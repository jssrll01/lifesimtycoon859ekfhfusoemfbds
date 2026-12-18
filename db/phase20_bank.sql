-- Phase 20: bank core. Safe to re-run.
create table if not exists public.bank_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  savings numeric not null default 0 check (savings >= 0),
  savings_at timestamptz not null default now(),
  loan_owed numeric not null default 0 check (loan_owed >= 0),
  loan_at timestamptz not null default now(),
  loan_due timestamptz,
  loan_limit int not null default 100,
  trust int not null default 0,
  credit numeric not null default 0 check (credit >= 0)
);
alter table public.bank_accounts enable row level security;
revoke all on public.bank_accounts from anon, authenticated;

create or replace function public.bank_settle(p_user uuid) returns public.bank_accounts
language plpgsql security definer set search_path = public as $$
declare b public.bank_accounts; d numeric;
begin
  insert into public.bank_accounts (user_id) values (p_user) on conflict (user_id) do nothing;
  select * into b from public.bank_accounts where user_id = p_user for update;
  d := extract(epoch from (now() - b.savings_at)) / 86400.0;
  if d > 0 and b.savings > 0 then b.savings := b.savings + b.savings * 0.00015 * d; end if;
  b.savings_at := now();
  d := extract(epoch from (now() - b.loan_at)) / 86400.0;
  if d > 0 and b.loan_owed > 0 then b.loan_owed := b.loan_owed + b.loan_owed * 0.0002 * d; end if;
  b.loan_at := now();
  update public.bank_accounts set savings = b.savings, savings_at = b.savings_at,
    loan_owed = b.loan_owed, loan_at = b.loan_at where user_id = p_user;
  return b;
end $$;

create or replace function public.bank_view(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare b public.bank_accounts;
begin
  b := public.bank_settle(p_user);
  return jsonb_build_object(
    'balance_cents', (select balance_cents from public.profiles where id = p_user),
    'savings', floor(b.savings)::bigint,
    'loan_owed', ceil(b.loan_owed)::bigint,
    'loan_due', b.loan_due,
    'loan_limit', b.loan_limit,
    'trust', b.trust,
    'trust_goal', 5,
    'credit', round(b.credit, 2),
    'held', b.loan_owed > 0 and b.loan_due is not null and b.loan_due < now()
  );
end $$;

create or replace function public.bank_guard(p_uid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_uid is null then raise exception 'not_authenticated'; end if;
  if exists (select 1 from public.profiles where id = p_uid and died_at is not null
             and died_at + interval '90 days' > now()) then raise exception 'dead'; end if;
end $$;

create or replace function public.bank_state() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform public.bank_guard(auth.uid());
  return public.bank_view(auth.uid());
end $$;

create or replace function public.bank_deposit(p_cents bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); b public.bank_accounts;
begin
  perform public.bank_guard(uid);
  if p_cents is null or p_cents < 1 then raise exception 'bad_amount'; end if;
  b := public.bank_settle(uid);
  if b.loan_owed > 0 and b.loan_due < now() then raise exception 'bank_held'; end if;
  perform public.apply_reward(uid, -p_cents, 0, 'Bank deposit');
  update public.bank_accounts set savings = savings + p_cents where user_id = uid;
  return public.bank_view(uid);
end $$;

create or replace function public.bank_withdraw(p_cents bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); b public.bank_accounts;
begin
  perform public.bank_guard(uid);
  if p_cents is null or p_cents < 1 then raise exception 'bad_amount'; end if;
  b := public.bank_settle(uid);
  if b.loan_owed > 0 and b.loan_due < now() then raise exception 'bank_held'; end if;
  if p_cents > floor(b.savings) then raise exception 'no_savings'; end if;
  update public.bank_accounts set savings = savings - p_cents where user_id = uid;
  perform public.apply_reward(uid, p_cents, 0, 'Bank withdrawal');
  return public.bank_view(uid);
end $$;

create or replace function public.bank_borrow(p_cents bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); b public.bank_accounts; days int;
begin
  perform public.bank_guard(uid);
  b := public.bank_settle(uid);
  if b.loan_owed > 0 then raise exception 'loan_active'; end if;
  if p_cents is null or p_cents < 1 or p_cents > b.loan_limit then raise exception 'over_limit'; end if;
  days := least(90, 14 * ceil(p_cents / 100.0))::int;
  update public.bank_accounts set loan_owed = p_cents, loan_at = now(),
    loan_due = now() + make_interval(days => days) where user_id = uid;
  perform public.apply_reward(uid, p_cents, 0, 'Bank loan');
  return public.bank_view(uid);
end $$;

create or replace function public.bank_repay(p_cents bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); b public.bank_accounts; pay bigint; left_owed numeric;
begin
  perform public.bank_guard(uid);
  if p_cents is null or p_cents < 1 then raise exception 'bad_amount'; end if;
  b := public.bank_settle(uid);
  if b.loan_owed <= 0 then raise exception 'no_loan'; end if;
  pay := least(p_cents, ceil(b.loan_owed)::bigint);
  perform public.apply_reward(uid, -pay, 0, 'Loan repayment');
  left_owed := greatest(0, b.loan_owed - pay);
  if left_owed <= 0 then
    b.trust := b.trust + 1;
    if b.trust >= 5 then
      b.loan_limit := floor(b.loan_limit * 1.5)::int;
      b.trust := 0;
    end if;
    update public.bank_accounts set loan_owed = 0, loan_due = null,
      trust = b.trust, loan_limit = b.loan_limit where user_id = uid;
  else
    update public.bank_accounts set loan_owed = left_owed where user_id = uid;
  end if;
  return public.bank_view(uid);
end $$;

create or replace function public.bank_exchange() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); b public.bank_accounts; whole bigint;
begin
  perform public.bank_guard(uid);
  b := public.bank_settle(uid);
  if b.loan_owed > 0 and b.loan_due < now() then raise exception 'bank_held'; end if;
  whole := floor(b.credit)::bigint;
  if whole < 1 then raise exception 'no_credit'; end if;
  update public.bank_accounts set savings = savings + whole, credit = credit - whole where user_id = uid;
  return public.bank_view(uid);
end $$;

revoke all on function public.bank_settle(uuid) from public, anon, authenticated;
revoke all on function public.bank_view(uuid) from public, anon, authenticated;
revoke all on function public.bank_guard(uuid) from public, anon, authenticated;
revoke all on function public.bank_state() from public, anon;
revoke all on function public.bank_deposit(bigint) from public, anon;
revoke all on function public.bank_withdraw(bigint) from public, anon;
revoke all on function public.bank_borrow(bigint) from public, anon;
revoke all on function public.bank_repay(bigint) from public, anon;
revoke all on function public.bank_exchange() from public, anon;
grant execute on function public.bank_state() to authenticated;
grant execute on function public.bank_deposit(bigint) to authenticated;
grant execute on function public.bank_withdraw(bigint) to authenticated;
grant execute on function public.bank_borrow(bigint) to authenticated;
grant execute on function public.bank_repay(bigint) to authenticated;
grant execute on function public.bank_exchange() to authenticated;

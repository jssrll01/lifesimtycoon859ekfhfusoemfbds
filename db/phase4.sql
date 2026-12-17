-- LifeSim Tycoon, Phase 4: economy and levels. Safe to re-run.
create table if not exists public.level_requirements (
  level int primary key check (level between 1 and 500),
  need numeric(40,0) not null check (need > 0)
);

do $$
declare
  n numeric := 100;
begin
  for i in 1..500 loop
    insert into public.level_requirements (level, need) values (i, n)
    on conflict (level) do update set need = excluded.need;
    n := round(n * 1.1);
  end loop;
end $$;

create table if not exists public.ledger (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  amount_cents bigint not null,
  exp_gained bigint not null,
  reason text not null check (char_length(reason) between 1 and 60),
  created_at timestamptz not null default now()
);
create index if not exists ledger_user_idx on public.ledger (user_id, id desc);

alter table public.level_requirements enable row level security;
alter table public.ledger enable row level security;
revoke all on public.level_requirements from anon, authenticated;
revoke all on public.ledger from anon, authenticated;

-- Only server code may call this. Players cannot.
create or replace function public.apply_reward(p_user uuid, p_cents bigint, p_exp bigint, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare
  r public.profiles;
  v_level int;
  v_exp numeric;
  req numeric;
begin
  if p_cents is null or p_exp is null or p_exp < 0 then raise exception 'bad_reward'; end if;
  select * into r from public.profiles where id = p_user for update;
  if not found then raise exception 'no_profile'; end if;
  if r.balance_cents + p_cents < 0 then raise exception 'insufficient_funds'; end if;

  v_level := r.level;
  v_exp := r.exp::numeric + p_exp;
  while v_level < 500 loop
    select q.need into req from public.level_requirements q where q.level = v_level + 1;
    exit when v_exp < req;
    v_exp := v_exp - req;
    v_level := v_level + 1;
  end loop;
  if v_level >= 500 then v_exp := 0; end if;

  update public.profiles
  set balance_cents = balance_cents + p_cents, level = v_level, exp = v_exp
  where id = p_user;
  insert into public.ledger (user_id, amount_cents, exp_gained, reason)
  values (p_user, p_cents, p_exp, p_reason);
end $$;

create or replace function public.economy_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  res jsonb;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select jsonb_build_object(
    'balance_cents', p.balance_cents,
    'level', p.level,
    'exp', p.exp,
    'exp_needed', q.need,
    'max_level', 500
  ) into res
  from public.profiles p
  left join public.level_requirements q on q.level = p.level + 1
  where p.id = uid;
  return res;
end $$;

create or replace function public.ledger_page(p_before bigint default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(t) order by t.id desc), '[]'::jsonb)
    from (
      select id, amount_cents, exp_gained, reason, created_at
      from public.ledger
      where user_id = uid and (p_before is null or id < p_before)
      order by id desc limit 20
    ) t
  );
end $$;

revoke all on function public.apply_reward(uuid, bigint, bigint, text) from public, anon, authenticated;
grant execute on function public.apply_reward(uuid, bigint, bigint, text) to service_role;
revoke all on function public.economy_state() from public, anon;
revoke all on function public.ledger_page(bigint) from public, anon;
grant execute on function public.economy_state() to authenticated;
grant execute on function public.ledger_page(bigint) to authenticated;

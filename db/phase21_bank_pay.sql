-- Phase 21: pay with wallet, savings or loan. Safe to re-run.
create or replace function public.pay_buy(p_item int, p_qty int, p_source text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  it public.items;
  b public.bank_accounts;
  have int;
  cost bigint;
  days int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_qty is null or p_qty < 1 or p_qty > 99 then raise exception 'bad_qty'; end if;
  if p_source is null or p_source not in ('wallet', 'savings', 'loan') then raise exception 'bad_source'; end if;
  select * into pr from public.profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  select * into it from public.items where id = p_item;
  if not found then raise exception 'no_item'; end if;
  select coalesce(max(qty), 0) into have from public.inventory where user_id = uid and item_id = it.id;
  if have + p_qty > 9999 then raise exception 'too_many'; end if;
  cost := it.price_cents::bigint * p_qty;

  if p_source = 'wallet' then
    perform public.apply_reward(uid, -cost, 0, left('Bought ' || it.name || ' x' || p_qty, 60));
  else
    b := public.bank_settle(uid);
    if b.loan_owed > 0 and b.loan_due < now() then raise exception 'bank_held'; end if;
    if p_source = 'savings' then
      if cost > floor(b.savings) then raise exception 'no_savings'; end if;
      update public.bank_accounts set savings = savings - cost where user_id = uid;
    else
      if b.loan_owed + cost > b.loan_limit then raise exception 'over_limit'; end if;
      if b.loan_owed = 0 then
        days := least(90, 14 * ceil(cost / 100.0))::int;
        update public.bank_accounts set loan_owed = cost, loan_at = now(),
          loan_due = now() + make_interval(days => days) where user_id = uid;
      else
        update public.bank_accounts set loan_owed = loan_owed + cost where user_id = uid;
      end if;
    end if;
    update public.bank_accounts set credit = credit + cost * 0.0001 where user_id = uid;
  end if;

  insert into public.inventory (user_id, item_id, qty) values (uid, it.id, p_qty)
  on conflict (user_id, item_id) do update set qty = public.inventory.qty + excluded.qty;
  return jsonb_build_object('balance_cents', (select balance_cents from public.profiles where id = uid));
end $$;

revoke all on function public.pay_buy(int, int, text) from public, anon;
grant execute on function public.pay_buy(int, int, text) to authenticated;

-- Phase 12: school costs 10% of clicks as hunger. Safe to re-run.
do $do$
declare
  d text := pg_get_functiondef('public.school_study(text,int)'::regprocedure);
  a text := 'total := r.partial_clicks + n;';
begin
  if position('school_hunger' in d) > 0 then return; end if;
  if position(a in d) = 0 then raise exception 'school_study changed'; end if;
  execute replace(d, a, '-- school_hunger
  update public.player_vitals set
    hunger = greatest(0, hunger - ((r.clicks_today + n) / 10 - r.clicks_today / 10)),
    updated_at = case when hunger > 0 and hunger <= (r.clicks_today + n) / 10 - r.clicks_today / 10
      then now() else updated_at end
  where user_id = uid;
  ' || a);
end $do$;

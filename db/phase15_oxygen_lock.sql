-- Phase 15: oxygen 85 or below blocks work, school and gym. Safe to re-run.
create or replace function public.mark_activity(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare v public.player_vitals;
begin
  v := public.settle_vitals(p_user);
  if v.oxygen <= 85 then raise exception 'low_oxygen'; end if;
  update public.player_vitals set energy_from = now() + interval '30 minutes' where user_id = p_user;
end $$;
revoke all on function public.mark_activity(uuid) from public, anon, authenticated;

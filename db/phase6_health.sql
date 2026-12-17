-- LifeSim Tycoon, Phase 6 paste 1: health and death. Safe to re-run.
create or replace function public.health_view(p_uid uuid) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'health', p.health,
    'max_health', 1000,
    'dead', (p.died_at is not null and p.died_at + interval '90 days' > now()),
    'died_at', p.died_at,
    'revive_at', case when p.died_at is not null then p.died_at + interval '90 days' end
  )
  from public.profiles p where p.id = p_uid
$$;

-- Server code only. Players cannot call this.
create or replace function public.apply_health(p_user uuid, p_delta int, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  r public.profiles;
  v int;
begin
  if p_delta is null or p_delta < -1000 or p_delta > 1000 then raise exception 'bad_health'; end if;
  select * into r from public.profiles where id = p_user for update;
  if not found then raise exception 'no_profile'; end if;

  if r.died_at is not null then
    if r.died_at + interval '90 days' > now() then
      return public.health_view(p_user);
    end if;
    r.health := 1000;
    r.died_at := null;
  end if;

  v := greatest(0, least(1000, r.health + p_delta));
  update public.profiles
  set health = v, died_at = case when v = 0 then now() else null end
  where id = p_user;
  return public.health_view(p_user);
end $$;

create or replace function public.health_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  r public.profiles;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into r from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if r.died_at is not null and r.died_at + interval '90 days' <= now() then
    update public.profiles set health = 1000, died_at = null where id = uid;
  end if;
  return public.health_view(uid);
end $$;

revoke all on function public.health_view(uuid) from public, anon, authenticated;
revoke all on function public.apply_health(uuid, int, text) from public, anon, authenticated;
grant execute on function public.apply_health(uuid, int, text) to service_role;
revoke all on function public.health_state() from public, anon;
grant execute on function public.health_state() to authenticated;

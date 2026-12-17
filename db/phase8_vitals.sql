-- LifeSim Tycoon, Phase 8 paste 1: hunger and strength. Safe to re-run.
create table if not exists public.player_vitals (
  user_id uuid primary key references auth.users(id) on delete cascade,
  hunger int not null default 1000 check (hunger between 0 and 1000),
  strength int not null default 0 check (strength between 0 and 1000),
  starve_used int not null default 0 check (starve_used between 0 and 500),
  updated_at timestamptz not null default now()
);
alter table public.player_vitals enable row level security;
revoke all on public.player_vitals from anon, authenticated;

-- Decay stays OFF until players can buy and eat food.
do $$
begin
  if to_regprocedure('public.vitals_live()') is null then
    execute 'create function public.vitals_live() returns boolean language sql stable as ''select false''';
  end if;
end $$;

create or replace function public.settle_vitals(p_user uuid) returns public.player_vitals
language plpgsql security definer set search_path = public as $$
declare
  pr public.profiles;
  v public.player_vitals;
  pts int;
  mins int;
  m int;
  take int;
begin
  select * into pr from public.profiles where id = p_user for update;
  if not found then raise exception 'no_profile'; end if;
  insert into public.player_vitals (user_id) values (p_user) on conflict (user_id) do nothing;
  select * into v from public.player_vitals where user_id = p_user for update;

  if pr.died_at is not null then
    if v.updated_at <> pr.died_at + interval '90 days' then
      v.hunger := 1000; v.strength := 0; v.starve_used := 0;
      v.updated_at := pr.died_at + interval '90 days';
    end if;
    if pr.died_at + interval '90 days' <= now() then
      pr.died_at := null; pr.health := 1000;
    end if;
  end if;

  if not public.vitals_live() then
    v.updated_at := greatest(v.updated_at, now());
  elsif pr.died_at is null then
    if v.hunger > 0 then
      v.starve_used := 0;
      pts := greatest(0, floor(extract(epoch from (now() - v.updated_at)) / 120))::int;
      pts := least(pts, v.hunger);
      v.hunger := v.hunger - pts;
      v.updated_at := v.updated_at + pts * interval '2 minutes';
    end if;
    if v.hunger = 0 then
      mins := greatest(0, floor(extract(epoch from (now() - v.updated_at)) / 60))::int;
      take := least(v.strength, 500 - v.starve_used);
      m := least(mins, (take + 9) / 10);
      take := least(take, m * 10);
      v.strength := v.strength - take;
      v.starve_used := v.starve_used + take;
      mins := mins - m;
      v.updated_at := v.updated_at + m * interval '1 minute';
      m := least(mins, (pr.health + 9) / 10);
      pr.health := greatest(0, pr.health - m * 10);
      v.updated_at := v.updated_at + m * interval '1 minute';
      if pr.health = 0 then
        pr.died_at := v.updated_at;
        v.hunger := 1000; v.strength := 0; v.starve_used := 0;
        v.updated_at := pr.died_at + interval '90 days';
      end if;
    end if;
  end if;

  update public.profiles set health = pr.health, died_at = pr.died_at where id = p_user;
  update public.player_vitals set hunger = v.hunger, strength = v.strength,
    starve_used = v.starve_used, updated_at = v.updated_at
  where user_id = p_user;
  return v;
end $$;

create or replace function public.vitals_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  v public.player_vitals;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  v := public.settle_vitals(uid);
  return public.health_view(uid) || jsonb_build_object('hunger', v.hunger, 'strength', v.strength);
end $$;

revoke all on function public.vitals_live() from public, anon, authenticated;
revoke all on function public.settle_vitals(uuid) from public, anon, authenticated;
revoke all on function public.vitals_state() from public, anon;
grant execute on function public.vitals_state() to authenticated;

-- Phase 14: energy, oxygen, organs. Safe to re-run.
alter table public.player_vitals
  add column if not exists energy int not null default 1000 check (energy between 0 and 1000),
  add column if not exists energy_from timestamptz not null default now(),
  add column if not exists oxygen int not null default 100 check (oxygen between 0 and 100),
  add column if not exists oxygen_at timestamptz not null default now(),
  add column if not exists organs int not null default 100 check (organs between 0 and 100);

create or replace function public.settle_vitals(p_user uuid) returns public.player_vitals
language plpgsql security definer set search_path = public as $$
declare
  pr public.profiles;
  v public.player_vitals;
  pts int;
  mins int;
  m int;
  take int;
  k int;
  dx int;
  stp interval;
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

  if public.vitals_live() and pr.died_at is null then
    -- energy: +5 per minute, starting 30 minutes after the last activity
    if v.energy < 1000 and now() > v.energy_from then
      k := floor(extract(epoch from (now() - v.energy_from)) / 60)::int;
      if k > 0 then
        k := least(k, (1000 - v.energy + 4) / 5);
        v.energy := least(1000, v.energy + k * 5);
        v.energy_from := v.energy_from + k * interval '1 minute';
      end if;
    end if;
    if v.energy >= 1000 then v.energy_from := greatest(v.energy_from, now()); end if;

    -- oxygen: +5 per 30 min above 30; at 30 or below it only drains
    if v.oxygen > 30 then
      if v.oxygen < 100 then
        k := floor(extract(epoch from (now() - v.oxygen_at)) / 1800)::int;
        if k > 0 then
          k := least(k, (100 - v.oxygen + 4) / 5);
          v.oxygen := least(100, v.oxygen + k * 5);
          v.oxygen_at := v.oxygen_at + k * interval '30 minutes';
        end if;
      end if;
      if v.oxygen >= 100 then v.oxygen_at := now(); end if;
    else
      loop
        exit when v.oxygen <= 0;
        stp := case when v.oxygen <= 10 then interval '30 minutes' else interval '1 hour' end;
        exit when now() - v.oxygen_at < stp;
        dx := case when v.oxygen <= 10 then 5 when v.oxygen <= 20 then 2 else 1 end;
        v.oxygen := greatest(0, v.oxygen - dx);
        v.oxygen_at := v.oxygen_at + stp;
      end loop;
      if v.oxygen <= 0 then v.oxygen_at := now(); end if;
    end if;
  else
    v.oxygen_at := now();
    v.energy_from := greatest(v.energy_from, now());
  end if;

  update public.profiles set health = pr.health, died_at = pr.died_at where id = p_user;
  update public.player_vitals set hunger = v.hunger, strength = v.strength,
    starve_used = v.starve_used, updated_at = v.updated_at,
    energy = v.energy, energy_from = v.energy_from,
    oxygen = v.oxygen, oxygen_at = v.oxygen_at
  where user_id = p_user;
  return v;
end $$;

create or replace function public.mark_activity(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform public.settle_vitals(p_user);
  update public.player_vitals set energy_from = now() + interval '30 minutes' where user_id = p_user;
end $$;

create or replace function public.vitals_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  v public.player_vitals;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  v := public.settle_vitals(uid);
  return public.health_view(uid) || jsonb_build_object('hunger', v.hunger, 'strength', v.strength,
    'energy', v.energy, 'oxygen', v.oxygen, 'organs', v.organs);
end $$;

revoke all on function public.settle_vitals(uuid) from public, anon, authenticated;
revoke all on function public.mark_activity(uuid) from public, anon, authenticated;
revoke all on function public.vitals_state() from public, anon;
grant execute on function public.vitals_state() to authenticated;

-- every work, school and gym click counts as activity
do $do$
declare
  sig text;
  d text;
  a text := 'if uid is null then raise exception ''not_authenticated''; end if;';
begin
  foreach sig in array array['public.school_study(text,int)', 'public.work_click(bigint,int)', 'public.gym_click(int,int)'] loop
    d := pg_get_functiondef(sig::regprocedure);
    if position('mark_activity' in d) = 0 then
      if position(a in d) = 0 then raise exception '% changed', sig; end if;
      execute replace(d, a, a || E'\n  perform public.mark_activity(uid);');
    end if;
  end loop;
end $do$;

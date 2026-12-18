-- Phase 18: lifestyle. Safe to re-run.
alter table public.player_vitals
  add column if not exists lifestyle int not null default 1000 check (lifestyle between 0 and 1000),
  add column if not exists low_hunger boolean not null default false,
  add column if not exists life_at timestamptz not null default now(),
  add column if not exists energy_bonus numeric not null default 0,
  add column if not exists oxygen_bonus numeric not null default 0;

create table if not exists public.lifestyle_carry (
  user_id uuid primary key references auth.users(id) on delete cascade,
  str_frac numeric not null default 0
);
alter table public.lifestyle_carry enable row level security;
revoke all on public.lifestyle_carry from anon, authenticated;

create or replace function public.lifestyle_str_bonus(p_user uuid, p_base int) returns int
language plpgsql security definer set search_path = public as $$
declare ls int; f numeric; b int;
begin
  select lifestyle into ls from public.player_vitals where user_id = p_user;
  if ls is null or ls <= 800 then return 0; end if;
  insert into public.lifestyle_carry (user_id) values (p_user) on conflict do nothing;
  update public.lifestyle_carry set str_frac = str_frac + p_base * 0.01
    where user_id = p_user returning str_frac into f;
  b := floor(f)::int;
  update public.lifestyle_carry set str_frac = f - b where user_id = p_user;
  return b;
end $$;

create or replace function public.settle_vitals(p_user uuid) returns public.player_vitals
language plpgsql security definer set search_path = public as $$
declare
  pr public.profiles;
  v public.player_vitals;
  e record;
  pts int; mins int; m int; take int; k int; dx int; add int;
  tgt int; hrs1 int; hrs2 int; before_h int; h0 int;
  stp interval;
  u0 timestamptz;
  fz double precision; im double precision; ov1 double precision; ov2 double precision; frac double precision;
  bon numeric;
  tank_on boolean;
begin
  perform set_config('lifesim.bypass', '1', true);
  select * into pr from public.profiles where id = p_user for update;
  if not found then raise exception 'no_profile'; end if;
  insert into public.player_vitals (user_id) values (p_user) on conflict (user_id) do nothing;
  select * into v from public.player_vitals where user_id = p_user for update;

  if pr.died_at is not null then
    if v.updated_at <> pr.died_at + interval '90 days' then
      v.hunger := 1000; v.strength := 0; v.starve_used := 0;
      v.updated_at := pr.died_at + interval '90 days';
      v.hunger_lock_until := null;
      delete from public.active_effects where user_id = p_user;
    end if;
    if pr.died_at + interval '90 days' <= now() then
      pr.died_at := null; pr.health := 1000; v.organs := 100;
      v.lifestyle := 1000; v.low_hunger := false; v.life_at := now();
    end if;
  end if;

  if not public.vitals_live() then
    v.updated_at := greatest(v.updated_at, now());
  elsif pr.died_at is null then
    fz := public.effect_overlap(p_user, v.updated_at, now(), 'freeze');
    if fz > 0 then v.updated_at := v.updated_at + make_interval(secs => fz); end if;
    h0 := v.hunger;
    u0 := v.updated_at;
    if v.hunger > 0 then
      v.starve_used := 0;
      pts := greatest(0, floor(extract(epoch from (now() - v.updated_at)) / 120))::int;
      pts := least(pts, v.hunger);
      v.hunger := v.hunger - pts;
      v.updated_at := v.updated_at + pts * interval '2 minutes';
    end if;
    if v.hunger = 0 then
      im := public.effect_overlap(p_user, v.updated_at, now(), 'immune');
      if im > 0 then v.updated_at := v.updated_at + make_interval(secs => im); end if;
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
        v.hunger_lock_until := null;
        delete from public.active_effects where user_id = p_user;
      end if;
    end if;
  end if;

  if public.vitals_live() and pr.died_at is null then
    -- lifestyle: -1% per hour while hunger is at 20% or below, until it passes 30%
    if h0 is not null then
      if v.low_hunger and h0 > 300 then
        v.low_hunger := false; v.life_at := now();
      end if;
      if not v.low_hunger and v.hunger <= 200 then
        v.low_hunger := true;
        v.life_at := case when h0 <= 200 then u0 else u0 + (h0 - 200) * interval '2 minutes' end;
      end if;
    end if;
    if v.low_hunger then
      k := floor(extract(epoch from (now() - v.life_at)) / 3600)::int;
      if k > 0 then
        v.lifestyle := greatest(0, v.lifestyle - 10 * k);
        v.life_at := v.life_at + k * interval '1 hour';
      end if;
    else
      v.life_at := now();
    end if;

    ov2 := public.drug_overlap_n(p_user, v.pen_at, now(), 2) + v.pen_carry;
    ov1 := public.drug_overlap_n(p_user, v.pen_at, now(), 1)
         - public.drug_overlap_n(p_user, v.pen_at, now(), 2) + v.pen_carry1;
    hrs2 := floor(ov2 / 3600)::int;
    v.pen_carry := floor(ov2 - hrs2 * 3600)::int;
    hrs1 := floor(ov1 / 3600)::int;
    v.pen_carry1 := floor(ov1 - hrs1 * 3600)::int;
    v.pen_at := now();
    if hrs1 > 0 or hrs2 > 0 then
      pr.health := greatest(0, pr.health - 10 * hrs2);
      v.oxygen := greatest(0, v.oxygen - hrs2);
      v.organs := greatest(0, v.organs - 2 * hrs1 - 5 * hrs2);
    end if;

    before_h := v.hunger;
    for e in
      select a.id, a.started_at, a.ends_at, a.applied, a.saved, x.kind, x.minutes, x.str_per_hour,
             x.str_max, x.oxy_total, x.end_hunger_pct, x.end_hunger_set, x.end_energy_pct, x.end_health_pct
      from public.active_effects a join public.item_effects x on x.item_id = a.item_id
      where a.user_id = p_user order by a.started_at
    loop
      frac := least(1.0, extract(epoch from (now() - e.started_at)) / (e.minutes * 60.0));
      if e.str_per_hour > 0 then
        tgt := floor(e.str_per_hour * e.minutes / 60.0 * frac)::int;
        if tgt > e.applied then
          v.strength := least(1000, v.strength + tgt - e.applied);
          update public.active_effects set applied = tgt where id = e.id;
        end if;
      end if;
      if e.oxy_total > 0 then
        tgt := floor(e.oxy_total * frac)::int;
        if tgt > e.applied then
          if v.oxygen <= 30 then v.oxygen_at := now(); end if;
          v.oxygen := least(100, v.oxygen + tgt - e.applied);
          update public.active_effects set applied = tgt where id = e.id;
        end if;
      end if;
      if now() >= e.ends_at then
        v.energy := greatest(0, v.energy - e.end_energy_pct * 10);
        v.hunger := greatest(0, v.hunger - e.end_hunger_pct * 10);
        if e.end_hunger_set is not null then v.hunger := least(v.hunger, e.end_hunger_set); end if;
        pr.health := greatest(0, pr.health - e.end_health_pct * 10);
        if e.str_max then v.strength := e.saved; end if;
        if e.kind = 'tank' then v.oxygen_at := greatest(v.oxygen_at, e.ends_at); end if;
        delete from public.active_effects where id = e.id;
      end if;
    end loop;
    if before_h > 0 and v.hunger = 0 then v.updated_at := now(); end if;
    if (pr.health = 0 or v.organs <= 0) and pr.died_at is null then
      pr.died_at := now();
      v.hunger := 1000; v.strength := 0; v.starve_used := 0;
      v.updated_at := pr.died_at + interval '90 days';
      v.hunger_lock_until := null;
      delete from public.active_effects where user_id = p_user;
    end if;
  end if;

  if public.vitals_live() and pr.died_at is null then
    if v.energy < 1000 and now() > v.energy_from then
      k := floor(extract(epoch from (now() - v.energy_from)) / 60)::int;
      if k > 0 then
        k := least(k, (1000 - v.energy + 4) / 5);
        add := 0;
        if v.lifestyle > 800 then
          bon := v.energy_bonus + k * 5 * 0.01;
          add := floor(bon)::int;
          v.energy_bonus := bon - add;
        end if;
        v.energy := least(1000, v.energy + k * 5 + add);
        v.energy_from := v.energy_from + k * interval '1 minute';
      end if;
    end if;
    if v.energy >= 1000 then v.energy_from := greatest(v.energy_from, now()); end if;

    if v.oxygen > 30 then
      if v.oxygen < 100 then
        k := floor(extract(epoch from (now() - v.oxygen_at)) / 1800)::int;
        if k > 0 then
          k := least(k, (100 - v.oxygen + 4) / 5);
          add := 0;
          if v.lifestyle > 800 then
            bon := v.oxygen_bonus + k * 5 * 0.01;
            add := floor(bon)::int;
            v.oxygen_bonus := bon - add;
          end if;
          v.oxygen := least(100, v.oxygen + k * 5 + add);
          v.oxygen_at := v.oxygen_at + k * interval '30 minutes';
        end if;
      end if;
      if v.oxygen >= 100 then v.oxygen_at := now(); end if;
    else
      tank_on := exists (select 1 from public.active_effects a
        join public.item_effects x on x.item_id = a.item_id
        where a.user_id = p_user and x.kind = 'tank' and a.ends_at > now());
      if tank_on then
        v.oxygen_at := now();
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
    end if;
  else
    v.oxygen_at := now();
    v.energy_from := greatest(v.energy_from, now());
    v.pen_at := now();
    v.pen_carry := 0;
    v.pen_carry1 := 0;
  end if;

  update public.profiles set health = pr.health, died_at = pr.died_at where id = p_user;
  update public.player_vitals set hunger = v.hunger, strength = v.strength,
    starve_used = v.starve_used, updated_at = v.updated_at,
    energy = v.energy, energy_from = v.energy_from,
    oxygen = v.oxygen, oxygen_at = v.oxygen_at, organs = v.organs,
    pen_at = v.pen_at, pen_carry = v.pen_carry, pen_carry1 = v.pen_carry1,
    hunger_lock_until = v.hunger_lock_until,
    lifestyle = v.lifestyle, low_hunger = v.low_hunger, life_at = v.life_at,
    energy_bonus = v.energy_bonus, oxygen_bonus = v.oxygen_bonus
  where user_id = p_user;
  perform set_config('lifesim.bypass', '', true);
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
  return public.health_view(uid) || jsonb_build_object('hunger', v.hunger, 'strength', v.strength,
    'energy', v.energy, 'oxygen', v.oxygen, 'organs', v.organs, 'lifestyle', v.lifestyle,
    'effects', (select coalesce(jsonb_agg(jsonb_build_object('name', i.name, 'ends_at', a.ends_at)
        order by a.ends_at), '[]'::jsonb)
      from public.active_effects a join public.items i on i.id = a.item_id
      where a.user_id = uid and a.ends_at > now()));
end $$;

-- each drug used: lifestyle -5%
do $do$
declare d text := pg_get_functiondef('public.inventory_use(int)'::regprocedure);
  a text := 'if fx.fill_hunger then';
begin
  if position('lifestyle' in d) > 0 then return; end if;
  if position(a in d) = 0 then raise exception 'inventory_use changed'; end if;
  execute replace(d, a, 'if fx.kind = ''drug'' then update public.player_vitals set lifestyle = greatest(0, lifestyle - 50) where user_id = uid; end if;
  ' || a);
end $do$;

-- gym: +1% strength bonus while lifestyle is above 80%
do $do$
declare d text := pg_get_functiondef('public.gym_click(int,int)'::regprocedure);
  a text := 'strength = least(1000, strength + x.clicks / 10),';
begin
  if position('lifestyle_str_bonus' in d) > 0 then return; end if;
  if position(a in d) = 0 then raise exception 'gym_click changed'; end if;
  execute replace(d, a, 'strength = least(1000, strength + x.clicks / 10 + public.lifestyle_str_bonus(uid, x.clicks / 10)),');
end $do$;

revoke all on function public.lifestyle_str_bonus(uuid, int) from public, anon, authenticated;
revoke all on function public.settle_vitals(uuid) from public, anon, authenticated;
revoke all on function public.vitals_state() from public, anon;
grant execute on function public.vitals_state() to authenticated;

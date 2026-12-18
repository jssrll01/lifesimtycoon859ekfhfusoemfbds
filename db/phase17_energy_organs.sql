-- Phase 17: energy costs, food energy, organs rules. Safe to re-run.
alter table public.player_vitals add column if not exists pen_carry1 int not null default 0;

create or replace function public.drug_overlap_n(p_user uuid, p_from timestamptz, p_to timestamptz, p_n int)
returns double precision language plpgsql stable set search_path = public as $$
declare
  r record;
  tot double precision := 0;
begin
  if p_to <= p_from then return 0; end if;
  for r in
    select o.t, o.n from (
      select p.t, lead(p.t) over (order by p.t) as n from (
        select p_from as t
        union select p_to
        union select a.started_at from public.active_effects a join public.item_effects x on x.item_id = a.item_id
          where a.user_id = p_user and x.kind = 'drug' and a.started_at > p_from and a.started_at < p_to
        union select a.ends_at from public.active_effects a join public.item_effects x on x.item_id = a.item_id
          where a.user_id = p_user and x.kind = 'drug' and a.ends_at > p_from and a.ends_at < p_to
      ) p
    ) o where o.n is not null
  loop
    if (select count(*) from public.active_effects a join public.item_effects x on x.item_id = a.item_id
        where a.user_id = p_user and x.kind = 'drug'
          and a.started_at <= r.t + (r.n - r.t) / 2 and a.ends_at > r.t + (r.n - r.t) / 2) >= p_n then
      tot := tot + extract(epoch from (r.n - r.t));
    end if;
  end loop;
  return tot;
end $$;

create or replace function public.settle_vitals(p_user uuid) returns public.player_vitals
language plpgsql security definer set search_path = public as $$
declare
  pr public.profiles;
  v public.player_vitals;
  e record;
  pts int; mins int; m int; take int; k int; dx int;
  tgt int; hrs1 int; hrs2 int; before_h int;
  stp interval;
  fz double precision; im double precision; ov1 double precision; ov2 double precision; frac double precision;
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
    end if;
  end if;

  if not public.vitals_live() then
    v.updated_at := greatest(v.updated_at, now());
  elsif pr.died_at is null then
    fz := public.effect_overlap(p_user, v.updated_at, now(), 'freeze');
    if fz > 0 then v.updated_at := v.updated_at + make_interval(secs => fz); end if;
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
    -- one drug: organs -2 per hour. two or more: organs -5, health -1%, oxygen -1 per hour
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
        v.energy := least(1000, v.energy + k * 5);
        v.energy_from := v.energy_from + k * interval '1 minute';
      end if;
    end if;
    if v.energy >= 1000 then v.energy_from := greatest(v.energy_from, now()); end if;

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
    hunger_lock_until = v.hunger_lock_until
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
    'energy', v.energy, 'oxygen', v.oxygen, 'organs', v.organs,
    'effects', (select coalesce(jsonb_agg(jsonb_build_object('name', i.name, 'ends_at', a.ends_at)
        order by a.ends_at), '[]'::jsonb)
      from public.active_effects a join public.items i on i.id = a.item_id
      where a.user_id = uid and a.ends_at > now()));
end $$;

-- energy cost: 1 energy per click for work, school and gym
create or replace function public.charge_energy(p_user uuid, p_cost int) returns void
language plpgsql security definer set search_path = public as $$
declare cur int;
begin
  select energy into cur from public.player_vitals where user_id = p_user for update;
  if not found then return; end if;
  if cur <= 0 then raise exception 'no_energy'; end if;
  update public.player_vitals set energy = greatest(0, energy - p_cost),
    energy_from = now() + interval '30 minutes' where user_id = p_user;
end $$;

create or replace function public.energy_charge_trg() returns trigger
language plpgsql security definer set search_path = public as $$
declare d int;
begin
  if TG_TABLE_NAME = 'employment' then
    if NEW.cycle_start is distinct from OLD.cycle_start then d := NEW.clicks_done;
    else d := NEW.clicks_done - OLD.clicks_done; end if;
  elsif TG_TABLE_NAME = 'school_progress' then
    d := NEW.clicks_today - OLD.clicks_today;
  else
    if NEW.day_key is distinct from OLD.day_key then d := NEW.clicks;
    else d := NEW.clicks - OLD.clicks; end if;
  end if;
  if d > 0 then perform public.charge_energy(NEW.user_id, d); end if;
  return NEW;
end $$;

drop trigger if exists energy_work on public.employment;
create trigger energy_work before update on public.employment
  for each row execute function public.energy_charge_trg();
drop trigger if exists energy_school on public.school_progress;
create trigger energy_school before update on public.school_progress
  for each row execute function public.energy_charge_trg();
drop trigger if exists energy_gym on public.gym_progress;
create trigger energy_gym before update on public.gym_progress
  for each row execute function public.energy_charge_trg();

-- food gives energy: 10% of its hunger
do $do$
declare d text := pg_get_functiondef('public.inventory_eat(int)'::regprocedure);
  a text := 'return public.inventory_view(uid);';
begin
  if position('food_energy' in d) > 0 then return; end if;
  if position(a in d) = 0 then raise exception 'inventory_eat changed'; end if;
  execute replace(d, a, 'update public.player_vitals set energy = least(1000, energy + it.hunger / 10) where user_id = uid; -- food_energy
  ' || a);
end $do$;

revoke all on function public.drug_overlap_n(uuid, timestamptz, timestamptz, int) from public, anon, authenticated;
revoke all on function public.settle_vitals(uuid) from public, anon, authenticated;
revoke all on function public.charge_energy(uuid, int) from public, anon, authenticated;
revoke all on function public.energy_charge_trg() from public, anon, authenticated;
revoke all on function public.vitals_state() from public, anon;
grant execute on function public.vitals_state() to authenticated;

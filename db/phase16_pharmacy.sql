-- Phase 16: pharmacy, drug effects, oxygen tanks. Safe to re-run.
alter table public.player_vitals
  add column if not exists hunger_lock_until timestamptz,
  add column if not exists pen_at timestamptz not null default now(),
  add column if not exists pen_carry int not null default 0;

create table if not exists public.item_effects (
  item_id int primary key references public.items(id) on delete cascade,
  code text unique not null,
  classification text not null,
  kind text not null,
  minutes int not null,
  no_hunger boolean not null default false,
  starve_safe boolean not null default false,
  food_bonus int not null default 0,
  fill_hunger boolean not null default false,
  str_per_hour int not null default 0,
  str_max boolean not null default false,
  oxy_total int not null default 0,
  end_hunger_pct int not null default 0,
  end_hunger_set int,
  end_energy_pct int not null default 0,
  end_health_pct int not null default 0,
  summary text not null
);
create table if not exists public.active_effects (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  item_id int not null references public.items(id),
  started_at timestamptz not null,
  ends_at timestamptz not null,
  applied int not null default 0,
  saved int not null default 0
);
create index if not exists active_effects_user_idx on public.active_effects (user_id);
alter table public.item_effects enable row level security;
alter table public.active_effects enable row level security;
revoke all on public.item_effects from anon, authenticated;
revoke all on public.active_effects from anon, authenticated;

do $do$
declare r record; iid int;
begin
  for r in select * from (values
    ('Noverex (NVX-01)','NVX-01','Experimental Appetite Suppressant','drug',1440,40,true,false,0,false,0,false,0,75,null::int,0,0,'No hunger loss for 24h. After: hunger -75%.'),
    ('Appetron (APT-02)','APT-02','Appetite Suppressant','drug',720,25,false,true,0,false,0,false,0,0,null::int,20,0,'No starvation damage at 0 hunger for 12h. After: energy -20%.'),
    ('Saturox (STX-03)','STX-03','Satiety Inducer','drug',480,30,true,false,0,true,0,false,0,0,100,20,0,'Hunger full and frozen for 8h. After: hunger drops to 100, energy -20%.'),
    ('Hungerex (HGX-04)','HGX-04','Hunger Suppressant','drug',960,30,true,false,0,false,0,false,0,0,null::int,10,0,'Hunger stays frozen for 16h. After: energy -10%.'),
    ('Apetrex (APX-05)','APX-05','Appetite Regulator','drug',60,5,false,false,50,false,0,false,0,0,null::int,10,0,'Food gives +50% hunger for 1h. After: energy -10%.'),
    ('Nutravax (NTX-06)','NTX-06','Experimental Metabolic Suppressant','drug',1440,35,true,false,0,false,0,false,0,0,null::int,0,3,'No hunger for 24h. After: health -3%.'),
    ('Satirox (SRX-07)','SRX-07','Synthetic Satiety Agent','drug',360,20,true,false,0,true,0,false,0,0,150,0,0,'Hunger full and frozen for 6h. After: hunger drops to 150.'),
    ('Gastroven (GSV-08)','GSV-08','Gastrointestinal Suppressant','drug',60,4,true,false,0,false,0,false,0,0,null::int,10,0,'No hunger for 1h. After: energy -10%.'),
    ('Somnirex (SMX-10)','SMX-10','Experimental Appetite Suppressant','drug',2940,60,true,false,0,false,0,false,0,0,null::int,0,6,'No hunger for 49h. After: health -6%.'),
    ('Strenovex (STX-01)','STX-01','Experimental Strength Enhancer','drug',120,8,false,false,0,false,10,false,0,0,null::int,10,0,'Strength +10 per hour for 2h. After: energy -10%.'),
    ('Titanex (TTX-04)','TTX-04','Advanced Muscular Enhancer','drug',360,20,false,false,0,false,15,false,0,0,null::int,7,0,'Strength +15 per hour for 6h. After: energy -7%.'),
    ('Maxoril (MXR-06)','MXR-06','High-Potency Strength Enhancer','drug',60,50,false,false,0,false,200,false,0,20,null::int,0,0,'Strength +200 per hour for 1h. After: hunger -20%.'),
    ('Dynarex (DNR-09)','DNR-09','Synthetic Strength Enhancer','drug',30,80,false,false,0,false,0,true,0,0,null::int,10,0,'Strength maxed for 30 min, then returns. After: energy -10%.'),
    ('OxyPure (OXP-01)','OXP-01','Portable Oxygen Tank','tank',120,10,false,false,0,false,0,false,2,0,null::int,0,0,'Oxygen +1 per hour for 2h.'),
    ('Airvex (ARX-02)','ARX-02','Medical Oxygen Cylinder','tank',240,20,false,false,0,false,0,false,4,0,null::int,0,0,'Oxygen +1 per hour for 4h, plus 1% bonus.'),
    ('OxyMax (OXM-03)','OXM-03','High-Capacity Oxygen Tank','tank',480,40,false,false,0,false,0,false,8,0,null::int,0,0,'Oxygen +1 per hour for 8h.'),
    ('Aerovent (ARV-05)','ARV-05','Emergency Oxygen Supply','tank',30,15,false,false,0,false,0,false,5,0,null::int,0,0,'Oxygen +5 over 30 minutes.'),
    ('OxyCore (OXC-06)','OXC-06','Industrial Oxygen Cylinder','tank',360,30,false,false,0,false,0,false,6,0,null::int,0,0,'Oxygen +1 per hour for 6h.'),
    ('Pulmora (PLM-07)','PLM-07','Medical Oxygen Tank','tank',180,15,false,false,0,false,0,false,3,0,null::int,0,0,'Oxygen +1 per hour for 3h.'),
    ('AirNova (ANV-08)','ANV-08','Advanced Portable Oxygen System','tank',720,60,false,false,0,false,0,false,12,0,null::int,0,0,'Oxygen +1 per hour for 12h.')
  ) as d(name, code, cls, kind, minutes, coins, nh, ss, bonus, fl, sph, smax, oxy, ehp, ehs, een, ehl, summary)
  loop
    insert into public.items (kind, name, hunger, price_cents)
    values (case when r.kind = 'tank' then 'oxygen' else 'drug' end, r.name, 0, r.coins * 100)
    on conflict (name) do update set kind = excluded.kind, price_cents = excluded.price_cents
    returning id into iid;
    insert into public.item_effects (item_id, code, classification, kind, minutes, no_hunger, starve_safe,
      food_bonus, fill_hunger, str_per_hour, str_max, oxy_total, end_hunger_pct, end_hunger_set,
      end_energy_pct, end_health_pct, summary)
    values (iid, r.code, r.cls, r.kind, r.minutes, r.nh, r.ss, r.bonus, r.fl, r.sph, r.smax, r.oxy,
      r.ehp, r.ehs, r.een, r.ehl, r.summary)
    on conflict (item_id) do update set code = excluded.code, classification = excluded.classification,
      kind = excluded.kind, minutes = excluded.minutes, no_hunger = excluded.no_hunger,
      starve_safe = excluded.starve_safe, food_bonus = excluded.food_bonus, fill_hunger = excluded.fill_hunger,
      str_per_hour = excluded.str_per_hour, str_max = excluded.str_max, oxy_total = excluded.oxy_total,
      end_hunger_pct = excluded.end_hunger_pct, end_hunger_set = excluded.end_hunger_set,
      end_energy_pct = excluded.end_energy_pct, end_health_pct = excluded.end_health_pct,
      summary = excluded.summary;
  end loop;
end $do$;

-- hunger cannot be deducted while a no-hunger drug is active
create or replace function public.vitals_freeze_guard() returns trigger
language plpgsql as $$
begin
  if NEW.hunger < OLD.hunger and OLD.hunger_lock_until is not null and OLD.hunger_lock_until > now()
     and coalesce(current_setting('lifesim.bypass', true), '') <> '1' then
    NEW.hunger := OLD.hunger;
    NEW.updated_at := OLD.updated_at;
  end if;
  return NEW;
end $$;
drop trigger if exists vitals_freeze on public.player_vitals;
create trigger vitals_freeze before update on public.player_vitals
  for each row execute function public.vitals_freeze_guard();

create or replace function public.effect_overlap(p_user uuid, p_from timestamptz, p_to timestamptz, p_mode text)
returns double precision language plpgsql stable set search_path = public as $$
declare
  e record;
  t0 timestamptz := p_from;
  ss timestamptz;
  tot double precision := 0;
begin
  if p_to <= p_from then return 0; end if;
  for e in
    select greatest(a.started_at, p_from) as s1, least(a.ends_at, p_to) as f1
    from public.active_effects a join public.item_effects x on x.item_id = a.item_id
    where a.user_id = p_user and a.started_at < p_to and a.ends_at > p_from
      and ((p_mode = 'freeze' and x.no_hunger) or (p_mode = 'immune' and x.starve_safe))
    order by a.started_at
  loop
    if e.f1 > t0 then
      ss := greatest(e.s1, t0);
      tot := tot + extract(epoch from (e.f1 - ss));
      t0 := e.f1;
    end if;
  end loop;
  return tot;
end $$;

create or replace function public.drug_overlap2(p_user uuid, p_from timestamptz, p_to timestamptz)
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
          and a.started_at <= r.t + (r.n - r.t) / 2 and a.ends_at > r.t + (r.n - r.t) / 2) >= 2 then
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
  tgt int; hrs int; before_h int;
  stp interval;
  fz double precision; im double precision; ov double precision; frac double precision;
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
      pr.died_at := null; pr.health := 1000;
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
    -- two or more drugs at once: 1% health, oxygen and organs per hour
    ov := public.drug_overlap2(p_user, v.pen_at, now()) + v.pen_carry;
    hrs := floor(ov / 3600)::int;
    v.pen_carry := floor(ov - hrs * 3600)::int;
    v.pen_at := now();
    if hrs > 0 then
      pr.health := greatest(0, pr.health - 10 * hrs);
      v.oxygen := greatest(0, v.oxygen - hrs);
      v.organs := greatest(0, v.organs - hrs);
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
    if pr.health = 0 and pr.died_at is null then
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
  end if;

  update public.profiles set health = pr.health, died_at = pr.died_at where id = p_user;
  update public.player_vitals set hunger = v.hunger, strength = v.strength,
    starve_used = v.starve_used, updated_at = v.updated_at,
    energy = v.energy, energy_from = v.energy_from,
    oxygen = v.oxygen, oxygen_at = v.oxygen_at, organs = v.organs,
    pen_at = v.pen_at, pen_carry = v.pen_carry, hunger_lock_until = v.hunger_lock_until
  where user_id = p_user;
  perform set_config('lifesim.bypass', '', true);
  return v;
end $$;

create or replace function public.pharmacy_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  perform public.settle_vitals(uid);
  return jsonb_build_object(
    'balance_cents', (select balance_cents from public.profiles where id = uid),
    'items', (
      select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'name', i.name, 'class', x.classification,
        'kind', x.kind, 'minutes', x.minutes, 'price_cents', i.price_cents, 'summary', x.summary)
        order by (x.kind = 'tank'), i.price_cents), '[]'::jsonb)
      from public.items i join public.item_effects x on x.item_id = i.id
    ),
    'active', (
      select coalesce(jsonb_agg(jsonb_build_object('name', i.name, 'ends_at', a.ends_at) order by a.ends_at), '[]'::jsonb)
      from public.active_effects a join public.items i on i.id = a.item_id
      where a.user_id = uid and a.ends_at > now()
    )
  );
end $$;

create or replace function public.inventory_view(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v public.player_vitals;
begin
  v := public.settle_vitals(p_user);
  return jsonb_build_object(
    'hunger', v.hunger,
    'items', (
      select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'name', i.name, 'kind', i.kind,
        'hunger', i.hunger, 'qty', n.qty, 'summary', x.summary) order by i.kind, i.name), '[]'::jsonb)
      from public.inventory n join public.items i on i.id = n.item_id
      left join public.item_effects x on x.item_id = i.id
      where n.user_id = p_user and n.qty > 0
    )
  );
end $$;

create or replace function public.inventory_use(p_item int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  fx public.item_effects;
  v public.player_vitals;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  select * into fx from public.item_effects where item_id = p_item;
  if not found then raise exception 'not_usable'; end if;
  v := public.settle_vitals(uid);
  if exists (select 1 from public.active_effects where user_id = uid and item_id = p_item and ends_at > now()) then
    raise exception 'already_active';
  end if;
  update public.inventory set qty = qty - 1 where user_id = uid and item_id = p_item and qty > 0;
  if not found then raise exception 'not_owned'; end if;
  insert into public.active_effects (user_id, item_id, started_at, ends_at, saved)
  values (uid, p_item, now(), now() + make_interval(mins => fx.minutes), v.strength);
  if fx.fill_hunger then update public.player_vitals set hunger = 1000 where user_id = uid; end if;
  if fx.str_max then update public.player_vitals set strength = 1000 where user_id = uid; end if;
  if fx.no_hunger then
    update public.player_vitals
    set hunger_lock_until = greatest(coalesce(hunger_lock_until, now()), now() + make_interval(mins => fx.minutes))
    where user_id = uid;
  end if;
  return public.inventory_view(uid);
end $$;

-- Apetrex: food gives bonus hunger while active
do $do$
declare d text := pg_get_functiondef('public.inventory_eat(int)'::regprocedure);
  a text := 'hunger = least(1000, hunger + it.hunger)';
begin
  if position('food_bonus' in d) > 0 then return; end if;
  if position(a in d) = 0 then raise exception 'inventory_eat changed'; end if;
  execute replace(d, a, 'hunger = least(1000, hunger + it.hunger + it.hunger * coalesce((select max(x.food_bonus) from public.active_effects ae join public.item_effects x on x.item_id = ae.item_id where ae.user_id = uid and ae.ends_at > now()), 0) / 100)');
end $do$;

revoke all on function public.vitals_freeze_guard() from public, anon, authenticated;
revoke all on function public.effect_overlap(uuid, timestamptz, timestamptz, text) from public, anon, authenticated;
revoke all on function public.drug_overlap2(uuid, timestamptz, timestamptz) from public, anon, authenticated;
revoke all on function public.settle_vitals(uuid) from public, anon, authenticated;
revoke all on function public.inventory_view(uuid) from public, anon, authenticated;
revoke all on function public.pharmacy_state() from public, anon;
revoke all on function public.inventory_use(int) from public, anon;
grant execute on function public.pharmacy_state() to authenticated;
grant execute on function public.inventory_use(int) to authenticated;

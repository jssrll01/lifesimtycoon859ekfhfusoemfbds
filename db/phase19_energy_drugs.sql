-- Phase 19: energy drugs. Safe to re-run.
alter table public.item_effects
  add column if not exists energy_max boolean not null default false,
  add column if not exists energy_free boolean not null default false,
  add column if not exists energy_per_hour int not null default 0,
  add column if not exists energy_cost_pct int not null default 0,
  add column if not exists regen_pct int not null default 0,
  add column if not exists end_str_pct int not null default 0;

do $do$
declare r record; iid int;
begin
  for r in select * from (values
    ('Enerovex (ENV-01)','ENV-01','Experimental Energy Enhancer',60,50,true,false,0,0,0,10,0,'Energy full at once. After 1h: hunger -10%.'),
    ('Vitaron (VTR-02)','VTR-02','Synthetic Energy Booster',180,40,false,false,100,0,0,10,0,'Energy +100 per hour for 3h. After: hunger -10%.'),
    ('Energex (EGX-03)','EGX-03','High-Potency Energy Stimulant',60,35,false,true,0,0,0,0,20,'No energy cost for 1h. After: strength -20%.'),
    ('Revion (RVN-04)','RVN-04','Energy Recovery Compound',30,25,false,false,600,0,0,10,0,'Energy +10 per minute for 30 min. After: hunger -10%.'),
    ('Endurax (EDX-05)','EDX-05','Physical Endurance Enhancer',360,45,false,false,0,50,0,0,10,'Energy cost halved for 6h. After: strength -10%.'),
    ('Voltaren (VLT-06)','VLT-06','Experimental Metabolic Booster',180,30,false,false,0,0,30,10,0,'Resting energy regeneration +30% for 3h. After: hunger -10%.'),
    ('Zenerex (ZNX-07)','ZNX-07','Advanced Energy Stimulant',540,90,true,true,0,0,0,10,0,'Energy full at once and no energy cost for 9h. After: hunger -10%.'),
    ('Dynavit (DVT-09)','DVT-09','Long-Acting Energy Enhancer',720,70,false,false,0,0,100,10,10,'Resting energy regeneration doubled for 12h. After: strength -10%, hunger -10%.')
  ) as d(name, code, cls, minutes, coins, emax, efree, eph, ecp, rp, ehp, esp, summary)
  loop
    insert into public.items (kind, name, hunger, price_cents)
    values ('drug', r.name, 0, r.coins * 100)
    on conflict (name) do update set kind = 'drug', price_cents = excluded.price_cents
    returning id into iid;
    insert into public.item_effects (item_id, code, classification, kind, minutes, summary,
      energy_max, energy_free, energy_per_hour, energy_cost_pct, regen_pct, end_hunger_pct, end_str_pct)
    values (iid, r.code, r.cls, 'drug', r.minutes, r.summary,
      r.emax, r.efree, r.eph, r.ecp, r.rp, r.ehp, r.esp)
    on conflict (item_id) do update set code = excluded.code, classification = excluded.classification,
      kind = 'drug', minutes = excluded.minutes, summary = excluded.summary,
      energy_max = excluded.energy_max, energy_free = excluded.energy_free,
      energy_per_hour = excluded.energy_per_hour, energy_cost_pct = excluded.energy_cost_pct,
      regen_pct = excluded.regen_pct, end_hunger_pct = excluded.end_hunger_pct,
      end_str_pct = excluded.end_str_pct;
  end loop;
end $do$;

create or replace function public.charge_energy(p_user uuid, p_cost int) returns void
language plpgsql security definer set search_path = public as $$
declare cur int; fre boolean; pct int; cost int;
begin
  select energy into cur from public.player_vitals where user_id = p_user for update;
  if not found then return; end if;
  select coalesce(bool_or(x.energy_free), false), coalesce(max(x.energy_cost_pct), 0)
    into fre, pct
  from public.active_effects a join public.item_effects x on x.item_id = a.item_id
  where a.user_id = p_user and a.ends_at > now();
  if cur <= 0 and not fre then raise exception 'no_energy'; end if;
  cost := case when fre then 0 else (p_cost * (100 - pct) + 99) / 100 end;
  update public.player_vitals set energy = greatest(0, energy - cost),
    energy_from = now() + interval '30 minutes' where user_id = p_user;
end $$;

do $do$
declare
  d text := pg_get_functiondef('public.settle_vitals(uuid)'::regprocedure);
  a1 text := $q$x.end_energy_pct, x.end_health_pct$q$;
  a2 text := $q$if now() >= e.ends_at then$q$;
  a3 text := $q$pr.health := greatest(0, pr.health - e.end_health_pct * 10);$q$;
  a4 text := $q$v.energy := least(1000, v.energy + k * 5 + add);$q$;
  b2 text := $q$if e.energy_per_hour > 0 then
        tgt := floor(e.energy_per_hour * e.minutes / 60.0 * frac)::int;
        if tgt > e.applied then
          v.energy := least(1000, v.energy + tgt - e.applied);
          update public.active_effects set applied = tgt where id = e.id;
        end if;
      end if;
      $q$;
  b3 text := $q$
        v.strength := greatest(0, v.strength - e.end_str_pct * 10);$q$;
  b4 text := $q$v.energy := least(1000, v.energy + k * 5 + add + floor(k * 5 * (select coalesce(sum(x.regen_pct), 0)
          from public.active_effects a join public.item_effects x on x.item_id = a.item_id
          where a.user_id = p_user and a.ends_at > now()) / 100.0)::int);$q$;
begin
  if position('energy_per_hour' in d) > 0 then return; end if;
  if position(a1 in d) = 0 or position(a2 in d) = 0 or position(a3 in d) = 0 or position(a4 in d) = 0 then
    raise exception 'settle_vitals changed';
  end if;
  d := replace(d, a1, a1 || ', x.end_str_pct, x.energy_per_hour');
  d := replace(d, a2, b2 || a2);
  d := replace(d, a3, a3 || b3);
  d := replace(d, a4, b4);
  execute d;
end $do$;

do $do$
declare d text := pg_get_functiondef('public.inventory_use(int)'::regprocedure);
  a text := 'if fx.str_max then';
begin
  if position('energy_max' in d) > 0 then return; end if;
  if position(a in d) = 0 then raise exception 'inventory_use changed'; end if;
  execute replace(d, a, 'if fx.energy_max then update public.player_vitals set energy = 1000 where user_id = uid; end if;
  ' || a);
end $do$;

revoke all on function public.settle_vitals(uuid) from public, anon, authenticated;
revoke all on function public.charge_energy(uuid, int) from public, anon, authenticated;
revoke all on function public.inventory_use(int) from public, anon;
grant execute on function public.inventory_use(int) to authenticated;

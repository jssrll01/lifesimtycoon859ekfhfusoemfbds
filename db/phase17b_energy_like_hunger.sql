-- Phase 17b: energy cost equals hunger cost. Safe to re-run.
create or replace function public.energy_charge_trg() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  d int := 0;
  cost int := 0;
  tc int;
  gc int;
begin
  if TG_TABLE_NAME = 'employment' then
    if NEW.cycle_start is distinct from OLD.cycle_start then d := NEW.clicks_done;
    else d := NEW.clicks_done - OLD.clicks_done; end if;
    if NEW.paid and (not OLD.paid or NEW.cycle_start is distinct from OLD.cycle_start) then
      select task_clicks into tc from public.jobs where id = NEW.job_id;
      cost := (coalesce(tc, 0) * 20 + 99) / 100;
    end if;
  elsif TG_TABLE_NAME = 'school_progress' then
    d := NEW.clicks_today - OLD.clicks_today;
    cost := NEW.clicks_today / 10 - OLD.clicks_today / 10;
  else
    if NEW.day_key is distinct from OLD.day_key then d := NEW.clicks;
    else d := NEW.clicks - OLD.clicks; end if;
    select clicks into gc from public.gym_exercises where id = NEW.exercise_id;
    if NEW.clicks >= coalesce(gc, 2147483647)
       and not (OLD.clicks >= gc and OLD.day_key = NEW.day_key) then
      cost := gc / 5;
    end if;
  end if;
  if d > 0 then perform public.charge_energy(NEW.user_id, greatest(0, cost)); end if;
  return NEW;
end $$;
revoke all on function public.energy_charge_trg() from public, anon, authenticated;

-- LifeSim Tycoon, Phase 10: multiple jobs, work hunger cost. Safe to re-run.
do $$
begin
  if not exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'employment' and column_name = 'id') then
    alter table public.employment drop constraint employment_pkey;
    alter table public.employment add column id bigint generated always as identity primary key;
  end if;
end $$;
create index if not exists employment_user_idx on public.employment (user_id);

drop function if exists public.work_click(int);
drop function if exists public.quit_job();

create or replace function public.work_view(p_uid uuid) returns jsonb
language plpgsql stable set search_path = public as $$
begin
  return jsonb_build_object(
    'max_jobs', 5,
    'jobs', (
      select coalesce(jsonb_agg(t.x order by t.id), '[]'::jsonb)
      from (
        select e.id, jsonb_build_object(
          'id', e.id,
          'name', j.name,
          'task_clicks', j.task_clicks,
          'task_minutes', j.task_minutes,
          'salary_cents', j.salary_cents,
          'city', c.name,
          'country', k.name,
          'ends_at', e.ends_at,
          'hunger_cost', (j.task_clicks * 20 + 99) / 100,
          'clicks_done', case when e.cycle_start is not null
              and now() < e.cycle_start + make_interval(mins => j.task_minutes) then e.clicks_done else 0 end,
          'paid', e.cycle_start is not null
              and now() < e.cycle_start + make_interval(mins => j.task_minutes) and e.paid,
          'cycle_ends_at', case when e.cycle_start is not null
              and now() < e.cycle_start + make_interval(mins => j.task_minutes)
              then e.cycle_start + make_interval(mins => j.task_minutes) end
        ) as x
        from public.employment e
        join public.jobs j on j.id = e.job_id
        left join public.map_cities c on c.id = e.city_id
        left join public.map_regions r on r.id = c.region_id
        left join public.map_countries k on k.id = r.country_id
        where e.user_id = p_uid and (e.ends_at is null or now() < e.ends_at)
      ) t
    ),
    'offers', (
      select coalesce(jsonb_agg(to_jsonb(t) order by t.id), '[]'::jsonb)
      from (
        select a.id, jb.name, c.name as city
        from public.job_applications a
        join public.jobs jb on jb.id = a.job_id
        left join public.map_cities c on c.id = a.city_id
        where a.user_id = p_uid and a.outcome = 'hired' and not a.taken
          and now() >= a.resolve_at and a.month_key = public.month_start()
        order by a.id limit 10
      ) t
    )
  );
end $$;

create or replace function public.take_job(p_app bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  a public.job_applications;
  cnt int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  delete from public.employment where user_id = uid and ends_at is not null and now() >= ends_at;
  select count(*) into cnt from public.employment where user_id = uid;
  if cnt >= 5 then raise exception 'max_jobs'; end if;
  select * into a from public.job_applications where id = p_app and user_id = uid for update;
  if not found or a.outcome <> 'hired' or now() < a.resolve_at or a.taken
     or a.month_key is distinct from public.month_start() then
    raise exception 'bad_offer';
  end if;
  insert into public.employment (user_id, job_id, city_id, month_key, ends_at)
  values (uid, a.job_id, a.city_id, a.month_key, public.month_end(a.month_key));
  update public.job_applications set taken = true where id = a.id;
  return public.work_view(uid);
end $$;

create or replace function public.quit_job(p_emp bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  delete from public.employment where id = p_emp and user_id = uid;
  if not found then raise exception 'no_job'; end if;
  return public.work_view(uid);
end $$;

create or replace function public.work_click(p_emp bigint, p_clicks int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  v public.player_vitals;
  e public.employment;
  j public.jobs;
  cyc interval;
  elapsed numeric;
  allowed int;
  n int;
  cost int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_clicks is null or p_clicks < 1 or p_clicks > 20 then raise exception 'bad_clicks'; end if;
  v := public.settle_vitals(uid);
  select * into pr from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  if v.hunger <= 0 then raise exception 'starving'; end if;

  delete from public.employment where user_id = uid and ends_at is not null and now() >= ends_at;
  select * into e from public.employment where id = p_emp and user_id = uid for update;
  if not found then raise exception 'no_job'; end if;
  select * into j from public.jobs where id = e.job_id;
  cyc := make_interval(mins => j.task_minutes);

  if e.cycle_start is null or now() >= e.cycle_start + cyc then
    e.cycle_start := now(); e.clicks_done := 0; e.paid := false;
  end if;
  if e.paid or e.clicks_done >= j.task_clicks then raise exception 'cycle_done'; end if;

  if e.last_click_at is null then elapsed := 3;
  else elapsed := extract(epoch from (clock_timestamp() - e.last_click_at));
  end if;
  allowed := least(20, floor(elapsed * 10)::int + 1);
  n := least(p_clicks, allowed, j.task_clicks - e.clicks_done);
  if n < 1 then return public.work_view(uid); end if;

  e.clicks_done := e.clicks_done + n;
  if e.clicks_done >= j.task_clicks then
    e.paid := true;
    perform public.apply_reward(uid, j.salary_cents, 0, left('Salary: ' || j.name, 60));
    cost := (j.task_clicks * 20 + 99) / 100;
    update public.player_vitals
    set hunger = greatest(0, hunger - cost),
        updated_at = case when hunger - cost <= 0 then now() else updated_at end
    where user_id = uid;
  end if;

  update public.employment set cycle_start = e.cycle_start, clicks_done = e.clicks_done,
    paid = e.paid, last_click_at = clock_timestamp()
  where id = e.id;
  return public.work_view(uid);
end $$;

revoke all on function public.quit_job(bigint) from public, anon;
revoke all on function public.work_click(bigint, int) from public, anon;
grant execute on function public.quit_job(bigint) to authenticated;
grant execute on function public.work_click(bigint, int) to authenticated;

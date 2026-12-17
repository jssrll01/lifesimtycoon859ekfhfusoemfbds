-- LifeSim Tycoon, Phase 7 paste 2: monthly job rotation. Safe to re-run.
alter table public.job_applications add column if not exists city_id int references public.map_cities(id);
alter table public.job_applications add column if not exists month_key date;
alter table public.employment add column if not exists city_id int references public.map_cities(id);
alter table public.employment add column if not exists month_key date;
alter table public.employment add column if not exists ends_at timestamptz;
create index if not exists job_apps_city_idx on public.job_applications (user_id, month_key, city_id);

create or replace function public.month_start() returns date
language sql stable as $$
  select date_trunc('month', now() at time zone 'Asia/Manila')::date
$$;

create or replace function public.month_end(p_month date) returns timestamptz
language sql stable as $$
  select ((p_month + interval '1 month')::timestamp at time zone 'Asia/Manila')
$$;

-- Anyone already employed keeps the job until the end of this month.
update public.employment
set ends_at = public.month_end(public.month_start()), month_key = public.month_start()
where ends_at is null;

-- 8 openings per city per month. Same inputs always give the same jobs.
create or replace function public.city_job_ids(p_city int, p_month date) returns setof int
language sql stable set search_path = public as $$
  with n as (select count(*)::bigint as c from public.jobs),
  r as (select j.id, row_number() over (order by j.id) - 1 as rn from public.jobs j)
  select distinct r.id
  from generate_series(0, 7) k, n, r
  where n.c > 0
    and r.rn = abs(hashtext(p_city::text || ':' || p_month::text || ':' || k::text)::bigint) % n.c
$$;

create or replace function public.city_jobs(p_city int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  v_sk bigint;
  v_age int;
  m date := public.month_start();
  info jsonb;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;

  select jsonb_build_object('id', c.id, 'name', c.name, 'region', r.name, 'country', k.name)
  into info
  from public.map_cities c
  join public.map_regions r on r.id = c.region_id
  join public.map_countries k on k.id = r.country_id
  where c.id = p_city;
  if info is null then raise exception 'bad_city'; end if;

  select skill_exp into v_sk from public.school_progress where user_id = uid;
  v_sk := coalesce(v_sk, 0);
  v_age := floor(extract(epoch from (now() - pr.created_at)) / 86400)::int;

  return jsonb_build_object(
    'city', info,
    'month', m,
    'ends_at', public.month_end(m),
    'jobs', (
      select coalesce(jsonb_agg(to_jsonb(t) order by t.id), '[]'::jsonb)
      from (
        select j.id, j.name, j.fee_cents, j.chance_pct, j.req_skill_exp, j.req_level,
               j.req_age_days, j.task_clicks, j.task_minutes, j.salary_cents,
               (v_sk >= j.req_skill_exp and pr.level >= j.req_level and v_age >= j.req_age_days) as meets,
               (select case when now() < a.resolve_at then 'pending' else a.outcome end
                from public.job_applications a
                where a.user_id = uid and a.job_id = j.id and a.city_id = p_city and a.month_key = m
                order by a.id desc limit 1) as applied
        from public.jobs j
        join public.city_job_ids(p_city, m) o(id) on o.id = j.id
      ) t
    )
  );
end $$;

create or replace function public.my_applications(p_before bigint default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  return jsonb_build_object(
    'active', (select count(*) from public.job_applications where user_id = uid and now() < resolve_at),
    'max_active', 3,
    'items', (
      select coalesce(jsonb_agg(to_jsonb(t) order by t.id desc), '[]'::jsonb)
      from (
        select a.id, j.name, c.name as city, a.applied_at, a.resolve_at,
               case
                 when now() < a.resolve_at then 'pending'
                 when a.outcome = 'hired' and not a.taken
                      and (a.month_key is null or a.month_key < public.month_start()) then 'expired'
                 else a.outcome
               end as status
        from public.job_applications a
        join public.jobs j on j.id = a.job_id
        left join public.map_cities c on c.id = a.city_id
        where a.user_id = uid and (p_before is null or a.id < p_before)
        order by a.id desc limit 20
      ) t
    )
  );
end $$;

create or replace function public.apply_job(p_job int, p_city int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  j public.jobs;
  v_sk bigint;
  v_age int;
  v_active int;
  v_out text;
  m date := public.month_start();
  v_resolve timestamptz := now() + interval '1 hour';
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;

  if not exists (select 1 from public.map_cities where id = p_city) then raise exception 'bad_city'; end if;
  select * into j from public.jobs where id = p_job;
  if not found then raise exception 'bad_job'; end if;
  if not exists (select 1 from public.city_job_ids(p_city, m) o(id) where o.id = p_job) then
    raise exception 'not_open';
  end if;
  if v_resolve >= public.month_end(m) then raise exception 'month_ending'; end if;

  select skill_exp into v_sk from public.school_progress where user_id = uid;
  v_sk := coalesce(v_sk, 0);
  v_age := floor(extract(epoch from (now() - pr.created_at)) / 86400)::int;
  if v_sk < j.req_skill_exp then raise exception 'need_skill'; end if;
  if pr.level < j.req_level then raise exception 'need_level'; end if;
  if v_age < j.req_age_days then raise exception 'need_age'; end if;

  if exists (select 1 from public.job_applications
             where user_id = uid and job_id = p_job and city_id = p_city and month_key = m
               and (now() < resolve_at or outcome = 'hired')) then
    raise exception 'already_applied';
  end if;
  select count(*) into v_active from public.job_applications where user_id = uid and now() < resolve_at;
  if v_active >= 3 then raise exception 'too_many'; end if;

  perform public.apply_reward(uid, -j.fee_cents, 0, left('Job application: ' || j.name, 60));

  v_out := case when floor(random() * 100) + 1 <= j.chance_pct then 'hired' else 'rejected' end;
  insert into public.job_applications (user_id, job_id, fee_cents, outcome, resolve_at, city_id, month_key)
  values (uid, p_job, j.fee_cents, v_out, v_resolve, p_city, m);

  return jsonb_build_object('status', 'pending', 'resolve_at', v_resolve);
end $$;

drop function if exists public.apply_job(int);

create or replace function public.work_view(p_uid uuid) returns jsonb
language plpgsql stable set search_path = public as $$
declare
  e public.employment;
  j public.jobs;
  live boolean;
  v_city text;
  v_country text;
  res jsonb;
begin
  select * into e from public.employment
  where user_id = p_uid and (ends_at is null or now() < ends_at);
  if found then
    select * into j from public.jobs where id = e.job_id;
    select c.name, k.name into v_city, v_country
    from public.map_cities c
    join public.map_regions r on r.id = c.region_id
    join public.map_countries k on k.id = r.country_id
    where c.id = e.city_id;
    live := e.cycle_start is not null and now() < e.cycle_start + make_interval(mins => j.task_minutes);
    res := jsonb_build_object(
      'job', jsonb_build_object('id', j.id, 'name', j.name, 'task_clicks', j.task_clicks,
                                'task_minutes', j.task_minutes, 'salary_cents', j.salary_cents,
                                'city', v_city, 'country', v_country, 'ends_at', e.ends_at),
      'clicks_done', case when live then e.clicks_done else 0 end,
      'paid', live and e.paid,
      'cycle_ends_at', case when live then e.cycle_start + make_interval(mins => j.task_minutes) end
    );
  else
    res := jsonb_build_object('job', null);
  end if;
  return res || jsonb_build_object('offers', (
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
  ));
end $$;

create or replace function public.work_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  delete from public.employment where user_id = uid and ends_at is not null and now() >= ends_at;
  return public.work_view(uid);
end $$;

create or replace function public.take_job(p_app bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  a public.job_applications;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  delete from public.employment where user_id = uid and ends_at is not null and now() >= ends_at;
  if exists (select 1 from public.employment where user_id = uid) then raise exception 'already_employed'; end if;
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

create or replace function public.work_click(p_clicks int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  e public.employment;
  j public.jobs;
  cyc interval;
  elapsed numeric;
  allowed int;
  n int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_clicks is null or p_clicks < 1 or p_clicks > 20 then raise exception 'bad_clicks'; end if;
  select * into pr from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;

  delete from public.employment where user_id = uid and ends_at is not null and now() >= ends_at;
  select * into e from public.employment where user_id = uid for update;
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
  end if;

  update public.employment set cycle_start = e.cycle_start, clicks_done = e.clicks_done,
    paid = e.paid, last_click_at = clock_timestamp()
  where user_id = uid;
  return public.work_view(uid);
end $$;

revoke all on function public.month_start() from public, anon, authenticated;
revoke all on function public.month_end(date) from public, anon, authenticated;
revoke all on function public.city_job_ids(int, date) from public, anon, authenticated;
revoke all on function public.work_view(uuid) from public, anon, authenticated;
revoke all on function public.city_jobs(int) from public, anon;
revoke all on function public.my_applications(bigint) from public, anon;
revoke all on function public.apply_job(int, int) from public, anon;
revoke all on function public.work_state() from public, anon;
revoke all on function public.take_job(bigint) from public, anon;
revoke all on function public.work_click(int) from public, anon;
grant execute on function public.city_jobs(int) to authenticated;
grant execute on function public.my_applications(bigint) to authenticated;
grant execute on function public.apply_job(int, int) to authenticated;
grant execute on function public.work_state() to authenticated;
grant execute on function public.take_job(bigint) to authenticated;
grant execute on function public.work_click(int) to authenticated;

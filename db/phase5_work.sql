-- LifeSim Tycoon, Phase 5 paste 4: work cycle. Safe to re-run.
alter table public.job_applications add column if not exists taken boolean not null default false;

create table if not exists public.employment (
  user_id uuid primary key references auth.users(id) on delete cascade,
  job_id int not null references public.jobs(id),
  started_at timestamptz not null default now(),
  cycle_start timestamptz,
  clicks_done int not null default 0 check (clicks_done >= 0),
  paid boolean not null default false,
  last_click_at timestamptz
);
alter table public.employment enable row level security;
revoke all on public.employment from anon, authenticated;

create or replace function public.work_view(p_uid uuid) returns jsonb
language plpgsql stable set search_path = public as $$
declare
  e public.employment;
  j public.jobs;
  live boolean;
  res jsonb;
begin
  select * into e from public.employment where user_id = p_uid;
  if found then
    select * into j from public.jobs where id = e.job_id;
    live := e.cycle_start is not null and now() < e.cycle_start + make_interval(mins => j.task_minutes);
    res := jsonb_build_object(
      'job', jsonb_build_object('id', j.id, 'name', j.name, 'task_clicks', j.task_clicks,
                                'task_minutes', j.task_minutes, 'salary_cents', j.salary_cents),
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
      select a.id, jb.name
      from public.job_applications a join public.jobs jb on jb.id = a.job_id
      where a.user_id = p_uid and a.outcome = 'hired' and not a.taken and now() >= a.resolve_at
      order by a.id limit 10
    ) t
  ));
end $$;

create or replace function public.work_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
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
  if exists (select 1 from public.employment where user_id = uid) then raise exception 'already_employed'; end if;
  select * into a from public.job_applications where id = p_app and user_id = uid for update;
  if not found or a.outcome <> 'hired' or now() < a.resolve_at or a.taken then raise exception 'bad_offer'; end if;
  insert into public.employment (user_id, job_id) values (uid, a.job_id);
  update public.job_applications set taken = true where id = a.id;
  return public.work_view(uid);
end $$;

create or replace function public.quit_job() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  delete from public.employment where user_id = uid;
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

revoke all on function public.work_view(uuid) from public, anon, authenticated;
revoke all on function public.work_state() from public, anon;
revoke all on function public.take_job(bigint) from public, anon;
revoke all on function public.quit_job() from public, anon;
revoke all on function public.work_click(int) from public, anon;
grant execute on function public.work_state() to authenticated;
grant execute on function public.take_job(bigint) to authenticated;
grant execute on function public.quit_job() to authenticated;
grant execute on function public.work_click(int) to authenticated;

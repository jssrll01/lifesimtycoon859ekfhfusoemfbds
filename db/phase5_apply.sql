-- LifeSim Tycoon, Phase 5 paste 2: job applications. Safe to re-run.
create table if not exists public.job_applications (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  job_id int not null references public.jobs(id),
  fee_cents bigint not null check (fee_cents >= 0),
  outcome text not null check (outcome in ('hired','rejected')),
  applied_at timestamptz not null default now(),
  resolve_at timestamptz not null
);
create index if not exists job_apps_user_idx on public.job_applications (user_id, id desc);
alter table public.job_applications enable row level security;
revoke all on public.job_applications from anon, authenticated;

create or replace function public.jobs_page(p_after int default 0) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  v_sk bigint;
  v_age int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  select skill_exp into v_sk from public.school_progress where user_id = uid;
  v_sk := coalesce(v_sk, 0);
  v_age := floor(extract(epoch from (now() - pr.created_at)) / 86400)::int;
  return (
    select coalesce(jsonb_agg(to_jsonb(t) order by t.id), '[]'::jsonb)
    from (
      select j.id, j.name, j.fee_cents, j.chance_pct, j.req_skill_exp, j.req_level,
             j.req_age_days, j.task_clicks, j.task_minutes, j.salary_cents,
             (v_sk >= j.req_skill_exp and pr.level >= j.req_level and v_age >= j.req_age_days) as meets
      from public.jobs j
      where j.id > coalesce(p_after, 0)
      order by j.id limit 20
    ) t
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
        select a.id, j.name, a.applied_at, a.resolve_at,
               case when now() < a.resolve_at then 'pending' else a.outcome end as status
        from public.job_applications a join public.jobs j on j.id = a.job_id
        where a.user_id = uid and (p_before is null or a.id < p_before)
        order by a.id desc limit 20
      ) t
    )
  );
end $$;

create or replace function public.apply_job(p_job int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  j public.jobs;
  v_sk bigint;
  v_age int;
  v_active int;
  v_out text;
  v_resolve timestamptz := now() + interval '1 hour';
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid for update;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;

  select * into j from public.jobs where id = p_job;
  if not found then raise exception 'bad_job'; end if;

  select skill_exp into v_sk from public.school_progress where user_id = uid;
  v_sk := coalesce(v_sk, 0);
  v_age := floor(extract(epoch from (now() - pr.created_at)) / 86400)::int;
  if v_sk < j.req_skill_exp then raise exception 'need_skill'; end if;
  if pr.level < j.req_level then raise exception 'need_level'; end if;
  if v_age < j.req_age_days then raise exception 'need_age'; end if;

  if exists (select 1 from public.job_applications
             where user_id = uid and job_id = p_job and (now() < resolve_at or outcome = 'hired')) then
    raise exception 'already_applied';
  end if;
  select count(*) into v_active from public.job_applications where user_id = uid and now() < resolve_at;
  if v_active >= 3 then raise exception 'too_many'; end if;

  perform public.apply_reward(uid, -j.fee_cents, 0, left('Job application: ' || j.name, 60));

  v_out := case when floor(random() * 100) + 1 <= j.chance_pct then 'hired' else 'rejected' end;
  insert into public.job_applications (user_id, job_id, fee_cents, outcome, resolve_at)
  values (uid, p_job, j.fee_cents, v_out, v_resolve);

  return jsonb_build_object('status', 'pending', 'resolve_at', v_resolve);
end $$;

revoke all on function public.jobs_page(int) from public, anon;
revoke all on function public.my_applications(bigint) from public, anon;
revoke all on function public.apply_job(int) from public, anon;
grant execute on function public.jobs_page(int) to authenticated;
grant execute on function public.my_applications(bigint) to authenticated;
grant execute on function public.apply_job(int) to authenticated;

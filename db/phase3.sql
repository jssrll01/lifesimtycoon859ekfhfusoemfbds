-- LifeSim Tycoon, Phase 3: school system. Safe to re-run.
create table if not exists public.school_stages (
  id text primary key,
  ord int not null unique,
  name text not null,
  required_exp int not null check (required_exp >= 0),
  clicks_per_group int not null check (clicks_per_group > 0),
  exp_per_group int not null check (exp_per_group > 0),
  max_exp_per_day int not null check (max_exp_per_day > 0)
);

insert into public.school_stages (id, ord, name, required_exp, clicks_per_group, exp_per_group, max_exp_per_day) values
  ('basics', 1, 'Basics', 0, 3, 1, 100),
  ('highschool', 2, 'High School', 300, 5, 2, 120),
  ('college', 3, 'College', 1000, 8, 4, 148),
  ('masters', 4, 'Masters', 3000, 10, 6, 180)
on conflict (id) do update set
  ord = excluded.ord, name = excluded.name, required_exp = excluded.required_exp,
  clicks_per_group = excluded.clicks_per_group, exp_per_group = excluded.exp_per_group,
  max_exp_per_day = excluded.max_exp_per_day;

create table if not exists public.school_progress (
  user_id uuid primary key references auth.users(id) on delete cascade,
  skill_exp bigint not null default 0 check (skill_exp >= 0),
  current_stage text not null default 'basics' references public.school_stages(id),
  partial_clicks int not null default 0 check (partial_clicks >= 0),
  day_key date not null default ((now() at time zone 'Asia/Manila')::date),
  clicks_today int not null default 0 check (clicks_today >= 0),
  exp_today int not null default 0 check (exp_today >= 0),
  last_click_at timestamptz
);

alter table public.school_stages enable row level security;
alter table public.school_progress enable row level security;
revoke all on public.school_stages from anon, authenticated;
revoke all on public.school_progress from anon, authenticated;

create or replace function public.school_snapshot(r public.school_progress) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'skill_exp', r.skill_exp,
    'current_stage', r.current_stage,
    'highest_stage', (select id from public.school_stages where required_exp <= r.skill_exp order by ord desc limit 1),
    'partial_clicks', r.partial_clicks,
    'daily_clicks', 300,
    'clicks_left', greatest(0, 300 - r.clicks_today),
    'exp_today', r.exp_today,
    'next_unlock', (select jsonb_build_object('id', id, 'name', name, 'required_exp', required_exp)
                    from public.school_stages where required_exp > r.skill_exp order by ord limit 1),
    'stages', (select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'required_exp', required_exp,
                    'clicks_per_group', clicks_per_group, 'exp_per_group', exp_per_group,
                    'max_exp_per_day', max_exp_per_day) order by ord) from public.school_stages)
  )
$$;

create or replace function public.school_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  r public.school_progress;
  today date := (now() at time zone 'Asia/Manila')::date;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  insert into public.school_progress (user_id) values (uid) on conflict (user_id) do nothing;
  select * into r from public.school_progress where user_id = uid for update;
  if r.day_key <> today then
    update public.school_progress set day_key = today, clicks_today = 0, exp_today = 0
    where user_id = uid returning * into r;
  end if;
  return public.school_snapshot(r);
end $$;

create or replace function public.school_study(p_stage text, p_clicks int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  r public.school_progress;
  s public.school_stages;
  hi public.school_stages;
  today date := (now() at time zone 'Asia/Manila')::date;
  died timestamptz;
  elapsed numeric;
  allowed int;
  n int;
  room int;
  cap_clicks int;
  total int;
  gained int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_clicks is null or p_clicks < 1 or p_clicks > 20 then raise exception 'bad_clicks'; end if;

  select died_at into died from public.profiles where id = uid;
  if died is not null and died + interval '90 days' > now() then raise exception 'dead'; end if;

  insert into public.school_progress (user_id) values (uid) on conflict (user_id) do nothing;
  select * into r from public.school_progress where user_id = uid for update;
  if r.day_key <> today then
    update public.school_progress set day_key = today, clicks_today = 0, exp_today = 0
    where user_id = uid returning * into r;
  end if;

  select * into hi from public.school_stages where required_exp <= r.skill_exp order by ord desc limit 1;
  select * into s from public.school_stages where id = p_stage;
  if not found then raise exception 'bad_stage'; end if;
  if s.id <> r.current_stage and s.id <> hi.id then raise exception 'stage_locked'; end if;

  if r.clicks_today >= 300 then raise exception 'no_clicks_left'; end if;

  room := greatest(0, s.max_exp_per_day - r.exp_today);
  cap_clicks := (room / s.exp_per_group) * s.clicks_per_group + (s.clicks_per_group - 1) - r.partial_clicks;
  if cap_clicks < 1 then raise exception 'exp_cap'; end if;

  if r.last_click_at is null then elapsed := 3;
  else elapsed := extract(epoch from (clock_timestamp() - r.last_click_at));
  end if;
  allowed := least(20, floor(elapsed * 10)::int + 1);

  n := least(p_clicks, allowed, 300 - r.clicks_today, cap_clicks);
  if n < 1 then
    return public.school_snapshot(r) || jsonb_build_object('accepted', 0, 'gained', 0);
  end if;

  total := r.partial_clicks + n;
  gained := (total / s.clicks_per_group) * s.exp_per_group;

  update public.school_progress set
    skill_exp = skill_exp + gained,
    partial_clicks = total % s.clicks_per_group,
    clicks_today = clicks_today + n,
    exp_today = exp_today + gained,
    current_stage = case when s.id = hi.id then hi.id else r.current_stage end,
    last_click_at = clock_timestamp()
  where user_id = uid returning * into r;

  return public.school_snapshot(r) || jsonb_build_object('accepted', n, 'gained', gained);
end $$;

revoke all on function public.school_snapshot(public.school_progress) from public, anon, authenticated;
revoke all on function public.school_state() from public, anon;
revoke all on function public.school_study(text, int) from public, anon;
grant execute on function public.school_state() to authenticated;
grant execute on function public.school_study(text, int) to authenticated;

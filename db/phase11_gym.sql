-- Phase 11: gym + starving blocks school. Safe to re-run.
do $$ begin
  if not exists (select 1 from information_schema.columns where table_schema='public'
      and table_name='player_vitals' and column_name='strength') then
    raise exception 'player_vitals.strength not found';
  end if;
end $$;

create table if not exists public.gym_exercises (
  id int generated always as identity primary key,
  name text unique not null,
  clicks int not null
);
create table if not exists public.gym_progress (
  user_id uuid references auth.users on delete cascade,
  exercise_id int references public.gym_exercises,
  day_key date not null,
  clicks int not null default 0,
  last_click_at timestamptz,
  primary key (user_id, exercise_id)
);
alter table public.gym_exercises enable row level security;
alter table public.gym_progress enable row level security;

insert into public.gym_exercises (name, clicks)
select trim(n), g.c from (values
 (50, 'Neck Rolls,Arm Circles,Walking,Marching in Place,Toe Touches,Hip Circles,Ankle Hops,Wall Push-ups,Calf Raises,Shoulder Shrugs,Leg Swings,Cat-Cow Stretch,Bird Dog,Glute Bridge,Dead Bug,Step Touch,Side Bends,Wrist Curls,Heel Raises,Chair Squats,Incline Walk,Light Cycling,Yoga Flow,Tai Chi,Balance Stand'),
 (100, 'Jogging,Jumping Jacks,Squats,Lunges,Push-ups,Sit-ups,Crunches,Plank,High Knees,Butt Kicks,Step-ups,Cycling,Swimming,Jump Rope,Side Plank,Superman Hold,Leg Raises,Russian Twists,Mountain Climbers,Wall Sit,Bicep Curls,Lateral Raises,Skating Hops,Shadow Boxing,Dancing'),
 (150, 'Running,Burpees,Pull-ups,Chin-ups,Dips,Bench Press,Overhead Press,Bent-over Rows,Goblet Squats,Kettlebell Swings,Box Jumps,Rowing,Stair Climbing,Hiking,Heavy Bag Boxing,Battle Ropes,Leg Press,Lat Pulldown,Hip Thrusts,Farmer Carry,Medicine Ball Slams,Pike Push-ups,Hanging Knee Raises,Jump Squats,Bear Crawl'),
 (200, 'Sprinting,Deadlift,Back Squat,Front Squat,Clean and Jerk,Snatch,Thrusters,Muscle-ups,Handstand Push-ups,Pistol Squats,Sled Push,Sled Pull,Tire Flips,Sandbag Carry,Rope Climb,Power Clean,Weighted Pull-ups,Weighted Dips,Hill Sprints,Bulgarian Split Squats,Turkish Get-up,Front Lever,Dragon Flag,Atlas Stones,Marathon Training')
) g(c, names), unnest(string_to_array(g.names, ',')) n
on conflict (name) do nothing;

create or replace function public.gym_view(p_uid uuid) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'strength', v.strength, 'hunger', v.hunger,
    'exercises', (select jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'clicks', x.clicks,
        'done', coalesce(p.clicks, 0)) order by x.id)
      from public.gym_exercises x
      left join public.gym_progress p on p.exercise_id = x.id and p.user_id = p_uid
        and p.day_key = (now() at time zone 'Asia/Manila')::date))
  from public.player_vitals v where v.user_id = p_uid
$$;

create or replace function public.gym_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  perform public.settle_vitals(uid);
  return public.gym_view(uid);
end $$;

create or replace function public.gym_click(p_ex int, p_clicks int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  v public.player_vitals;
  x public.gym_exercises;
  p public.gym_progress;
  today date := (now() at time zone 'Asia/Manila')::date;
  last_at timestamptz;
  n int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_clicks is null or p_clicks < 1 or p_clicks > 20 then raise exception 'bad_clicks'; end if;
  v := public.settle_vitals(uid);
  if exists (select 1 from public.profiles where id = uid and died_at + interval '90 days' > now())
    then raise exception 'dead'; end if;
  if v.hunger <= 0 then raise exception 'starving'; end if;
  select * into x from public.gym_exercises where id = p_ex;
  if not found then raise exception 'bad_exercise'; end if;

  perform 1 from public.profiles where id = uid for update;
  insert into public.gym_progress (user_id, exercise_id, day_key) values (uid, p_ex, today)
    on conflict do nothing;
  select * into p from public.gym_progress where user_id = uid and exercise_id = p_ex;
  if p.day_key <> today then p.clicks := 0; end if;
  if p.clicks >= x.clicks then raise exception 'done_today'; end if;

  select max(last_click_at) into last_at from public.gym_progress where user_id = uid;
  n := least(p_clicks, x.clicks - p.clicks,
    coalesce(floor(extract(epoch from clock_timestamp() - last_at) * 10)::int + 1, 20));
  if n < 1 then return public.gym_view(uid); end if;

  update public.gym_progress set day_key = today, clicks = p.clicks + n, last_click_at = clock_timestamp()
    where user_id = uid and exercise_id = p_ex;
  if p.clicks + n >= x.clicks then
    update public.player_vitals set
      strength = least(1000, strength + x.clicks / 10),
      hunger = greatest(0, hunger - x.clicks / 5),
      updated_at = case when hunger - x.clicks / 5 <= 0 then now() else updated_at end
    where user_id = uid;
  end if;
  return public.gym_view(uid);
end $$;

revoke all on function public.gym_view(uuid) from public, anon, authenticated;
revoke all on function public.gym_state() from public, anon;
revoke all on function public.gym_click(int, int) from public, anon;
grant execute on function public.gym_state() to authenticated;
grant execute on function public.gym_click(int, int) to authenticated;

-- block school at 0 hunger
do $do$
declare d text := pg_get_functiondef('public.school_study(text,int)'::regprocedure);
begin
  if position('starving' in d) > 0 then return; end if;
  if position('select died_at into died' in d) = 0 then raise exception 'school_study changed'; end if;
  execute replace(d, 'select died_at into died',
    'if (public.settle_vitals(uid)).hunger <= 0 then raise exception ''starving''; end if;
  select died_at into died');
end $do$;

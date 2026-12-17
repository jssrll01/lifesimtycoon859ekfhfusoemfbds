-- LifeSim Tycoon, Phase 2: profiles, PINs, RPCs, RLS. Safe to re-run.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  first_name text not null check (char_length(first_name) between 1 and 30),
  last_name text not null check (char_length(last_name) between 1 and 30),
  username text not null check (username ~ '^[a-z0-9_]{3,20}$'),
  balance_cents bigint not null default 100 check (balance_cents >= 0),
  level int not null default 0 check (level between 0 and 500),
  exp bigint not null default 0 check (exp >= 0),
  health int not null default 1000 check (health between 0 and 1000),
  died_at timestamptz,
  created_at timestamptz not null default now()
);

create unique index if not exists profiles_username_idx on public.profiles (username);

create table if not exists public.user_pins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  pin_hash text not null,
  failed_attempts int not null default 0,
  locked_until timestamptz,
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.user_pins enable row level security;

revoke all on public.profiles from anon, authenticated;
revoke all on public.user_pins from anon, authenticated;
grant select on public.profiles to authenticated;

drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

create or replace function public.lock_names() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.first_name is distinct from old.first_name
     or new.last_name is distinct from old.last_name
     or new.id is distinct from old.id then
    raise exception 'names_locked';
  end if;
  return new;
end $$;

drop trigger if exists profiles_lock_names on public.profiles;
create trigger profiles_lock_names before update on public.profiles
  for each row execute function public.lock_names();

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  fn text := btrim(coalesce(new.raw_user_meta_data->>'first_name', ''));
  ln text := btrim(coalesce(new.raw_user_meta_data->>'last_name', ''));
  un text := lower(btrim(coalesce(new.raw_user_meta_data->>'username', '')));
begin
  if fn !~ '^[[:alpha:]][[:alpha:] .''-]{0,29}$' then raise exception 'invalid_first_name'; end if;
  if ln !~ '^[[:alpha:]][[:alpha:] .''-]{0,29}$' then raise exception 'invalid_last_name'; end if;
  if un !~ '^[a-z0-9_]{3,20}$' then raise exception 'invalid_username'; end if;
  insert into public.profiles (id, first_name, last_name, username)
  values (new.id, fn, ln, un);
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.username_available(p_username text) returns boolean
language plpgsql security definer stable set search_path = public as $$
declare u text := lower(btrim(coalesce(p_username, '')));
begin
  if u !~ '^[a-z0-9_]{3,20}$' then return false; end if;
  return not exists (select 1 from public.profiles where username = u);
end $$;

create or replace function public.set_pin(p_pin text) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_pin is null or p_pin !~ '^[0-9]{6}$' then raise exception 'invalid_pin'; end if;
  insert into public.user_pins (user_id, pin_hash, failed_attempts, locked_until, updated_at)
  values (uid, crypt(p_pin, gen_salt('bf')), 0, null, now())
  on conflict (user_id) do update
    set pin_hash = excluded.pin_hash, failed_attempts = 0, locked_until = null, updated_at = now();
end $$;

create or replace function public.verify_pin(p_pin text) returns boolean
language plpgsql security definer set search_path = public, extensions as $$
declare
  uid uuid := auth.uid();
  r public.user_pins%rowtype;
  n int;
begin
  if uid is null then return false; end if;
  select * into r from public.user_pins where user_id = uid for update;
  if not found then return false; end if;
  if r.locked_until is not null and r.locked_until > now() then
    raise exception 'pin_locked';
  end if;
  if p_pin is not null and p_pin ~ '^[0-9]{6}$' and r.pin_hash = crypt(p_pin, r.pin_hash) then
    update public.user_pins set failed_attempts = 0, locked_until = null where user_id = uid;
    return true;
  end if;
  n := r.failed_attempts + 1;
  if n >= 5 then
    update public.user_pins set failed_attempts = 0, locked_until = now() + interval '15 minutes' where user_id = uid;
  else
    update public.user_pins set failed_attempts = n where user_id = uid;
  end if;
  return false;
end $$;

revoke all on function public.lock_names() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.username_available(text) from public;
revoke all on function public.set_pin(text) from public, anon;
revoke all on function public.verify_pin(text) from public, anon;
grant execute on function public.username_available(text) to anon, authenticated;
grant execute on function public.set_pin(text) to authenticated;
grant execute on function public.verify_pin(text) to authenticated;

-- LifeSim Tycoon, Phase 7 paste 1: world map. Safe to re-run.
create table if not exists public.map_countries (
  id int primary key,
  name text not null unique
);
create table if not exists public.map_regions (
  id int primary key,
  country_id int not null references public.map_countries(id) on delete cascade,
  name text not null,
  unique (country_id, name)
);
create table if not exists public.map_cities (
  id int primary key,
  region_id int not null references public.map_regions(id) on delete cascade,
  name text not null
);
create index if not exists map_regions_country_idx on public.map_regions (country_id, id);
create index if not exists map_cities_region_idx on public.map_cities (region_id, id);

alter table public.map_countries enable row level security;
alter table public.map_regions enable row level security;
alter table public.map_cities enable row level security;
revoke all on public.map_countries from anon, authenticated;
revoke all on public.map_regions from anon, authenticated;
revoke all on public.map_cities from anon, authenticated;

create or replace function public.map_list_countries() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', c.id, 'name', c.name,
      'regions', (select count(*) from public.map_regions r where r.country_id = c.id)
    ) order by c.id), '[]'::jsonb)
    from public.map_countries c
  );
end $$;

create or replace function public.map_list_regions(p_country int) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  return jsonb_build_object(
    'country', (select jsonb_build_object('id', c.id, 'name', c.name) from public.map_countries c where c.id = p_country),
    'regions', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', r.id, 'name', r.name,
        'cities', (select count(*) from public.map_cities x where x.region_id = r.id)
      ) order by r.id), '[]'::jsonb)
      from public.map_regions r where r.country_id = p_country
    )
  );
end $$;

create or replace function public.map_list_cities(p_region int, p_after int default 0) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  return jsonb_build_object(
    'region', (select jsonb_build_object('id', r.id, 'name', r.name, 'country_id', r.country_id,
                      'country', c.name)
               from public.map_regions r join public.map_countries c on c.id = r.country_id
               where r.id = p_region),
    'cities', (
      select coalesce(jsonb_agg(to_jsonb(t) order by t.id), '[]'::jsonb)
      from (
        select id, name from public.map_cities
        where region_id = p_region and id > coalesce(p_after, 0)
        order by id limit 25
      ) t
    )
  );
end $$;

revoke all on function public.map_list_countries() from public, anon;
revoke all on function public.map_list_regions(int) from public, anon;
revoke all on function public.map_list_cities(int, int) from public, anon;
grant execute on function public.map_list_countries() to authenticated;
grant execute on function public.map_list_regions(int) to authenticated;
grant execute on function public.map_list_cities(int, int) to authenticated;

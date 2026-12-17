-- LifeSim Tycoon, Phase 9: market, inventory, food. Safe to re-run.
create table if not exists public.items (
  id int generated always as identity primary key,
  kind text not null default 'food',
  name text not null unique check (char_length(name) between 1 and 40),
  price_cents int not null check (price_cents > 0),
  hunger int not null default 0 check (hunger between 0 and 1000)
);
create table if not exists public.inventory (
  user_id uuid not null references auth.users(id) on delete cascade,
  item_id int not null references public.items(id) on delete cascade,
  qty int not null check (qty between 0 and 9999),
  primary key (user_id, item_id)
);
alter table public.items enable row level security;
alter table public.inventory enable row level security;
revoke all on public.items from anon, authenticated;
revoke all on public.inventory from anon, authenticated;

insert into public.items (kind, name, hunger, price_cents)
select 'food', split_part(l, '|', 1), split_part(l, '|', 2)::int, split_part(l, '|', 3)::int
from unnest(string_to_array($f$
Bread|10|5
Pandesal|8|4
Banana|12|6
Apple|12|7
Orange|10|6
Boiled egg|15|8
Fried egg|18|10
Plain rice|25|12
Garlic rice|30|15
Water biscuit|6|3
Crackers|8|4
Peanuts|10|5
Boiled corn|18|9
Boiled banana|16|8
Camote|20|10
Cassava cake|22|12
Bibingka|25|13
Puto|12|6
Kutsinta|12|6
Taho|14|8
Mango|20|12
Pineapple slice|10|6
Watermelon slice|12|7
Papaya|14|8
Grapes|12|8
Strawberries|10|8
Pear|12|7
Peach|12|8
Guava|10|6
Coconut water|8|6
Dragon fruit|14|10
Kiwi|10|7
Lychee|8|6
Rambutan|8|6
Jackfruit|24|14
Durian slice|40|30
Avocado|25|15
Melon slice|12|8
Cherries|8|7
Plums|10|7
Oatmeal|35|18
Pancakes|40|22
Waffles|42|24
French toast|40|22
Cereal bowl|30|16
Toast with butter|15|8
Longganisa|45|25
Tapsilog|90|50
Tocilog|85|48
Bangsilog|85|48
Longsilog|80|45
Hotdog sandwich|35|20
Ham sandwich|40|22
Egg sandwich|35|20
Cheese sandwich|35|20
Bagel|35|20
Croissant|30|20
Donut|20|12
Muffin|25|15
Granola bar|15|10
Chicken adobo|110|65
Pork adobo|115|68
Sinigang na baboy|120|70
Sinigang na hipon|105|65
Tinola|100|60
Nilaga|125|72
Kare-kare|150|90
Sisig|140|85
Lechon kawali|160|95
Crispy pata|200|120
Bicol express|130|78
Dinuguan|115|68
Menudo|120|72
Caldereta|135|82
Afritada|120|72
Mechado|125|75
Pinakbet|70|40
Ginataang gulay|75|45
Laing|75|45
Lumpiang shanghai|50|30
Pancit canton|80|45
Pancit bihon|80|45
Palabok|95|55
Spaghetti Filipino style|100|58
Arroz caldo|70|40
Lugaw|50|28
Goto|65|38
Mami|85|50
Batchoy|95|55
Bulalo|150|90
Fried chicken|110|65
Fried chicken meal|160|95
Grilled liempo|140|84
Inihaw na bangus|110|66
Fried tilapia|95|56
Daing na bangus|100|60
Tuyo|40|24
Tinapa|45|27
Gambas|85|52
Grilled squid|80|48
Cheeseburger|120|72
Hamburger|100|60
Double burger|200|120
Hot dog|60|36
Pizza slice|70|42
Whole pizza|320|190
Pasta carbonara|130|78
Spaghetti bolognese|125|75
Lasagna|160|96
Mac and cheese|100|60
Fried rice|90|54
Beef steak|220|140
Pork chop|160|96
Chicken steak|150|90
Grilled chicken|130|78
Roast chicken|200|120
Fish and chips|150|90
French fries|50|30
Onion rings|45|28
Chicken nuggets|60|36
Sushi roll|90|60
Salmon sashimi|80|60
Ramen|140|84
Udon|120|72
Tempura|90|54
Tonkatsu|150|90
Beef teriyaki|140|90
Chicken katsu curry|160|96
Gyoza|60|36
Takoyaki|45|30
Onigiri|40|24
Bibimbap|150|92
Korean fried chicken|140|90
Tteokbokki|90|54
Kimchi fried rice|110|66
Pad thai|120|72
Tom yum soup|70|45
Green curry|130|80
Pho|120|72
Banh mi|90|54
Siopao|45|27
Siomai|40|24
Dumplings|60|36
Chow mein|100|60
Beef broccoli|115|70
Sweet and sour pork|120|72
Kung pao chicken|120|72
Peking duck|200|130
Congee|60|36
Dim sum set|130|80
Egg roll|35|20
Hot and sour soup|50|32
Wonton soup|60|36
Mapo tofu|90|54
Roast pork rice|130|78
Chicken rice|120|72
Nasi goreng|120|72
Beef rendang|150|95
Satay skewers|80|50
Laksa|130|80
Beef taco|60|36
Burrito|140|84
Quesadilla|90|54
Nachos|70|42
Enchiladas|130|78
Chicken curry|130|78
Butter chicken|150|92
Chicken biryani|170|102
Naan bread|35|20
Samosa|35|20
Shawarma|130|80
Falafel wrap|100|60
Hummus and pita|60|36
Kebab|140|86
Greek salad|40|28
Caesar salad|50|34
Garden salad|30|20
Vegetable soup|45|26
Tomato soup|40|24
Clam chowder|100|64
Ice cream|25|18
Halo-halo|60|40
Leche flan|40|26
Chocolate cake|60|40
Cheesecake|60|42
Brownie|35|24
Cookies|20|12
Milk tea|30|22
Fruit smoothie|30|20
Milk|20|12
Soy milk|18|10
Hot chocolate|25|16
Orange juice|15|10
Iced coffee|10|12
Protein shake|60|45
Lobster dinner|300|250
Lechon belly plate|250|160
Boodle fight set|450|280
Roast turkey plate|350|220
Royal feast|600|400
$f$, E'\n')) as l
where l <> ''
on conflict (name) do update set hunger = excluded.hunger, price_cents = excluded.price_cents;

do $$
begin
  if (select count(*) from public.items where kind = 'food') <> 200 then
    raise exception 'food count is not 200';
  end if;
end $$;

create or replace function public.inventory_view(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v public.player_vitals;
begin
  v := public.settle_vitals(p_user);
  return jsonb_build_object(
    'hunger', v.hunger,
    'items', (
      select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'name', i.name, 'kind', i.kind,
        'hunger', i.hunger, 'qty', n.qty) order by i.kind, i.name), '[]'::jsonb)
      from public.inventory n join public.items i on i.id = n.item_id
      where n.user_id = p_user and n.qty > 0
    )
  );
end $$;

create or replace function public.market_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  return jsonb_build_object(
    'balance_cents', (select balance_cents from public.profiles where id = uid),
    'items', (
      select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'name', i.name,
        'price_cents', i.price_cents, 'hunger', i.hunger) order by i.id), '[]'::jsonb)
      from public.items i where i.kind = 'food'
    )
  );
end $$;

create or replace function public.market_buy(p_item int, p_qty int default 1) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  it public.items;
  have int;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  if p_qty is null or p_qty < 1 or p_qty > 99 then raise exception 'bad_qty'; end if;
  select * into pr from public.profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  select * into it from public.items where id = p_item;
  if not found then raise exception 'no_item'; end if;
  select coalesce(max(qty), 0) into have from public.inventory where user_id = uid and item_id = it.id;
  if have + p_qty > 9999 then raise exception 'too_many'; end if;

  perform public.apply_reward(uid, -(it.price_cents::bigint * p_qty), 0,
    left('Bought ' || it.name || ' x' || p_qty, 60));
  insert into public.inventory (user_id, item_id, qty) values (uid, it.id, p_qty)
  on conflict (user_id, item_id) do update set qty = public.inventory.qty + excluded.qty;

  return jsonb_build_object('balance_cents', (select balance_cents from public.profiles where id = uid));
end $$;

create or replace function public.inventory_state() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  return public.inventory_view(uid);
end $$;

create or replace function public.inventory_eat(p_item int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pr public.profiles;
  it public.items;
  v public.player_vitals;
begin
  if uid is null then raise exception 'not_authenticated'; end if;
  select * into pr from public.profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  if pr.died_at is not null and pr.died_at + interval '90 days' > now() then raise exception 'dead'; end if;
  select * into it from public.items where id = p_item;
  if not found or it.kind <> 'food' or it.hunger < 1 then raise exception 'not_food'; end if;

  v := public.settle_vitals(uid);
  if v.hunger >= 1000 then raise exception 'already_full'; end if;

  update public.inventory set qty = qty - 1 where user_id = uid and item_id = it.id and qty > 0;
  if not found then raise exception 'not_owned'; end if;
  update public.player_vitals set hunger = least(1000, hunger + it.hunger) where user_id = uid;
  return public.inventory_view(uid);
end $$;

revoke all on function public.inventory_view(uuid) from public, anon, authenticated;
revoke all on function public.market_state() from public, anon;
revoke all on function public.market_buy(int, int) from public, anon;
revoke all on function public.inventory_state() from public, anon;
revoke all on function public.inventory_eat(int) from public, anon;
grant execute on function public.market_state() to authenticated;
grant execute on function public.market_buy(int, int) to authenticated;
grant execute on function public.inventory_state() to authenticated;
grant execute on function public.inventory_eat(int) to authenticated;

-- Turn hunger decay ON, starting from now so nobody loses hunger for past time.
create or replace function public.vitals_live() returns boolean language sql stable as $$ select true $$;
update public.player_vitals set updated_at = now() where updated_at < now();

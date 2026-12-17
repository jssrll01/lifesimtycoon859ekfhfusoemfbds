-- Phase 13: item catalog with 400 foods. Safe to re-run.
create table if not exists public.items (
  id int generated always as identity primary key,
  name text unique not null,
  kind text not null default 'food',
  hunger int not null default 0,
  price_cents int not null
);
alter table public.items enable row level security;

with g(bases, styles, vals) as (values
 ('Apple,Banana,Mango,Orange,Grape,Pineapple,Guava,Papaya,Melon,Peach',
  'Juice,Dried Snack,Jam,Fruit Cup,Salad', '8,10,12,14,20'),
 ('Cheese,Ham,Egg,Chocolate,Ube,Coconut,Tuna,Chicken,Strawberry,Butter',
  'Bread,Bun,Muffin,Pie,Sandwich', '12,14,18,30,35'),
 ('Chicken,Pork,Beef,Fish,Shrimp,Squid,Turkey,Duck,Tofu,Egg',
  'Soup,Adobo,Curry,Stew,Rice Bowl', '30,45,55,60,70'),
 ('Chicken,Pork,Beef,Fish,Shrimp,Squid,Turkey,Duck,Tofu,Egg',
  'Skewer,Dumplings,Noodles,Fried Rice,Pasta', '15,30,45,55,60'),
 ('Chicken,Pork,Beef,Fish,Shrimp,Squid,Turkey,Duck,Tofu,Egg',
  'Taco,Wrap,Burger,Burrito,Pizza', '30,40,55,65,80'),
 ('Carrot,Corn,Potato,Pumpkin,Spinach,Cabbage,Broccoli,Eggplant,Mushroom,Tomato',
  'Fritters,Salad,Soup,Stir-fry,Roast', '15,20,25,30,35'),
 ('Vanilla,Chocolate,Strawberry,Mango,Ube,Coffee,Matcha,Caramel,Banana,Coconut',
  'Milk,Cookies,Ice Cream,Shake,Cake', '10,14,18,22,30'),
 ('Cheese,Barbecue,Garlic,Chili,Salted,Honey,Butter,Sour Cream,Seaweed,Pepper',
  'Crackers,Popcorn,Peanuts,Chips,Fries', '8,10,12,15,25')
)
insert into public.items (name, hunger, price_cents)
select b || ' ' || s.name, v.val::int, (v.val::int + 1) / 2
from g,
  unnest(string_to_array(g.bases, ',')) b,
  unnest(string_to_array(g.styles, ',')) with ordinality s(name, i),
  unnest(string_to_array(g.vals, ',')) with ordinality v(val, i)
where s.i = v.i
on conflict (name) do nothing;

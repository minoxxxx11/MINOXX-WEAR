-- MINOX.WEAR schema. Run in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  full_name text, phone text,
  role text not null default 'customer' check (role in ('customer','staff','admin')),
  created_at timestamptz default now()
);
create or replace function is_staff() returns boolean language sql security definer stable as
$$ select exists (select 1 from profiles where id = auth.uid() and role in ('staff','admin')) $$;
create or replace function is_admin() returns boolean language sql security definer stable as
$$ select exists (select 1 from profiles where id = auth.uid() and role = 'admin') $$;

create or replace function handle_new_user() returns trigger language plpgsql security definer as $$
begin insert into profiles (id, full_name) values (new.id, new.raw_user_meta_data->>'full_name'); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

create table categories (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name jsonb not null,            -- {"en":"","fr":"","ar":""}
  image_url text, sort int default 0, active boolean default true
);

create table products (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name jsonb not null, description jsonb,
  category_id uuid references categories on delete set null,
  price int not null check (price >= 0),          -- DZD
  compare_at_price int check (compare_at_price is null or compare_at_price > price),
  images text[] not null default '{}',
  featured boolean default false, is_new boolean default false,
  active boolean default true, is_demo boolean default false,
  created_at timestamptz default now()
);

create table product_variants (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references products on delete cascade,
  size text not null, color text not null, color_hex text,
  stock int not null default 0 check (stock >= 0),
  unique (product_id, size, color)
);

create table wilayas (
  code int primary key, name text not null,
  delivery_fee int not null default 0, active boolean default true
);

create table addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  full_name text, phone text, wilaya_code int references wilayas, commune text, address text
);

create table promo_codes (
  code text primary key, percent_off int check (percent_off between 1 and 100),
  active boolean default true, expires_at timestamptz
);

create table orders (
  id uuid primary key default gen_random_uuid(),
  order_number text unique not null,
  user_id uuid references auth.users on delete set null,
  full_name text not null, phone text not null,
  wilaya_code int not null references wilayas, commune text not null,
  address text not null, notes text,
  payment_method text not null default 'cod',
  subtotal int not null, discount int not null default 0,
  shipping int not null, total int not null,
  promo_code text,
  status text not null default 'pending'
    check (status in ('pending','confirmed','shipped','delivered','cancelled')),
  created_at timestamptz default now()
);
create table order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders on delete cascade,
  variant_id uuid references product_variants on delete set null,
  product_name text not null, size text, color text,
  unit_price int not null, quantity int not null check (quantity > 0)
);

create table settings (key text primary key, value jsonb not null);  -- contact, socials, whatsapp, payment methods, homepage, banners
create table newsletter (email text primary key, created_at timestamptz default now());

-- Public checkout runs here so prices, stock and shipping are computed server-side, never trusted from the browser.
create or replace function place_order(
  p_name text, p_phone text, p_wilaya int, p_commune text, p_address text,
  p_notes text, p_promo text, p_items jsonb   -- [{"variant_id":"..","quantity":1}]
) returns text language plpgsql security definer as $$
declare
  it jsonb; v record; pr record; oid uuid := gen_random_uuid();
  sub int := 0; disc int := 0; ship int; num text;
begin
  if p_phone !~ '^(\+213|0)(5|6|7)[0-9]{8}$' then raise exception 'invalid_phone'; end if;
  if jsonb_array_length(p_items) = 0 then raise exception 'empty_cart'; end if;
  select delivery_fee into ship from wilayas where code = p_wilaya and active;
  if ship is null then raise exception 'invalid_wilaya'; end if;
  num := 'MNX-' || to_char(now(),'YYMMDD') || '-' || upper(substr(encode(gen_random_bytes(3),'hex'),1,5));
  insert into orders (id, order_number, user_id, full_name, phone, wilaya_code, commune, address, notes,
                      subtotal, shipping, total)
  values (oid, num, auth.uid(), p_name, p_phone, p_wilaya, p_commune, p_address, p_notes, 0, ship, 0);
  for it in select * from jsonb_array_elements(p_items) loop
    select pv.*, p.price, p.name->>'en' as pname into v
      from product_variants pv join products p on p.id = pv.product_id
      where pv.id = (it->>'variant_id')::uuid and p.active for update of pv;
    if not found or v.stock < (it->>'quantity')::int then raise exception 'out_of_stock'; end if;
    update product_variants set stock = stock - (it->>'quantity')::int where id = v.id;
    insert into order_items (order_id, variant_id, product_name, size, color, unit_price, quantity)
      values (oid, v.id, v.pname, v.size, v.color, v.price, (it->>'quantity')::int);
    sub := sub + v.price * (it->>'quantity')::int;
  end loop;
  if p_promo is not null then
    select * into pr from promo_codes where code = upper(p_promo) and active and (expires_at is null or expires_at > now());
    if found then disc := sub * pr.percent_off / 100; end if;
  end if;
  update orders set subtotal = sub, discount = disc, total = sub - disc + ship,
         promo_code = case when disc > 0 then upper(p_promo) end where id = oid;
  return num;
end $$;
grant execute on function place_order to anon, authenticated;

-- Row-level security
alter table profiles enable row level security;       alter table categories enable row level security;
alter table products enable row level security;       alter table product_variants enable row level security;
alter table wilayas enable row level security;        alter table addresses enable row level security;
alter table promo_codes enable row level security;    alter table orders enable row level security;
alter table order_items enable row level security;    alter table settings enable row level security;
alter table newsletter enable row level security;

create policy "own profile read" on profiles for select using (id = auth.uid() or is_staff());
create policy "own profile update" on profiles for update using (id = auth.uid())
  with check (id = auth.uid() and role = (select role from profiles where id = auth.uid()));
create policy "admin manages profiles" on profiles for all using (is_admin());

create policy "public read categories" on categories for select using (active or is_staff());
create policy "public read products" on products for select using (active or is_staff());
create policy "public read variants" on product_variants for select using (true);
create policy "public read wilayas" on wilayas for select using (true);
create policy "public read settings" on settings for select using (key not like 'private.%' or is_staff());
create policy "staff write categories" on categories for all using (is_staff());
create policy "staff write products" on products for all using (is_staff());
create policy "staff write variants" on product_variants for all using (is_staff());
create policy "admin write wilayas" on wilayas for all using (is_admin());
create policy "admin write settings" on settings for all using (is_admin());
create policy "admin promo" on promo_codes for all using (is_admin());
create policy "own addresses" on addresses for all using (user_id = auth.uid());
create policy "own orders read" on orders for select using (user_id = auth.uid() or is_staff());
create policy "staff update orders" on orders for update using (is_staff());
create policy "own items read" on order_items for select
  using (exists (select 1 from orders o where o.id = order_id and (o.user_id = auth.uid() or is_staff())));
create policy "anyone subscribes" on newsletter for insert with check (true);
create policy "staff read newsletter" on newsletter for select using (is_staff());

-- Storage bucket for product images (public read, staff upload)
insert into storage.buckets (id, name, public) values ('products','products',true) on conflict do nothing;
create policy "public read images" on storage.objects for select using (bucket_id = 'products');
create policy "staff upload images" on storage.objects for insert with check (bucket_id = 'products' and is_staff());
create policy "staff delete images" on storage.objects for delete using (bucket_id = 'products' and is_staff());

-- 58 wilayas (delivery fee 0 until set in admin)
insert into wilayas (code, name) values
(1,'Adrar'),(2,'Chlef'),(3,'Laghouat'),(4,'Oum El Bouaghi'),(5,'Batna'),(6,'Béjaïa'),(7,'Biskra'),(8,'Béchar'),
(9,'Blida'),(10,'Bouira'),(11,'Tamanrasset'),(12,'Tébessa'),(13,'Tlemcen'),(14,'Tiaret'),(15,'Tizi Ouzou'),
(16,'Alger'),(17,'Djelfa'),(18,'Jijel'),(19,'Sétif'),(20,'Saïda'),(21,'Skikda'),(22,'Sidi Bel Abbès'),
(23,'Annaba'),(24,'Guelma'),(25,'Constantine'),(26,'Médéa'),(27,'Mostaganem'),(28,'M''Sila'),(29,'Mascara'),
(30,'Ouargla'),(31,'Oran'),(32,'El Bayadh'),(33,'Illizi'),(34,'Bordj Bou Arréridj'),(35,'Boumerdès'),
(36,'El Tarf'),(37,'Tindouf'),(38,'Tissemsilt'),(39,'El Oued'),(40,'Khenchela'),(41,'Souk Ahras'),(42,'Tipaza'),
(43,'Mila'),(44,'Aïn Defla'),(45,'Naâma'),(46,'Aïn Témouchent'),(47,'Ghardaïa'),(48,'Relizane'),
(49,'Timimoun'),(50,'Bordj Badji Mokhtar'),(51,'Ouled Djellal'),(52,'Béni Abbès'),(53,'In Salah'),
(54,'In Guezzam'),(55,'Touggourt'),(56,'Djanet'),(57,'El M''Ghair'),(58,'El Meniaa')
on conflict do nothing;

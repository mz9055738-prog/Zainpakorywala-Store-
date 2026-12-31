-- Zain Delivery Store: ONE-TIME DATABASE SETUP
create extension if not exists pgcrypto;

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null,
  price numeric(12,2) not null check (price >= 0),
  image_url text,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,
  phone text not null,
  address text not null,
  items jsonb not null,
  total numeric(12,2) not null check (total >= 0),
  status text not null default 'new'
    check (status in ('new','accepted','preparing','out_for_delivery','delivered','cancelled')),
  created_at timestamptz not null default now()
);

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.admin_users enable row level security;

create or replace function public.is_store_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.admin_users where user_id = auth.uid());
$$;

drop policy if exists "Public can view active products" on public.products;
create policy "Public can view active products" on public.products
for select to anon, authenticated using (is_active = true or public.is_store_admin());

drop policy if exists "Admins manage products" on public.products;
create policy "Admins manage products" on public.products
for all to authenticated using (public.is_store_admin()) with check (public.is_store_admin());

drop policy if exists "Customers can place orders" on public.orders;
create policy "Customers can place orders" on public.orders
for insert to anon, authenticated with check (
  length(trim(customer_name)) > 0 and length(trim(phone)) > 0
  and length(trim(address)) > 0 and jsonb_typeof(items) = 'array'
);

drop policy if exists "Admins view orders" on public.orders;
create policy "Admins view orders" on public.orders
for select to authenticated using (public.is_store_admin());

drop policy if exists "Admins update orders" on public.orders;
create policy "Admins update orders" on public.orders
for update to authenticated using (public.is_store_admin()) with check (public.is_store_admin());

drop policy if exists "Admins can view own admin row" on public.admin_users;
create policy "Admins can view own admin row" on public.admin_users
for select to authenticated using (user_id = auth.uid());

grant usage on schema public to anon, authenticated;
grant select on public.products to anon, authenticated;
grant insert, update, delete on public.products to authenticated;
grant insert on public.orders to anon, authenticated;
grant select, update on public.orders to authenticated;
grant select on public.admin_users to authenticated;

-- ADMIN ACCOUNT SETUP (once):
-- 1) Supabase Dashboard > Authentication > Users > Add user:
--    create an email/password account for yourself.
-- 2) Copy that user's UUID (ID).
-- 3) Replace PASTE_AUTH_USER_UUID below with the UUID and run this statement:
-- insert into public.admin_users(user_id) values ('PASTE_AUTH_USER_UUID');
-- Do NOT make admin_users public-insertable. Never place service_role key in the website.

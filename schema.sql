-- Maison La Ouini – Supabase Schema (im SQL Editor ausführen)
-- Rollen: 'customer' (Standard) und 'admin'. Rollen werden NUR serverseitig vergeben.

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'customer' check (role in ('customer','admin')),
  created_at timestamptz default now()
);

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'admin');
$$;

-- Profil automatisch bei Registrierung anlegen (immer als customer)
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, email, role) values (new.id, new.email, 'customer');
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create table public.drops (
  id uuid primary key default gen_random_uuid(),
  name text not null, product text not null, description text,
  image_url text, price numeric(10,2) not null check (price >= 0),
  stock int not null check (stock >= 0), sold int not null default 0,
  published_at timestamptz not null, expires_at timestamptz not null,
  created_at timestamptz default now(), check (expires_at > published_at)
);

create table public.discount_codes (
  id uuid primary key default gen_random_uuid(),
  code text unique not null, percent int not null check (percent between 1 and 90),
  valid_until date not null, active boolean not null default true,
  created_at timestamptz default now()
);

create table public.drop_settings (
  id int primary key default 1 check (id = 1),
  auto_end boolean not null default true,
  notify_customers boolean not null default true
);
insert into drop_settings default values;

create table public.newsletter (
  id uuid primary key default gen_random_uuid(),
  email text unique not null, created_at timestamptz default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  text text not null, created_at timestamptz default now()
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  total numeric(10,2) not null, code text,
  items jsonb not null, created_at timestamptz default now()
);

-- RLS
alter table profiles enable row level security;
alter table drops enable row level security;
alter table discount_codes enable row level security;
alter table drop_settings enable row level security;
alter table newsletter enable row level security;
alter table notifications enable row level security;
alter table orders enable row level security;

create policy "own profile" on profiles for select using (id = auth.uid() or is_admin());
-- (keine Update-Policy: Nutzer können ihre Rolle nicht selbst ändern)

create policy "drops public read" on drops for select using (true);
create policy "drops admin write" on drops for all using (is_admin()) with check (is_admin());

-- Codes sind für Kunden NICHT lesbar; Einlösung nur über validate_discount_code()
create policy "codes admin" on discount_codes for all using (is_admin()) with check (is_admin());

create policy "settings read" on drop_settings for select using (true);
create policy "settings admin" on drop_settings for update using (is_admin()) with check (is_admin());

create policy "newsletter insert" on newsletter for insert with check (true);
create policy "newsletter admin read" on newsletter for select using (is_admin());

create policy "notes read" on notifications for select using (true);
create policy "notes admin" on notifications for insert with check (is_admin());

create policy "orders own read" on orders for select using (user_id = auth.uid() or is_admin());
-- Bestellungen werden nur über place_order() geschrieben (siehe unten)

create or replace function public.validate_discount_code(p_code text)
returns int language sql stable security definer set search_path = public as $$
  select percent from discount_codes
  where code = upper(trim(p_code)) and active and valid_until >= current_date;
$$;

-- Atomare Bestellung: prüft Zeitfenster, Bestand, Code und Preis serverseitig
create or replace function public.place_order(p_drop uuid, p_qty int, p_code text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare d drops; pct int := 0; oid uuid; tot numeric;
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  if p_qty < 1 or p_qty > 5 then raise exception 'invalid quantity'; end if;
  select * into d from drops where id = p_drop for update;
  if d.id is null or now() < d.published_at then raise exception 'drop not live'; end if;
  if (select auto_end from drop_settings) and now() >= d.expires_at then raise exception 'drop ended'; end if;
  if d.sold + p_qty > d.stock then raise exception 'sold out'; end if;
  if p_code is not null then pct := coalesce(validate_discount_code(p_code), 0); end if;
  tot := round(d.price * p_qty * (100 - pct) / 100.0, 2);
  update drops set sold = sold + p_qty where id = d.id;
  insert into orders (user_id, total, code, items)
    values (auth.uid(), tot, nullif(pct,0)::text, jsonb_build_array(jsonb_build_object('drop', d.id, 'product', d.product, 'qty', p_qty)))
    returning id into oid;
  return oid;
end $$;

-- Storage für Produktbilder (öffentlich lesbar, nur Admin schreibt)
insert into storage.buckets (id, name, public) values ('drop-images','drop-images',true) on conflict do nothing;
create policy "images read" on storage.objects for select using (bucket_id = 'drop-images');
create policy "images admin write" on storage.objects for all
  using (bucket_id = 'drop-images' and public.is_admin()) with check (bucket_id = 'drop-images' and public.is_admin());

-- Ersten Admin festlegen (nach eigener Registrierung, E-Mail anpassen):
-- update profiles set role = 'admin' where email = 'deine@mail.de';

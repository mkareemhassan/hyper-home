-- Hyper Home: customer accounts (additive; nothing here changes existing tables or app behavior)
create extension if not exists pgcrypto;

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  phone text not null unique,
  name text not null default '',
  password_hash text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.customer_sessions (
  token text primary key,
  customer_id uuid not null references public.customers(id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '30 days'
);

create table if not exists public.customer_addresses (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers(id) on delete cascade,
  label text not null default 'المنزل',
  address text not null,
  lat double precision,
  lng double precision,
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.customers enable row level security;
alter table public.customer_sessions enable row level security;
alter table public.customer_addresses enable row level security;

create or replace function public._norm_phone(p text) returns text
language sql immutable as $$
  select regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g')
$$;

-- internal: resolve a session token to a customer id (null when missing/expired)
create or replace function public._customer_by_token(p_token text) returns uuid
language sql security definer set search_path = public as $$
  select customer_id from public.customer_sessions
   where token = coalesce(p_token, '') and expires_at > now()
$$;

create or replace function public.customer_signup(p_phone text, p_password text, p_name text default '')
returns json language plpgsql security definer set search_path = public, extensions as $$
declare
  v_phone text := public._norm_phone(p_phone);
  v_id uuid;
  v_token text;
  c public.customers;
begin
  if length(v_phone) < 10 then
    return json_build_object('ok', false, 'error', 'رقم الموبايل مش صحيح');
  end if;
  if length(coalesce(p_password, '')) < 6 then
    return json_build_object('ok', false, 'error', 'كلمة السر لازم 6 حروف أو أرقام على الأقل');
  end if;
  if exists (select 1 from public.customers where phone = v_phone) then
    return json_build_object('ok', false, 'error', 'الرقم ده متسجل قبل كده، ادخل بكلمة السر');
  end if;
  insert into public.customers (phone, name, password_hash)
  values (v_phone, coalesce(p_name, ''), crypt(p_password, gen_salt('bf')))
  returning id into v_id;
  v_token := encode(gen_random_bytes(32), 'hex');
  insert into public.customer_sessions (token, customer_id) values (v_token, v_id);
  select * into c from public.customers where id = v_id;
  return json_build_object('ok', true, 'token', v_token, 'phone', c.phone, 'name', c.name);
end $$;

create or replace function public.customer_login(p_phone text, p_password text)
returns json language plpgsql security definer set search_path = public, extensions as $$
declare
  v_phone text := public._norm_phone(p_phone);
  c public.customers;
  v_token text;
begin
  select * into c from public.customers where phone = v_phone;
  if c.id is null or c.password_hash <> crypt(coalesce(p_password, ''), c.password_hash) then
    return json_build_object('ok', false, 'error', 'الرقم أو كلمة السر غلط');
  end if;
  v_token := encode(gen_random_bytes(32), 'hex');
  insert into public.customer_sessions (token, customer_id) values (v_token, c.id);
  return json_build_object('ok', true, 'token', v_token, 'phone', c.phone, 'name', c.name);
end $$;

create or replace function public.customer_logout(p_token text)
returns json language plpgsql security definer set search_path = public as $$
begin
  delete from public.customer_sessions where token = coalesce(p_token, '');
  return json_build_object('ok', true);
end $$;

create or replace function public.customer_me(p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare c public.customers;
begin
  select * into c from public.customers where id = public._customer_by_token(p_token);
  if c.id is null then
    return json_build_object('ok', false);
  end if;
  return json_build_object('ok', true, 'phone', c.phone, 'name', c.name);
end $$;

create or replace function public.customer_change_password(p_token text, p_old text, p_new text)
returns json language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid := public._customer_by_token(p_token); c public.customers;
begin
  if v_id is null then
    return json_build_object('ok', false, 'error', 'الجلسة انتهت، ادخل تاني');
  end if;
  if length(coalesce(p_new, '')) < 6 then
    return json_build_object('ok', false, 'error', 'كلمة السر الجديدة قصيرة');
  end if;
  select * into c from public.customers where id = v_id;
  if c.password_hash <> crypt(coalesce(p_old, ''), c.password_hash) then
    return json_build_object('ok', false, 'error', 'كلمة السر القديمة غلط');
  end if;
  update public.customers
     set password_hash = crypt(p_new, gen_salt('bf')), updated_at = now()
   where id = v_id;
  delete from public.customer_sessions where customer_id = v_id and token <> coalesce(p_token, '');
  return json_build_object('ok', true);
end $$;

create or replace function public.customer_addresses(p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token);
begin
  if v_id is null then
    return json_build_object('ok', false, 'addresses', '[]'::json);
  end if;
  return json_build_object('ok', true, 'addresses', coalesce((
    select json_agg(json_build_object(
             'id', a.id, 'label', a.label, 'address', a.address,
             'lat', a.lat, 'lng', a.lng, 'is_default', a.is_default)
           order by a.is_default desc, a.created_at desc)
      from public.customer_addresses a where a.customer_id = v_id), '[]'::json));
end $$;

create or replace function public.customer_add_address(
  p_token text, p_address text, p_label text default 'المنزل',
  p_lat double precision default null, p_lng double precision default null, p_default boolean default false)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token); v_aid uuid; v_count int;
begin
  if v_id is null then
    return json_build_object('ok', false, 'error', 'الجلسة انتهت، ادخل تاني');
  end if;
  if length(coalesce(p_address, '')) < 4 then
    return json_build_object('ok', false, 'error', 'اكتب العنوان بالتفصيل');
  end if;
  select count(*) into v_count from public.customer_addresses where customer_id = v_id;
  if p_default or v_count = 0 then
    update public.customer_addresses set is_default = false where customer_id = v_id;
  end if;
  insert into public.customer_addresses (customer_id, label, address, lat, lng, is_default)
  values (v_id, coalesce(nullif(p_label, ''), 'المنزل'), p_address, p_lat, p_lng, p_default or v_count = 0)
  returning id into v_aid;
  return json_build_object('ok', true, 'id', v_aid);
end $$;

create or replace function public.customer_delete_address(p_token text, p_id uuid)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token);
begin
  if v_id is null then
    return json_build_object('ok', false, 'error', 'الجلسة انتهت، ادخل تاني');
  end if;
  delete from public.customer_addresses where id = p_id and customer_id = v_id;
  return json_build_object('ok', true);
end $$;

create or replace function public.customer_set_default_address(p_token text, p_id uuid)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token);
begin
  if v_id is null then
    return json_build_object('ok', false, 'error', 'الجلسة انتهت، ادخل تاني');
  end if;
  update public.customer_addresses set is_default = false where customer_id = v_id;
  update public.customer_addresses set is_default = true where id = p_id and customer_id = v_id;
  return json_build_object('ok', true);
end $$;

-- order history: matches by phone, so orders placed as a guest before signing up show up too
create or replace function public.customer_orders(p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token); v_phone text;
begin
  if v_id is null then
    return json_build_object('ok', false, 'orders', '[]'::json);
  end if;
  select phone into v_phone from public.customers where id = v_id;
  return json_build_object('ok', true, 'orders', coalesce((
    select json_agg(json_build_object(
             'order_number', o.order_number, 'status', o.status, 'total', o.total,
             'created_at', o.created_at, 'address', o.address,
             'payment_method', o.payment_method, 'items', o.item_count)
           order by o.created_at desc)
      from (select o.*, (select coalesce(sum(quantity), 0) from public.order_items i where i.order_id = o.id) as item_count
              from public.orders o
             where public._norm_phone(o.customer_phone) = v_phone) o), '[]'::json));
end $$;

-- dashboard side: the owner resets a customer's password (no SMS in this demo)
create or replace function public.admin_reset_customer_password(p_phone text, p_new text)
returns json language plpgsql security definer set search_path = public, extensions as $$
declare v_phone text := public._norm_phone(p_phone); c public.customers;
begin
  if length(coalesce(p_new, '')) < 6 then
    return json_build_object('ok', false, 'error', 'كلمة السر الجديدة قصيرة');
  end if;
  select * into c from public.customers where phone = v_phone;
  if c.id is null then
    return json_build_object('ok', false, 'error', 'مفيش حساب بالرقم ده');
  end if;
  update public.customers set password_hash = crypt(p_new, gen_salt('bf')), updated_at = now() where id = c.id;
  delete from public.customer_sessions where customer_id = c.id;
  return json_build_object('ok', true, 'phone', c.phone, 'name', c.name);
end $$;

create or replace function public.admin_customers()
returns json language plpgsql security definer set search_path = public as $$
begin
  return json_build_object('ok', true, 'customers', coalesce((
    select json_agg(json_build_object('phone', c.phone, 'name', c.name, 'created_at', c.created_at)
                    order by c.created_at desc) from public.customers c), '[]'::json));
end $$;

grant execute on function public.customer_signup(text, text, text) to anon, authenticated;
grant execute on function public.customer_login(text, text) to anon, authenticated;
grant execute on function public.customer_logout(text) to anon, authenticated;
grant execute on function public.customer_me(text) to anon, authenticated;
grant execute on function public.customer_change_password(text, text, text) to anon, authenticated;
grant execute on function public.customer_addresses(text) to anon, authenticated;
grant execute on function public.customer_add_address(text, text, text, double precision, double precision, boolean) to anon, authenticated;
grant execute on function public.customer_delete_address(text, uuid) to anon, authenticated;
grant execute on function public.customer_set_default_address(text, uuid) to anon, authenticated;
grant execute on function public.customer_orders(text) to anon, authenticated;
grant execute on function public.admin_reset_customer_password(text, text) to anon, authenticated;
grant execute on function public.admin_customers() to anon, authenticated;

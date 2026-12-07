-- هايبر هوم — كوبونات الخصم
-- الكود بيتحقق منه على السيرفر، مش في التطبيق.

create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  kind text not null default 'percent' check (kind in ('percent', 'fixed')),
  value numeric not null default 0,
  min_order numeric not null default 0,
  expires_at timestamptz,
  usage_limit integer,
  used_count integer not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.coupons enable row level security;

alter table public.orders add column if not exists coupon_code text;
alter table public.orders add column if not exists discount numeric not null default 0;

-- التحقق من كود: بيرجع قيمة الخصم ولا رسالة واضحة ليه مرفوض.
create or replace function public.coupon_check(p_code text, p_subtotal numeric)
returns json language plpgsql security definer set search_path = public as $$
declare c public.coupons; v_sub numeric := coalesce(p_subtotal, 0); v_disc numeric;
begin
  select * into c from public.coupons where upper(code) = upper(trim(coalesce(p_code, '')));
  if c.id is null then
    return json_build_object('ok', false, 'error', 'الكود مش موجود');
  end if;
  if not c.active then
    return json_build_object('ok', false, 'error', 'الكود متوقف');
  end if;
  if c.expires_at is not null and c.expires_at < now() then
    return json_build_object('ok', false, 'error', 'الكود انتهت مدته');
  end if;
  if c.usage_limit is not null and c.used_count >= c.usage_limit then
    return json_build_object('ok', false, 'error', 'الكود خلص عدد مراته');
  end if;
  if v_sub < c.min_order then
    return json_build_object('ok', false, 'error',
      'الكود بيشتغل على طلبات من ' || c.min_order::int || ' ج.م');
  end if;
  v_disc := case when c.kind = 'percent' then round(v_sub * c.value / 100.0) else c.value end;
  if v_disc > v_sub then v_disc := v_sub; end if;
  return json_build_object('ok', true, 'code', upper(c.code), 'kind', c.kind,
                           'value', c.value, 'discount', v_disc);
end $$;

-- بعد ما الطلب يتعمل: عدد مرات استخدام الكود بيزيد.
create or replace function public.coupon_use(p_code text)
returns json language plpgsql security definer set search_path = public as $$
declare c public.coupons;
begin
  select * into c from public.coupons where upper(code) = upper(trim(coalesce(p_code, '')));
  if c.id is null then return json_build_object('ok', false); end if;
  update public.coupons set used_count = used_count + 1 where id = c.id;
  return json_build_object('ok', true);
end $$;

-- الداشبورد
create or replace function public.admin_coupons()
returns json language plpgsql security definer set search_path = public as $$
begin
  return json_build_object('ok', true, 'coupons', coalesce((
    select json_agg(json_build_object(
             'id', c.id, 'code', c.code, 'kind', c.kind, 'value', c.value,
             'min_order', c.min_order, 'expires_at', c.expires_at,
             'usage_limit', c.usage_limit, 'used_count', c.used_count, 'active', c.active)
           order by c.created_at desc) from public.coupons c), '[]'::json));
end $$;

create or replace function public.admin_save_coupon(
  p_id uuid, p_code text, p_kind text, p_value numeric, p_min_order numeric,
  p_expires_at timestamptz, p_usage_limit integer, p_active boolean)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if length(trim(coalesce(p_code, ''))) < 2 then
    return json_build_object('ok', false, 'error', 'اكتب كود من حرفين على الأقل');
  end if;
  if coalesce(p_value, 0) <= 0 then
    return json_build_object('ok', false, 'error', 'قيمة الخصم لازم تكون أكبر من صفر');
  end if;
  if p_kind = 'percent' and p_value > 100 then
    return json_build_object('ok', false, 'error', 'النسبة مش ممكن تزيد عن 100');
  end if;
  if exists (select 1 from public.coupons where upper(code) = upper(trim(p_code)) and id <> coalesce(p_id, '00000000-0000-0000-0000-000000000000'::uuid)) then
    return json_build_object('ok', false, 'error', 'الكود ده موجود بالفعل');
  end if;
  if p_id is null then
    insert into public.coupons (code, kind, value, min_order, expires_at, usage_limit, active)
    values (upper(trim(p_code)), p_kind, p_value, coalesce(p_min_order, 0), p_expires_at, p_usage_limit, coalesce(p_active, true))
    returning id into v_id;
  else
    update public.coupons set code = upper(trim(p_code)), kind = p_kind, value = p_value,
           min_order = coalesce(p_min_order, 0), expires_at = p_expires_at,
           usage_limit = p_usage_limit, active = coalesce(p_active, true)
     where id = p_id returning id into v_id;
  end if;
  return json_build_object('ok', true, 'id', v_id);
end $$;

create or replace function public.admin_delete_coupon(p_id uuid)
returns json language plpgsql security definer set search_path = public as $$
begin
  delete from public.coupons where id = p_id;
  return json_build_object('ok', true);
end $$;

grant execute on function public.coupon_check(text, numeric) to anon, authenticated;
grant execute on function public.coupon_use(text) to anon, authenticated;
grant execute on function public.admin_coupons() to anon, authenticated;
grant execute on function public.admin_save_coupon(uuid, text, text, numeric, numeric, timestamptz, integer, boolean) to anon, authenticated;
grant execute on function public.admin_delete_coupon(uuid) to anon, authenticated;

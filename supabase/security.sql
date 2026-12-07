-- قفل الكتابة المباشرة على قاعدة البيانات.
-- المشكلة: مفتاح الموقع العام (anon) مكتوب في كود الموقع، والجداول كانت مفتوحة
-- بسياسات demo_all_* (using true / with check true)، فأي حد يقدر يعدّل أي طلب.
-- الحل: القراءة العامة للكتالوج بس، وكل كتابة عن طريق RPC بيتحقق من صاحبها:
--   * العميل: بكود استلام الطلب أو بتوكن حسابه (نفس اللي مستخدم في order_position)
--   * المندوب: بتوكن جلسته (courier_sessions)
--   * لوحة التحكم: بجلسة Supabase Auth (دور authenticated)
-- الترتيب: نفّذ الجزء (أ) الأول (إضافة الدوال) — مش بيغيّر أي سلوك.
-- الجزء (ب) هو القفل نفسه، بيتنفذ بعد ما النسخة الجديدة من التطبيق تبقى لايف.

-- ============================================================
-- (أ) الدوال الجديدة — آمنة، مفيش تغيير سلوك
-- ============================================================
-- طلب جديد: الإنشاء بقى على السيرفر، والعميل بياخد رقم الطلب وكود الاستلام.
create or replace function public.place_order(
  p_claim_key text,
  p_customer_name text,
  p_customer_phone text,
  p_address text,
  p_payment_method text,
  p_subtotal numeric,
  p_delivery_fee numeric,
  p_discount numeric,
  p_total numeric,
  p_items jsonb,
  p_coupon_code text default null,
  p_customer_token text default null
) returns json language plpgsql security definer set search_path = public as $$
declare
  new_no text;
  oid uuid;
  cid uuid;
  it jsonb;
  cnt int := 0;
begin
  if p_claim_key is null or length(p_claim_key) < 16 then
    return json_build_object('ok', false, 'error', 'bad_claim_key');
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    return json_build_object('ok', false, 'error', 'no_items');
  end if;
  if p_total is null or p_total < 0 then
    return json_build_object('ok', false, 'error', 'bad_total');
  end if;

  -- رقم الطلب: أعلى رقم موجود + ١، مقفول بقفل استشاري عشان طلبين ما ياخدوش نفس الرقم
  perform pg_advisory_xact_lock(918273645);
  select 'HH-' || (coalesce(max(nullif(regexp_replace(order_number, '\D', '', 'g'), '')::bigint), 10000) + 1)
    into new_no
    from public.orders;
  while exists (select 1 from public.orders where order_number = new_no) loop
    select 'HH-' || ((regexp_replace(new_no, '\D', '', 'g'))::bigint + 1) into new_no;
  end loop;

  if p_customer_token is not null and length(p_customer_token) > 0 then
    cid := public._customer_by_token(p_customer_token);
  end if;

  insert into public.orders (
    order_number, claim_key, customer_id, customer_name, customer_phone, address,
    payment_method, subtotal, delivery_fee, discount, total, status, coupon_code
  ) values (
    new_no, p_claim_key, cid, coalesce(nullif(p_customer_name, ''), 'عميل هايبر هوم'),
    coalesce(nullif(p_customer_phone, ''), '01000000000'), coalesce(nullif(p_address, ''), 'بني سويف'),
    coalesce(nullif(p_payment_method, ''), 'cash'), coalesce(p_subtotal, p_total), coalesce(p_delivery_fee, 0),
    coalesce(p_discount, 0), p_total, 'pending', nullif(p_coupon_code, '')
  ) returning id into oid;

  for it in select * from jsonb_array_elements(p_items) loop
    insert into public.order_items (order_id, product_id, product_name, unit_price, quantity)
    values (
      oid,
      nullif(it->>'product_id', '')::uuid,
      coalesce(it->>'product_name', ''),
      coalesce((it->>'unit_price')::numeric, 0),
      coalesce((it->>'quantity')::int, 1)
    );
    cnt := cnt + 1;
  end loop;

  insert into public.order_status_history (order_id, status, note)
  values (oid, 'pending', 'الطلب اتعمل من التطبيق');

  if p_coupon_code is not null and length(p_coupon_code) > 0 then
    begin
      perform public.coupon_use(p_coupon_code);
    exception when others then null;
    end;
  end if;

  return json_build_object('ok', true, 'order_number', new_no, 'items', cnt);
end $$;

-- بيانات التتبع للعميل: الحالة + المندوب + سجل المراحل، لأصحاب الطلب بس.
create or replace function public.order_track(p_order text, p_key text default null)
returns json language plpgsql security definer set search_path = public as $$
declare o public.orders%rowtype; ok boolean := false; c record; hist json;
begin
  select * into o from public.orders where order_number = p_order limit 1;
  if o.id is null then return json_build_object('ok', false, 'error', 'no_order'); end if;

  if o.customer_id is not null then
    ok := public._customer_by_token(p_key) = o.customer_id;
  end if;
  if not ok and o.claim_key is not null then
    ok := p_key is not null and p_key = o.claim_key;
  end if;
  if not ok and o.customer_id is null and o.claim_key is null then
    ok := true;
  end if;
  if not ok then return json_build_object('ok', false, 'error', 'locked'); end if;

  select c2.name, c2.phone into c from public.couriers c2 where c2.id = o.courier_id;

  select coalesce(json_agg(json_build_object('status', h.status, 'created_at', h.created_at) order by h.created_at), '[]'::json)
    into hist
    from public.order_status_history h where h.order_id = o.id;

  return json_build_object('ok', true, 'order_number', o.order_number, 'status', o.status,
    'created_at', o.created_at, 'total', o.total,
    'courier_name', coalesce(c.name, ''), 'courier_phone', coalesce(c.phone, ''),
    'history', hist);
end $$;

-- المندوب بيغيّر حالة طلبه هو بس. (نفس التوقيع القديم: بيرجع boolean)
create or replace function public.courier_set_status(p_token text, p_order text, p_status text)
returns boolean language plpgsql security definer set search_path = public as $$
declare cid uuid; oid uuid;
begin
  if p_status not in ('pending', 'confirmed', 'preparing', 'on_the_way', 'delivered', 'cancelled') then
    return false;
  end if;
  select s.courier_id into cid from public.courier_sessions s where s.token = p_token;
  if cid is null then return false; end if;
  select o.id into oid from public.orders o where o.order_number = p_order and o.courier_id = cid;
  if oid is null then return false; end if;
  update public.orders set status = p_status, updated_at = now() where id = oid;
  insert into public.order_status_history (order_id, status, note)
  values (oid, p_status, 'تحديث من المندوب');
  return true;
end $$;

-- لوحة التحكم: تغيير حالة أي طلب (بجلسة مشرف مسجلة).
create or replace function public.admin_set_order_status(p_order text, p_status text, p_note text default null)
returns json language plpgsql security definer set search_path = public as $$
declare oid uuid;
begin
  if auth.role() <> 'authenticated' then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  if p_status not in ('pending', 'confirmed', 'preparing', 'on_the_way', 'delivered', 'cancelled') then
    return json_build_object('ok', false, 'error', 'bad_status');
  end if;
  update public.orders set status = p_status, updated_at = now() where order_number = p_order returning id into oid;
  if oid is null then return json_build_object('ok', false, 'error', 'no_order'); end if;
  insert into public.order_status_history (order_id, status, note)
  values (oid, p_status, coalesce(p_note, 'تحديث من لوحة التحكم'));
  return json_build_object('ok', true);
end $$;

-- لوحة التحكم: إسناد مندوب لطلب.
create or replace function public.admin_assign_courier(p_order text, p_courier uuid)
returns json language plpgsql security definer set search_path = public as $$
declare oid uuid;
begin
  if auth.role() <> 'authenticated' then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  update public.orders set courier_id = p_courier, updated_at = now() where order_number = p_order returning id into oid;
  if oid is null then return json_build_object('ok', false, 'error', 'no_order'); end if;
  return json_build_object('ok', true);
end $$;

grant execute on function public.place_order(text, text, text, text, text, numeric, numeric, numeric, numeric, jsonb, text, text) to anon, authenticated;
grant execute on function public.order_track(text, text) to anon, authenticated;
grant execute on function public.courier_set_status(text, text, text) to anon, authenticated;
grant execute on function public.admin_set_order_status(text, text, text) to authenticated;
grant execute on function public.admin_assign_courier(text, uuid) to authenticated;
-- دوال المشرف القديمة كانت مفتوحة للمفتاح العام: أي حد يقدر يطلب كود استعادة
-- لأي رقم، أو يغيّر كلمة سر مندوب. تتقفل كلها على المشرف المسجل بس.
do $$
declare r record;
begin
  for r in select p.oid::regprocedure as sig
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname like 'admin\_%'
  loop
    execute format('revoke execute on function %s from anon, public', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end $$;


notify pgrst, 'reload schema';

-- ============================================================
-- (ب) القفل — يتنفذ بعد ما النسخة الجديدة تبقى لايف
-- ملاحظة: من غير begin/commit حوالين الملف، محرر SQL في Supabase بيرجّع Transaction
-- مفتوحة من غير commit فالدوال بتتنفذ وبعدين بتتلغي.
-- ============================================================
-- (سيبهم معلّقين لحد نافذة التنزيل: شيل التعليق عنهم في خطوة واحدة)

-- drop policy if exists demo_all_products on public.products;
-- drop policy if exists demo_all_categories on public.categories;
-- drop policy if exists demo_all_orders on public.orders;
-- drop policy if exists demo_all_order_items on public.order_items;
-- drop policy if exists demo_all_osh on public.order_status_history;
-- drop policy if exists demo_all_couriers on public.couriers;

-- create policy public_read_products on public.products for select to anon, authenticated using (true);
-- create policy public_read_categories on public.categories for select to anon, authenticated using (true);

-- create policy admin_all_products on public.products for all to authenticated using (true) with check (true);
-- create policy admin_all_categories on public.categories for all to authenticated using (true) with check (true);
-- create policy admin_all_couriers on public.couriers for all to authenticated using (true) with check (true);
-- create policy admin_all_orders on public.orders for all to authenticated using (true) with check (true);
-- create policy admin_all_order_items on public.order_items for all to authenticated using (true) with check (true);
-- create policy admin_all_osh on public.order_status_history for all to authenticated using (true) with check (true);


-- ============================================================
-- (ج) حماية دوال المشرف: مالك المتجر بس (اتنفذت على الحي ٧ ديسمبر)
-- ============================================================
create or replace function public.is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(auth.jwt()->>'email','') = 'info@hyperhome-eg.com';
$$;
revoke execute on function public.is_owner() from anon, public;
grant execute on function public.is_owner() to authenticated;

-- admin_customers و admin_issue_reset_code بقى جواهم شرط is_owner()
-- (شوف النسخة اللي اتنفذت على الحي في ٧ ديسمبر، أو أعد تنفيذ الجسمين بالشرط).

drop policy if exists admin_all_products on public.products;
drop policy if exists admin_all_categories on public.categories;
drop policy if exists admin_all_couriers on public.couriers;
drop policy if exists admin_all_orders on public.orders;
drop policy if exists admin_all_order_items on public.order_items;
drop policy if exists admin_all_osh on public.order_status_history;
create policy admin_all_products on public.products for all to authenticated using (public.is_owner()) with check (public.is_owner());
create policy admin_all_categories on public.categories for all to authenticated using (public.is_owner()) with check (public.is_owner());
create policy admin_all_couriers on public.couriers for all to authenticated using (public.is_owner()) with check (public.is_owner());
create policy admin_all_orders on public.orders for all to authenticated using (public.is_owner()) with check (public.is_owner());
create policy admin_all_order_items on public.order_items for all to authenticated using (public.is_owner()) with check (public.is_owner());
create policy admin_all_osh on public.order_status_history for all to authenticated using (public.is_owner()) with check (public.is_owner());
notify pgrst, 'reload schema';


-- ============================================================
-- (د) نفس الحماية على باقي دوال المشرف (اتنفذت على الحي ٧ ديسمبر)
-- ============================================================
CREATE OR REPLACE FUNCTION public.admin_set_courier_password(p_courier_id uuid, p_password text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
begin
  if not public.is_owner() then return false; end if;
  update couriers set password_hash = crypt(p_password, gen_salt('bf')) where id = p_courier_id;
  return found;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_save_coupon(p_id uuid, p_code text, p_kind text, p_value numeric, p_min_order numeric, p_expires_at timestamp with time zone, p_usage_limit integer, p_active boolean)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_id uuid;
begin
  if not public.is_owner() then return json_build_object('ok', false, 'error', 'not_admin'); end if;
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
end $function$;

CREATE OR REPLACE FUNCTION public.admin_delete_coupon(p_id uuid)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_owner() then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  delete from public.coupons where id = p_id;
  return json_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.admin_coupons()
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_owner() then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  return json_build_object('ok', true, 'coupons', coalesce((
    select json_agg(json_build_object(
             'id', c.id, 'code', c.code, 'kind', c.kind, 'value', c.value,
             'min_order', c.min_order, 'expires_at', c.expires_at,
             'usage_limit', c.usage_limit, 'used_count', c.used_count, 'active', c.active)
           order by c.created_at desc) from public.coupons c), '[]'::json));
end $function$;

create or replace function public.admin_set_order_status(p_order text, p_status text, p_note text default null)
returns json language plpgsql security definer set search_path = public as $$
declare oid uuid;
begin
  if not public.is_owner() then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  if auth.role() <> 'authenticated' then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  if p_status not in ('pending', 'confirmed', 'preparing', 'on_the_way', 'delivered', 'cancelled') then
    return json_build_object('ok', false, 'error', 'bad_status');
  end if;
  update public.orders set status = p_status, updated_at = now() where order_number = p_order returning id into oid;
  if oid is null then return json_build_object('ok', false, 'error', 'no_order'); end if;
  insert into public.order_status_history (order_id, status, note)
  values (oid, p_status, coalesce(p_note, 'تحديث من لوحة التحكم'));
  return json_build_object('ok', true);
end $$;

create or replace function public.admin_assign_courier(p_order text, p_courier uuid)
returns json language plpgsql security definer set search_path = public as $$
declare oid uuid;
begin
  if not public.is_owner() then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  if auth.role() <> 'authenticated' then return json_build_object('ok', false, 'error', 'not_admin'); end if;
  update public.orders set courier_id = p_courier, updated_at = now() where order_number = p_order returning id into oid;
  if oid is null then return json_build_object('ok', false, 'error', 'no_order'); end if;
  return json_build_object('ok', true);
end $$;

notify pgrst, 'reload schema';

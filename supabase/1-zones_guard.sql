-- هايبر هوم — منع الطلبات من غير منطقة توصيل (١٥ ديسمبر ٢٠٢٦)
--
-- المشكلة: دالة place_order كانت بتقبل طلب من غير p_zone وبتخليه توصيل صفر.
-- ده كان مقصود في يوم ١٥ ديسمبر عشان النسخة القديمة من التطبيق اللي على
-- موبايلات العملاء تفضل شغالة، لكن النتيجة إن أي عميل لسه على نسخة أقدم
-- (APK قديم أو نسخة قديمة متخزنة في المتصفح) بيطلب توصيل مجاني، والسجل
-- مابيقولش إن فيه حاجة ناقصة.
--
-- الحل: الدالة بترفض الطلب لو مفيش منطقة، وبترجّع error = 'zone_required'.
-- العميل اللي على النسخة الحالية مش بيتأثر: السلة بتمنع الطلب من غير منطقة
-- أصلاً. العميل اللي على نسخة قديمة هيشوف رسالة إن الطلب مجاش، وده أحسن من
-- إن المتجر يخسر سعر التوصيل في صمت — لكن لازم صاحب المتجر يعرف إن العملاء
-- دول محتاجين يحدّثوا التطبيق قبل التنفيذ.
--
-- الملف ده مش بيتنفذ لوحده: بيتنفذ من محرر SQL في Supabase بعد موافقة صاحب
-- المتجر. وآمن يتنفذ أكتر من مرة.
--
-- ملاحظة: توقيع الدالة زي ما هو (١٣ باراميتر) فـ create or replace بيستبدلها
-- من غير ما يمسح الـ grants، ومش بيلمس أي صف في جدول الطلبات.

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
  p_customer_token text default null,
  p_zone text default null
) returns json language plpgsql security definer set search_path = public as $$
declare
  new_no text;
  oid uuid;
  cid uuid;
  it jsonb;
  cnt int := 0;
  v_zone text;
  v_fee numeric := 0;
  v_subtotal numeric;
  v_total numeric;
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

  -- سعر التوصيل: السيرفر بيقراه من جدول المناطق على اسم المنطقة اللي العميل اختارها.
  -- أي رقم توصيل جاي من التطبيق بيتجاهل خالص.
  -- من غير منطقة = مفيش طلب. قبل كده كان الطلب بيعدي بتوصيل صفر وخلاص،
  -- فأي نسخة قديمة من التطبيق (أو نسخة متخزنة في المتصفح) كانت بتاكل
  -- سعر التوصيل على حساب المتجر.
  v_zone := nullif(btrim(coalesce(p_zone, '')), '');
  if v_zone is null then
    return json_build_object('ok', false, 'error', 'zone_required');
  end if;
  select z.fee into v_fee
    from public.delivery_zones z
   where z.name = v_zone and z.active;
  if v_fee is null then
    return json_build_object('ok', false, 'error', 'zone_not_found');
  end if;

  v_subtotal := coalesce(p_subtotal, p_total);
  v_total := v_subtotal - coalesce(p_discount, 0) + v_fee;
  if v_total < 0 then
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
    payment_method, subtotal, delivery_fee, discount, total, status, coupon_code, delivery_zone
  ) values (
    new_no, p_claim_key, cid, coalesce(nullif(p_customer_name, ''), 'عميل هايبر هوم'),
    coalesce(nullif(p_customer_phone, ''), '01000000000'), coalesce(nullif(p_address, ''), 'بني سويف'),
    coalesce(nullif(p_payment_method, ''), 'cash'), v_subtotal, v_fee,
    coalesce(p_discount, 0), v_total, 'pending', nullif(p_coupon_code, ''), v_zone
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

  return json_build_object('ok', true, 'order_number', new_no, 'items', cnt,
                           'delivery_zone', v_zone, 'delivery_fee', v_fee, 'total', v_total);
end $$;

grant execute on function public.place_order(text, text, text, text, text, numeric, numeric, numeric, numeric, jsonb, text, text, text) to anon, authenticated;

notify pgrst, 'reload schema';

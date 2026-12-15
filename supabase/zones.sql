-- هايبر هوم — سعر التوصيل حسب المنطقة (١٥ ديسمبر ٢٠٢٦)
-- 1) جدول مناطق التوصيل: الاسم + السعر، وبيتعدل من تاب «التوصيل» في الداشبورد.
-- 2) الطلب بيسجل المنطقة وسعرها، والسعر بيتحسب على السيرفر من الجدول ده — مش من التطبيق.
-- 3) الطلبات القديمة أرقامها زي ما هي: الأعمدة الجديدة بتتضاف من غير أي تعديل على صفوف موجودة.
-- الملف ده آمن يتنفذ أكتر من مرة.

-- ---------- 1) جدول المناطق ----------
create table if not exists public.delivery_zones (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  fee numeric not null default 0 check (fee >= 0),
  sort_order integer not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.delivery_zones enable row level security;

-- القراءة للكل: السلة بتعرض المناطق وأسعارها قبل الطلب.
drop policy if exists public_read_zones on public.delivery_zones;
create policy public_read_zones on public.delivery_zones
  for select to anon, authenticated using (true);

-- الكتابة لصاحب المتجر بس، زي باقي جداول الداشبورد.
drop policy if exists admin_all_zones on public.delivery_zones;
create policy admin_all_zones on public.delivery_zones
  for all to authenticated using (public.is_owner()) with check (public.is_owner());

grant select on public.delivery_zones to anon, authenticated;
grant insert, update, delete on public.delivery_zones to authenticated;

-- ---------- 2) المنطقة على الطلب ----------
-- السعر نفسه بيتحفظ في العمود الموجود delivery_fee.
alter table public.orders add column if not exists delivery_zone text;

-- ---------- 3) المناطق اللي كريم بدأ بيها ----------
-- أسعار البداية اللي وافق عليها (قابلة للتعديل من الداشبورد). لو المنطقة موجودة
-- بالفعل مش هتتلمس، عشان أي تعديل عمله صاحب المتجر مايتلغيش لو الملف اتنفذ تاني.
insert into public.delivery_zones (name, fee, sort_order) values
  ('ببا', 15, 1),
  ('قرى ببا', 20, 2),
  ('سمسطا', 25, 3),
  ('الفشن', 30, 4),
  ('بني سويف', 40, 5)
on conflict (name) do nothing;

-- ---------- 4) place_order: السعر من قاعدة البيانات ----------
-- التوقيع القديم بيتشال، والتوقيع الجديد بياخد اسم المنطقة بدل ما التطبيق يبعت رقم.
-- p_zone فاضي = عميل لسه على النسخة القديمة (من غير اختيار منطقة) → توصيل صفر،
-- فالتطبيق اللي على الحي مايتكسرش قبل ما النسخة الجديدة تتنزل.
drop function if exists public.place_order(text, text, text, text, text, numeric, numeric, numeric, numeric, jsonb, text, text);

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
  v_zone := nullif(btrim(coalesce(p_zone, '')), '');
  if v_zone is not null then
    select z.fee into v_fee
      from public.delivery_zones z
     where z.name = v_zone and z.active;
    if v_fee is null then
      return json_build_object('ok', false, 'error', 'zone_not_found');
    end if;
  else
    v_fee := 0;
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

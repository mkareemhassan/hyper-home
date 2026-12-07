-- تتبع حي للمندوب على الخريطة.
-- المندوب بيشارك موقعه من لحظة ما يقبل الطلب لحد التسليم،
-- والعميل بيقرأ آخر موقع على طلبه هو بس (مش أي حد عنده رقم الطلب).
-- إضافي بالكامل: مفيش أي تعديل على جداول موجودة.

create table if not exists public.order_positions (
  order_number text primary key,
  courier_id uuid references public.couriers(id) on delete cascade,
  lat double precision not null,
  lng double precision not null,
  accuracy double precision,
  updated_at timestamptz not null default now()
);

create index if not exists order_positions_updated_idx on public.order_positions (updated_at desc);

alter table public.order_positions enable row level security;

-- المندوب: يبعت موقعه على طلب من طلباته وهو لسه مفتوح
create or replace function public.courier_share_position(
  p_token text,
  p_order text,
  p_lat double precision,
  p_lng double precision,
  p_accuracy double precision default null
) returns json language plpgsql security definer set search_path = public as $$
declare cid uuid; o public.orders%rowtype;
begin
  select s.courier_id into cid from public.courier_sessions s where s.token = p_token;
  if cid is null then return json_build_object('ok', false, 'error', 'bad_token'); end if;
  select * into o from public.orders where order_number = p_order and courier_id = cid limit 1;
  if o.id is null then return json_build_object('ok', false, 'error', 'not_your_order'); end if;
  if o.status in ('delivered', 'cancelled') then return json_build_object('ok', false, 'error', 'order_closed'); end if;
  if p_lat is null or p_lng is null or p_lat < -90 or p_lat > 90 or p_lng < -180 or p_lng > 180 then
    return json_build_object('ok', false, 'error', 'bad_position');
  end if;
  insert into public.order_positions (order_number, courier_id, lat, lng, accuracy, updated_at)
  values (p_order, cid, p_lat, p_lng, p_accuracy, now())
  on conflict (order_number) do update
    set courier_id = excluded.courier_id,
        lat = excluded.lat,
        lng = excluded.lng,
        accuracy = excluded.accuracy,
        updated_at = now();
  return json_build_object('ok', true, 'at', now());
end $$;

-- العميل: يقرأ آخر موقع على طلبه، بعد ما يثبت إنه صاحب الطلب
-- (توكن حساب العميل، أو كود استلام الطلب للطلب من غير حساب)
create or replace function public.order_position(p_order text, p_key text default null)
returns json language plpgsql security definer set search_path = public as $$
declare o public.orders%rowtype; p public.order_positions%rowtype; ok boolean := false;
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

  select * into p from public.order_positions where order_number = p_order limit 1;
  if p.order_number is null then
    return json_build_object('ok', true, 'live', false, 'reason', 'no_position', 'status', o.status);
  end if;
  if p.updated_at < now() - interval '10 minutes' then
    return json_build_object('ok', true, 'live', false, 'reason', 'stale', 'status', o.status, 'updated_at', p.updated_at);
  end if;
  return json_build_object('ok', true, 'live', true, 'status', o.status,
    'lat', p.lat, 'lng', p.lng, 'accuracy', p.accuracy, 'updated_at', p.updated_at);
end $$;

grant execute on function public.courier_share_position(text, text, double precision, double precision, double precision) to anon, authenticated;
grant execute on function public.order_position(text, text) to anon, authenticated;

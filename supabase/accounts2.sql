-- هايبر هوم — تصحيح تصميم الحسابات (نسخة ٢)
-- 1) الطلب مايبقاش تابع لحساب لمجرد إن الرقم اللي اتكتب في التسجيل هو نفس رقم الطلب.
--    الطلب بيتبع حساب بس لو اتعمل وهو داخل بحسابه.
-- 2) استرجاع كلمة السر بكود مرة واحدة بدل ما صاحب المتجر يختار كلمة سر دائمة.

-- ---------- 1) ملكية الطلب ----------
alter table public.orders
  add column if not exists customer_id uuid references public.customers(id) on delete set null;

create index if not exists orders_customer_id_idx on public.orders (customer_id);

-- طلبات الحساب: بالملكية بس. طلبات الزوار (من غير حساب) مش بتظهر لأي حساب.
create or replace function public.customer_orders(p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token);
begin
  if v_id is null then
    return json_build_object('ok', false, 'orders', '[]'::json);
  end if;
  return json_build_object('ok', true, 'orders', coalesce((
    select json_agg(json_build_object(
             'order_number', o.order_number, 'status', o.status, 'total', o.total,
             'created_at', o.created_at, 'address', o.address,
             'payment_method', o.payment_method, 'items', o.item_count)
           order by o.created_at desc)
      from (select o.*, (select coalesce(sum(quantity), 0) from public.order_items i where i.order_id = o.id) as item_count
              from public.orders o
             where o.customer_id = v_id) o), '[]'::json));
end $$;

-- ---------- 2) كود استرجاع كلمة السر ----------
create table if not exists public.customer_reset_codes (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.customers(id) on delete cascade,
  code_hash text not null,
  expires_at timestamptz not null,
  used_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.customer_reset_codes enable row level security;
create index if not exists reset_codes_customer_idx on public.customer_reset_codes (customer_id, created_at desc);

-- صاحب المتجر بيطلع كود للعميل (٦ أرقام، صالح ٣٠ دقيقة، مرة واحدة).
create or replace function public.admin_issue_reset_code(p_phone text)
returns json language plpgsql security definer set search_path = public, extensions as $$
declare v_phone text := public._norm_phone(p_phone); c public.customers; v_code text;
begin
  select * into c from public.customers where phone = v_phone;
  if c.id is null then
    return json_build_object('ok', false, 'error', 'مفيش حساب بالرقم ده');
  end if;
  -- أي كود قديم لسه ماستعملش بيتلغي، عشان يبقى فيه كود واحد ساري لكل عميل
  update public.customer_reset_codes set used_at = now()
   where customer_id = c.id and used_at is null;
  v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
  insert into public.customer_reset_codes (customer_id, code_hash, expires_at)
  values (c.id, crypt(v_code, gen_salt('bf')), now() + interval '30 minutes');
  return json_build_object('ok', true, 'phone', c.phone, 'name', c.name,
                           'code', v_code, 'expires_in_minutes', 30);
end $$;

-- العميل بيدخل الكود + كلمة سر جديدة بنفسه.
create or replace function public.customer_reset_with_code(p_phone text, p_code text, p_new text)
returns json language plpgsql security definer set search_path = public, extensions as $$
declare v_phone text := public._norm_phone(p_phone); c public.customers; r public.customer_reset_codes;
begin
  if length(coalesce(p_new, '')) < 6 then
    return json_build_object('ok', false, 'error', 'كلمة السر الجديدة قصيرة');
  end if;
  select * into c from public.customers where phone = v_phone;
  if c.id is null then
    return json_build_object('ok', false, 'error', 'مفيش حساب بالرقم ده');
  end if;
  select * into r from public.customer_reset_codes
   where customer_id = c.id and used_at is null and expires_at > now()
   order by created_at desc limit 1;
  if r.id is null then
    return json_build_object('ok', false, 'error', 'الكود مش صالح أو انتهت مدته، اطلب كود جديد من المتجر');
  end if;
  if r.code_hash <> crypt(coalesce(p_code, ''), r.code_hash) then
    return json_build_object('ok', false, 'error', 'الكود غلط');
  end if;
  update public.customer_reset_codes set used_at = now() where id = r.id;
  update public.customers set password_hash = crypt(p_new, gen_salt('bf')), updated_at = now() where id = c.id;
  delete from public.customer_sessions where customer_id = c.id;
  return json_build_object('ok', true, 'phone', c.phone);
end $$;

-- مفيش كلمة سر دائمة بيختارها صاحب المتجر من الداشبورد.
drop function if exists public.admin_reset_customer_password(text, text);

grant execute on function public.admin_issue_reset_code(text) to anon, authenticated;
grant execute on function public.customer_reset_with_code(text, text, text) to anon, authenticated;

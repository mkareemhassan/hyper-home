-- هايبر هوم — حذف الحساب من داخل التطبيق (نسخة ٤)
-- 1) العميل بيقدر يحذف حسابه بنفسه من غير ما يكلم حد.
-- 2) الطلبات تفضل في السجلات (الحسابات والمبالغ)، بس من غير اسم ولا رقم ولا عنوان.

create or replace function public.customer_delete_account(p_token text, p_password text)
returns json language plpgsql security definer set search_path = public, extensions as $$
declare
  v_id uuid := public._customer_by_token(p_token);
  c public.customers;
begin
  if v_id is null then
    return json_build_object('ok', false, 'error', 'الجلسة انتهت، سجل دخول تاني وحاول تاني');
  end if;

  select * into c from public.customers where id = v_id;
  if c.id is null then
    return json_build_object('ok', false, 'error', 'الحساب مش موجود');
  end if;

  if c.password_hash <> crypt(coalesce(p_password, ''), c.password_hash) then
    return json_build_object('ok', false, 'error', 'كلمة السر غلط');
  end if;

  -- الطلبات: بتفضل للسجلات، وبيتشال منها كل حاجة تعرّف العميل
  update public.orders
     set customer_name  = 'عميل محذوف',
         customer_phone = '',
         address        = 'عنوان محذوف',
         customer_id    = null
   where customer_id = v_id
      or public._norm_phone(customer_phone) = c.phone;

  -- العناوين والجلسات والحساب نفسه
  delete from public.customer_addresses where customer_id = v_id;
  delete from public.customer_sessions  where customer_id = v_id;
  delete from public.customers          where id = v_id;

  return json_build_object('ok', true);
end $$;

revoke all on function public.customer_delete_account(text, text) from public;
grant execute on function public.customer_delete_account(text, text) to anon, authenticated;

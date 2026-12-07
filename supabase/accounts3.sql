-- هايبر هوم — ربط الطلب بحساب من غير ما حد يقدر يدّعي طلب غيره
-- كل طلب بياخد مفتاح عشوائي وقت إنشائه. الحساب بيربط الطلب بيه بس،
-- فمفيش حد يقدر ياخد طلب بمجرد ما يعرف رقمه أو رقم الموبايل.

alter table public.orders add column if not exists claim_key text;

create or replace function public.customer_claim_order(p_token text, p_order_number text, p_claim_key text)
returns json language plpgsql security definer set search_path = public as $$
declare v_id uuid := public._customer_by_token(p_token); v_rows integer := 0;
begin
  if v_id is null then
    return json_build_object('ok', false, 'error', 'الجلسة انتهت');
  end if;
  if coalesce(p_claim_key, '') = '' then
    return json_build_object('ok', false, 'error', 'مفتاح الطلب ناقص');
  end if;
  update public.orders set customer_id = v_id
   where order_number = p_order_number
     and claim_key = p_claim_key
     and customer_id is null;
  get diagnostics v_rows = row_count;
  return json_build_object('ok', v_rows > 0);
end $$;

grant execute on function public.customer_claim_order(text, text, text) to anon, authenticated;

-- هايبر هوم — مخزن صور المنتجات
-- بكت عام للقراءة (الموقع بيحمّل الصور منه)، والرفع من لوحة التحكم.
-- ملاحظة أمنية مقصودة للنسخة التجريبية: الرفع مفتوح للمفتاح العام،
-- فلازم يتقفل بمفتاح رفع موقّع قبل ما المتجر يبقى حقيقي.

insert into storage.buckets (id, name, public)
values ('products', 'products', true)
on conflict (id) do update set public = true;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'products read') then
    create policy "products read" on storage.objects for select using (bucket_id = 'products');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'products upload') then
    create policy "products upload" on storage.objects for insert to anon, authenticated with check (bucket_id = 'products');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'products replace') then
    create policy "products replace" on storage.objects for update to anon, authenticated using (bucket_id = 'products');
  end if;
end $$;

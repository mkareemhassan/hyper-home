-- حذف صور المنتجات من لوحة التحكم (البكت كان للقراءة والرفع بس)
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'products delete') then
    create policy "products delete" on storage.objects for delete to anon, authenticated using (bucket_id = 'products');
  end if;
end $$;

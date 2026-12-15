-- أكواد المنتجات: كل صف في products لازم يبقى له code.
--
-- المشكلة اللي السكريبت ده بيقفلها: المنتج اللي بيتضاف من لوحة التحكم كان بيتحفظ
-- من غير code، والتعديل والمسح في اللوحة بيستهدفوا الصف بالـ code، فماكانوش
-- بيطابقوا أي صف — والصنف كمان ماكانش بيتطلب من الموقع لأن السلة بتبعت الـ code.
--
-- التطبيق بقى يولّد code عند الإضافة (lib/admin.dart → newProductCode) والتعديل
-- والمسح بقوا يستهدفوا id (الـ uuid) الأول. السكريبت ده بيمنع المشكلة من أي مصدر تاني.
-- آمن يتنفذ أكتر من مرة.

-- 1) لو إدخال مابعتش code، الجدول يولّد واحد لوحده.
alter table public.products
  alter column code set default ('p' || replace(gen_random_uuid()::text, '-', ''));

-- 2) أي صف قديم ناقصه code ياخد واحد (مفيش ولا صف حالياً، بس للاحتياط).
update public.products
   set code = 'p' || replace(gen_random_uuid()::text, '-', '')
 where code is null or btrim(code) = '';

-- 3) الكود مايتكررش.
create unique index if not exists products_code_uniq on public.products (code);

-- 4) وبعد كده مايبقاش NULL أصلاً.
alter table public.products alter column code set not null;

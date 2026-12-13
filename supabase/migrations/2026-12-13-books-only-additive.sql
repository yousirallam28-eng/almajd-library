-- معهد المجد — مكتبة الشيوخ والكتب
-- ترقية إضافية (additive): بتربط الكتاب بالشيخ مباشرة عشان الشكل الجديد (كتب بس).
-- مفيش أي حذف ومفيش أي تغيير في بيانات موجودة:
--   • science_columns و lessons وجدولهم وبياناتهم زي ما هم.
--   • عمود books.column_id باقي زي ما هو، فالنسخة المنشورة دلوقتي (اللي بتقرا بالعواميد) تفضل شغالة.
--   • الإضافة الوحيدة: عمود books.sheikh_id + تعبئته + تريجر بيملاه تلقائي.
-- شغّله مرة واحدة في سوبا بيز → SQL Editor. كل خطوة آمنة لو اتشغلت تاني.

begin;

-- 1) عمود جديد: الكتاب تابع لأنهي شيخ (بيسمح بالفراغ عشان النسخة القديمة تكتب من غيره)
alter table public.books
  add column if not exists sheikh_id uuid references public.sheikhs(id);

-- 2) تعبئة العمود الجديد من العمود القديم
update public.books b
   set sheikh_id = c.sheikh_id
  from public.science_columns c
 where b.column_id = c.id
   and b.sheikh_id is distinct from c.sheikh_id;

create index if not exists books_sheikh_id_idx on public.books(sheikh_id);

-- 3) column_id يقبل الفراغ: الشكل الجديد مبيعرفش عواميد، فالكتاب الجديد بيتكتب من غير عمود.
--    الكتب القديمة سايبين عمودها زي ما هو (بيتحفظ للرجوع وللنسخة القديمة).
alter table public.books alter column column_id drop not null;

-- 4) مزامنة: أي كتاب بيتكتب من النسخة القديمة (بعمود) بياخد الشيخ بتاعه تلقائي،
--    عشان يبان في الشكل الجديد ومايتحذفش لما الشكل الجديد يحفظ.
create or replace function public.books_fill_sheikh() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.sheikh_id is null and new.column_id is not null then
    select c.sheikh_id into new.sheikh_id from public.science_columns c where c.id = new.column_id;
  end if;
  return new;
end $$;

drop trigger if exists books_fill_sheikh on public.books;
create trigger books_fill_sheikh before insert or update on public.books
for each row execute function public.books_fill_sheikh();

commit;

-- ===== تحقق بعد التنفيذ =====
-- الأرقام قبل الترقية (13 ديسمبر 2026): sheikhs 3 · science_columns 2 · books 2 · lessons 2 · reviewers 2
select count(*) as books, count(sheikh_id) as with_sheikh, count(column_id) as with_column from public.books;
select count(*) as lessons from public.lessons;
select count(*) as columns from public.science_columns;
select count(*) as sheikhs from public.sheikhs;

-- ===== الرجوع (لو احتاجنا) =====
-- drop trigger if exists books_fill_sheikh on public.books;
-- drop function if exists public.books_fill_sheikh();
-- drop index if exists public.books_sheikh_id_idx;
-- alter table public.books drop column if exists sheikh_id;
-- alter table public.books alter column column_id set not null;  -- بس لو مفيش كتب اتكتبت من غير عمود

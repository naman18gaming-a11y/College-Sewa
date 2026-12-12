-- ============================================================================
-- College Sewa — STORAGE PIPELINE FIXES
-- supabase/migrations/20261001000000_storage_pipeline_fixes.sql
--
-- Every item confirmed against the live project (bucket metadata read with the
-- service key, uploads attempted for real, signed URLs signed as real students).
--
-- Idempotent. Deletes no object and no row.
-- ============================================================================

-- ── 1) THE `fees` BUCKET DOES NOT EXIST  *** feature-breaking *** ───────────
-- EVIDENCE (live): FeeService.bucket = 'fees' (fee_service.dart:27) but
-- listBuckets() returns 11 buckets and 'fees' is not among them. An upload
-- attempt answers:
--     storage.from('fees').upload(...) → "Bucket not found"
-- So every student payment-proof upload and every official-receipt upload fails.
-- The Fees workflow cannot store or return a single file.
--
-- Path convention the app already uses (fee_service.dart:307, 574):
--     fees/{student_uid}/{scope}_{timestamp}_{safeName}
-- i.e. the standard self-folder pattern, which the policies below enforce.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'fees', 'fees', false, 5242880,
  array['application/pdf','image/png','image/jpeg','image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = 5242880,
      allowed_mime_types = array['application/pdf','image/png','image/jpeg','image/webp'];

-- ── 2) STORAGE POLICIES FOR THE NEW BUCKET ─────────────────────────────────
-- Students read/write only inside their own uid folder; fee managers read all.
-- The manager check is guarded: can_manage_fees() is created by the fees
-- migration, which may not have run yet.
do $$
begin
  -- student: upload / replace own proof
  drop policy if exists p_fees_student_insert on storage.objects;
  create policy p_fees_student_insert on storage.objects
    for insert to authenticated
    with check (
      bucket_id = 'fees'
      and (storage.foldername(name))[1] = auth.uid()::text
    );

  drop policy if exists p_fees_student_read on storage.objects;
  create policy p_fees_student_read on storage.objects
    for select to authenticated
    using (
      bucket_id = 'fees'
      and (storage.foldername(name))[1] = auth.uid()::text
    );

  drop policy if exists p_fees_student_update on storage.objects;
  create policy p_fees_student_update on storage.objects
    for update to authenticated
    using (
      bucket_id = 'fees'
      and (storage.foldername(name))[1] = auth.uid()::text
    );

  -- manager: read every proof (needed to verify a payment)
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
             where n.nspname = 'public' and p.proname = 'can_manage_fees') then
    drop policy if exists p_fees_manager_read on storage.objects;
    execute $p$
      create policy p_fees_manager_read on storage.objects
        for select to authenticated
        using (bucket_id = 'fees' and public.can_manage_fees())
    $p$;
  end if;
end $$;

-- ── 3) NO BUCKET ENFORCED A MIME TYPE OR (almost) A SIZE ────────────────────
-- EVIDENCE (live bucket metadata):
--   only seating-plans had file_size_limit (25 MB); the other 10 were
--   UNLIMITED with ANY mime.
-- EVIDENCE (live upload): a student uploaded an image/png into `submissions`
--   and it was ACCEPTED, then confirmed stored as image/png. Production already
--   holds a .jpeg, a .docx and an application/octet-stream inside `submissions`,
--   and two .jpeg files inside `notes-files` — so the mismatched types are real,
--   not theoretical, and they break the PDF annotate screen.
-- The app already routes by extension (file_open_service), so these limits
-- simply enforce what the UI expects.
do $$
declare
  b record;
begin
  for b in
    select * from (values
      ('submissions',       26214400::bigint, array['application/pdf','image/png','image/jpeg','image/webp']::text[]),
      ('notes-files',       26214400::bigint, array['application/pdf','image/png','image/jpeg','image/webp']::text[]),
      ('digital-ids',        8388608::bigint, array['image/png','image/jpeg','image/webp']::text[]),
      ('attachments',       26214400::bigint, array['application/pdf','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','image/png','image/jpeg']::text[]),
      ('circulars',         26214400::bigint, array['application/pdf','image/png','image/jpeg']::text[]),
      ('seating-plans',     26214400::bigint, array['application/pdf']::text[]),
      ('admit-cards',       10485760::bigint, array['application/pdf','image/png','image/jpeg']::text[]),
      ('profile-photos',     5242880::bigint, array['image/png','image/jpeg','image/webp']::text[]),
      ('assignment-submissions', 26214400::bigint, array['application/pdf','image/png','image/jpeg','image/webp']::text[]),
      ('syllabus',          26214400::bigint, array['application/pdf']::text[])
    ) as t(name, lim, mimes)
  loop
    if exists (select 1 from storage.buckets where id = b.name) then
      update storage.buckets
         set file_size_limit = b.lim,
             allowed_mime_types = b.mimes
       where id = b.name;
    end if;
  end loop;
end $$;

-- ── 4) ORPHAN DETECTION (report only — never deletes) ──────────────────────
-- EVIDENCE (live): 21 objects across the buckets; 13 have no matching DB row and
-- 3 DB paths have no object. Classification is safe; removal is a human call.
-- This function answers "what is in storage that the database does not know
-- about?" so nobody has to eyeball the dashboard.
create or replace function public.storage_orphan_report()
returns table (bucket text, object_name text, size_bytes bigint, created timestamptz, verdict text)
language sql stable security definer set search_path = public, storage as $$
  with known as (
    -- every path the app can store, normalised: strip a signed/public URL prefix
    select regexp_replace(file_url, '^.*/object/(public|sign)/[^/]+/', '') as p
      from public.notes where file_url is not null
    union all
    select regexp_replace(unnest(file_urls), '^.*/object/(public|sign)/[^/]+/', '')
      from public.submissions where file_urls is not null
    union all
    select front_storage_path from public.digital_id_requests where front_storage_path is not null
    union all
    select back_storage_path  from public.digital_id_requests where back_storage_path  is not null
    union all
    select regexp_replace(pdf_url, '^.*/object/(public|sign)/[^/]+/', '')
      from public.seating_plans where pdf_url is not null
    union all
    select regexp_replace(attachment_url, '^.*/object/(public|sign)/[^/]+/', '')
      from public.college_updates where attachment_url is not null
    union all
    select regexp_replace(receipt_url, '^.*/object/(public|sign)/[^/]+/', '')
      from public.fee_payments where receipt_url is not null
  )
  select o.bucket_id::text,
         o.name::text,
         coalesce((o.metadata->>'size')::bigint, 0),
         o.created_at,
         case
           when exists (select 1 from known k
                        where k.p = o.name
                           or k.p = o.bucket_id || '/' || o.name
                           or o.name like '%' || k.p)
             then 'REFERENCED'
           when coalesce((o.metadata->>'size')::bigint, 0) = 0
             then 'EMPTY_FILE'
           else 'ORPHAN_CANDIDATE'
         end
  from storage.objects o
  where o.bucket_id in ('submissions','notes-files','notes','digital-ids','attachments',
                        'circulars','seating-plans','fees','admit-cards','profile-photos')
  order by o.bucket_id, o.name;
$$;

-- diagnostic only: never exposed to app users
revoke all on function public.storage_orphan_report() from anon, authenticated;

-- ── 5) SELF-CHECK — every row must read PASS ────────────────────────────────
select * from (
  select 1 as n, 'fees bucket exists' as check_name,
         case when exists (select 1 from storage.buckets where id = 'fees')
              then 'PASS' else 'FAIL' end as result
  union all
  select 2, 'fees bucket is private',
         case when (select public from storage.buckets where id = 'fees') is false
              then 'PASS' else 'FAIL' end
  union all
  select 3, 'fees bucket has a mime allow-list',
         case when (select allowed_mime_types from storage.buckets where id = 'fees') is not null
              then 'PASS' else 'FAIL' end
  union all
  select 4, 'fees student-upload policy present',
         case when exists (select 1 from pg_policies
                           where schemaname='storage' and tablename='objects'
                             and policyname='p_fees_student_insert')
              then 'PASS' else 'FAIL' end
  union all
  select 5, 'submissions bucket now restricts mime',
         case when (select allowed_mime_types from storage.buckets where id = 'submissions') is not null
              then 'PASS' else 'FAIL' end
  union all
  select 6, 'submissions bucket now has a size limit',
         case when (select file_size_limit from storage.buckets where id = 'submissions') is not null
              then 'PASS' else 'FAIL' end
  union all
  select 7, 'every app bucket has a size limit',
         case when (select count(*) from storage.buckets
                    where id in ('submissions','notes-files','digital-ids','attachments','circulars',
                                 'seating-plans','admit-cards','profile-photos','fees','syllabus')
                      and file_size_limit is null) = 0
              then 'PASS' else 'FAIL' end
  union all
  select 8, 'orphan report function exists',
         case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                           where n.nspname='public' and p.proname='storage_orphan_report')
              then 'PASS' else 'FAIL' end
) t order by n;

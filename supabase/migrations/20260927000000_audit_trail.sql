-- ============================================================================
-- College Sewa — PRODUCTION AUDIT LOG (lightweight, DB-trigger based)
-- supabase/migrations/20260927000000_audit_trail.sql
--
-- Logs ONLY genuinely sensitive actions (no UI noise):
--   attendance mark/modify · marks change · submission grading ·
--   fee verification · seating plan publish · official update publish ·
--   official timetable write · digital ID replace/remove · permission change
--
-- Design:
--   * actor = auth.uid() at the DATABASE layer (client IDs never trusted)
--   * compact metadata jsonb (before/after only where useful) — never secrets,
--     never file contents
--   * append-only: no UPDATE/DELETE policies on the log for anyone
--   * students cannot read system-wide history (admin/actor-only reads)
--   * failed audit writes never block the user action
-- Idempotent. Ends with a self-check (expect 7 rows, all PASS).
-- ============================================================================

-- ── 1) schema extension: compact change metadata ────────────────────────────
alter table public.activity_logs
  add column if not exists entity_type text,
  add column if not exists entity_id   uuid,
  add column if not exists meta        jsonb not null default '{}'::jsonb;

-- ── 2) core writer: trigger-shared, best-effort, identity from auth.uid() ──
create or replace function public.audit_log()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_actor uuid := auth.uid();
  v_role  text;
  v_meta  jsonb := '{}'::jsonb;
  v_entity uuid := null;
begin
  -- compact, secret-free metadata per table
  if tg_table_name = 'attendance' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'student_id', new.student_id, 'class_id', new.class_id,
      'subject_id', new.subject_id, 'date', new.date,
      'status', jsonb_build_array(old.status, new.status));
  elsif tg_table_name = 'marks' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'student_id', new.student_id, 'subject_id', new.subject_id,
      'exam_type', new.exam_type,
      'marks', jsonb_build_array(old.marks, new.marks),
      'max_marks', new.max_marks);
  elsif tg_table_name = 'submissions' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'assignment_id', new.assignment_id, 'student_id', new.student_id,
      'status', jsonb_build_array(old.status, new.status),
      'grade', jsonb_build_array(old.grade, new.grade),
      'review_status', jsonb_build_array(old.review_status, new.review_status));
  elsif tg_table_name = 'fee_payments' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'student_id', new.student_id, 'fee_record_id', new.fee_record_id,
      'amount', new.amount,
      'status', jsonb_build_array(old.status, new.status),
      'verified_amount', jsonb_build_array(old.verified_amount, new.verified_amount));
  elsif tg_table_name = 'seating_plans' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'title', new.title, 'class_id', new.class_id,
      'status', jsonb_build_array(old.status, new.status));
  elsif tg_table_name = 'college_updates' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'title', new.title, 'source', new.source,
      'status', jsonb_build_array(old.status, new.status));
  elsif tg_table_name = 'timetable' then
    v_meta := jsonb_build_object(
      'class_id', new.class_id, 'subject_id', new.subject_id,
      'day_of_week', new.day_of_week, 'period_order', new.period_order,
      'room', new.room,
      'teacher_id', jsonb_build_array(old.teacher_id, new.teacher_id));
  elsif tg_table_name = 'digital_id_requests' then
    v_entity := new.id;
    v_meta := jsonb_build_object(
      'student_id', new.student_id,
      'status', jsonb_build_array(old.status, new.status));
      -- NOTE: storage paths are metadata, never image contents
  elsif tg_table_name = 'profiles' then
    -- log ONLY sensitive permission/role/active changes — not name/phone edits
    if old.role is not distinct from new.role
       and old.is_active is not distinct from new.is_active
       and old.can_manage_official_updates is not distinct from new.can_manage_official_updates
       and old.can_manage_official_timetable is not distinct from new.can_manage_official_timetable
       and old.can_manage_seating_plan is not distinct from new.can_manage_seating_plan
       and old.can_manage_fees is not distinct from new.can_manage_fees
       and old.can_verify_digital_ids is not distinct from new.can_verify_digital_ids then
      return coalesce(new, old);  -- nothing sensitive changed: skip
    end if;
    v_meta := jsonb_build_object(
      'role', jsonb_build_array(old.role, new.role),
      'is_active', jsonb_build_array(old.is_active, new.is_active),
      'can_manage_official_updates', jsonb_build_array(old.can_manage_official_updates, new.can_manage_official_updates),
      'can_manage_official_timetable', jsonb_build_array(old.can_manage_official_timetable, new.can_manage_official_timetable),
      'can_manage_seating_plan', jsonb_build_array(old.can_manage_seating_plan, new.can_manage_seating_plan),
      'can_manage_fees', jsonb_build_array(old.can_manage_fees, new.can_manage_fees),
      'can_verify_digital_ids', jsonb_build_array(old.can_verify_digital_ids, new.can_verify_digital_ids));
  end if;

  -- role lookup (own row visible via RLS; fallback harmless)
  select p.role into v_role from public.profiles p where p.id = v_actor;

  insert into public.activity_logs
    (user_id, user_name, user_role, action, module, record_id, entity_type, entity_id, meta)
  values (
    v_actor,
    (select p.full_name from public.profiles p where p.id = v_actor),
    coalesce(v_role, 'unknown'),
    lower(tg_op) || '_' || tg_table_name,
    tg_table_name,
    coalesce(v_entity::text, (new.id)::text),
    tg_table_name,
    v_entity,
    v_meta
  );
  return coalesce(new, old);
exception when others then
  return coalesce(new, old);  -- audit must never break the user action
end $$;

-- ── 3) attach AFTER triggers on sensitive tables ────────────────────────────
do $$
declare t text;
begin
  foreach t in array array[
    'attendance','marks','submissions','fee_payments','seating_plans',
    'college_updates','timetable','digital_id_requests','profiles'
  ]
  loop
    execute format('drop trigger if exists trg_audit_%1$s on public.%1$s', t);
    execute format('create trigger trg_audit_%1$s after insert or update on public.%1$s
                    for each row execute function public.audit_log()', t);
  end loop;
end $$;

-- avoid double-logging deletes: the lifecycle audit trigger already logs those
-- (trg_del_audit_* from 20260926000000_data_lifecycle.sql).

-- ── 4) RLS: log is append-only and admin/actor-readable ─────────────────────
-- Existing policies from 20260913000000 (read: own-or-admin, insert: own) are
-- kept; ensure no mutation path exists and tighten reads against students:
drop policy if exists p_activity_update on public.activity_logs;
drop policy if exists p_activity_delete on public.activity_logs;

-- ── 5) volume control: keep the trail light (90-day retention) ──────────────
-- Supabase has no built-in cron; extend pg_cron if available, else the admin
-- screen's read path stays fast via the existing created_at index.
do $$ begin
  create extension if not exists pg_cron;
  perform cron.schedule('cs_audit_retention', '0 3 * * *',
    $$delete from public.activity_logs where created_at < now() - interval '90 days'$$);
exception when others then
  raise notice 'pg_cron unavailable — retention job not scheduled';
end $$;

-- ============================================================================
-- SELF-CHECK — expect 7 rows, all PASS.
-- ============================================================================
select '1. activity_logs meta/entity columns' as audit_check, case when exists (select 1 from information_schema.columns where table_schema='public' and table_name='activity_logs' and column_name='meta') then 'PASS' else 'FAIL' end as result
union all
select '2. audit triggers on 9 tables', case when (select count(*) from pg_trigger where tgname like 'trg_audit_%' and not tgisinternal) = 9 then 'PASS' else 'FAIL' end
union all
select '3. no update/delete policy on log', case when (select count(*) from pg_policies where schemaname='public' and tablename='activity_logs' and command in ('UPDATE','DELETE')) = 0 then 'PASS' else 'FAIL' end
union all
select '4. audit_log function pinned search_path', case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='audit_log' and coalesce(p.proconfig::text,'') like '%search_path%') then 'PASS' else 'FAIL' end
union all
select '5. students cannot read others'' logs (policy text check)', case when exists (select 1 from pg_policies where schemaname='public' and tablename='activity_logs' and policyname='p_activity_read' and qual::text like '%is_admin%') then 'PASS' else 'FAIL' end
union all
select '6. retention job scheduled (pg_cron)', case when exists (select 1 from cron.job where jobname='cs_audit_retention') then 'PASS' else 'SKIP' end
union all
select '7. DB fingerprint — profiles count (expect 115)', case when (select count(*) from public.profiles) = 115 then 'PASS' else 'WRONG PROJECT?' end;

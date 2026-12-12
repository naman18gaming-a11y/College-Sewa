-- ============================================================================
-- College Sewa — FEES + NEFT VERIFICATION MODULE
--   Student submits NEFT proof → authorized staff (can_manage_fees) verifies
--   → official receipt uploaded → fee_records status kept consistent
--   SERVER-SIDE via verify_fee_payment() (never trusted to the client).
-- Idempotent. Run in Supabase SQL Editor (also appended to RUN_ALL_PENDING.sql).
-- ============================================================================

-- ── 1) Permission: can_manage_fees (mirrors can_manage_seating_plan) ───────
-- Grant with:  update public.profiles set can_manage_fees = true where id = '<uuid>';
alter table public.profiles
  add column if not exists can_manage_fees boolean not null default false;

create or replace function public.can_manage_fees()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin()
      or coalesce((select p.can_manage_fees
                   from public.profiles p
                   where p.id = auth.uid()), false);
$$;

-- ── 2) Evolve fee_payments (existing clean-reset table) ────────────────────
-- receipt_url keeps storing the student's NEFT-PROOF storage path (legacy
-- column name reused — documented in FeeService). The OFFICIAL college
-- receipt gets its own columns below.
alter table public.fee_payments
  add column if not exists bank_name text,
  add column if not exists remarks text,
  add column if not exists proof_name text,
  add column if not exists proof_size bigint,
  add column if not exists correction_reason text,
  add column if not exists revision integer not null default 1,
  add column if not exists verified_amount numeric(12,2),
  add column if not exists verified_at timestamptz,
  add column if not exists official_receipt_path text,
  add column if not exists official_receipt_name text,
  add column if not exists official_receipt_uploaded_at timestamptz,
  add column if not exists official_receipt_uploaded_by uuid references public.profiles(id) on delete set null,
  add column if not exists updated_at timestamptz not null default now();

-- Widen the status state machine. Legacy 'pending' → 'submitted'.
alter table public.fee_payments drop constraint if exists fee_payments_status_check;
update public.fee_payments set status = 'submitted' where status = 'pending';
alter table public.fee_payments
  add constraint fee_payments_status_check
  check (status in ('submitted','under_verification','correction_required','verified','rejected'));

create index if not exists idx_fee_pay_status on public.fee_payments(status);
create index if not exists idx_fee_pay_record on public.fee_payments(fee_record_id);

-- Duplicate-UTR guard (DB-level). Wrapped so dirty legacy data can never
-- fail the migration — it just skips the index and reports via NOTICE.
do $$
begin
  begin
    create unique index if not exists uq_fee_payments_utr
      on public.fee_payments (lower(btrim(transaction_id)))
      where coalesce(btrim(transaction_id), '') <> '';
  exception when others then
    raise notice 'uq_fee_payments_utr skipped: % (dedupe existing UTRs first)', sqlerrm;
  end;
end $$;

-- ── 3) fee_records: publish metadata + manager-facing columns ──────────────
alter table public.fee_records
  add column if not exists academic_session text,
  add column if not exists published_by uuid references public.profiles(id) on delete set null;

-- ── 4) RLS — fees are FINANCIAL data: strictly scoped ──────────────────────
alter table public.fee_records enable row level security;
alter table public.fee_payments enable row level security;

-- Students read ONLY their own records; fee managers read all.
drop policy if exists "p_fee_read_own" on public.fee_records;
create policy p_fee_read_own on public.fee_records
  for select to authenticated
  using (student_id = auth.uid() or public.can_manage_fees());

-- ONLY authorized fee managers may publish/modify fee records.
drop policy if exists "p_fee_admin" on public.fee_records;
create policy p_fee_admin on public.fee_records
  for all to authenticated
  using (public.can_manage_fees()) with check (public.can_manage_fees());

drop policy if exists "p_feepay_read_own" on public.fee_payments;
create policy p_feepay_read_own on public.fee_payments
  for select to authenticated
  using (student_id = auth.uid() or public.can_manage_fees());

-- Student inserts own NEFT submission — and can NEVER self-verify.
drop policy if exists "p_feepay_insert_own" on public.fee_payments;
create policy p_feepay_insert_own on public.fee_payments
  for insert to authenticated
  with check (student_id = auth.uid() and status = 'submitted');

-- Student may edit own row ONLY while it is awaiting verification
-- (correction flow); status cannot be flipped to verified/rejected here.
drop policy if exists "p_feepay_update_own" on public.fee_payments;
create policy p_feepay_update_own on public.fee_payments
  for update to authenticated
  using (student_id = auth.uid() and status in ('submitted','correction_required'))
  with check (student_id = auth.uid() and status in ('submitted','correction_required'));

-- Manager full control (verification runs through the RPC below).
drop policy if exists "p_feepay_manager" on public.fee_payments;
create policy p_feepay_manager on public.fee_payments
  for all to authenticated
  using (public.can_manage_fees()) with check (public.can_manage_fees());

-- ── 5) Server-side verification + fee-record status recalculation ──────────
-- Keeps fee_records.status consistent with verified payments.
create or replace function public.recalc_fee_record_status(p_fee_record_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_total numeric;
  v_verified numeric;
begin
  select amount into v_total from public.fee_records where id = p_fee_record_id;
  if v_total is null then return; end if;
  select coalesce(sum(coalesce(verified_amount, amount)), 0) into v_verified
    from public.fee_payments
    where fee_record_id = p_fee_record_id and status = 'verified';
  update public.fee_records set
    status = case
      when v_verified <= 0 then 'pending'
      when v_verified >= v_total then 'paid'
      else 'partial' end,
    updated_at = now()
    where id = p_fee_record_id;
end $$;

-- The ONLY way a payment becomes verified/corrected/rejected.
-- Returns the updated row so the client can refresh a single card.
create or replace function public.verify_fee_payment(
  p_payment_id uuid,
  p_action text,                                   -- 'under_verification' | 'verify' | 'request_correction' | 'reject'
  p_correction_reason text default null,
  p_verified_amount numeric default null
) returns json
language plpgsql security definer set search_path = public as $$
declare
  v_manager boolean;
  v_pay public.fee_payments%rowtype;
begin
  select public.can_manage_fees() into v_manager;
  if not v_manager then
    raise exception 'Not authorized for fee management.' using errcode = '42501';
  end if;

  select * into v_pay from public.fee_payments where id = p_payment_id;
  if not found then raise exception 'Payment not found.'; end if;

  if p_action = 'under_verification' then
    if v_pay.status in ('verified') then
      raise exception 'This payment is already verified.';
    end if;
    update public.fee_payments set status = 'under_verification', updated_at = now()
      where id = p_payment_id;

  elsif p_action = 'request_correction' then
    if v_pay.status = 'verified' then
      raise exception 'Verified payments cannot be sent back for correction.';
    end if;
    if coalesce(btrim(p_correction_reason), '') = '' then
      raise exception 'A correction reason is required.';
    end if;
    update public.fee_payments
      set status = 'correction_required',
          correction_reason = btrim(p_correction_reason),
          updated_at = now()
      where id = p_payment_id;
    insert into public.notifications (user_id, title, body, type, related_id)
    values (v_pay.student_id,
            'Correction required — NEFT payment',
            'Fee office: ' || btrim(p_correction_reason),
            'fee', p_payment_id::text);

  elsif p_action = 'verify' then
    if v_pay.status = 'verified' then
      raise exception 'This payment is already verified.';
    end if;
    -- verified_amount comes ONLY from this call (or the row amount) —
    -- never from a client-tampered column value.
    update public.fee_payments
      set status = 'verified',
          verified_amount = coalesce(p_verified_amount, v_pay.amount),
          verified_at = now(),
          verified_by = auth.uid(),
          updated_at = now()
      where id = p_payment_id;
    perform public.recalc_fee_record_status(v_pay.fee_record_id);
    insert into public.notifications (user_id, title, body, type, related_id)
    values (v_pay.student_id,
            'Payment verified ✓',
            'Your NEFT payment of ₹' || to_char(coalesce(p_verified_amount, v_pay.amount), 'FM999999999') || ' has been verified.',
            'fee', p_payment_id::text);

  elsif p_action = 'reject' then
    if v_pay.status = 'verified' then
      raise exception 'Verified payments cannot be rejected. Use correction flow.';
    end if;
    update public.fee_payments
      set status = 'rejected',
          correction_reason = coalesce(btrim(p_correction_reason), correction_reason),
          updated_at = now()
      where id = p_payment_id;
    insert into public.notifications (user_id, title, body, type, related_id)
    values (v_pay.student_id,
            'NEFT payment rejected',
            'Fee office: ' || coalesce(btrim(p_correction_reason), 'The submitted proof could not be accepted.'),
            'fee', p_payment_id::text);

  else
    raise exception 'Unknown action "%".', p_action;
  end if;

  return to_jsonb((select * from public.fee_payments where id = p_payment_id))::json;
end $$;

-- ── 6) Storage: private 'fees' bucket ──────────────────────────────────────
-- Path scheme: fees/{student_uid}/{payment-scoped file}
-- Students read/write ONLY their own folder; fee managers have full access.
insert into storage.buckets (id, name, public)
values ('fees', 'fees', false)
on conflict (id) do nothing;

drop policy if exists "fees read" on storage.objects;
create policy "fees read" on storage.objects
  for select to authenticated
  using (bucket_id = 'fees'
         and ((storage.foldername(name))[1] = auth.uid()::text
              or public.can_manage_fees()));

drop policy if exists "fees upload" on storage.objects;
create policy "fees upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'fees'
         and ((storage.foldername(name))[1] = auth.uid()::text
              or public.can_manage_fees()));

drop policy if exists "fees update" on storage.objects;
create policy "fees update" on storage.objects
  for update to authenticated
  using (bucket_id = 'fees'
         and ((storage.foldername(name))[1] = auth.uid()::text
              or public.can_manage_fees()));

drop policy if exists "fees delete" on storage.objects;
create policy "fees delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'fees' and public.can_manage_fees());

-- ── Done. Grant a staff account:
--    update public.profiles set can_manage_fees = true where id = '<uuid>';
-- ============================================================================

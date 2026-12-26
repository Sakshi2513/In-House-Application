-- Office money held by a supervisor (float), and paying outsourced labour from it.
-- The app only keeps the record; the money itself is handed over outside it.

grant select on float_accounts, float_limits, float_requests, float_transactions, outsourced_payments, outsourced_payment_days to authenticated;
create policy read_accounts on float_accounts for select to authenticated
  using (supervisor_id = private.me() or private.my_role() in ('admin', 'accounts'));
-- the rest follow the account
create policy read_limits on float_limits for select to authenticated using (exists (select 1 from float_accounts a where a.id = float_account_id));
create policy read_requests on float_requests for select to authenticated using (exists (select 1 from float_accounts a where a.id = float_account_id));
create policy read_money on float_transactions for select to authenticated using (exists (select 1 from float_accounts a where a.id = float_account_id));
create policy read_payments on outsourced_payments for select to authenticated
  using (private.my_role() in ('admin', 'accounts') or private.supervises_job(job_id));
create policy read_payment_days on outsourced_payment_days for select to authenticated
  using (exists (select 1 from outsourced_payments p where p.id = payment_id));

-- a supervisor's account is made the first time it is needed
create function private.float_account(p_supervisor uuid) returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  insert into float_accounts(supervisor_id) values (p_supervisor) on conflict (supervisor_id) do nothing;
  select id into v_id from float_accounts where supervisor_id = p_supervisor for update;
  return v_id;
end $$;
create function private.float_balance(p_account uuid) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce((select balance from v_float_balance where float_account_id = p_account), 0)
$$;
-- the caller's account, checked for enough money
create function private.spending_account(p_amount numeric) returns uuid language plpgsql security definer set search_path = public as $$
declare v_account uuid;
begin
  if private.my_role() is distinct from 'supervisor' then perform fail('Only a supervisor holds float'); end if;
  if p_amount is null or p_amount <= 0 then perform fail('Enter the amount'); end if;
  v_account := private.float_account(auth.uid());
  if p_amount > private.float_balance(v_account) then perform fail(format('You hold only ₹ %s', trim_scale(private.float_balance(v_account)))); end if;
  return v_account;
end $$;

-- a supervisor gets their own line, Admin and Accounts get every supervisor
create function float_summary() returns table (supervisor_id uuid, full_name text, balance numeric, limit_amount numeric)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, coalesce(v.balance, 0), v.limit_amount
  from profiles p left join v_float_balance v on v.supervisor_id = p.id
  where p.role = 'supervisor' and p.is_active and (p.id = private.me() or private.my_role() in ('admin', 'accounts'))
  order by p.full_name
$$;

create function set_float_limit(p_supervisor uuid, p_limit numeric) returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
begin
  if private.my_role() is distinct from 'admin' then perform fail('Only Admin sets the limit'); end if;
  if p_limit is null or p_limit < 0 then perform fail('Enter the limit'); end if;
  if not exists (select 1 from profiles where id = p_supervisor and role = 'supervisor') then perform fail('Choose the supervisor'); end if;
  insert into float_limits(float_account_id, limit_amount, applies_from, set_by)
  values (private.float_account(p_supervisor), p_limit, current_date, auth.uid())
  on conflict (float_account_id, applies_from) do update set limit_amount = excluded.limit_amount, set_by = excluded.set_by;
end $$;

create function request_float(p_amount numeric, p_job uuid, p_reason text) returns void language plpgsql security definer set search_path = public as $$
declare v_account uuid;
declare v_limit numeric;
begin
  if private.my_role() is distinct from 'supervisor' then perform fail('Only a supervisor asks for float'); end if;
  if p_amount is null or p_amount <= 0 then perform fail('Enter the amount'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Write why'); end if;
  if p_job is not null and not private.supervises_job(p_job) then perform fail('This is not your job'); end if;
  v_account := private.float_account(auth.uid());
  if exists (select 1 from float_requests where float_account_id = v_account and status = 'pending') then perform fail('A request is already waiting'); end if;
  select limit_amount into v_limit from v_float_balance where float_account_id = v_account;
  if private.float_balance(v_account) + p_amount > v_limit then perform fail(format('That is over your limit of ₹ %s', trim_scale(v_limit))); end if;
  insert into float_requests(float_account_id, job_id, amount, reason) values (v_account, p_job, p_amount, trim(p_reason));
end $$;

create function decide_float_request(p_id uuid, p_approve boolean, p_amount numeric default null) returns void language plpgsql security definer set search_path = public as $$
declare r float_requests;
declare v_amount numeric;
begin
  if private.my_role() is distinct from 'admin' then perform fail('Only Admin approves float'); end if;
  select * into r from float_requests where id = p_id and status = 'pending' for update;
  if r.id is null then perform fail('This is already decided'); end if;
  if p_approve then v_amount := coalesce(p_amount, r.amount); end if;
  if v_amount <= 0 or v_amount > r.amount then perform fail('Check the amount'); end if;
  update float_requests set status = case when p_approve then 'approved' else 'rejected' end::request_status,
    approved_amount = v_amount, decided_by = auth.uid(), decided_at = now() where id = p_id;
end $$;

-- recorded by Admin until the Accounts app is built
create function give_float(p_request uuid, p_pay_mode pay_mode, p_reference text) returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare r float_requests;
begin
  if private.my_role() is null or private.my_role() not in ('admin', 'accounts') then perform fail('Only the office records money given'); end if;
  select * into r from float_requests where id = p_request and status = 'approved' for update;
  if r.id is null or exists (select 1 from float_transactions where float_request_id = p_request and not_received_at is null) then
    perform fail('This money is already given');
  end if;
  if p_pay_mode is null then perform fail('Choose how it was given'); end if;
  insert into float_transactions(float_account_id, kind, amount, float_request_id, job_id, pay_mode, reference_no, entered_by, txn_date)
  values (r.float_account_id, 'given', r.approved_amount, r.id, r.job_id, p_pay_mode, nullif(trim(p_reference), ''), auth.uid(), current_date);
end $$;

-- counted in the balance only after the supervisor says it arrived
create function confirm_float(p_txn uuid, p_received boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  update float_transactions t set received_at = case when p_received then now() end, not_received_at = case when not p_received then now() end
  where t.id = p_txn and t.kind = 'given' and t.received_at is null and t.not_received_at is null
    and exists (select 1 from float_accounts a where a.id = t.float_account_id and a.supervisor_id = private.me());
  if not found then perform fail('Nothing to confirm'); end if;
end $$;

create function spend_float(p_job uuid, p_purpose text, p_amount numeric, p_no_bill_reason text, p_photo jsonb default null)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_account uuid := private.spending_account(p_amount);
declare v_reason text := case when p_photo is null then nullif(trim(p_no_bill_reason), '') end;
begin
  if coalesce(trim(p_purpose), '') = '' then perform fail('Write what for'); end if;
  if p_job is not null and not private.supervises_job(p_job) then perform fail('This is not your job'); end if;
  if p_photo is null and v_reason is null then perform fail('Add the bill photo, or say why there is no bill'); end if;
  insert into float_transactions(float_account_id, kind, amount, scope, job_id, purpose, bill_file_id, no_bill_reason, entered_by, txn_date)
  values (v_account, 'spent', p_amount, case when p_job is null then 'company' else 'job' end::expense_scope, p_job, trim(p_purpose),
    case when p_photo is not null then private.add_site_photo(p_photo) end, v_reason, auth.uid(), current_date);
end $$;

create function return_float(p_amount numeric, p_photo jsonb) returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_account uuid := private.spending_account(p_amount);
begin
  if p_photo is null then perform fail('Add a photo of the handover'); end if;
  insert into float_transactions(float_account_id, kind, amount, proof_file_id, entered_by, txn_date)
  values (v_account, 'returned', p_amount, private.add_site_photo(p_photo), auth.uid(), current_date);
end $$;

-- a purchase the supervisor paid for comes out of their float when it is approved
create function t_purchase_float() returns trigger language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_supervisor uuid;
begin
  select case when role = 'supervisor' then id else supervisor_id end into v_supervisor from profiles where id = new.user_id;
  if v_supervisor is not null then
    insert into float_transactions(float_account_id, kind, amount, scope, job_id, purpose, bill_file_id, no_bill_reason, entered_by, txn_date)
    select private.float_account(v_supervisor), 'spent', new.approved_amount, 'job', v.job_id, new.item_name, new.bill_file_id, new.no_bill_reason, auth.uid(), current_date
    from site_visits v where v.id = new.site_visit_id
    returning id into new.float_transaction_id;
  end if;
  return new;
end $$;
create trigger from_float before update of status on purchases for each row
  when (new.status = 'approved' and old.status <> 'approved' and new.paid_from = 'supervisor_float') execute function t_purchase_float();

-- outsourced days of my jobs that are not paid yet
create function unpaid_labour() returns table (id uuid, job_id uuid, job_code text, person_id uuid, full_name text, work_date date, mark attendance_mark, hours numeric, wage_amount numeric, work_done text)
language sql stable security definer set search_path = public as $$
  select a.id, a.job_id, j.job_code, p.id, p.full_name, a.work_date, a.mark, a.hours, a.wage_amount, a.work_done
  from outsourced_attendance a join jobs j on j.id = a.job_id join outsourced_people p on p.id = a.person_id
  where private.my_role() = 'supervisor' and private.acts_as(j.supervisor_id) and a.wage_amount > 0
    and not exists (select 1 from outsourced_payment_days d where d.attendance_id = a.id)
  order by j.job_code, p.full_name, a.work_date
$$;

-- the supervisor sets the right wage before paying; the worker can then no longer change that day
create function set_wage(p_day uuid, p_amount numeric) returns void language plpgsql security definer set search_path = public as $$
begin
  if p_amount is null or p_amount < 0 or p_amount > 10000 then perform fail('Enter the wage'); end if;
  update outsourced_attendance a set wage_amount = p_amount, verified_by = auth.uid(), verified_at = now()
  where a.id = p_day and private.supervises_job(a.job_id) and not exists (select 1 from outsourced_payment_days d where d.attendance_id = a.id);
  if not found then perform fail('This day cannot be changed'); end if;
end $$;

-- pays every unpaid day of one person on one job, in cash from the float
create function pay_outsourced(p_job uuid, p_person uuid) returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_days uuid[];
declare v_total numeric;
declare v_account uuid;
declare v_txn uuid;
declare v_payment uuid;
begin
  if not coalesce(private.supervises_job(p_job), false) then perform fail('This is not your job'); end if;
  -- the job is held, so the same days cannot be paid twice at once
  perform 1 from jobs where id = p_job for update;
  select array_agg(id), sum(wage_amount) into v_days, v_total from outsourced_attendance a
  where a.job_id = p_job and a.person_id = p_person and a.wage_amount > 0
    and not exists (select 1 from outsourced_payment_days d where d.attendance_id = a.id);
  if v_days is null then perform fail('Nothing to pay'); end if;
  v_account := private.spending_account(v_total);
  insert into float_transactions(float_account_id, kind, amount, scope, job_id, purpose, no_bill_reason, entered_by, txn_date)
  select v_account, 'spent', v_total, 'job', p_job, 'Wage: ' || full_name, 'Outsourced wage', auth.uid(), current_date
  from outsourced_people where id = p_person returning id into v_txn;
  insert into outsourced_payments(job_id, float_transaction_id, amount, pay_mode, paid_at, paid_by)
  values (p_job, v_txn, v_total, 'cash', now(), auth.uid()) returning id into v_payment;
  insert into outsourced_payment_days(payment_id, attendance_id, amount)
  select v_payment, id, wage_amount from outsourced_attendance where id = any(v_days);
  update outsourced_attendance set verified_by = auth.uid(), verified_at = now() where id = any(v_days) and verified_at is null;
end $$;

-- a wrong payment is taken back in full with a reason; the days can then be paid again
create function undo_payment(p_id uuid, p_reason text) returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare p outsourced_payments;
declare v_txn uuid;
begin
  select * into p from outsourced_payments where id = p_id for update;
  if p.id is null or p.correction_of_id is not null or not coalesce(private.supervises_job(p.job_id), false)
     or exists (select 1 from outsourced_payments where correction_of_id = p_id) then perform fail('This payment cannot be undone'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Give a reason'); end if;
  insert into float_transactions(float_account_id, kind, amount, reverses_id, job_id, purpose, entered_by, txn_date)
  select float_account_id, 'reversal', amount, id, job_id, trim(p_reason), auth.uid(), current_date
  from float_transactions where id = p.float_transaction_id returning id into v_txn;
  insert into outsourced_payments(job_id, float_transaction_id, amount, pay_mode, paid_at, paid_by, correction_of_id, correction_reason)
  values (p.job_id, v_txn, -p.amount, p.pay_mode, now(), auth.uid(), p_id, trim(p_reason));
  delete from outsourced_payment_days where payment_id = p_id;
end $$;

revoke execute on function private.float_account, private.float_balance, private.spending_account from public, anon, authenticated;
revoke execute on function float_summary, set_float_limit, request_float, decide_float_request, give_float, confirm_float, spend_float, return_float, unpaid_labour, set_wage, pay_outsourced, undo_payment from public, anon;
grant execute on function float_summary, set_float_limit, request_float, decide_float_request, give_float, confirm_float, spend_float, return_float, unpaid_labour, set_wage, pay_outsourced, undo_payment to authenticated;

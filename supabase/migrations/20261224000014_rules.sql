-- Rules the database enforces

-- single row checks
alter table profiles add check (weekly_off between 0 and 6);
alter table change_requests add check (status <> 'rejected' or reject_reason is not null);
alter table supervisor_moves add check (old_supervisor_id <> new_supervisor_id);
alter table supervisor_cover add check (to_date >= from_date), add check (cover_id <> supervisor_id);
alter table number_series add check (next_number > 0);
alter table period_locks add check (extract(day from month) = 1);
alter table jobs add check (job_value >= 0), add check (status <> 'finished' or job_value is not null);
alter table job_handovers add check (from_supervisor_id <> to_supervisor_id);
alter table job_extras add check (amount >= 0);
alter table attendance add check (end_at > start_at), add check (hours_worked between 0 and 24);
alter table site_visits add check (not is_far or far_reason is not null);
alter table work_logs add check (quantity >= 0);
alter table day_records add check (portion in (0.5, 1));
alter table leave_requests add check (to_date >= from_date), add check (leave_type in ('leave', 'comp_off'));
alter table stock_movements add check (quantity <> 0);
alter table material_reservations add check (quantity > 0);
alter table material_issues add check (quantity > 0);
alter table material_returns add check (quantity > 0);
alter table purchases add check (amount > 0), add check (bill_file_id is not null or no_bill_reason is not null);
alter table vehicles add check (ownership <> 'own' or owner_user_id is not null);
alter table journeys add check (amount >= 0), add check (toll_amount between 0 and 5000),
  add check (ended_at is null or closed_by is not null or num_nulls(end_device_time, end_location, end_accuracy_m, end_photo_file_id) = 0),
  add check (closed_by is null or close_reason is not null),
  add check (claim_status not in ('approved', 'paid') or (ended_at is not null and (vehicle_type = 'hired' or coalesce(distance_km, 0) > 0)));
alter table fuel_entries add check (litres > 0 and amount > 0);
alter table float_requests add check (amount > 0);
alter table float_transactions add check (amount > 0), add check (scope is distinct from 'job' or job_id is not null),
  add check (kind <> 'spent' or bill_file_id is not null or no_bill_reason is not null);
alter table float_handovers add check (from_account_id <> to_account_id);
alter table office_cash_entries add check (amount > 0);
alter table card_transactions add check (amount > 0);
alter table company_expenses add check (amount > 0);
alter table expense_claims add check (claimant_id is not null or claimant_name is not null), add check (amount > 0);
alter table opening_balances add check (case kind
  when 'float' then float_account_id is not null when 'client' then client_id is not null
  when 'supplier' then supplier_id is not null when 'card' then card_id is not null else true end);
alter table outsourced_people add check (daily_wage > 0);
alter table outsourced_attendance add check (mark <> 'hours' or hours is not null);
alter table outsourced_payments add check (correction_of_id is null or correction_reason is not null);
alter table pay_rates add check (case pay_type when 'monthly' then monthly_salary is not null else daily_rate is not null end);
alter table advances add check (monthly_recovery <= amount);
alter table payroll_lines add check (net_amount >= 0);
alter table payroll_line_items add check (amount >= 0);
alter table invoices add check (total_amount = taxable_amount + cgst_amount + sgst_amount + igst_amount);
alter table client_payments add check (amount > 0), add check (kind <> 'advance' or job_id is not null);
alter table supplier_bills add check (total_amount = taxable_amount + gst_amount);
alter table supplier_bill_items add check (quantity > 0);
alter table supplier_payments add check (amount > 0);
alter table files add check (size_bytes <= 10485760);
alter table approvals add check (num_nonnulls(attendance_id, work_log_id, journey_id, purchase_id, job_request_id, expense_claim_id) = 1),
  add check (decision <> 'sent_back' or reason is not null);
alter table queries add check (num_nonnulls(attendance_id, attendance_edit_id, salary_slip_id) = 1);
-- nobody approves their own request
alter table change_requests add check (decided_by <> user_id);
alter table job_requests add check (decided_by <> worker_id);
alter table leave_requests add check (decided_by <> user_id);
alter table company_expenses add check (approved_by <> entered_by);
alter table supplier_bills add check (approved_by <> entered_by);
alter table money_rules add check (decided_by <> proposed_by);
alter table advances add check (approved_by <> entered_by and approved_by <> user_id);
alter table payroll_runs add check (approved_by <> run_by);
-- only one at a time
create unique index on bank_accounts (user_id) where is_primary;
create unique index on money_rules (kind, applies_from) where status = 'approved';
create unique index on job_assignments (job_id, worker_id) where removed_at is null;
create unique index on tool_loans (tool_id) where status = 'with_worker';
create unique index on salary_payments (payroll_line_id) where status <> 'failed';

-- rules that look at other rows
create function fail(msg text) returns void language plpgsql as $$ begin raise exception '%', msg using errcode = 'check_violation'; end $$;

create function t_day_share() returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform 1 from attendance where id = new.attendance_id for no key update;
  if (select coalesce(sum(case day_share when 'full' then 1 when 'half' then 0.5 when 'quarter' then 0.25 else 0 end), 0) from site_visits where attendance_id = new.attendance_id) > 1
  then perform fail('day shares pass one day'); end if;
  return null;
end $$;
create trigger day_share after insert or update on site_visits for each row execute function t_day_share();

create function t_stock() returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform 1 from items where id = new.item_id for no key update;
  if (select sum(quantity) from stock_movements where item_id = new.item_id) < 0 then perform fail('stock below zero'); end if;
  return null;
end $$;
create trigger stock after insert or update on stock_movements for each row execute function t_stock();

create function t_returns() returns trigger language plpgsql security definer set search_path = public as $$
declare issued numeric;
begin
  select quantity into issued from material_issues where id = new.material_issue_id for no key update;
  if (select sum(quantity) from material_returns where material_issue_id = new.material_issue_id) > issued then perform fail('returned more than issued'); end if;
  return null;
end $$;
create trigger returns_cap after insert or update on material_returns for each row execute function t_returns();

create function t_odometer() returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform 1 from vehicles where id = new.vehicle_id for no key update;
  if exists (select 1 from fuel_entries where vehicle_id = new.vehicle_id and id <> new.id and
     ((entry_date <= new.entry_date and odometer_km > new.odometer_km) or (entry_date > new.entry_date and odometer_km < new.odometer_km)))
  then perform fail('odometer goes back'); end if;
  return new;
end $$;
create trigger odometer before insert or update on fuel_entries for each row execute function t_odometer();

create function t_supplier_pay() returns trigger language plpgsql security definer set search_path = public as $$
declare total numeric; st bill_status;
begin
  if new.supplier_bill_id is null then
    perform 1 from suppliers where id = new.supplier_id for no key update;
    if (select coalesce(sum(amount), 0) from supplier_payments where supplier_id = new.supplier_id and supplier_bill_id is null and status = 'paid')
       > (select coalesce(sum(amount), 0) from opening_balances where supplier_id = new.supplier_id) then perform fail('paid more than the opening dues'); end if;
    return null;
  end if;
  select total_amount, status into total, st from supplier_bills where id = new.supplier_bill_id and supplier_id = new.supplier_id for no key update;
  if not found then perform fail('bill belongs to another supplier'); end if;
  if st in ('pending', 'sent_back') then perform fail('bill is not approved'); end if;
  if (select coalesce(sum(amount), 0) from supplier_payments where supplier_bill_id = new.supplier_bill_id and status = 'paid') > total then perform fail('paid more than the bill'); end if;
  return null;
end $$;
create trigger supplier_pay after insert or update on supplier_payments for each row execute function t_supplier_pay();

create function t_alloc() returns trigger language plpgsql security definer set search_path = public as $$
declare pay numeric; inv numeric;
begin
  select amount + tds_amount into pay from client_payments where id = new.payment_id for no key update;
  select total_amount - coalesce((select sum(amount) from credit_notes where invoice_id = i.id), 0) into inv from invoices i where id = new.invoice_id for no key update;
  if (select sum(amount) from payment_allocations where payment_id = new.payment_id) > pay then perform fail('more than the payment'); end if;
  if (select sum(amount) from payment_allocations where invoice_id = new.invoice_id) > inv then perform fail('more than the invoice balance'); end if;
  return null;
end $$;
create trigger alloc after insert or update on payment_allocations for each row execute function t_alloc();

create function t_tally() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from period_locks where month = date_trunc('month', new.month)) then perform fail('month is not locked'); end if;
  return new;
end $$;
create trigger tally before insert on tally_exports for each row execute function t_tally();

-- an issued invoice keeps its figures; it can only be cancelled
create function t_invoice() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.status = 'draft' then return coalesce(new, old); end if;
  if tg_op = 'DELETE' then perform fail('issued invoice cannot be deleted'); end if;
  if to_jsonb(new) - '{status,cancelled_by,cancel_reason,pdf_file_id,updated_at}'::text[] <> to_jsonb(old) - '{status,cancelled_by,cancel_reason,pdf_file_id,updated_at}'::text[]
  then perform fail('issued invoice cannot be edited'); end if;
  return new;
end $$;
create trigger invoice_frozen before update or delete on invoices for each row execute function t_invoice();

-- add-only history and ledgers; the columns named as arguments may be filled in once
create function t_add_only() returns trigger language plpgsql security definer set search_path = public as $$
declare k text; may text[] := coalesce(tg_argv, '{}');
begin
  if tg_op in ('DELETE', 'TRUNCATE') then perform fail(tg_table_name || ' is add-only'); end if;
  if to_jsonb(new) - may <> to_jsonb(old) - may then perform fail(tg_table_name || ' is add-only'); end if;
  foreach k in array may loop
    if to_jsonb(old) ->> k is not null and to_jsonb(old) ->> k is distinct from to_jsonb(new) ->> k then perform fail(tg_table_name || '.' || k || ' is already set'); end if;
  end loop;
  return new;
end $$;
create trigger add_only before update or delete on float_transactions for each row execute function t_add_only('received_at', 'not_received_at');
create trigger add_only before update or delete on office_cash_entries for each row execute function t_add_only();
create trigger add_only before update or delete on card_transactions for each row execute function t_add_only();
create trigger add_only before update or delete on audit_log for each row execute function t_add_only();
create trigger add_only before update or delete on approvals for each row execute function t_add_only();
create trigger add_only before update or delete on attendance_edits for each row execute function t_add_only();
create trigger add_only before update or delete on job_status_events for each row execute function t_add_only();
do $$
declare t text;
begin
  foreach t in array array['float_transactions', 'office_cash_entries', 'card_transactions', 'audit_log', 'approvals', 'attendance_edits', 'job_status_events', 'journeys']
  loop execute format('create trigger no_truncate before truncate on %I for each statement execute function t_add_only()', t); end loop;
end $$;

-- approved figures stay as approved; the columns named second may still move
create function t_frozen() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if to_jsonb(old) ->> 'status' = any (tg_argv[0]::text[]) then return coalesce(new, old); end if;
  if tg_op = 'DELETE' then perform fail(tg_table_name || ': approved record cannot be deleted'); end if;
  if to_jsonb(new) - tg_argv[1]::text[] <> to_jsonb(old) - tg_argv[1]::text[] then perform fail(tg_table_name || ': approved record cannot be edited'); end if;
  return new;
end $$;
create trigger frozen before update or delete on supplier_bills for each row execute function t_frozen('{pending,sent_back}', '{status,delivery_note_file_id,updated_at}');
create trigger frozen before update or delete on company_expenses for each row execute function t_frozen('{pending,sent_back}', '{status,updated_at}');
create trigger frozen before update or delete on purchases for each row execute function t_frozen('{pending,sent_back}', '{status,duplicate_of_id,updated_at}');
create trigger frozen before update or delete on advances for each row execute function t_frozen('{pending}', '{status,updated_at}');
create trigger frozen before update or delete on expense_claims for each row execute function t_frozen('{submitted,rejected}', '{status,payroll_line_id,paid_on,pay_mode,updated_at}');

-- lines follow their parent: once it is issued or approved they cannot change
create function t_lines() returns trigger language plpgsql security definer set search_path = public as $$
declare id text; st text;
begin
  foreach id in array array[case when tg_op <> 'INSERT' then to_jsonb(old) ->> tg_argv[1] end, case when tg_op <> 'DELETE' then to_jsonb(new) ->> tg_argv[1] end] loop
    if id is null then continue; end if;
    execute tg_argv[0] into st using id::uuid;
    if not st = any (tg_argv[2]::text[]) then perform fail(tg_table_name || ' is closed for changes'); end if;
  end loop;
  return coalesce(new, old);
end $$;
create trigger lines before insert or update or delete on invoice_items for each row execute function t_lines(
  'select status::text from invoices where id = $1 for no key update', 'invoice_id', '{draft}');
create trigger lines before insert or update or delete on supplier_bill_items for each row execute function t_lines(
  'select status::text from supplier_bills where id = $1 for no key update', 'supplier_bill_id', '{pending,sent_back}');
create trigger lines before insert or update or delete on payroll_lines for each row execute function t_lines(
  'select status::text from payroll_runs where id = $1 for no key update', 'payroll_run_id', '{draft,sent_back}');
create trigger lines before insert or update or delete on payroll_line_items for each row execute function t_lines(
  'select r.status::text from payroll_lines l join payroll_runs r on r.id = l.payroll_run_id where l.id = $1 for no key update of r', 'payroll_line_id', '{draft,sent_back}');

-- a journey is never deleted; after it ends only the decision, a missing distance and payment can be filled in
create function t_journey() returns trigger language plpgsql security definer set search_path = public as $$
declare may text[] := '{claim_status,reject_reason,approved_amount,payroll_line_id,updated_at}';
begin
  if tg_op = 'DELETE' then perform fail('journeys cannot be deleted'); end if;
  if old.ended_at is null then return new; end if;
  if old.claim_status = 'paid' then perform fail('paid journeys cannot be changed'); end if;
  if old.claim_status = 'submitted' then may := may || '{toll_amount}'::text[]; end if;
  if old.distance_km is null then may := may || '{distance_km,distance_error,distance_filled_by,amount}'::text[]; end if;
  if to_jsonb(new) - may <> to_jsonb(old) - may then perform fail('a finished journey cannot be changed'); end if;
  return new;
end $$;
create trigger guard before update or delete on journeys for each row execute function t_journey();

-- reasons to look closely at a journey before approving it
create function journey_flags(j journeys) returns text[] language sql stable set search_path = public, extensions as $$
  with previous as (
    select p.ended_at, p.end_location from journeys p
    where p.user_id = j.user_id and p.id <> j.id and p.end_location is not null and p.ended_at <= j.started_at
    order by p.ended_at desc limit 1
  )
  select array_remove(array[
    case when greatest(j.start_accuracy_m, coalesce(j.end_accuracy_m, 0)) > 100 then 'weak_gps' end,
    case when abs(extract(epoch from j.started_at - j.start_device_time)) > 600
           or abs(extract(epoch from j.ended_at - j.end_device_time)) > 600 then 'late_or_wrong_clock' end,
    case when j.ended_at is not null and j.distance_km < 0.2 then 'almost_no_movement' end,
    case when j.distance_km > 1 and j.distance_km / greatest(extract(epoch from j.ended_at - j.started_at) / 3600, 0.001) > 80 then 'too_fast' end,
    case when exists (select 1 from previous p where st_distance(p.end_location, j.start_location) > 1000
           and st_distance(p.end_location, j.start_location) / 1000 / greatest(extract(epoch from j.started_at - p.ended_at) / 3600, 0.001) > 80)
         then 'location_jump' end,
    case when j.ended_at is null and now() - j.started_at > interval '12 hours' then 'left_open' end,
    case when extract(hour from j.started_at at time zone 'Asia/Kolkata') not between 6 and 21 then 'night_start' end
  ], null)
$$;

-- a locked month: no new rows, no deletes, no change to dates or amounts (status and payment marks may move)
create function t_lock() returns trigger language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare c text := tg_argv[0]; d date; k text;
begin
  if tg_op <> 'INSERT' then
    d := (to_jsonb(old) ->> c)::date;
    if exists (select 1 from period_locks where month = date_trunc('month', d)) then
      if tg_op = 'DELETE' then perform fail('month is locked'); end if;
      for k in select unnest(array[c, 'amount', 'approved_amount', 'taxable_amount', 'gst_amount', 'total_amount', 'hours_worked', 'overtime_hours', 'quantity',
        'rate', 'tds_amount', 'fare_amount', 'toll_amount', 'litres', 'cost', 'monthly_recovery']) loop
        if to_jsonb(old) ->> k is distinct from to_jsonb(new) ->> k then perform fail('month is locked'); end if;
      end loop;
    end if;
  end if;
  if tg_op <> 'DELETE' then
    d := (to_jsonb(new) ->> c)::date;
    if (tg_op = 'INSERT' or d is distinct from (to_jsonb(old) ->> c)::date) and exists (select 1 from period_locks where month = date_trunc('month', d)) then perform fail('month is locked'); end if;
  end if;
  return coalesce(new, old);
end $$;
do $$
declare r record;
begin
  for r in select * from (values ('attendance', 'work_date'), ('day_records', 'work_date'), ('outsourced_attendance', 'work_date'), ('journeys', 'journey_date'),
    ('float_transactions', 'txn_date'), ('card_transactions', 'txn_date'), ('office_cash_entries', 'entry_date'), ('company_expenses', 'paid_on'),
    ('expense_claims', 'expense_date'), ('fuel_entries', 'entry_date'), ('vehicle_services', 'service_date'), ('invoices', 'invoice_date'),
    ('client_payments', 'received_on'), ('credit_notes', 'note_date'), ('supplier_bills', 'bill_date'), ('supplier_payments', 'paid_on'), ('stock_movements', 'moved_at'),
    ('purchases', 'created_at'), ('outsourced_payments', 'paid_at'), ('salary_payments', 'paid_on'), ('advances', 'given_on')) v(t, c)
  loop execute format('create trigger month_lock before insert or update or delete on %I for each row execute function t_lock(%L)', r.t, r.c); end loop;
end $$;

-- status moves only along allowed steps
create function t_steps() returns trigger language plpgsql security definer set search_path = public as $$
declare c text := tg_argv[0]; a text; b text;
begin
  a := to_jsonb(old) ->> c; b := to_jsonb(new) ->> c;
  if a is distinct from b and not (a || '>' || b = any (tg_argv[1:])) then perform fail(tg_table_name || ': ' || a || ' cannot become ' || b); end if;
  return new;
end $$;
create trigger steps before update on float_requests for each row execute function t_steps('status', 'pending>approved', 'pending>rejected');
create trigger steps before update on leave_requests for each row execute function t_steps('status', 'pending>approved', 'pending>rejected');
create trigger steps before update on expense_claims for each row execute function t_steps('status', 'submitted>approved', 'submitted>rejected', 'approved>paid', 'rejected>submitted');
create trigger steps before update on payroll_runs for each row execute function t_steps('status', 'draft>waiting_approval', 'waiting_approval>sent_back', 'sent_back>waiting_approval', 'waiting_approval>approved', 'approved>paid', 'paid>closed');

create trigger steps before update on invoices for each row execute function t_steps('status', 'draft>issued', 'draft>cancelled', 'issued>cancelled');
create trigger steps before update on supplier_bills for each row execute function t_steps('status', 'pending>approved', 'pending>sent_back', 'sent_back>pending',
  'approved>part_paid', 'approved>paid', 'part_paid>paid', 'part_paid>approved', 'paid>part_paid', 'paid>approved');
create trigger steps before update on company_expenses for each row execute function t_steps('status', 'pending>approved', 'pending>sent_back', 'sent_back>pending');
create trigger steps before update on purchases for each row execute function t_steps('status', 'pending>approved', 'pending>sent_back', 'sent_back>pending');
create trigger steps before update on advances for each row execute function t_steps('status', 'pending>approved', 'pending>rejected', 'approved>open', 'open>closed');
create trigger steps before update on journeys for each row execute function t_steps('claim_status', 'submitted>approved', 'submitted>rejected', 'approved>rejected', 'rejected>approved', 'approved>paid');

-- nobody approves their own record, also through the approvals table
create function t_no_self() returns trigger language plpgsql security definer set search_path = public as $$
declare owner uuid;
begin
  owner := coalesce(
    (select user_id from attendance where id = new.attendance_id),
    (select v.user_id from work_logs w join site_visits v on v.id = w.site_visit_id where w.id = new.work_log_id),
    (select user_id from journeys where id = new.journey_id),
    (select user_id from purchases where id = new.purchase_id),
    (select worker_id from job_requests where id = new.job_request_id),
    (select claimant_id from expense_claims where id = new.expense_claim_id));
  if owner = new.decided_by then perform fail('nobody approves their own record'); end if;
  return new;
end $$;
create trigger no_self before insert on approvals for each row execute function t_no_self();
create function t_no_self_float() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.decided_by = (select supervisor_id from float_accounts where id = new.float_account_id) then perform fail('nobody approves their own record'); end if;
  return new;
end $$;
create trigger no_self before insert or update on float_requests for each row execute function t_no_self_float();

-- audit trail on money, attendance, pay and settings
create function t_audit() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into audit_log(actor_id, table_name, row_id, action, old_data, new_data)
  values (auth.uid(), tg_table_name, coalesce(new.id, old.id), tg_op, case when tg_op <> 'INSERT' then to_jsonb(old) end, case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return null;
end $$;
do $$
declare t text;
begin
  foreach t in array array['attendance', 'pay_rates', 'app_settings', 'money_rules', 'float_transactions', 'float_requests', 'office_cash_entries', 'card_transactions', 'company_expenses',
    'expense_claims', 'advances', 'payroll_runs', 'payroll_lines', 'salary_payments', 'invoices', 'client_payments', 'supplier_bills', 'supplier_payments', 'bank_accounts',
    'profiles', 'journeys', 'purchases', 'outsourced_payments', 'payment_allocations', 'credit_notes', 'opening_balances', 'float_limits', 'float_handovers', 'advance_recoveries', 'payroll_line_items', 'period_locks']
  loop execute format('create trigger audit after insert or update or delete on %I for each row execute function t_audit()', t); end loop;
end $$;

-- updated_at keeps itself
create function t_touch() returns trigger language plpgsql as $$ begin new.updated_at := now(); return new; end $$;
do $$
declare t text;
begin
  for t in select c.table_name from information_schema.columns c join pg_tables p on p.schemaname = c.table_schema and p.tablename = c.table_name
    where c.table_schema = 'public' and c.column_name = 'updated_at'
  loop execute format('create trigger touch before update on %I for each row execute function t_touch()', t); end loop;
end $$;

-- gapless numbering
create function next_number(p_kind text, p_year text) returns text language plpgsql as $$
declare r text;
begin
  update number_series set next_number = next_number + 1 where kind = p_kind and financial_year = p_year returning prefix || (next_number - 1) into r;
  if r is null then perform fail('no number series'); end if;
  return r;
end $$;


revoke execute on function next_number(text, text) from public, anon, authenticated;

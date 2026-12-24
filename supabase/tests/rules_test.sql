\set ON_ERROR_STOP on
\pset footer off
-- short ids for readability
create function u(n int) returns uuid language sql immutable as $$ select ('00000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$;

-- people: 1 admin, 2 accounts, 3 supervisor, 4 and 5 workers, 6 second supervisor
insert into auth.users select u(n) from generate_series(1, 6) n;
insert into profiles(id, employee_code, full_name, mobile_number, role, joined_on) values
 (u(1), '0001', 'Admin', '9000000001', 'admin', '2024-01-01'), (u(2), '0140', 'Priya', '9000000002', 'accounts', '2024-01-01'),
 (u(3), '0042', 'Anil', '9000000003', 'supervisor', '2024-01-01'), (u(4), '0123', 'Ravi', '9000000004', 'worker', '2024-01-01'),
 (u(5), '0124', 'Suresh', '9000000005', 'worker', '2024-01-01'), (u(6), '0043', 'Sunil', '9000000006', 'supervisor', '2024-01-01');
update profiles set supervisor_id = u(3) where id in (u(4), u(5));
insert into files(id, bucket, path, mime_type, size_bytes, sha256, uploaded_by) values (u(100), 'proofs', 'a.jpg', 'image/jpeg', 1000, 'x', u(3));
insert into pay_rates(user_id, pay_type, monthly_salary, applies_from, set_by) values (u(4), 'monthly', 18200, '2024-01-01', u(1));

-- client, site, job
insert into clients(id, name, phone) values (u(200), 'Mr. Patil', '9800000000');
insert into client_sites(id, client_id, name, address) values (u(201), u(200), 'Patil Villa', 'Hadapsar');
insert into work_types(id, name, default_unit) values (u(202), 'Bathroom tiling', 'sq ft');
insert into jobs(id, job_code, sales_order_no, client_id, site_id, work_type_id, supervisor_id, source, job_value) values (u(203), 'J-104', 'SO-23104', u(200), u(201), u(202), u(3), 'inspection_app', 52500);
insert into job_assignments(job_id, worker_id, assigned_by, assigned_at) values (u(203), u(4), u(3), now());

-- attendance, visit, work
insert into attendance(id, user_id, work_date, status, start_at, end_at, hours_worked) values (u(300), u(4), '2026-12-16', 'ended', '2026-12-16 09:02+05:30', '2026-12-16 18:30+05:30', 9.4);
insert into site_visits(id, attendance_id, job_id, user_id, arrived_at, day_share) values (u(301), u(300), u(203), u(4), '2026-12-16 09:40+05:30', 'full');

-- stock: opening 50 bags at 412, issue 2
insert into items(id, item_code, name, unit) values (u(400), 'GD-001', 'Tile adhesive', 'bag');
insert into stock_movements(item_id, kind, quantity, rate, moved_by, moved_at) values (u(400), 'opening', 50, 412, u(1), '2026-12-01');
insert into material_issues(id, site_visit_id, item_id, quantity, issued_by, issued_at) values (u(401), u(301), u(400), 2, u(4), '2026-12-16');
insert into stock_movements(item_id, kind, quantity, material_issue_id, moved_by, moved_at) values (u(400), 'issued', -2, u(401), u(4), '2026-12-16');

-- float: given 6000 (confirmed), spent 2100, limit 10000; 5000 approved but not yet confirmed
insert into float_accounts(id, supervisor_id) values (u(500), u(3)), (u(501), u(6));
insert into float_limits(float_account_id, limit_amount, applies_from, set_by) values (u(500), 10000, '2026-01-01', u(1));
insert into float_transactions(id, float_account_id, kind, amount, entered_by, txn_date, received_at) values (u(502), u(500), 'given', 6000, u(2), '2026-12-11', '2026-12-11');
insert into float_transactions(float_account_id, kind, amount, scope, job_id, bill_file_id, entered_by, txn_date) values (u(500), 'spent', 2100, 'job', u(203), u(100), u(3), '2026-12-12');
insert into float_transactions(id, float_account_id, kind, amount, entered_by, txn_date) values (u(503), u(500), 'given', 5000, u(2), '2026-12-17');

-- invoice 52,500 with 20,000 advance
insert into invoices(id, job_id, client_id, invoice_number, invoice_date, due_date, place_of_supply, taxable_amount, cgst_amount, sgst_amount, total_amount, status, raised_by)
 values (u(600), u(203), u(200), 'INV-118', '2026-12-17', '2027-01-01', '27', 44492, 4004, 4004, 52500, 'issued', u(2));
insert into client_payments(id, client_id, job_id, kind, amount, pay_mode, received_on, recorded_by) values (u(601), u(200), u(203), 'advance', 20000, 'bank', '2026-12-02', u(2));
insert into payment_allocations(payment_id, invoice_id, amount) values (u(601), u(600), 20000);

-- supplier: bill 24,780, paid 10,580; opening dues 1,000
insert into suppliers(id, name) values (u(700), 'Shree Traders');
insert into supplier_bills(id, supplier_id, bill_number, bill_date, taxable_amount, gst_amount, total_amount, bill_file_id, status, entered_by, approved_by)
 values (u(701), u(700), 'ST-2291', '2026-12-16', 21000, 3780, 24780, u(100), 'approved', u(2), u(1));
insert into supplier_payments(supplier_id, supplier_bill_id, amount, paid_on, pay_mode, recorded_by) values (u(700), u(701), 10580, '2026-12-10', 'bank', u(2));
insert into opening_balances(kind, supplier_id, amount, as_on, entered_by) values ('supplier', u(700), 1000, '2026-12-01', u(2));

-- vehicle and number series
insert into vehicles(id, reg_number, name, ownership) values (u(800), 'MH 12 AB 4521', 'Tempo', 'company');
insert into fuel_entries(vehicle_id, user_id, entry_date, litres, amount, odometer_km, pay_mode, bill_file_id) values (u(800), u(3), '2026-12-12', 21, 2000, 42180, 'cash', u(100));
insert into number_series(kind, financial_year, prefix, next_number) values ('invoice', '2026-27', 'INV-', 119);
insert into tools(id, tool_code, name, value) values (u(900), 'T-01', 'Tile cutter', 2400);
insert into tool_loans(tool_id, user_id, issued_on, issued_by) values (u(900), u(4), '2026-12-12', u(1));
insert into float_requests(id, float_account_id, amount, reason) values (u(504), u(500), 5000, 'Material');
insert into leave_requests(id, user_id, leave_type, from_date, to_date, reason) values (u(950), u(4), 'leave', '2026-12-22', '2026-12-23', 'Family');
insert into journeys(id, user_id, job_id, journey_date, vehicle_type, from_label, to_label, started_at, start_device_time, start_location, start_accuracy_m, start_photo_file_id,
  ended_at, end_device_time, end_location, end_accuracy_m, end_photo_file_id, distance_km, ta_rate, amount, approved_amount, claim_status)
 values (u(960), u(4), u(203), '2026-12-16', 'own_scooter', 'Home', 'Job 104', '2026-12-16 08:30+05:30', '2026-12-16 08:30+05:30', 'POINT(73.93 18.50)', 12, u(100),
  '2026-12-16 09:30+05:30', '2026-12-16 09:30+05:30', 'POINT(73.90 18.55)', 15, u(100), 24.31, 3.25, 79, 79, 'approved'),
 (u(962), u(5), null, '2026-12-16', 'own_bike', 'Home', 'Shop', '2026-12-16 10:00+05:30', '2026-12-16 10:00+05:30', 'POINT(73.93 18.50)', 12, u(100),
  '2026-12-16 10:05+05:30', '2026-12-16 10:05+05:30', 'POINT(73.93 18.50)', 12, u(100), 0, 3.25, 0, null, 'submitted');
insert into journeys(id, user_id, journey_date, vehicle_type, from_label, to_label, started_at, start_device_time, start_location, start_accuracy_m, start_photo_file_id)
 values (u(961), u(5), '2026-12-17', 'own_bike', 'Home', 'Shop', '2026-12-17 09:00+05:30', '2026-12-17 09:00+05:30', 'POINT(73.93 18.50)', 12, u(100));

-- November salary, approved
insert into payroll_runs(id, month, run_by, run_at) values (u(970), '2026-11-01', u(2), now());
insert into payroll_lines(id, payroll_run_id, user_id, pay_rate_id, days_worked, gross_amount, deduction_amount, net_amount)
 select u(971), u(970), u(4), id, 26, 18200, 0, 18200 from pay_rates;
update payroll_runs set status = 'waiting_approval' where id = u(970);
update payroll_runs set status = 'approved', approved_by = u(1) where id = u(970);

\echo '== totals compared with the screens'
select 'stock left' as what, quantity::text as got, '48' as expected from v_stock_on_hand
union all select 'float held by Anil', balance::text, '3900 (the 5000 is not yet confirmed)' from v_float_balance where float_account_id = u(500)
union all select 'invoice balance', balance::text, '32500' from v_invoice_balance
union all select 'client still to pay', balance::text, '32500' from v_client_balance
union all select 'supplier due', due::text, '14200 + 1000 opening' from v_supplier_dues
union all select 'leave used', leave_left::text, 'no balance row yet' from v_leave_balance
union all select 'job profit', round(profit, 2)::text, '52500 - 824 material - 700 labour - 79 travel = 50897' from v_job_profit
union all select 'cash book rows', count(*)::text, '4' from v_cash_book;

-- every statement below must be refused
create table results(n serial, attempt text, refused boolean, reason text);
create function try(p_what text, p_sql text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
    raise exception 'WENT_THROUGH';
  exception when others then
    insert into results(attempt, refused, reason) values (p_what, sqlerrm <> 'WENT_THROUGH', left(case when sqlerrm = 'WENT_THROUGH' then '' else sqlerrm end, 90));
  end;
end $$;

select from (values
 (try('same person marked twice on one day', $q$insert into attendance(user_id, work_date) values (u(4), '2026-12-16')$q$)),
 (try('day shares more than one day', $q$insert into site_visits(attendance_id, job_id, user_id, arrived_at, day_share) values (u(300), u(203), u(4), now(), 'half')$q$)),
 (try('far from site without a reason', $q$insert into site_visits(attendance_id, job_id, user_id, arrived_at, is_far) values (u(300), u(203), u(4), now(), true)$q$)),
 (try('issue more stock than exists', $q$insert into stock_movements(item_id, kind, quantity, moved_by, moved_at) values (u(400), 'issued', -500, u(1), now())$q$)),
 (try('return more material than issued', $q$insert into material_returns(material_issue_id, kind, quantity) values (u(401), 'return', 3)$q$)),
 (try('edit a float entry', $q$update float_transactions set amount = 1 where id = u(502)$q$)),
 (try('delete a float entry', $q$delete from float_transactions where id = u(502)$q$)),
 (try('spend float with no bill and no reason', $q$insert into float_transactions(float_account_id, kind, amount, entered_by, txn_date) values (u(500), 'spent', 50, u(3), '2026-12-17')$q$)),
 (try('approve the same float request twice over', $q$do $d$ begin update float_requests set status = 'rejected' where id = u(504); update float_requests set status = 'approved' where id = u(504); end $d$$q$)),
 (try('approve own leave', $q$update leave_requests set status = 'approved', decided_by = u(4) where id = u(950)$q$)),
 (try('accounts approves own supplier bill', $q$insert into supplier_bills(supplier_id, bill_number, bill_date, taxable_amount, gst_amount, total_amount, bill_file_id, entered_by, approved_by) values (u(700), 'ST-9', '2026-12-18', 1, 0, 1, u(100), u(2), u(2))$q$)),
 (try('same supplier bill entered twice', $q$insert into supplier_bills(supplier_id, bill_number, bill_date, taxable_amount, gst_amount, total_amount, bill_file_id, entered_by) values (u(700), 'ST-2291', '2026-12-18', 1, 0, 1, u(100), u(2))$q$)),
 (try('pay a supplier more than the bill', $q$insert into supplier_payments(supplier_id, supplier_bill_id, amount, paid_on, pay_mode, recorded_by) values (u(700), u(701), 20000, '2026-12-18', 'bank', u(2))$q$)),
 (try('pay more than the opening dues', $q$insert into supplier_payments(supplier_id, amount, paid_on, pay_mode, recorded_by) values (u(700), 1500, '2026-12-18', 'bank', u(2))$q$)),
 (try('use more of a payment than was received', $q$update payment_allocations set amount = 25000 where payment_id = u(601)$q$)),
 (try('invoice total that does not add up', $q$insert into invoices(job_id, client_id, invoice_date, due_date, place_of_supply, taxable_amount, total_amount, raised_by) values (u(203), u(200), '2026-12-17', '2027-01-01', '27', 100, 200, u(2))$q$)),
 (try('change an issued invoice', $q$update invoices set total_amount = 1, taxable_amount = 1, cgst_amount = 0, sgst_amount = 0 where id = u(600)$q$)),
 (try('delete an issued invoice', $q$delete from invoices where id = u(600)$q$)),
 (try('give one tool to two people', $q$insert into tool_loans(tool_id, user_id, issued_on, issued_by) values (u(900), u(5), '2026-12-17', u(1))$q$)),
 (try('odometer reading going back', $q$insert into fuel_entries(vehicle_id, user_id, entry_date, litres, amount, odometer_km, pay_mode, bill_file_id) values (u(800), u(3), '2026-12-17', 10, 900, 40000, 'cash', u(100))$q$)),
 (try('same worker on a job twice', $q$insert into job_assignments(job_id, worker_id, assigned_by, assigned_at) values (u(203), u(4), u(3), now())$q$)),
 (try('finish a job with no value', $q$update jobs set job_value = null, status = 'finished' where id = u(203)$q$)),
 (try('approval that points to nothing', $q$insert into approvals(step, decision, decided_by) values ('supervisor', 'approved', u(3))$q$)),
 (try('delete a person', $q$delete from profiles where id = u(4)$q$)),
 (try('file bigger than 10 MB', $q$insert into files(bucket, path, mime_type, size_bytes, sha256, uploaded_by) values ('proofs', 'b', 'image/jpeg', 20000000, 'y', u(3))$q$)),
 (try('export to Tally before the month is locked', $q$insert into tally_exports(month, file_id, exported_by) values ('2026-12-01', u(100), u(2))$q$)),
 (try('change the audit log', $q$update audit_log set action = 'x'$q$)),
 (try('delete from the audit log', $q$delete from audit_log$q$)),
 (try('worker approves own journey', $q$insert into approvals(journey_id, step, decision, decided_by) values (u(960), 'supervisor', 'approved', u(4))$q$)),
 (try('supervisor approves own float request', $q$update float_requests set status = 'approved', decided_by = u(3) where id = u(504)$q$)),
 (try('set an issued invoice back to draft', $q$update invoices set status = 'draft' where id = u(600)$q$)),
 (try('add a line to an issued invoice', $q$insert into invoice_items(invoice_id, line_no, description, sac_code, quantity, rate, taxable_amount, gst_percent) values (u(600), 1, 'x', '9954', 1, 1, 1, 18)$q$)),
 (try('change an approved supplier bill', $q$update supplier_bills set total_amount = 1, taxable_amount = 1, gst_amount = 0 where id = u(701)$q$)),
 (try('move an approved bill back to pending', $q$update supplier_bills set status = 'pending' where id = u(701)$q$)),
 (try('change an approved salary', $q$update payroll_lines set net_amount = 99999 where id = u(971)$q$)),
 (try('add to an approved salary', $q$insert into payroll_line_items(payroll_line_id, kind, head, label, amount) values (u(971), 'earning', 'bonus', 'Bonus', 500)$q$)),
 (try('change a finished journey', $q$update journeys set distance_km = 99 where id = u(960)$q$)),
 (try('delete a journey', $q$delete from journeys where id = u(962)$q$)),
 (try('start a second journey while one is open', $q$insert into journeys(user_id, journey_date, vehicle_type, from_label, to_label, start_device_time, start_location, start_accuracy_m, start_photo_file_id) values (u(5), '2026-12-17', 'own_bike', 'a', 'b', now(), 'POINT(73 18)', 5, u(100))$q$)),
 (try('approve a journey of 0 km', $q$update journeys set claim_status = 'approved' where id = u(962)$q$)),
 (try('empty the audit log', $q$truncate audit_log$q$))
) v(x);

-- lock December and try again
insert into period_locks(month, locked_by, locked_at) values ('2026-12-01', u(1), now());
select from (values
 (try('new attendance in a locked month', $q$insert into attendance(user_id, work_date) values (u(5), '2026-12-20')$q$)),
 (try('change hours in a locked month', $q$update attendance set hours_worked = 5 where id = u(300)$q$)),
 (try('move an entry out of a locked month', $q$update journeys set journey_date = '2027-01-02' where id = u(960)$q$)),
 (try('delete an expense-month journey', $q$delete from journeys where id = u(960)$q$)),
 (try('add an advance in a locked month', $q$insert into advances(user_id, kind, amount, monthly_recovery, given_on, entered_by) values (u(4), 'advance', 100, 100, '2026-12-20', u(2))$q$)),
 (try('pay salary dated in a locked month', $q$insert into salary_payments(payroll_line_id, amount, pay_mode, paid_on, status) values (u(971), 100, 'bank', '2026-12-20', 'paid')$q$)),
 (try('change TDS in a locked month', $q$update client_payments set tds_amount = 5 where id = u(601)$q$)),
 (try('stock entry late on 31 December', $q$insert into stock_movements(item_id, kind, quantity, moved_by, moved_at) values (u(400), 'added', 1, u(1), '2026-12-31 23:00+05:30')$q$))
) v(x);

\echo '== things that must still work'
-- 12:30 at night on 1 January belongs to January, not to locked December
insert into stock_movements(item_id, kind, quantity, moved_by, moved_at) values (u(400), 'added', 1, u(1), '2027-01-01 00:30+05:30');
select 'journey warnings' as what, journey_flags(j)::text as got, '{almost_no_movement}' as expected from journeys j where id = u(962);
-- the supervisor confirms float after the month is locked; a locked bill can still be marked part paid
update float_transactions set received_at = now() where id = u(503);
update supplier_bills set status = 'part_paid' where id = u(701);
update leave_requests set status = 'approved', decided_by = u(3) where id = u(950);
insert into tally_exports(month, file_id, exported_by) values ('2026-12-01', u(100), u(2));
select next_number('invoice', '2026-27') as first, next_number('invoice', '2026-27') as second;
select 'float after confirming' as what, balance::text as got, '8900' as expected from v_float_balance where float_account_id = u(500)
union all select 'money tables with data but no audit row', count(*)::text, '0' from (values ('attendance'),('pay_rates'),('profiles'),('float_transactions'),('float_limits'),('float_requests'),('invoices'),('client_payments'),('payment_allocations'),('supplier_bills'),('supplier_payments'),('opening_balances'),('journeys'),('period_locks')) v(t) where not exists (select 1 from audit_log where table_name = v.t);

-- a signed-in person sees nothing until a policy allows it
drop role if exists app_user; create role app_user;
grant usage on schema public to app_user;
grant select on all tables in schema public to app_user;
set role app_user;
select 'rows visible without a policy' as what, count(*)::text as got, '0' as expected from profiles;
reset role;

\echo '== attempts to break the rules'
select count(*) as attempts, count(*) filter (where refused) as refused from results;
select attempt, refused, reason from results order by n;
select case when bool_and(refused) then 'RULES PASSED' else 'RULES FAILED' end as result from results;

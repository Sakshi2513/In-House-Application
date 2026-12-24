-- Totals that are worked out, never typed; each reader sees only what their access allows

create view v_stock_on_hand with (security_invoker = true) as
select i.id as item_id, i.name,
  coalesce(sum(m.quantity), 0) as quantity,
  sum(m.quantity * m.rate) filter (where m.quantity > 0 and m.rate is not null) / nullif(sum(m.quantity) filter (where m.quantity > 0 and m.rate is not null), 0) as avg_rate,
  coalesce((select sum(quantity) from material_reservations r where r.item_id = i.id and r.status = 'active'), 0) as reserved
from items i left join stock_movements m on m.item_id = i.id group by i.id;

create view v_float_balance with (security_invoker = true) as
select a.id as float_account_id, a.supervisor_id,
  coalesce((select sum(amount) from opening_balances o where o.float_account_id = a.id), 0)
  + coalesce((select sum(case
        when t.kind = 'given' and t.received_at is null then 0
        when t.kind in ('given', 'handover_in') then t.amount
        when t.kind in ('spent', 'returned', 'handover_out') then -t.amount
        when t.kind = 'reversal' then (select case when o.kind in ('given', 'handover_in') then -t.amount else t.amount end from float_transactions o where o.id = t.reverses_id)
      end) from float_transactions t where t.float_account_id = a.id), 0) as balance,
  (select limit_amount from float_limits l where l.float_account_id = a.id and l.applies_from <= current_date order by l.applies_from desc limit 1) as limit_amount
from float_accounts a;

create view v_office_cash with (security_invoker = true) as
select coalesce((select sum(amount) from opening_balances where kind = 'office_cash'), 0)
  + coalesce((select sum((case when kind in ('float_returned', 'withdrawal') then amount else -amount end) * (case when reverses_id is null then 1 else -1 end)) from office_cash_entries), 0) as cash;

create view v_card_balance with (security_invoker = true) as
select c.id as card_id, c.card_name,
  coalesce((select sum(amount) from opening_balances o where o.card_id = c.id), 0)
  + coalesce((select sum(case t.kind when 'loaded' then t.amount when 'spent' then -t.amount
      else (select case when o.kind = 'loaded' then -t.amount else t.amount end from card_transactions o where o.id = t.reverses_id) end)
      from card_transactions t where t.card_id = c.id), 0) as balance
from company_cards c;

create view v_invoice_balance with (security_invoker = true) as
select i.id as invoice_id, i.invoice_number, i.client_id, i.total_amount,
  x.received, x.credited, i.total_amount - x.received - x.credited as balance,
  case when i.total_amount - x.received - x.credited > 0 then greatest(current_date - i.due_date, 0) else 0 end as overdue_days
from invoices i cross join lateral (select
  coalesce((select sum(a.amount) from payment_allocations a join client_payments p on p.id = a.payment_id where a.invoice_id = i.id and p.status = 'paid'), 0) as received,
  coalesce((select sum(amount) from credit_notes where invoice_id = i.id), 0) as credited) x
where i.status = 'issued';

create view v_client_balance with (security_invoker = true) as
select c.id as client_id, c.name,
  coalesce((select sum(amount) from opening_balances o where o.client_id = c.id), 0)
  + coalesce((select sum(total_amount) from invoices where client_id = c.id and status = 'issued'), 0)
  - coalesce((select sum(n.amount) from credit_notes n join invoices i on i.id = n.invoice_id where i.client_id = c.id), 0)
  - coalesce((select sum(amount + tds_amount) from client_payments where client_id = c.id and status = 'paid'), 0) as balance
from clients c;

create view v_supplier_dues with (security_invoker = true) as
select s.id as supplier_id, s.name, b.billed, p.paid, o.opening + b.billed - p.paid as due
from suppliers s
cross join lateral (select coalesce(sum(amount), 0) as opening from opening_balances where supplier_id = s.id) o
cross join lateral (select coalesce(sum(total_amount), 0) as billed from supplier_bills where supplier_id = s.id and status in ('approved', 'part_paid', 'paid')) b
cross join lateral (select coalesce(sum(amount), 0) as paid from supplier_payments where supplier_id = s.id and status = 'paid') p;

create view v_advance_balance with (security_invoker = true) as
select a.id as advance_id, a.user_id, a.amount - coalesce((select sum(amount) from advance_recoveries r where r.advance_id = a.id), 0) as left_to_recover
from advances a where a.status in ('approved', 'open');

create view v_leave_balance with (security_invoker = true) as
select b.user_id, b.year, b.allowed_days - x.leave as leave_left, b.comp_off_earned - x.comp as comp_off_left
from leave_balances b cross join lateral (select
  coalesce(sum(case when half_day then 0.5 else to_date - from_date + 1 end) filter (where leave_type = 'leave'), 0) as leave,
  coalesce(sum(case when half_day then 0.5 else to_date - from_date + 1 end) filter (where leave_type = 'comp_off'), 0) as comp
  from leave_requests where user_id = b.user_id and status = 'approved' and extract(year from from_date) = b.year) x;

create view v_job_profit with (security_invoker = true) as
select j.id as job_id, j.job_code, j.job_value, m.material, l.labour, t.travel, p.purchases, o.outsourced, tl.tool_loss,
  j.job_value - m.material - l.labour - t.travel - p.purchases - o.outsourced - tl.tool_loss as profit
from jobs j
cross join lateral (select coalesce(sum((i.quantity - coalesce((select sum(quantity) from material_returns r where r.material_issue_id = i.id and r.kind <> 'damaged'), 0)) * coalesce(s.avg_rate, 0)), 0) as material
  from material_issues i join site_visits v on v.id = i.site_visit_id left join v_stock_on_hand s on s.item_id = i.item_id where v.job_id = j.id) m
cross join lateral (select coalesce(sum((case v.day_share when 'full' then 1 when 'half' then 0.5 when 'quarter' then 0.25 else 0 end) *
    (select case r.pay_type when 'daily' then r.daily_rate else r.monthly_salary / 26 end from pay_rates r where r.user_id = v.user_id and r.applies_from <= a.work_date order by r.applies_from desc limit 1)), 0) as labour
  from site_visits v join attendance a on a.id = v.attendance_id where v.job_id = j.id) l
cross join lateral (select coalesce(sum(approved_amount), 0) + coalesce((select sum(f.amount) from fuel_entries f join journeys x on x.id = f.journey_id where x.job_id = j.id), 0) as travel
  from journeys where job_id = j.id and claim_status in ('approved', 'paid')) t
cross join lateral (select coalesce(sum(coalesce(u.approved_amount, u.amount)), 0) as purchases from purchases u join site_visits v on v.id = u.site_visit_id where v.job_id = j.id and u.status = 'approved') p
cross join lateral (select coalesce(sum(amount), 0) as outsourced from outsourced_payments where job_id = j.id) o
cross join lateral (select coalesce(sum(x.value), 0) as tool_loss from tool_loans tl join tools x on x.id = tl.tool_id where tl.job_id = j.id and tl.lost_decision = 'write_off') tl;

create view v_cash_book with (security_invoker = true) as
select received_on as entry_date, 'Client payment' as entry, pay_mode, amount as money_in, 0::numeric as money_out from client_payments where status = 'paid'
union all select paid_on, 'Supplier payment', pay_mode, 0, amount from supplier_payments where status = 'paid'
union all select paid_on, 'Salary', pay_mode, 0, amount from salary_payments where status = 'paid'
union all select txn_date, 'Float given', coalesce(pay_mode, 'cash'), 0, amount from float_transactions where kind = 'given'
union all select txn_date, 'Float returned', coalesce(pay_mode, 'cash'), amount, 0 from float_transactions where kind = 'returned'
union all select paid_on, description, pay_mode, 0, amount from company_expenses where status = 'approved' and pay_mode <> 'card'
union all select txn_date, 'Card loaded', 'bank'::pay_mode, 0, amount from card_transactions where kind = 'loaded'
union all select paid_on, title, pay_mode, 0, coalesce(approved_amount, amount) from expense_claims where status = 'paid' and payroll_line_id is null and paid_on is not null
union all select entry_date, kind::text, 'cash'::pay_mode, case when kind = 'withdrawal' then amount else 0 end, case when kind = 'deposit' then amount else 0 end from office_cash_entries where kind in ('deposit', 'withdrawal');

create view v_monthly_summary with (security_invoker = true) as
with m(month, head, amount) as (
  select date_trunc('month', invoice_date)::date, 'billed', total_amount from invoices where status = 'issued'
  union all select r.month, 'salary', l.gross_amount from payroll_lines l join payroll_runs r on r.id = l.payroll_run_id
  union all select date_trunc('month', bill_date)::date, 'material', total_amount from supplier_bills where status in ('approved', 'part_paid', 'paid')
  union all select date_trunc('month', journey_date)::date, 'travel', approved_amount from journeys where claim_status in ('approved', 'paid')
  union all select date_trunc('month', paid_on)::date, 'company', amount from company_expenses where status = 'approved')
select month, head, sum(amount) as amount from m group by month, head;

create view v_statutory with (security_invoker = true) as
with s(month, head, amount) as (
  select r.month, i.head, i.amount from payroll_line_items i join payroll_lines l on l.id = i.payroll_line_id join payroll_runs r on r.id = l.payroll_run_id where i.head in ('pf', 'esi', 'professional_tax', 'tds')
  union all select date_trunc('month', invoice_date)::date, 'gst_collected', cgst_amount + sgst_amount + igst_amount from invoices where status = 'issued'
  union all select date_trunc('month', note_date)::date, 'gst_collected', -gst_amount from credit_notes
  union all select date_trunc('month', bill_date)::date, 'gst_paid', gst_amount from supplier_bills where status in ('approved', 'part_paid', 'paid'))
select month, head, sum(amount) as amount from s group by month, head;

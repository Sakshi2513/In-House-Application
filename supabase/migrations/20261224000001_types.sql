-- Extensions and fixed choice lists

create extension if not exists postgis with schema extensions;

-- dates and month ends follow India time
do $$ begin execute format('alter database %I set timezone to %L', current_database(), 'Asia/Kolkata'); end $$;

create type user_role as enum ('worker', 'supervisor', 'admin', 'accounts');
create type change_field as enum ('mobile', 'bank', 'photo', 'emergency_contact');
create type request_status as enum ('pending', 'approved', 'rejected');
create type review_status as enum ('pending', 'approved', 'sent_back');
create type claim_status as enum ('submitted', 'approved', 'paid', 'rejected');
create type day_status as enum ('not_started', 'working', 'ended');
create type work_status as enum ('finished', 'partly', 'blocked');
create type visit_status as enum ('open', 'finished', 'continues_tomorrow', 'stopped_by_supervisor');
create type day_share as enum ('full', 'half', 'quarter');
create type day_type as enum ('present', 'leave', 'comp_off', 'week_off', 'holiday', 'office', 'godown', 'idle', 'absent');
create type job_source as enum ('inspection_app', 'admin');
create type job_status as enum ('new', 'running', 'on_hold', 'cancelled', 'finished');
create type held_reason as enum ('incomplete', 'duplicate');
create type reopen_reason as enum ('repeat_work', 'complaint', 'other');
create type handover_status as enum ('pending', 'confirmed', 'declined');
create type extra_status as enum ('sent_to_admin', 'approved', 'declined');
create type vehicle_type as enum ('own_scooter', 'own_bike', 'company', 'hired');
create type vehicle_owner as enum ('company', 'own', 'hired');
create type pay_mode as enum ('cash', 'bank', 'upi', 'card');
create type stock_move as enum ('opening', 'added', 'issued', 'returned', 'damaged', 'correction');
create type material_back as enum ('return', 'leftover', 'damaged');
create type tool_status as enum ('in_store', 'with_worker', 'lost');
create type loan_status as enum ('with_worker', 'returned', 'lost');
create type tool_condition as enum ('good', 'damaged');
create type lost_decision as enum ('replace', 'write_off', 'recover');
create type paid_from as enum ('own_money', 'supervisor_float');
create type float_txn as enum ('given', 'spent', 'returned', 'handover_in', 'handover_out', 'reversal');
create type card_txn as enum ('loaded', 'spent', 'reversal');
create type cash_txn as enum ('float_given', 'float_returned', 'expense', 'deposit', 'withdrawal');
create type expense_scope as enum ('job', 'company');
create type expense_kind as enum ('office', 'tools', 'repairs', 'room', 'other');
create type opening_kind as enum ('float', 'client', 'supplier', 'card', 'office_cash', 'bank');
create type attendance_mark as enum ('full', 'half', 'hours', 'absent');
create type pay_type as enum ('monthly', 'daily');
create type advance_kind as enum ('advance', 'loan');
create type advance_status as enum ('pending', 'approved', 'rejected', 'open', 'closed');
create type payroll_status as enum ('draft', 'waiting_approval', 'sent_back', 'approved', 'paid', 'closed');
create type line_kind as enum ('earning', 'deduction');
create type transfer_status as enum ('pending', 'paid', 'failed');
create type invoice_status as enum ('draft', 'issued', 'cancelled');
create type client_pay_kind as enum ('advance', 'against_invoice');
create type bill_status as enum ('pending', 'approved', 'sent_back', 'part_paid', 'paid');
create type payment_status as enum ('paid', 'failed', 'reversed');
create type reservation_status as enum ('active', 'issued', 'released');
create type rule_kind as enum ('gst', 'invoice_number', 'pf', 'esi', 'professional_tax', 'tds', 'spend_limit', 'bill_due_days');

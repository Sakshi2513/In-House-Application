-- 9. Salary (links are added later; every table starts locked)

-- Read: own, Admin, Accounts. Write: Admin.
create table pay_rates (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  pay_type pay_type not null,
  monthly_salary numeric(12,2),
  daily_rate numeric(10,2),
  overtime_rate numeric(10,2) not null default 0,
  food_allowance numeric(10,2) not null default 0,
  room_allowance numeric(10,2) not null default 0,
  pf_number text,
  esi_number text,
  pan_enc bytea,
  tds_monthly numeric(10,2) not null default 0,
  applies_from date not null,
  set_by uuid not null,
  created_at timestamptz not null default now()
);
alter table pay_rates enable row level security;

-- Read: own, Admin, Accounts. Write: Accounts adds; Admin approves.
create table advances (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  kind advance_kind not null,
  amount numeric(12,2) not null,
  monthly_recovery numeric(12,2) not null,
  given_on date not null,
  status advance_status not null default 'pending',
  entered_by uuid not null,
  approved_by uuid,
  approved_at timestamptz,
  reject_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table advances enable row level security;

-- Read: own, Admin, Accounts. Write: added by payroll.
create table advance_recoveries (
  id uuid primary key default gen_random_uuid(),
  advance_id uuid not null,
  payroll_line_id uuid not null,
  amount numeric(12,2) not null,
  created_at timestamptz not null default now()
);
alter table advance_recoveries enable row level security;

-- Read: Accounts, Admin. Write: Accounts prepares; Admin approves.
create table payroll_runs (
  id uuid primary key default gen_random_uuid(),
  month date not null unique,
  status payroll_status not null default 'draft',
  run_by uuid not null,
  run_at timestamptz not null,
  approved_by uuid,
  approved_at timestamptz,
  sent_back_reason text,
  closed_by uuid,
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table payroll_runs enable row level security;

-- Read: own after approval, Admin, Accounts. Write: server works it out while draft.
create table payroll_lines (
  id uuid primary key default gen_random_uuid(),
  payroll_run_id uuid not null,
  user_id uuid not null,
  pay_rate_id uuid not null,
  days_worked numeric(4,1) not null,
  paid_leave_days numeric(4,1) not null default 0,
  overtime_hours numeric(6,2) not null default 0,
  gross_amount numeric(12,2) not null,
  deduction_amount numeric(12,2) not null,
  carried_in numeric(12,2) not null default 0,
  net_amount numeric(12,2) not null,
  carried_out numeric(12,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table payroll_lines enable row level security;

-- Read: same as the pay line. Write: server; Accounts adds deductions.
create table payroll_line_items (
  id uuid primary key default gen_random_uuid(),
  payroll_line_id uuid not null,
  kind line_kind not null,
  head text not null,
  label text not null,
  amount numeric(12,2) not null,
  reason text,
  added_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table payroll_line_items enable row level security;

-- Read: own, Admin, Accounts. Write: Accounts.
create table salary_payments (
  id uuid primary key default gen_random_uuid(),
  payroll_line_id uuid not null,
  bank_account_id uuid,
  amount numeric(12,2) not null,
  pay_mode pay_mode not null,
  reference_no text,
  paid_on date,
  status transfer_status not null default 'pending',
  failed_reason text,
  marked_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table salary_payments enable row level security;

-- Read: own, Admin, Accounts. Write: server only.
create table salary_slips (
  id uuid primary key default gen_random_uuid(),
  payroll_line_id uuid not null unique,
  pdf_file_id uuid not null,
  published_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table salary_slips enable row level security;


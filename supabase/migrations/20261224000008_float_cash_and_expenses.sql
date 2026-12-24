-- 7. Float, cash and expenses (links are added later; every table starts locked)

-- Read: own, Admin, Accounts. Write: created automatically.
create table float_accounts (
  id uuid primary key default gen_random_uuid(),
  supervisor_id uuid not null unique,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table float_accounts enable row level security;

-- Read: own, Admin, Accounts. Write: Admin.
create table float_limits (
  id uuid primary key default gen_random_uuid(),
  float_account_id uuid not null,
  limit_amount numeric(12,2) not null,
  applies_from date not null,
  set_by uuid not null,
  created_at timestamptz not null default now()
);
alter table float_limits enable row level security;

-- Read: own, Admin, Accounts. Write: supervisor asks; Admin decides.
create table float_requests (
  id uuid primary key default gen_random_uuid(),
  float_account_id uuid not null,
  job_id uuid,
  amount numeric(12,2) not null,
  approved_amount numeric(12,2),
  reason text not null,
  status request_status not null default 'pending',
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table float_requests enable row level security;

-- Read: own, Admin, Accounts. Write: Accounts gives; supervisor spends and returns.
create table float_transactions (
  id uuid primary key default gen_random_uuid(),
  float_account_id uuid not null,
  kind float_txn not null,
  amount numeric(12,2) not null,
  float_request_id uuid,
  handover_id uuid,
  reverses_id uuid,
  scope expense_scope,
  job_id uuid,
  purpose text,
  pay_mode pay_mode,
  reference_no text,
  bill_file_id uuid,
  no_bill_reason text,
  proof_file_id uuid,
  received_at timestamptz,
  not_received_at timestamptz,
  entered_by uuid not null,
  txn_date date not null,
  created_at timestamptz not null default now()
);
alter table float_transactions enable row level security;

-- Read: both supervisors, Admin, Accounts. Write: sender asks; receiver accepts.
create table float_handovers (
  id uuid primary key default gen_random_uuid(),
  from_account_id uuid not null,
  to_account_id uuid not null,
  amount numeric(12,2) not null,
  open_bills smallint not null default 0,
  status handover_status not null default 'pending',
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table float_handovers enable row level security;

-- Read: Admin, Accounts. Write: Accounts.
create table office_cash_entries (
  id uuid primary key default gen_random_uuid(),
  kind cash_txn not null,
  amount numeric(12,2) not null,
  float_transaction_id uuid,
  company_expense_id uuid,
  reverses_id uuid,
  note text,
  entry_date date not null,
  entered_by uuid not null,
  created_at timestamptz not null default now()
);
alter table office_cash_entries enable row level security;

-- Read: holder, Accounts, Admin. Write: Accounts.
create table company_cards (
  id uuid primary key default gen_random_uuid(),
  card_name text not null,
  last4 text,
  holder_id uuid not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table company_cards enable row level security;

-- Read: holder, Accounts, Admin. Write: Accounts.
create table card_transactions (
  id uuid primary key default gen_random_uuid(),
  card_id uuid not null,
  kind card_txn not null,
  amount numeric(12,2) not null,
  purpose text not null,
  job_id uuid,
  bill_file_id uuid,
  reverses_id uuid,
  txn_date date not null,
  entered_by uuid not null,
  created_at timestamptz not null default now()
);
alter table card_transactions enable row level security;

-- Read: Accounts, Admin. Write: Accounts adds; Admin approves above the limit.
create table company_expenses (
  id uuid primary key default gen_random_uuid(),
  kind expense_kind not null,
  description text not null,
  amount numeric(12,2) not null,
  paid_on date not null,
  pay_mode pay_mode not null,
  card_transaction_id uuid,
  bill_file_id uuid not null,
  status review_status not null default 'pending',
  entered_by uuid not null,
  approved_by uuid,
  approved_at timestamptz,
  reject_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table company_expenses enable row level security;

-- Read: own, supervisor, Admin, Accounts. Write: own or Accounts adds; Admin approves.
create table expense_claims (
  id uuid primary key default gen_random_uuid(),
  claimant_id uuid,
  claimant_name text,
  scope expense_scope not null,
  job_id uuid,
  title text not null,
  bill_number text,
  amount numeric(12,2) not null,
  approved_amount numeric(12,2),
  bill_file_id uuid,
  expense_date date not null,
  status claim_status not null default 'submitted',
  reject_reason text,
  is_opening boolean not null default false,
  entered_by uuid not null,
  payroll_line_id uuid,
  paid_on date,
  pay_mode pay_mode,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table expense_claims enable row level security;

-- Read: Accounts, Admin. Write: Accounts, until the first month is locked.
create table opening_balances (
  id uuid primary key default gen_random_uuid(),
  kind opening_kind not null,
  float_account_id uuid,
  client_id uuid,
  supplier_id uuid,
  card_id uuid,
  amount numeric(12,2) not null,
  as_on date not null,
  note text,
  proof_file_id uuid,
  entered_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table opening_balances enable row level security;


-- 10. Billing and suppliers (links are added later; every table starts locked)

-- Read: Accounts, Admin. Write: Accounts.
create table invoices (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  client_id uuid not null,
  invoice_number text unique,
  invoice_date date not null,
  due_date date not null,
  client_gstin text,
  place_of_supply text not null,
  taxable_amount numeric(12,2) not null,
  cgst_amount numeric(12,2) not null default 0,
  sgst_amount numeric(12,2) not null default 0,
  igst_amount numeric(12,2) not null default 0,
  total_amount numeric(12,2) not null,
  status invoice_status not null default 'draft',
  pdf_file_id uuid,
  raised_by uuid not null,
  cancelled_by uuid,
  cancel_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table invoices enable row level security;

-- Read: same as the invoice. Write: Accounts while draft.
create table invoice_items (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null,
  line_no smallint not null,
  description text not null,
  sac_code text not null,
  quantity numeric(12,3) not null default 1,
  rate numeric(12,2) not null,
  taxable_amount numeric(12,2) not null,
  gst_percent numeric(5,2) not null,
  job_extra_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table invoice_items enable row level security;

-- Read: Accounts, Admin. Write: Accounts; reversed, never deleted.
create table client_payments (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null,
  job_id uuid,
  kind client_pay_kind not null,
  amount numeric(12,2) not null,
  tds_amount numeric(12,2) not null default 0,
  pay_mode pay_mode not null,
  reference_no text,
  received_on date not null,
  status payment_status not null default 'paid',
  recorded_by uuid not null,
  reversed_by uuid,
  reversal_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table client_payments enable row level security;

-- Read: Accounts, Admin. Write: Accounts.
create table payment_allocations (
  id uuid primary key default gen_random_uuid(),
  payment_id uuid not null,
  invoice_id uuid not null,
  amount numeric(12,2) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table payment_allocations enable row level security;

-- Read: Accounts, Admin. Write: Accounts.
create table credit_notes (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null,
  note_number text not null unique,
  taxable_amount numeric(12,2) not null,
  gst_amount numeric(12,2) not null,
  amount numeric(12,2) not null,
  reason text not null,
  note_date date not null,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table credit_notes enable row level security;

-- Read: Accounts, Admin. Write: Accounts.
create table invoice_reminders (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null,
  message text not null,
  sent_on date not null,
  sent_by uuid not null,
  created_at timestamptz not null default now()
);
alter table invoice_reminders enable row level security;

-- Read: Accounts, Admin. Write: Accounts, Admin.
create table suppliers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  address text,
  gstin text unique,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table suppliers enable row level security;

-- Read: Accounts, Admin. Write: Accounts adds; Admin approves.
create table supplier_bills (
  id uuid primary key default gen_random_uuid(),
  supplier_id uuid not null,
  bill_number text not null,
  bill_date date not null,
  due_date date,
  taxable_amount numeric(12,2) not null,
  gst_amount numeric(12,2) not null,
  total_amount numeric(12,2) not null,
  bill_file_id uuid not null,
  delivery_note_file_id uuid,
  status bill_status not null default 'pending',
  entered_by uuid not null,
  approved_by uuid,
  approved_at timestamptz,
  reject_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table supplier_bills enable row level security;

-- Read: same as the bill. Write: Accounts until approved.
create table supplier_bill_items (
  id uuid primary key default gen_random_uuid(),
  supplier_bill_id uuid not null,
  item_id uuid not null,
  quantity numeric(12,3) not null,
  rate numeric(12,2) not null,
  gst_percent numeric(5,2) not null,
  amount numeric(12,2) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table supplier_bill_items enable row level security;

-- Read: Accounts, Admin. Write: Accounts, approved bills and opening dues.
create table supplier_payments (
  id uuid primary key default gen_random_uuid(),
  supplier_id uuid not null,
  supplier_bill_id uuid,
  amount numeric(12,2) not null,
  paid_on date not null,
  pay_mode pay_mode not null,
  reference_no text,
  proof_file_id uuid,
  card_transaction_id uuid,
  status payment_status not null default 'paid',
  failed_on date,
  failed_reason text,
  recorded_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table supplier_payments enable row level security;

-- Read: Accounts, Admin. Write: Accounts.
create table tally_exports (
  id uuid primary key default gen_random_uuid(),
  month date not null,
  file_id uuid not null,
  exported_by uuid not null,
  created_at timestamptz not null default now()
);
alter table tally_exports enable row level security;


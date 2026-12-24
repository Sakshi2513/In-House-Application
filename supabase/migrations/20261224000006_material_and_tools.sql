-- 5. Material and tools (links are added later; every table starts locked)

-- Read: everyone. Write: Admin.
create table items (
  id uuid primary key default gen_random_uuid(),
  item_code text not null unique,
  name text not null,
  brand text,
  category text,
  unit text not null,
  reorder_level numeric(12,3),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table items enable row level security;

-- Read: Admin, Accounts. Write: added by the database; Admin corrects.
create table stock_movements (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null,
  kind stock_move not null,
  quantity numeric(12,3) not null,
  rate numeric(12,2),
  reason text,
  material_issue_id uuid,
  material_return_id uuid,
  supplier_bill_item_id uuid,
  moved_by uuid not null,
  moved_at timestamptz not null,
  created_at timestamptz not null default now()
);
alter table stock_movements enable row level security;

-- Read: job supervisor, Admin. Write: supervisor.
create table material_reservations (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  item_id uuid not null,
  quantity numeric(12,3) not null,
  status reservation_status not null default 'active',
  reserved_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table material_reservations enable row level security;

-- Read: own, job supervisor, Admin, Accounts. Write: worker adds; supervisor checks.
create table material_issues (
  id uuid primary key default gen_random_uuid(),
  site_visit_id uuid not null,
  item_id uuid not null,
  quantity numeric(12,3) not null,
  issued_by uuid not null,
  issued_at timestamptz not null,
  reservation_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table material_issues enable row level security;

-- Read: own, job supervisor, Admin. Write: worker adds.
create table material_returns (
  id uuid primary key default gen_random_uuid(),
  material_issue_id uuid not null,
  kind material_back not null,
  quantity numeric(12,3) not null,
  reason text,
  photo_file_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table material_returns enable row level security;

-- Read: own, job supervisor, Admin, Accounts. Write: worker adds; supervisor decides.
create table purchases (
  id uuid primary key default gen_random_uuid(),
  site_visit_id uuid not null,
  user_id uuid not null,
  item_name text not null,
  quantity numeric(12,3) not null,
  unit text,
  shop_name text not null,
  bill_number text,
  amount numeric(12,2) not null,
  approved_amount numeric(12,2),
  bill_file_id uuid,
  no_bill_reason text,
  paid_from paid_from not null,
  float_transaction_id uuid,
  status review_status not null default 'pending',
  duplicate_of_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table purchases enable row level security;

-- Read: Admin, supervisors; own loans (worker). Write: Admin.
create table tools (
  id uuid primary key default gen_random_uuid(),
  tool_code text not null unique,
  name text not null,
  status tool_status not null default 'in_store',
  value numeric(12,2) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table tools enable row level security;

-- Read: the holder, their supervisor, Admin. Write: Admin gives; holder returns or reports lost.
create table tool_loans (
  id uuid primary key default gen_random_uuid(),
  tool_id uuid not null,
  user_id uuid not null,
  job_id uuid,
  issued_on date not null,
  issued_by uuid not null,
  returned_on date,
  status loan_status not null default 'with_worker',
  condition tool_condition,
  return_note text,
  return_file_id uuid,
  lost_note text,
  lost_file_id uuid,
  reported_lost_at timestamptz,
  lost_decision lost_decision,
  decided_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table tool_loans enable row level security;


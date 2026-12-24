-- 2. Company set-up (links are added later; every table starts locked)

-- Read: everyone signed in (name and phone). Write: Admin.
create table company (
  id uuid primary key default gen_random_uuid(),
  legal_name text not null,
  gstin text not null,
  pan text,
  state_code text not null,
  address text not null,
  phone text,
  email text,
  bank_name text,
  bank_account_no text,
  bank_ifsc text,
  logo_file_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table company enable row level security;

-- Read: everyone. Write: Admin.
create table offices (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  address text not null,
  phone text,
  location extensions.geography(Point,4326),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table offices enable row level security;

-- Read: everyone. Write: Admin.
create table app_settings (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  value jsonb not null,
  applies_from date not null,
  changed_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table app_settings enable row level security;

-- Read: Accounts, Admin. Write: Accounts proposes; Admin decides.
create table money_rules (
  id uuid primary key default gen_random_uuid(),
  kind rule_kind not null,
  value jsonb not null,
  applies_from date not null,
  status review_status not null default 'pending',
  reason text,
  proposed_by uuid not null,
  decided_by uuid,
  decided_at timestamptz,
  sent_back_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table money_rules enable row level security;

-- Read: Accounts, Admin. Write: database function only.
create table number_series (
  id uuid primary key default gen_random_uuid(),
  kind text not null,
  financial_year text not null,
  prefix text not null,
  next_number integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table number_series enable row level security;

-- Read: everyone. Write: Admin.
create table holidays (
  id uuid primary key default gen_random_uuid(),
  holiday_date date not null unique,
  name text not null,
  added_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table holidays enable row level security;

-- Read: Admin, Accounts. Write: Admin only.
create table period_locks (
  id uuid primary key default gen_random_uuid(),
  month date not null unique,
  locked_by uuid not null,
  locked_at timestamptz not null,
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table period_locks enable row level security;

-- Read: everyone. Write: owner only.
create table app_releases (
  id uuid primary key default gen_random_uuid(),
  platform text not null,
  version text not null,
  is_supported boolean not null default true,
  released_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table app_releases enable row level security;

-- Read: Admin. Write: Admin.
create table import_batches (
  id uuid primary key default gen_random_uuid(),
  kind text not null,
  file_id uuid not null,
  rows_total integer not null,
  rows_ok integer not null,
  errors jsonb,
  imported_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table import_batches enable row level security;


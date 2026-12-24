-- 8. Outsourced labour (links are added later; every table starts locked)

-- Read: supervisors, team workers, Admin, Accounts. Write: supervisor, or worker on the job.
create table outsourced_people (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  phone text,
  skill text not null,
  daily_wage numeric(10,2) not null,
  added_by uuid not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table outsourced_people enable row level security;

-- Read: job supervisor and team, Admin, Accounts. Write: worker or supervisor adds; supervisor verifies.
create table outsourced_attendance (
  id uuid primary key default gen_random_uuid(),
  person_id uuid not null,
  job_id uuid not null,
  work_date date not null,
  mark attendance_mark not null,
  hours numeric(4,2),
  work_done text,
  wage_amount numeric(10,2) not null,
  entered_by uuid not null,
  verified_by uuid,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table outsourced_attendance enable row level security;

-- Read: job supervisor, Admin, Accounts. Write: supervisor; a correction is a new row.
create table outsourced_payments (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  float_transaction_id uuid,
  amount numeric(12,2) not null,
  pay_mode pay_mode not null,
  paid_at timestamptz not null,
  paid_by uuid not null,
  proof_file_id uuid,
  correction_of_id uuid,
  correction_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table outsourced_payments enable row level security;

-- Read: same as the payment. Write: added with the payment.
create table outsourced_payment_days (
  id uuid primary key default gen_random_uuid(),
  payment_id uuid not null,
  attendance_id uuid not null unique,
  amount numeric(10,2) not null,
  created_at timestamptz not null default now()
);
alter table outsourced_payment_days enable row level security;


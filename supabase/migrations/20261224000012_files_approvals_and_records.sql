-- 11. Files, approvals and records (links are added later; every table starts locked)

-- Read: whoever may see the record that uses it. Write: uploader adds; never overwritten.
create table files (
  id uuid primary key default gen_random_uuid(),
  bucket text not null,
  path text not null,
  mime_type text not null,
  size_bytes integer not null,
  sha256 text not null,
  location extensions.geography(Point,4326),
  taken_at timestamptz,
  device_id uuid,
  uploaded_by uuid not null,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table files enable row level security;

-- Read: record owner, approvers, Admin. Write: added by approve and send back.
create table approvals (
  id uuid primary key default gen_random_uuid(),
  attendance_id uuid,
  work_log_id uuid,
  journey_id uuid,
  purchase_id uuid,
  job_request_id uuid,
  expense_claim_id uuid,
  step text not null,
  decision review_status not null,
  approved_amount numeric(12,2),
  reason text,
  decided_by uuid not null,
  created_at timestamptz not null default now()
);
alter table approvals enable row level security;

-- Read: asker, supervisor, Admin, Accounts for salary. Write: own asks; supervisor or Admin answers.
create table queries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  attendance_id uuid,
  attendance_edit_id uuid,
  salary_slip_id uuid,
  message text not null,
  answer text,
  answered_by uuid,
  answered_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table queries enable row level security;

-- Read: own only. Write: server adds; own marks read.
create table notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  type text not null,
  title text not null,
  body text not null,
  link_type text,
  link_id uuid,
  read_at timestamptz,
  pushed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table notifications enable row level security;

-- Read: the person's supervisor, Admin. Write: server adds; supervisor or Admin resolves.
create table alerts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  attendance_id uuid,
  job_id uuid,
  type text not null,
  resolved_at timestamptz,
  resolved_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table alerts enable row level security;

-- Read: Admin only. Write: database trigger only; never changed.
create table audit_log (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid,
  table_name text not null,
  row_id uuid not null,
  action text not null,
  old_data jsonb,
  new_data jsonb,
  created_at timestamptz not null default now()
);
alter table audit_log enable row level security;

-- Read: Admin, Accounts. Write: added on every download.
create table report_exports (
  id uuid primary key default gen_random_uuid(),
  report text not null,
  filters jsonb,
  file_id uuid,
  exported_by uuid not null,
  created_at timestamptz not null default now()
);
alter table report_exports enable row level security;


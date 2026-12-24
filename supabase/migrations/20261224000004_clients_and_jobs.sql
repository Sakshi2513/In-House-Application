-- 3. Clients and jobs (links are added later; every table starts locked)

-- Read: Admin, Accounts, supervisor of its jobs. Write: inspection app, Admin.
create table clients (
  id uuid primary key default gen_random_uuid(),
  external_ref text unique,
  name text not null,
  phone text not null,
  address text,
  gstin text,
  state_code text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table clients enable row level security;

-- Read: people on its jobs, Admin, Accounts. Write: inspection app, Admin.
create table client_sites (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null,
  external_ref text unique,
  name text not null,
  address text not null,
  location extensions.geography(Point,4326),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table client_sites enable row level security;

-- Read: everyone. Write: Admin.
create table work_types (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  default_unit text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table work_types enable row level security;

-- Read: its supervisor and team, Admin, Accounts. Write: Admin, inspection app; supervisor finishes.
create table jobs (
  id uuid primary key default gen_random_uuid(),
  job_code text not null unique,
  sales_order_no text unique,
  client_id uuid not null,
  site_id uuid not null,
  work_type_id uuid not null,
  supervisor_id uuid,
  source job_source not null,
  status job_status not null default 'new',
  description text,
  start_date date,
  job_value numeric(12,2),
  warranty_until date,
  parent_job_id uuid,
  held_reason held_reason,
  finished_at timestamptz,
  finished_by uuid,
  final_note text,
  created_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table jobs enable row level security;

-- Read: people on the job, Admin. Write: added on every status change.
create table job_status_events (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  from_status job_status,
  to_status job_status not null,
  reason text,
  reopen_reason reopen_reason,
  effective_from date,
  changed_by uuid not null,
  created_at timestamptz not null default now()
);
alter table job_status_events enable row level security;

-- Read: job supervisor, Admin, Accounts. Write: inspection app; Admin adds settlement note.
create table quotations (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  external_ref text not null,
  quotation_number text not null,
  version integer not null,
  total_amount numeric(12,2) not null,
  pdf_file_id uuid not null,
  change_note text,
  settlement_note text,
  received_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table quotations enable row level security;

-- Read: Admin. Write: inspection app connection only.
create table inspection_events (
  id uuid primary key default gen_random_uuid(),
  event_id text not null unique,
  event_type text not null,
  payload jsonb not null,
  job_id uuid,
  processed_at timestamptz,
  error text,
  created_at timestamptz not null default now()
);
alter table inspection_events enable row level security;

-- Read: the worker, job supervisor, Admin. Write: job supervisor, Admin.
create table job_assignments (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  worker_id uuid not null,
  assigned_by uuid not null,
  assigned_at timestamptz not null,
  busy_warning_shown boolean not null default false,
  removed_by uuid,
  removed_at timestamptz,
  removed_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table job_assignments enable row level security;

-- Read: the worker, job supervisor, Admin. Write: worker adds; supervisor decides.
create table job_requests (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  worker_id uuid not null,
  reason text not null,
  status request_status not null default 'pending',
  held_minutes integer,
  decided_by uuid,
  decided_at timestamptz,
  reject_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table job_requests enable row level security;

-- Read: both supervisors, Admin. Write: supervisor asks; Admin confirms.
create table job_handovers (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  from_supervisor_id uuid not null,
  to_supervisor_id uuid not null,
  reason text not null,
  status handover_status not null default 'pending',
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table job_handovers enable row level security;

-- Read: job supervisor, Admin, Accounts. Write: supervisor adds; Admin decides.
create table job_extras (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  description text not null,
  amount numeric(12,2) not null,
  photo_file_id uuid,
  status extra_status not null default 'sent_to_admin',
  reported_by uuid not null,
  decided_by uuid,
  decided_at timestamptz,
  decision_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table job_extras enable row level security;

-- Read: job supervisor, Admin, Accounts. Write: job supervisor, once.
create table job_signoffs (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null unique,
  client_name text not null,
  signature_file_id uuid not null,
  signed_at timestamptz not null,
  report_file_id uuid,
  sent_at timestamptz,
  collected_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table job_signoffs enable row level security;

-- Read: job supervisor and team, Admin, Accounts. Write: inspection app; supervisor adds finished photos.
create table job_photos (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  file_id uuid not null,
  kind text not null,
  created_at timestamptz not null default now()
);
alter table job_photos enable row level security;

-- Read: Admin, supervisor of the job. Write: Admin.
create table complaints (
  id uuid primary key default gen_random_uuid(),
  job_id uuid not null,
  received_on date not null,
  description text not null,
  in_warranty boolean not null,
  rework_job_id uuid,
  logged_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table complaints enable row level security;


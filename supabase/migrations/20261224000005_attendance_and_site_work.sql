-- 4. Attendance and site work (links are added later; every table starts locked)

-- Read: own, own team (supervisor), Admin, Accounts. Write: own selfies; supervisor and Admin approve.
create table attendance (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  work_date date not null,
  status day_status not null default 'not_started',
  device_id uuid,
  start_at timestamptz,
  start_file_id uuid,
  start_location extensions.geography(Point,4326),
  start_place text,
  start_accuracy_m numeric(8,1),
  end_at timestamptz,
  end_file_id uuid,
  end_location extensions.geography(Point,4326),
  end_place text,
  location_mocked boolean not null default false,
  hours_worked numeric(4,2),
  overtime_hours numeric(4,2) not null default 0,
  approval_status review_status not null default 'pending',
  approving_supervisor_id uuid,
  sent_at timestamptz,
  auto_closed_at timestamptz,
  is_flagged boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table attendance enable row level security;

-- Read: the person, their supervisor, Admin. Write: added on every change.
create table attendance_edits (
  id uuid primary key default gen_random_uuid(),
  attendance_id uuid not null,
  field text not null,
  old_value text,
  new_value text not null,
  reason text not null,
  edited_by uuid not null,
  after_approval boolean not null default false,
  created_at timestamptz not null default now()
);
alter table attendance_edits enable row level security;

-- Read: own, job supervisor, Admin. Write: own; supervisor confirms or moves.
create table site_visits (
  id uuid primary key default gen_random_uuid(),
  attendance_id uuid not null,
  job_id uuid not null,
  user_id uuid not null,
  arrived_at timestamptz not null,
  arrive_location extensions.geography(Point,4326),
  distance_from_site_m integer,
  is_far boolean not null default false,
  far_reason text,
  left_at timestamptz,
  day_share day_share,
  status visit_status not null default 'open',
  moved_by uuid,
  confirmed_by uuid,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table site_visits enable row level security;

-- Read: own, job supervisor, Admin. Write: own until approved.
create table work_logs (
  id uuid primary key default gen_random_uuid(),
  site_visit_id uuid not null,
  work_type_id uuid not null,
  description text not null,
  quantity numeric(12,3) not null,
  unit text not null,
  work_status work_status not null,
  approval_status review_status not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table work_logs enable row level security;

-- Read: same as the work log. Write: own until approved.
create table work_log_photos (
  id uuid primary key default gen_random_uuid(),
  work_log_id uuid not null,
  file_id uuid not null,
  created_at timestamptz not null default now()
);
alter table work_log_photos enable row level security;

-- Read: own, job supervisor, Admin. Write: worker adds; supervisor resolves.
create table problems (
  id uuid primary key default gen_random_uuid(),
  site_visit_id uuid not null,
  category text not null,
  description text,
  stops_work boolean not null default false,
  photo_file_id uuid,
  resolved_at timestamptz,
  resolved_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table problems enable row level security;

-- Read: own, own team (supervisor), Admin, Accounts. Write: supervisor, Admin.
create table day_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  work_date date not null,
  day_type day_type not null,
  portion numeric(3,2) not null default 1,
  reason text,
  entered_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table day_records enable row level security;

-- Read: own, supervisor, Admin. Write: supervisor picks one.
create table day_conflicts (
  id uuid primary key default gen_random_uuid(),
  attendance_id uuid not null,
  first_value jsonb not null,
  later_value jsonb not null,
  kept text,
  resolved_by uuid,
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table day_conflicts enable row level security;

-- Read: own, supervisor, Admin. Write: own adds; supervisor decides.
create table leave_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  leave_type day_type not null,
  from_date date not null,
  to_date date not null,
  half_day boolean not null default false,
  reason text not null,
  status request_status not null default 'pending',
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table leave_requests enable row level security;

-- Read: own, supervisor, Admin, Accounts. Write: Admin.
create table leave_balances (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  year smallint not null,
  allowed_days numeric(4,1) not null,
  comp_off_earned numeric(4,1) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table leave_balances enable row level security;


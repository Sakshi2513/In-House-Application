-- 1. People and sign-in (links are added later; every table starts locked)

-- Read: own, own team (supervisor), Admin, Accounts. Write: Admin; own language and notification setting.
create table profiles (
  id uuid primary key,
  employee_code text not null unique,
  full_name text not null,
  mobile_number text not null unique,
  role user_role not null,
  supervisor_id uuid,
  region_id uuid,
  photo_file_id uuid,
  address text,
  emergency_contact_name text,
  emergency_contact_phone text,
  id_proof_type text,
  id_proof_seen_by uuid,
  joined_on date not null,
  weekly_off smallint not null default 0,
  language text not null default 'en',
  notifications_on boolean not null default true,
  is_active boolean not null default true,
  must_change_password boolean not null default true,
  temp_password_expires_at timestamptz,
  failed_login_count smallint not null default 0,
  locked_until timestamptz,
  last_working_day date,
  deactivated_reason text,
  deactivated_at timestamptz,
  deactivated_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table profiles enable row level security;

-- Read: own, Admin, Accounts. Write: only through an approved change request.
create table bank_accounts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  account_holder text not null,
  bank_name text,
  account_number_enc bytea not null,
  account_last4 text not null,
  ifsc text not null,
  is_primary boolean not null default true,
  approved_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table bank_accounts enable row level security;

-- Read: own, Admin. Write: own adds; Admin decides.
create table change_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  field change_field not null,
  old_value jsonb,
  new_value jsonb not null,
  status request_status not null default 'pending',
  decided_by uuid,
  decided_at timestamptz,
  reject_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table change_requests enable row level security;

-- Read: own, Admin, team sync state (supervisor). Write: own phone.
create table devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  device_uid text not null,
  platform text not null,
  app_version text not null,
  push_token text,
  last_seen_at timestamptz,
  last_synced_at timestamptz,
  pending_count integer not null default 0,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table devices enable row level security;

-- Read: everyone. Write: Admin.
create table tracking_policies (
  id uuid primary key default gen_random_uuid(),
  version text not null unique,
  body text not null,
  effective_from date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table tracking_policies enable row level security;

-- Read: own, Admin. Write: own adds.
create table consents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  policy_id uuid not null,
  device_id uuid not null,
  camera_allowed boolean not null,
  location_allowed boolean not null,
  notifications_allowed boolean not null,
  accepted_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table consents enable row level security;

-- Read: everyone. Write: Admin.
create table regions (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  city text not null,
  supervisor_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table regions enable row level security;

-- Read: the worker, both supervisors, Admin. Write: Admin.
create table supervisor_moves (
  id uuid primary key default gen_random_uuid(),
  worker_id uuid not null,
  old_supervisor_id uuid not null,
  new_supervisor_id uuid not null,
  from_date date not null,
  moved_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table supervisor_moves enable row level security;

-- Read: both supervisors, Admin. Write: Admin.
create table supervisor_cover (
  id uuid primary key default gen_random_uuid(),
  supervisor_id uuid not null,
  cover_id uuid not null,
  from_date date not null,
  to_date date not null,
  set_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table supervisor_cover enable row level security;


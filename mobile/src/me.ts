// The signed-in person's own details and past days.
import type { Share } from './days'
import { ask } from './jobs'
import { photoLinks } from './proof'
import { supabase } from './supabase'

export type Profile = {
  employee_code: string; joined_on: string; address: string | null
  emergency_contact_name: string | null; emergency_contact_phone: string | null; supervisor_id: string | null
}
export type Supervisor = { full_name: string; mobile_number: string }

export async function loadProfile(userId: string) {
  const profile = await ask<Profile>(supabase.from('profiles')
    .select('employee_code, joined_on, address, emergency_contact_name, emergency_contact_phone, supervisor_id').eq('id', userId).single())
  const supervisor = profile.supervisor_id
    ? await ask<Supervisor | null>(supabase.from('profiles').select('full_name, mobile_number').eq('id', profile.supervisor_id).maybeSingle())
    : null
  return { profile, supervisor }
}

export type PastDay = {
  work_date: string; status: 'not_started' | 'working' | 'ended'; approval_status: 'pending' | 'approved' | 'sent_back'
  start_at: string | null; start_place: string | null; end_at: string | null; end_place: string | null; hours_worked: number | null
  start_selfie: { path: string } | null; end_selfie: { path: string } | null
  approvals: { reason: string | null }[]
  attendance_edits: { old_value: string | null; new_value: string; reason: string }[]
  site_visits: { id: string; arrived_at: string; left_at: string | null; day_share: Share | null; job: { job_code: string } | null }[]
}

export async function listDays(userId: string) {
  const days = await ask<PastDay[]>(supabase.from('attendance')
    .select('work_date, status, approval_status, start_at, start_place, end_at, end_place, hours_worked, '
      + 'start_selfie:files!attendance_start_file_id_fk(path), end_selfie:files!attendance_end_file_id_fk(path), approvals(reason), attendance_edits(old_value, new_value, reason), site_visits(id, arrived_at, left_at, day_share, job:jobs(job_code))')
    .eq('user_id', userId).order('work_date', { ascending: false }).limit(31))
  const paths = days.flatMap((d) => [d.start_selfie?.path, d.end_selfie?.path]).filter((path): path is string => !!path)
  return { days, links: await photoLinks(paths) }
}

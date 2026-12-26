// Days waiting for approval, what was done in them, and time at my jobs to confirm.
import { ask } from './jobs'
import { issueColumns, type Issue } from './material'
import { photoLinks } from './proof'
import { supabase } from './supabase'
import type { WorkStatus } from './work'

export type Share = 'full' | 'half' | 'quarter'
export const shareNames: Record<Share, string> = { full: 'Full day', half: 'Half', quarter: 'Quarter' }
export const decisionNames = { pending: 'Waiting', approved: 'Approved', sent_back: 'Sent back' }

export type TeamDay = {
  id: string; work_date: string; status: 'working' | 'ended'; approval_status: keyof typeof decisionNames
  start_at: string; hours_worked: number | null; is_flagged: boolean; auto_closed_at: string | null
  user: { full_name: string } | null
}
const dayColumns = 'id, work_date, status, approval_status, start_at, hours_worked, is_flagged, auto_closed_at, user:profiles!attendance_user_id_fk(full_name)'

// ended days that need a decision (or were approved lately), and days left open for more than 12 hours
export function listTeamDays(myId: string, approved: boolean) {
  const query = supabase.from('attendance').select(dayColumns).neq('user_id', myId).order('work_date', { ascending: false }).limit(50)
  const openBefore = new Date(Date.now() - 12 * 3_600_000).toISOString()
  return ask<TeamDay[]>(approved ? query.eq('approval_status', 'approved')
    : query.neq('approval_status', 'approved').or(`status.eq.ended,and(status.eq.working,start_at.lt.${openBefore})`))
}

export type DayDetail = TeamDay & {
  end_at: string | null; start_place: string | null; end_place: string | null
  start_selfie: { path: string } | null; end_selfie: { path: string } | null
  approvals: { reason: string | null }[]
  attendance_edits: { id: string; old_value: string | null; new_value: string; reason: string }[]
  site_visits: {
    id: string; arrived_at: string; left_at: string | null; is_far: boolean; far_reason: string | null; day_share: Share | null
    job: { job_code: string } | null
    work_logs: { id: string; description: string; quantity: number; unit: string; work_status: WorkStatus; work_log_photos: { file: { path: string } | null }[] }[]
    problems: { id: string; category: string; description: string }[]
    material_issues: Issue[]
  }[]
}

export async function loadTeamDay(id: string) {
  const day = await ask<DayDetail>(supabase.from('attendance').select(`${dayColumns}, end_at, start_place, end_place,
    start_selfie:files!attendance_start_file_id_fk(path), end_selfie:files!attendance_end_file_id_fk(path),
    approvals(reason), attendance_edits(id, old_value, new_value, reason),
    site_visits(id, arrived_at, left_at, is_far, far_reason, day_share, job:jobs(job_code),
      work_logs(id, description, quantity, unit, work_status, work_log_photos(file:files(path))),
      problems(id, category, description), material_issues(${issueColumns}))`)
    .eq('id', id).order('arrived_at', { referencedTable: 'site_visits' }).single())
  const paths = [day.start_selfie?.path, day.end_selfie?.path,
    ...day.site_visits.flatMap((v) => v.work_logs.flatMap((w) => w.work_log_photos.map((p) => p.file?.path)))]
    .filter((path): path is string => !!path)
  return { day, links: await photoLinks(paths) }
}

export const reviewDay = (id: string, approve: boolean, reason: string, shares: Record<string, Share>) =>
  ask(supabase.rpc('review_day', { p_day: id, p_approve: approve, p_reason: reason, p_shares: shares }))
export const correctDay = (id: string, hours: number, reason: string) => ask(supabase.rpc('correct_day', { p_day: id, p_hours: hours, p_reason: reason }))
export const closeDay = (id: string, hours: number, reason: string) => ask(supabase.rpc('close_day', { p_day: id, p_hours: hours, p_reason: reason }))

export type VisitToConfirm = { id: string; full_name: string; job_code: string; arrived_at: string; left_at: string; is_far: boolean }
export const listVisitsToConfirm = () => ask<VisitToConfirm[]>(supabase.rpc('visits_to_confirm'))
export const confirmVisit = (id: string) => ask(supabase.rpc('confirm_visit', { p_visit: id }))

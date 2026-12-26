// Temporary people who work at a site for a job, and their attendance.
import { ask } from './jobs'
import { supabase } from './supabase'

export type Mark = 'full' | 'half' | 'hours' | 'absent'
export const markNames: Record<Mark, string> = { full: 'Full day', half: 'Half day', hours: 'Some hours', absent: 'Absent' }
export type Helper = { id: string; full_name: string; skill: string; daily_wage: number; mark: Mark | null; hours: number | null; wage_amount: number | null }
export type HelperDay = { id: string; work_date: string; mark: Mark; hours: number | null; wage_amount: number; work_done: string | null; person: { full_name: string; skill: string } }

export const markText = (mark: Mark, hours: number | null) => (mark === 'hours' ? `${hours} hours` : markNames[mark])

export const listHelpers = (visitId: string) => ask<Helper[]>(supabase.rpc('outsourced_today', { p_visit: visitId }))
export const addHelper = (visitId: string, name: string, phone: string, skill: string, wage: number) =>
  ask(supabase.rpc('add_outsourced', { p_visit: visitId, p_name: name, p_phone: phone, p_skill: skill, p_daily_wage: wage }))
export const markHelper = (visitId: string, personId: string, mark: Mark, hours: number | null, work: string) =>
  ask(supabase.rpc('mark_outsourced', { p_visit: visitId, p_person: personId, p_mark: mark, p_hours: hours, p_work: work }))
export const listHelperDays = (jobId: string) => ask<HelperDay[]>(supabase.from('outsourced_attendance')
  .select('id, work_date, mark, hours, wage_amount, work_done, person:outsourced_people(full_name, skill)')
  .eq('job_id', jobId).order('work_date', { ascending: false }).limit(50))

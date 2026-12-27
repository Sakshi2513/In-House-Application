// Leave requests and the days that were named although not worked.
import { ask } from './jobs'
import { supabase } from './supabase'

export type LeaveType = 'leave' | 'comp_off'
export type DayType = LeaveType | 'week_off' | 'holiday' | 'office' | 'godown' | 'idle' | 'absent'
export const leaveNames: Record<LeaveType, string> = { leave: 'Leave', comp_off: 'Comp off' }
export const dayTypeNames: Record<DayType, string> = {
  ...leaveNames, week_off: 'Week off', holiday: 'Holiday', office: 'Office day', godown: 'Godown day', idle: 'Idle day', absent: 'Absent',
}
export const statusNames = { pending: 'Waiting', approved: 'Approved', rejected: 'Not approved' }

export type Leave = {
  id: string; user_id: string; leave_type: LeaveType; from_date: string; to_date: string; half_day: boolean; reason: string
  status: keyof typeof statusNames; user: { full_name: string } | null
}
export type NamedDay = { id: string; work_date: string; day_type: DayType; portion: number; reason: string | null; user: { full_name: string } | null }

const leaveColumns = 'id, user_id, leave_type, from_date, to_date, half_day, reason, status, user:profiles!leave_requests_user_id_fk(full_name)'
const dayColumns = 'id, work_date, day_type, portion, reason, user:profiles!day_records_user_id_fk(full_name)'

export const listMyLeave = (userId: string) => ask<Leave[]>(supabase.from('leave_requests')
  .select(leaveColumns).eq('user_id', userId).order('from_date', { ascending: false }).limit(20))
export const listMyNamedDays = (userId: string) => ask<NamedDay[]>(supabase.from('day_records')
  .select(dayColumns).eq('user_id', userId).order('work_date', { ascending: false }).limit(20))
// the access rules give a supervisor the team's requests only
export const listWaitingLeave = (myId: string) => ask<Leave[]>(supabase.from('leave_requests')
  .select(leaveColumns).eq('status', 'pending').neq('user_id', myId).order('from_date'))
export const listTeamNamedDays = (myId: string) => ask<NamedDay[]>(supabase.from('day_records')
  .select(dayColumns).neq('user_id', myId).order('work_date', { ascending: false }).limit(20))

export const askLeave = (type: LeaveType, from: string, to: string, half: boolean, reason: string) =>
  ask(supabase.rpc('ask_leave', { p_type: type, p_from: from, p_to: to, p_half: half, p_reason: reason }))
export const decideLeave = (id: string, approve: boolean) => ask(supabase.rpc('decide_leave', { p_id: id, p_approve: approve }))
export const recordDay = (userIds: string[], date: string, type: DayType, half: boolean, reason: string) =>
  ask(supabase.rpc('record_day', { p_users: userIds, p_date: date, p_type: type, p_half: half, p_reason: reason }))

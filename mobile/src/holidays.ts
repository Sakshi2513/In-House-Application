// Holidays, weekly off and the leave that is left.
import { ask } from './jobs'
import { supabase } from './supabase'

export const weekDays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday']

export type Holiday = { id: string; holiday_date: string; name: string }
export type Balance = { user_id: string; year: number; leave_left: number; comp_off_left: number }
export type Allowance = { user_id: string; year: number; allowed_days: number; comp_off_earned: number }

// from the first of this year onwards
export const listHolidays = () => ask<Holiday[]>(supabase.from('holidays')
  .select('id, holiday_date, name').gte('holiday_date', `${new Date().getFullYear()}-01-01`).order('holiday_date'))
export const addHoliday = (date: string, name: string, byId: string) => ask(supabase.from('holidays').insert({ holiday_date: date, name, added_by: byId }))
export const removeHoliday = (id: string) => ask(supabase.from('holidays').delete().eq('id', id))

// the access rules decide whose balances are returned
export const listBalances = () => ask<Balance[]>(supabase.from('v_leave_balance')
  .select('user_id, year, leave_left, comp_off_left').gte('year', new Date().getFullYear()).order('year'))
export const listAllowances = (userId: string) => ask<Allowance[]>(supabase.from('leave_balances')
  .select('user_id, year, allowed_days, comp_off_earned').eq('user_id', userId))
export const balanceText = (b: Balance) => `${b.year}: ${b.leave_left} leave · ${b.comp_off_left} comp off left`
export const weeklyOff = (userId: string) => ask<{ weekly_off: number }>(supabase.from('profiles').select('weekly_off').eq('id', userId).single())
export const setLeaveSetup = (userId: string, offDay: number, year: number, days: number, compOff: number) =>
  ask(supabase.rpc('set_leave_setup', { p_user: userId, p_weekly_off: offDay, p_year: year, p_days: days, p_comp_off: compOff }))

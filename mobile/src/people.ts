// Workers and supervisors, and what Admin can do with their sign-in.
import { call, type Role } from './account'
import { supabase } from './supabase'

export type Person = {
  id: string; full_name: string; employee_code: string; mobile_number: string; role: Role
  supervisor_id: string | null; joined_on: string; is_active: boolean; must_change_password: boolean; locked_until: string | null
}

export async function listPeople() {
  const { data, error } = await supabase.from('profiles')
    .select('id, full_name, employee_code, mobile_number, role, supervisor_id, joined_on, is_active, must_change_password, locked_until')
    .in('role', ['worker', 'supervisor']).order('full_name')
  if (error) throw new Error('No connection. Check the internet and try again.')
  return data as Person[]
}

export type NewPerson = { fullName: string; employeeCode: string; mobile: string; role: Role; supervisorId: string | null; joinedOn: string }

export const addPerson = (person: NewPerson) => call<{ password: string }>('people', { action: 'add', ...person })
export const resetPassword = (id: string) => call<{ password: string }>('people', { action: 'reset_password', id })
export const unlock = (id: string) => call('people', { action: 'unlock', id })
export const setLogin = (id: string, on: boolean, reason = '') => call('people', { action: 'set_login', id, on, reason })

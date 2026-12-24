// Sign in, sign out, password and own record.
import { FunctionsHttpError } from '@supabase/supabase-js'
import { supabase } from './supabase'

export type Role = 'worker' | 'supervisor' | 'admin' | 'accounts'
export type Me = { id: string; full_name: string; mobile_number: string; role: Role; must_change_password: boolean }
export const roleNames: Record<Role, string> = { worker: 'Site worker', supervisor: 'Supervisor', admin: 'Admin', accounts: 'Accounts' }

// Calls a server function and throws its message, ready to show.
export async function call<T>(name: string, body: object): Promise<T> {
  const { data, error } = await supabase.functions.invoke(name, { body })
  if (!error) return data as T
  if (error instanceof FunctionsHttpError) {
    const reply = await error.context.json().catch(() => null)
    if (reply?.error) throw new Error(reply.error)
  }
  throw new Error('No connection. Check the internet and try again.')
}

export async function signIn(mobile: string, password: string) {
  const { session } = await call<{ session: { access_token: string; refresh_token: string } }>('sign-in', { mobile, password })
  const { error } = await supabase.auth.setSession(session)
  if (error) throw new Error('Could not sign in. Try again.')
}

// The server ends old sessions when a password changes, so sign in again with the new one.
export async function changePassword(mobile: string, password: string) {
  await call('people', { action: 'change_password', password })
  await signIn(mobile, password)
}

export const signOut = () => supabase.auth.signOut({ scope: 'local' })

// The signed-in person's record, or null when nobody is signed in.
export async function loadMe(): Promise<Me | null> {
  const { data } = await supabase.auth.getSession()
  if (!data.session) return null
  const { data: me, error } = await supabase.from('profiles')
    .select('id, full_name, mobile_number, role, must_change_password')
    .eq('id', data.session.user.id).maybeSingle()
  if (error) throw new Error('No connection. Check the internet and try again.')
  // no record is visible once the office turns a login off
  if (!me) await signOut()
  return me as Me | null
}

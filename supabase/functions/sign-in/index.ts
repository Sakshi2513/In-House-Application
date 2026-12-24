// Mobile number and password in, session out. Five wrong tries lock the sign-in for 15 minutes.
import { loginEmail, readMobile } from '../_shared/rules.ts'
import { BAN_LOCKED, db, publicClient, reply, serve } from '../_shared/server.ts'

const WRONG = 'Wrong mobile number or password'
const LOCKED = 'Too many wrong passwords. Try again in 15 minutes, or ask the office to unlock you.'

serve(async (body) => {
  const mobile = readMobile(body.mobile)
  if (!mobile || typeof body.password !== 'string' || !body.password) return reply(400, { error: WRONG })

  const { data: person, error: readError } = await db.from('profiles')
    .select('id, is_active, locked_until, must_change_password, temp_password_expires_at')
    .eq('mobile_number', mobile).maybeSingle()
  if (readError) throw readError
  if (!person) return reply(401, { error: WRONG })
  if (!person.is_active) return reply(403, { error: 'Your login is turned off. Ask the office.' })
  if (person.locked_until && new Date(person.locked_until) > new Date()) return reply(423, { error: LOCKED })

  const { data, error } = await publicClient().auth.signInWithPassword({ email: loginEmail(mobile), password: body.password })
  if (error) {
    if (error.code !== 'invalid_credentials') return reply(error.status ?? 500, { error: 'Could not sign in. Try again.' })
    const { data: locked, error: countError } = await db.rpc('failed_sign_in', { p_user: person.id })
    if (countError) throw countError
    if (!locked) return reply(401, { error: WRONG })
    // also stops sign-in attempts that do not come through this function
    await db.auth.admin.updateUserById(person.id, { ban_duration: BAN_LOCKED })
    return reply(423, { error: LOCKED })
  }

  if (person.must_change_password && person.temp_password_expires_at && new Date(person.temp_password_expires_at) < new Date()) {
    return reply(403, { error: 'The temporary password has expired. Ask the office for a new one.' })
  }
  const { error: resetError } = await db.rpc('signed_in', { p_user: person.id })
  if (resetError) throw resetError
  return reply(200, { session: data.session, mustChangePassword: person.must_change_password })
})

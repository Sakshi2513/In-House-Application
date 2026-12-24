// Admin adds people and manages their sign-in; everyone uses change_password for their own.
import { expiryFrom, isGoodPassword, loginEmail, readId, readPerson, temporaryPassword } from '../_shared/rules.ts'
import { BAN_OFF, BAN_SWITCHED_OFF, type Body, db, reply, serve } from '../_shared/server.ts'

async function caller(req: Request) {
  const token = req.headers.get('Authorization')?.replace('Bearer ', '') ?? ''
  const { data } = await db.auth.getUser(token)
  if (!data.user) return null
  const { data: profile } = await db.from('profiles')
    .select('id, role, is_active, must_change_password, temp_password_expires_at')
    .eq('id', data.user.id).maybeSingle()
  return profile?.is_active ? profile : null
}

// Changes the sign-in itself after the database has accepted the change.
async function updateLogin(id: string, changes: { password?: string; ban_duration?: string }) {
  const { error } = await db.auth.admin.updateUserById(id, changes)
  if (error) throw error
}

const adminActions: Record<string, (actor: string, body: Body) => Promise<Response>> = {
  add: async (actor, body) => {
    const person = readPerson(body)
    if (typeof person === 'string') return reply(400, { error: person })
    const password = temporaryPassword()
    const created = await db.auth.admin.createUser({ email: loginEmail(person.mobile), password, email_confirm: true })
    if (created.error) return reply(409, { error: 'Could not add. Is this mobile number already in use?' })
    const id = created.data.user.id
    const { error } = await db.rpc('add_person', {
      p_actor: actor, p_id: id, p_code: person.employeeCode, p_name: person.fullName, p_mobile: person.mobile,
      p_role: person.role, p_supervisor: person.supervisorId, p_joined: person.joinedOn, p_expires: expiryFrom(new Date()),
    })
    if (error) {
      await db.auth.admin.deleteUser(id)
      return reply(409, { error: error.message })
    }
    return reply(200, { id, password })
  },

  reset_password: async (actor, body) => {
    const id = readId(body.id)
    if (!id) return reply(400, { error: 'Choose a person' })
    const { error } = await db.rpc('set_temporary_password', { p_actor: actor, p_id: id, p_expires: expiryFrom(new Date()) })
    if (error) return reply(409, { error: error.message })
    const password = temporaryPassword()
    await updateLogin(id, { password, ban_duration: BAN_OFF })
    return reply(200, { password })
  },

  unlock: async (actor, body) => {
    const id = readId(body.id)
    if (!id) return reply(400, { error: 'Choose a person' })
    const { error } = await db.rpc('unlock_person', { p_actor: actor, p_id: id })
    if (error) return reply(409, { error: error.message })
    await updateLogin(id, { ban_duration: BAN_OFF })
    return reply(200, { ok: true })
  },

  set_login: async (actor, body) => {
    const id = readId(body.id)
    if (!id || typeof body.on !== 'boolean') return reply(400, { error: 'Choose a person' })
    const reason = typeof body.reason === 'string' ? body.reason.trim().slice(0, 300) : ''
    const { error } = await db.rpc('set_login', { p_actor: actor, p_id: id, p_on: body.on, p_reason: reason })
    if (error) return reply(409, { error: error.message })
    await updateLogin(id, { ban_duration: body.on ? BAN_OFF : BAN_SWITCHED_OFF })
    return reply(200, { ok: true })
  },
}

serve(async (body, req) => {
  const user = await caller(req)
  if (!user) return reply(401, { error: 'Please sign in' })

  if (body.action === 'change_password') {
    if (user.must_change_password && user.temp_password_expires_at && new Date(user.temp_password_expires_at) < new Date()) {
      return reply(403, { error: 'The temporary password has expired. Ask the office for a new one.' })
    }
    if (!isGoodPassword(body.password)) return reply(400, { error: 'Use at least 8 characters' })
    await updateLogin(user.id, { password: body.password })
    const { error } = await db.rpc('password_changed', { p_user: user.id })
    if (error) throw error
    return reply(200, { ok: true })
  }

  const name = String(body.action ?? '')
  if (!Object.hasOwn(adminActions, name)) return reply(400, { error: 'Unknown action' })
  if (user.role !== 'admin' || user.must_change_password) return reply(403, { error: 'Only Admin can do this' })
  return adminActions[name](user.id, body)
})

// Sign-in rules with no server dependencies, so they can be tested on their own.
export const ROLES = ['worker', 'supervisor', 'admin', 'accounts'] as const

// A 10 digit Indian mobile number, or null.
export function readMobile(value: unknown) {
  const digits = String(value ?? '').replace(/[\s-]/g, '').replace(/^(\+91|0)(?=\d{10}$)/, '')
  return /^[6-9]\d{9}$/.test(digits) ? digits : null
}

// People sign in with a mobile number. Supabase needs an email, so one is made from it; nothing is ever sent.
export const loginEmail = (mobile: string) => `${mobile}@login.example.com`

export const isGoodPassword = (value: unknown): value is string =>
  typeof value === 'string' && value.length >= 8 && value.length <= 72

// Easy to read out: no 0, o, 1, l or i.
export function temporaryPassword() {
  const letters = 'abcdefghjkmnpqrstuvwxyz23456789'
  return Array.from(crypto.getRandomValues(new Uint32Array(10)), (n) => letters[n % letters.length]).join('')
}

export const TEMPORARY_PASSWORD_DAYS = 7
export const expiryFrom = (now: Date) => new Date(now.getTime() + TEMPORARY_PASSWORD_DAYS * 86_400_000).toISOString()

const isId = (value: unknown): value is string =>
  typeof value === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value)
export const readId = (value: unknown) => (isId(value) ? value : null)

const readText = (value: unknown, max: number) => (typeof value === 'string' ? value.trim().slice(0, max) : '')

// Everything needed to add a person, or a message saying what is wrong.
export function readPerson(body: Record<string, unknown>) {
  const fullName = readText(body.fullName, 100)
  const employeeCode = readText(body.employeeCode, 20)
  const mobile = readMobile(body.mobile)
  const role = ROLES.find((r) => r === body.role)
  const joinedOn = readText(body.joinedOn, 10)
  const supervisorId = readId(body.supervisorId)
  if (!fullName) return 'Enter the name'
  if (!employeeCode) return 'Enter the employee ID'
  if (!mobile) return 'Enter a 10 digit mobile number'
  if (!role) return 'Choose a role'
  if (!/^\d{4}-\d{2}-\d{2}$/.test(joinedOn) || Number.isNaN(Date.parse(joinedOn))) return 'Enter the joining date'
  if (role === 'worker' && !supervisorId) return 'Choose a supervisor'
  return { fullName, employeeCode, mobile, role, joinedOn, supervisorId: role === 'worker' ? supervisorId : null }
}

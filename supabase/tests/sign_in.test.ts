import assert from 'node:assert/strict'
import { test } from 'node:test'
import { expiryFrom, isGoodPassword, readId, readMobile, readPerson, temporaryPassword } from '../functions/_shared/rules.ts'

test('mobile numbers are read in the usual ways of writing them', () => {
  for (const value of ['9812345678', '98123 45678', '+91 98123-45678', '09812345678']) assert.equal(readMobile(value), '9812345678')
  for (const value of ['', '12345', '1812345678', '98123456789', null]) assert.equal(readMobile(value), null)
})

test('passwords need 8 to 72 characters', () => {
  assert.ok(isGoodPassword('12345678'))
  assert.ok(!isGoodPassword('1234567'))
  assert.ok(!isGoodPassword('a'.repeat(73)))
  assert.ok(!isGoodPassword(undefined))
})

test('temporary passwords are good, different and easy to read', () => {
  const made = new Set(Array.from({ length: 200 }, temporaryPassword))
  assert.equal(made.size, 200)
  for (const password of made) assert.match(password, /^[a-hjkmnp-z2-9]{10}$/)
})

test('a temporary password works for 7 days', () => {
  assert.equal(expiryFrom(new Date('2026-12-24T10:00:00Z')), '2026-12-31T10:00:00.000Z')
})

test('adding a person checks every field', () => {
  const supervisorId = '00000000-0000-0000-0000-000000000003'
  const good = { fullName: ' Ravi Patil ', employeeCode: '0123', mobile: '9812345678', role: 'worker', joinedOn: '2026-12-01', supervisorId }
  assert.deepEqual(readPerson(good), { ...good, fullName: 'Ravi Patil' })
  assert.equal(readPerson({ ...good, supervisorId: null }), 'Choose a supervisor')
  assert.equal(readPerson({ ...good, role: 'owner' }), 'Choose a role')
  assert.equal(readPerson({ ...good, mobile: '1' }), 'Enter a 10 digit mobile number')
  assert.equal(readPerson({ ...good, joinedOn: '2026-13-40' }), 'Enter the joining date')
  const admin = readPerson({ ...good, role: 'admin' })
  assert.ok(typeof admin !== 'string' && admin.supervisorId === null)
  assert.equal(readId('not-an-id'), null)
})

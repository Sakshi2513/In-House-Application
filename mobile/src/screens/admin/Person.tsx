import { useEffect, useState } from 'react'
import { Alert } from 'react-native'
import { roleNames } from '../../account'
import { showDate } from '../../dates'
import { listPeople, resetPassword, setLogin, unlock, type Person as PersonRecord } from '../../people'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Field, PasswordNote, Screen, useAction } from '../../ui'

// Asks before anything that changes how a person signs in.
const confirm = (title: string, message: string, onYes: () => void) =>
  Alert.alert(title, message, [{ text: 'Cancel', style: 'cancel' }, { text: title, onPress: onYes }])

export function Person({ route }: ScreenProps<'Person'>) {
  const { id } = route.params
  const [people, setPeople] = useState<PersonRecord[]>()
  const [password, setPassword] = useState('')
  const [reason, setReason] = useState('')
  const { busy, error, run } = useAction()

  const load = async () => setPeople(await listPeople())
  useEffect(() => { run(load) }, [id])

  const person = people?.find((p) => p.id === id)
  if (!person) {
    return (
      <Screen subtitle={error ? undefined : 'Loading…'}>
        <ErrorNote message={error} />
        {error ? <Button label="Try again" onPress={() => run(load)} busy={busy} quiet /> : null}
      </Screen>
    )
  }

  const locked = !!person.locked_until && new Date(person.locked_until) > new Date()
  const supervisor = people?.find((p) => p.id === person.supervisor_id)
  const signIn = !person.is_active ? 'Turned off' : locked ? 'Locked after 5 wrong tries' : person.must_change_password ? 'Waiting for first sign-in' : 'On'

  // runs the change, then shows the record as it now is
  const change = (action: () => Promise<unknown>) => run(async () => {
    setPassword('')
    await action()
    await load()
  })
  const newPassword = async () => setPassword((await resetPassword(id)).password)

  return (
    <Screen>
      <Card title={person.full_name} lines={[
        `${roleNames[person.role]} · ${person.employee_code}`,
        `Mobile: ${person.mobile_number}`,
        ...(supervisor ? [`Supervisor: ${supervisor.full_name}`] : []),
        `Joined: ${showDate(person.joined_on)}`,
        `Sign-in: ${signIn}`,
      ]} />
      {password ? <PasswordNote name={person.full_name} password={password} /> : null}
      <ErrorNote message={error} />
      {person.is_active ? (
        <>
          {locked ? <Button label="Unlock sign-in" busy={busy} onPress={() => change(() => unlock(id))} /> : null}
          <Button label="Reset password" busy={busy} quiet
            onPress={() => confirm('Reset password', 'The old password stops working.', () => change(newPassword))} />
          <Field label="Reason for turning the login off" value={reason} onChangeText={setReason} autoCapitalize="sentences" placeholder="For example, left the company" />
          <Button label="Turn login off" busy={busy} quiet
            onPress={() => confirm('Turn login off', `${person.full_name} will not be able to sign in. Old entries stay.`, () => change(() => setLogin(id, false, reason)))} />
        </>
      ) : (
        <Button label="Turn login on" busy={busy}
          onPress={() => confirm('Turn login on', 'A new temporary password is made.', () => change(async () => {
            await setLogin(id, true)
            await newPassword()
          }))} />
      )}
    </Screen>
  )
}

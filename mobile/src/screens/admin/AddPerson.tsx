import { useEffect, useState } from 'react'
import { roleNames } from '../../account'
import { readDate, today } from '../../dates'
import { addPerson, listPeople, type Person } from '../../people'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, PasswordNote, Screen, useAction } from '../../ui'

export function AddPerson({ navigation }: ScreenProps<'AddPerson'>) {
  const [fullName, setFullName] = useState('')
  const [employeeCode, setEmployeeCode] = useState('')
  const [mobile, setMobile] = useState('')
  const [role, setRole] = useState<'worker' | 'supervisor'>('worker')
  const [supervisorId, setSupervisorId] = useState<string | null>(null)
  const [joined, setJoined] = useState(today())
  const [supervisors, setSupervisors] = useState<Person[]>([])
  const [password, setPassword] = useState('')
  const { busy, error, run } = useAction()

  useEffect(() => {
    run(async () => setSupervisors((await listPeople()).filter((p) => p.role === 'supervisor' && p.is_active)))
  }, [])

  const submit = () => run(async () => {
    const added = await addPerson({ fullName, employeeCode, mobile, role, supervisorId, joinedOn: readDate(joined) })
    setPassword(added.password)
  })

  if (password) {
    return (
      <Screen subtitle={`${fullName} · ${employeeCode} · ${roleNames[role]}`}>
        <PasswordNote name={fullName} password={password} />
        <Button label="Done" onPress={() => navigation.goBack()} />
      </Screen>
    )
  }

  return (
    <Screen>
      <Choice label="Role" value={role} onChange={setRole}
        options={[{ value: 'worker', label: roleNames.worker }, { value: 'supervisor', label: roleNames.supervisor }]} />
      <Field label="Full name" value={fullName} onChangeText={setFullName} autoCapitalize="words" placeholder="Enter full name" />
      <Field label="Employee ID" value={employeeCode} onChangeText={setEmployeeCode} placeholder="Enter employee ID" />
      <Field label="Mobile number" value={mobile} onChangeText={setMobile} keyboardType="phone-pad" maxLength={15} placeholder="Enter mobile number" />
      {role === 'worker' ? (
        supervisors.length ? (
          <Choice label="Supervisor" value={supervisorId} onChange={setSupervisorId}
            options={supervisors.map((s) => ({ value: s.id, label: s.full_name }))} />
        ) : <ErrorNote message="Add a supervisor first." />
      ) : null}
      <Field label="Joining date" value={joined} onChangeText={setJoined} keyboardType="numbers-and-punctuation" placeholder="DD-MM-YYYY" />
      <ErrorNote message={error} />
      <Button label="Add and make a temporary password" onPress={submit} busy={busy} />
    </Screen>
  )
}

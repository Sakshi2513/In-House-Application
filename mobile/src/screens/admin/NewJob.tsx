import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { addJob, listClients, listWorkTypes, type Client, type WorkType } from '../../jobs'
import { listPeople, type Person } from '../../people'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'

export function NewJob({ navigation }: ScreenProps<'NewJob'>) {
  const [clients, setClients] = useState<Client[]>([])
  const [workTypes, setWorkTypes] = useState<WorkType[]>([])
  const [supervisors, setSupervisors] = useState<Person[]>([])
  const [clientId, setClientId] = useState<string | null>(null)
  const [siteId, setSiteId] = useState<string | null>(null)
  const [workTypeId, setWorkTypeId] = useState<string | null>(null)
  const [supervisorId, setSupervisorId] = useState<string | null>(null)
  const [salesOrderNo, setSalesOrderNo] = useState('')
  const [value, setValue] = useState('')
  const { busy, error, setError, run } = useAction()

  // reload on return, so a client, site or work type just added can be picked
  useFocusEffect(useCallback(() => {
    run(async () => {
      const [c, w, p] = await Promise.all([listClients(), listWorkTypes(), listPeople()])
      setClients(c)
      setWorkTypes(w)
      setSupervisors(p.filter((person) => person.role === 'supervisor' && person.is_active))
    })
  }, []))

  const client = clients.find((c) => c.id === clientId)

  function submit() {
    const amount = Number(value.replace(/,/g, ''))
    if (!clientId || !siteId || !workTypeId || !supervisorId) return setError('Choose the client, site, work type and supervisor')
    if (!salesOrderNo.trim()) return setError('Enter the Sales Order number')
    if (!(amount > 0)) return setError('Enter the job value')
    run(async () => {
      await addJob({ salesOrderNo: salesOrderNo.trim(), clientId, siteId, workTypeId, supervisorId, value: amount })
      navigation.goBack()
    })
  }

  return (
    <Screen subtitle="For jobs that do not come from the inspection app">
      <Choice label="Client" value={clientId} onChange={(id) => { setClientId(id); setSiteId(null) }}
        options={clients.map((c) => ({ value: c.id, label: c.name }))} />
      <Button label="Add a client" quiet onPress={() => navigation.navigate('AddClient')} />
      {client ? (
        <>
          <Choice label="Site" value={siteId} onChange={setSiteId} options={client.client_sites.map((s) => ({ value: s.id, label: s.name }))} />
          <Button label="Add a site" quiet onPress={() => navigation.navigate('AddClient', { clientId: client.id, clientName: client.name })} />
        </>
      ) : null}
      <Choice label="Work type" value={workTypeId} onChange={setWorkTypeId} options={workTypes.map((w) => ({ value: w.id, label: w.name }))} />
      {workTypes.length ? null : <Button label="Add a work type" quiet onPress={() => navigation.navigate('WorkTypes')} />}
      <Choice label="Supervisor" value={supervisorId} onChange={setSupervisorId} options={supervisors.map((s) => ({ value: s.id, label: s.full_name }))} />
      <Field label="Sales Order No." value={salesOrderNo} onChangeText={setSalesOrderNo} autoCapitalize="characters" placeholder="SO-23104" />
      <Field label="Job value (₹)" value={value} onChangeText={setValue} keyboardType="numeric" placeholder="Enter amount" />
      <ErrorNote message={error} />
      <Button label="Create job" onPress={submit} busy={busy} />
    </Screen>
  )
}

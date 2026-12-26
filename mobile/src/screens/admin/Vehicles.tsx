import { useEffect, useState } from 'react'
import { addVehicle, listVehicles, type CompanyVehicle } from '../../journeys'
import { Button, Card, ErrorNote, Field, Screen, useAction } from '../../ui'

export function Vehicles() {
  const [vehicles, setVehicles] = useState<CompanyVehicle[]>()
  const [regNumber, setRegNumber] = useState('')
  const [name, setName] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => setVehicles(await listVehicles())
  useEffect(() => { run(load) }, [])

  const add = () => {
    if (!regNumber.trim() || !name.trim()) return setError('Enter the number and the name')
    run(async () => {
      await addVehicle(regNumber.trim().toUpperCase(), name.trim())
      setRegNumber('')
      setName('')
      await load()
    })
  }

  return (
    <Screen subtitle={vehicles ? `${vehicles.length} vehicles` : 'Loading…'}>
      <Field label="Registration number" value={regNumber} onChangeText={setRegNumber} autoCapitalize="characters" placeholder="MH 12 AB 1234" />
      <Field label="Name" value={name} onChangeText={setName} autoCapitalize="sentences" placeholder="For example, Tempo" />
      <ErrorNote message={error} />
      <Button label="Add vehicle" busy={busy} onPress={add} />
      {vehicles?.map((v) => <Card key={v.id} title={v.name} lines={[v.reg_number]} />)}
    </Screen>
  )
}

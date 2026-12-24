import { useEffect, useState } from 'react'
import { addWorkType, listWorkTypes, type WorkType } from '../../jobs'
import { Button, Card, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'

const units = [{ value: 'sq ft', label: 'Square feet' }, { value: 'rft', label: 'Running feet' }, { value: 'nos', label: 'Numbers' }]

export function WorkTypes() {
  const [types, setTypes] = useState<WorkType[]>([])
  const [name, setName] = useState('')
  const [unit, setUnit] = useState('sq ft')
  const { busy, error, setError, run } = useAction()

  const load = async () => setTypes(await listWorkTypes())
  useEffect(() => { run(load) }, [])

  function add() {
    if (!name.trim()) return setError('Enter the name')
    run(async () => {
      await addWorkType(name.trim(), unit)
      setName('')
      await load()
    })
  }

  return (
    <Screen>
      <Field label="New work type" value={name} onChangeText={setName} autoCapitalize="sentences" placeholder="For example, Waterproofing" />
      <Choice label="Measured in" value={unit} onChange={setUnit} options={units} />
      <ErrorNote message={error} />
      <Button label="Add work type" onPress={add} busy={busy} />
      {types.map((type) => <Card key={type.id} title={type.name} lines={[`Measured in ${type.default_unit}`]} />)}
    </Screen>
  )
}

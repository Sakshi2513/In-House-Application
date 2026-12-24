import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { listPeople, type Person } from '../../people'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'

export function People({ navigation }: ScreenProps<'People'>) {
  const [people, setPeople] = useState<Person[]>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setPeople(await listPeople()))

  // reload every time the screen is shown again
  useFocusEffect(useCallback(() => { load() }, []))

  const supervisors = people?.filter((p) => p.role === 'supervisor') ?? []
  const workers = people?.filter((p) => p.role === 'worker') ?? []

  const card = (person: Person, detail: string) => (
    <Card key={person.id} title={person.full_name} onPress={() => navigation.navigate('Person', { id: person.id })}
      lines={person.is_active ? [detail] : [detail, 'Login turned off']} />
  )

  return (
    <Screen subtitle={people ? `${supervisors.length} supervisors · ${workers.length} site workers` : 'Loading…'}>
      <Button label="Add a person" onPress={() => navigation.navigate('AddPerson')} />
      <ErrorNote message={error} />
      {error ? <Button label="Try again" onPress={load} busy={busy} quiet /> : null}
      {supervisors.map((s) => card(s, `Supervisor · ${workers.filter((w) => w.supervisor_id === s.id).length} workers`))}
      {workers.map((w) => card(w, `Site worker · ${supervisors.find((s) => s.id === w.supervisor_id)?.full_name ?? 'No supervisor'}`))}
    </Screen>
  )
}

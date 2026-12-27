import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Text, View } from 'react-native'
import { date, readDate } from '../../dates'
import { addHoliday, balanceText, listBalances, listHolidays, removeHoliday, type Balance, type Holiday } from '../../holidays'
import { listPeople, type Person } from '../../people'
import type { ScreenProps } from '../../routes'
import { Button, Card, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function Holidays({ navigation, myId }: ScreenProps<'Holidays'> & { myId: string }) {
  const [holidays, setHolidays] = useState<Holiday[]>()
  const [people, setPeople] = useState<Person[]>([])
  const [balances, setBalances] = useState<Balance[]>([])
  const [day, setDay] = useState('')
  const [name, setName] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [h, p, b] = await Promise.all([listHolidays(), listPeople(), listBalances()])
    setHolidays(h)
    setPeople(p.filter((person) => person.is_active && (person.role === 'worker' || person.role === 'supervisor')))
    setBalances(b)
  }
  useFocusEffect(useCallback(() => { run(load) }, []))

  const save = () => {
    const on = readDate(day)
    if (!on) return setError('Write the date as DD-MM-YYYY')
    if (!name.trim()) return setError('Write the name of the holiday')
    run(async () => {
      await addHoliday(on, name.trim(), myId)
      setDay('')
      setName('')
      await load()
    })
  }

  const heading = (text: string) => <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>{text}</Text>
  const now = new Date().toISOString().slice(0, 10)

  return (
    <Screen subtitle={holidays ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {heading('Holidays')}
      {holidays?.map((h) => (
        <View key={h.id} style={{ gap: 8 }}>
          <Card title={h.name} lines={[`${date(h.holiday_date)} ${h.holiday_date.slice(0, 4)}`]} />
          {h.holiday_date >= now ? <Button label={`Remove ${h.name}`} quiet busy={busy} onPress={() => run(async () => { await removeHoliday(h.id); await load() })} /> : null}
        </View>
      ))}
      <Field label="Date (DD-MM-YYYY)" value={day} onChangeText={setDay} keyboardType="numbers-and-punctuation" />
      <Field label="Name" value={name} onChangeText={setName} autoCapitalize="words" placeholder="For example, Republic Day" />
      <Button label="Save holiday" busy={busy} onPress={save} />
      {heading('Weekly off and leave')}
      {people.map((p) => {
        const mine = balances.filter((b) => b.user_id === p.id)
        return <Card key={p.id} title={p.full_name} lines={mine.length ? mine.map(balanceText) : ['Leave not set']}
          onPress={() => navigation.navigate('PersonLeave', { id: p.id, name: p.full_name })} />
      })}
    </Screen>
  )
}

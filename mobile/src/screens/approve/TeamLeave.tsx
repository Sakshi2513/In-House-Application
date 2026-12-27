import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Text, View } from 'react-native'
import { date, readDate, today } from '../../dates'
import { balanceText, listBalances, type Balance } from '../../holidays'
import { dayTypeNames, decideLeave, leaveNames, listTeamNamedDays, listWaitingLeave, recordDay, type DayType, type Leave, type NamedDay } from '../../leave'
import { listPeople, type Person } from '../../people'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function TeamLeave({ myId, isAdmin }: { myId: string; isAdmin: boolean }) {
  const [requests, setRequests] = useState<Leave[]>()
  const [named, setNamed] = useState<NamedDay[]>([])
  const [balances, setBalances] = useState<Balance[]>([])
  const [team, setTeam] = useState<Person[]>([])
  // a person's id, or 'all' for everyone in the list
  const [who, setWho] = useState<string | null>(null)
  const [day, setDay] = useState(today())
  const [type, setType] = useState<DayType | null>(null)
  const [length, setLength] = useState<'full' | 'half'>('full')
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [r, n, people, b] = await Promise.all([listWaitingLeave(myId), listTeamNamedDays(myId), listPeople(), listBalances()])
    setBalances(b)
    setRequests(r)
    setNamed(n)
    setTeam(people.filter((p) => p.is_active && p.id !== myId && (isAdmin || p.role === 'worker')))
  }
  useFocusEffect(useCallback(() => { run(load) }, [myId]))

  const save = () => {
    const on = readDate(day)
    if (!who) return setError('Choose the person')
    if (!on) return setError('Write the date as DD-MM-YYYY')
    if (!type) return setError('Choose the type of day')
    if (!reason.trim()) return setError('Write the reason')
    run(async () => {
      await recordDay(who === 'all' ? team.map((p) => p.id) : [who], on, type, length === 'half', reason)
      setWho(null)
      setType(null)
      setReason('')
      await load()
    })
  }

  const heading = (text: string) => <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>{text}</Text>

  return (
    <Screen subtitle={requests ? `${requests.length} leave requests waiting` : 'Loading…'}>
      <ErrorNote message={error} />
      {requests?.map((r) => (
        <View key={r.id} style={{ gap: 8 }}>
          <Card title={`${r.user?.full_name ?? 'Team member'} · ${leaveNames[r.leave_type]}`}
            lines={[r.from_date === r.to_date ? `${date(r.from_date)}${r.half_day ? ' · half day' : ''}` : `${date(r.from_date)} to ${date(r.to_date)}`, r.reason,
              ...balances.filter((b) => b.user_id === r.user_id && r.from_date.startsWith(String(b.year))).map(balanceText)]} />
          <Button label="Approve" busy={busy} onPress={() => run(async () => { await decideLeave(r.id, true); await load() })} />
          <Button label="Reject" quiet busy={busy} onPress={() => run(async () => { await decideLeave(r.id, false); await load() })} />
        </View>
      ))}
      {heading('Record a day')}
      <Choice label="Person" value={who} onChange={setWho}
        options={[...(team.length > 1 ? [{ value: 'all', label: 'Everyone' }] : []), ...team.map((p) => ({ value: p.id, label: p.full_name }))]} />
      <Field label="Date (DD-MM-YYYY)" value={day} onChangeText={setDay} keyboardType="numbers-and-punctuation" />
      <Choice label="Type of day" options={Object.entries(dayTypeNames).map(([value, label]) => ({ value: value as DayType, label }))} value={type} onChange={setType} />
      <Choice label="How long" options={[{ value: 'full', label: 'Full day' }, { value: 'half', label: 'Half day' }]} value={length} onChange={setLength} />
      <Field label="Reason" value={reason} onChangeText={setReason} autoCapitalize="sentences" />
      <Button label="Save the day" busy={busy} onPress={save} />
      {named.length ? heading('Recorded lately') : null}
      {named.map((d) => (
        <Card key={d.id} title={`${d.user?.full_name ?? 'Team member'} · ${date(d.work_date)}`}
          lines={[`${dayTypeNames[d.day_type]}${d.portion === 1 ? '' : ' · half day'}`, d.reason ?? ''].filter(Boolean)} />
      ))}
    </Screen>
  )
}

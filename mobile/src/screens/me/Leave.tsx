import { useEffect, useState } from 'react'
import { Text } from 'react-native'
import { date, readDate } from '../../dates'
import { balanceText, listBalances, listHolidays, type Balance, type Holiday } from '../../holidays'
import { askLeave, dayTypeNames, leaveNames, listMyLeave, listMyNamedDays, statusNames, type Leave as Request, type LeaveType, type NamedDay } from '../../leave'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function Leave({ myId }: { myId: string }) {
  const [requests, setRequests] = useState<Request[]>()
  const [named, setNamed] = useState<NamedDay[]>([])
  const [balances, setBalances] = useState<Balance[]>([])
  const [holidays, setHolidays] = useState<Holiday[]>([])
  const [type, setType] = useState<LeaveType | null>(null)
  const [from, setFrom] = useState('')
  const [to, setTo] = useState('')
  const [length, setLength] = useState<'full' | 'half'>('full')
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [r, n, b, h] = await Promise.all([listMyLeave(myId), listMyNamedDays(myId), listBalances(), listHolidays()])
    setRequests(r)
    setNamed(n)
    // a supervisor also receives the team's balances
    setBalances(b.filter((balance) => balance.user_id === myId))
    setHolidays(h.filter((holiday) => holiday.holiday_date >= new Date().toISOString().slice(0, 10)))
  }
  useEffect(() => { run(load) }, [myId])

  const send = () => {
    const start = readDate(from)
    // a single day needs only one date
    const end = to.trim() ? readDate(to) : start
    if (!type) return setError('Choose leave or comp off')
    if (!start || !end) return setError('Write the date as DD-MM-YYYY')
    if (!reason.trim()) return setError('Write the reason')
    run(async () => {
      await askLeave(type, start, end, length === 'half', reason)
      setType(null)
      setFrom('')
      setTo('')
      setLength('full')
      setReason('')
      await load()
    })
  }

  const heading = (text: string) => <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>{text}</Text>

  return (
    <Screen subtitle={requests ? 'Your supervisor decides.' : 'Loading…'}>
      {balances.map((b) => <Card key={b.year} title={balanceText(b)} lines={[]} />)}
      <Choice label="Type" options={Object.entries(leaveNames).map(([value, label]) => ({ value: value as LeaveType, label }))} value={type} onChange={setType} />
      <Field label="From (DD-MM-YYYY)" value={from} onChangeText={setFrom} keyboardType="numbers-and-punctuation" />
      <Field label="Until (leave empty for one day)" value={to} onChangeText={setTo} keyboardType="numbers-and-punctuation" />
      <Choice label="How long" options={[{ value: 'full', label: 'Full day' }, { value: 'half', label: 'Half day' }]} value={length} onChange={setLength} />
      <Field label="Reason" value={reason} onChangeText={setReason} autoCapitalize="sentences" />
      <ErrorNote message={error} />
      <Button label="Send to supervisor" busy={busy} onPress={send} />
      {requests?.length ? heading('Your requests') : null}
      {requests?.map((r) => (
        <Card key={r.id} title={`${leaveNames[r.leave_type]} · ${statusNames[r.status]}`}
          lines={[r.from_date === r.to_date ? `${date(r.from_date)}${r.half_day ? ' · half day' : ''}` : `${date(r.from_date)} to ${date(r.to_date)}`, r.reason]} />
      ))}
      {holidays.length ? heading('Coming holidays') : null}
      {holidays.map((h) => <Card key={h.id} title={h.name} lines={[`${date(h.holiday_date)} ${h.holiday_date.slice(0, 4)}`]} />)}
      {named.length ? heading('Days recorded for you') : null}
      {named.map((d) => (
        <Card key={d.id} title={`${date(d.work_date)} · ${dayTypeNames[d.day_type]}`} lines={[d.portion === 1 ? 'Full day' : 'Half day', d.reason ?? ''].filter(Boolean)} />
      ))}
    </Screen>
  )
}

import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Text, View } from 'react-native'
import { date } from '../../dates'
import { decideFloat, giveFloat, listHolders, listRequests, payModeNames, setLimit, toBeGiven, type FloatRequest, type Holder, type PayMode } from '../../float'
import { rupees } from '../../jobs'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function OfficeFloat() {
  const [holders, setHolders] = useState<Holder[]>()
  const [requests, setRequests] = useState<FloatRequest[]>([])
  const [who, setWho] = useState<string | null>(null)
  const [limit, setLimitText] = useState('')
  const [mode, setMode] = useState<PayMode | null>('cash')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [h, r] = await Promise.all([listHolders(), listRequests()])
    setHolders(h)
    setRequests(r)
  }
  useFocusEffect(useCallback(() => { run(load) }, []))

  const act = (action: () => Promise<unknown>) => run(async () => { await action(); await load() })
  const name = (id: string) => holders?.find((h) => h.supervisor_id === id)?.full_name ?? 'Supervisor'
  const saveLimit = () => {
    if (!who) return setError('Choose the supervisor')
    if (!(Number(limit) >= 0) || !limit) return setError('Enter the limit')
    act(async () => {
      await setLimit(who, Number(limit))
      setWho(null)
      setLimitText('')
    })
  }
  const heading = (text: string) => <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>{text}</Text>
  const card = (r: FloatRequest, amount: number) => (
    <Card title={`${name(r.account.supervisor_id)} · ${rupees(amount)}`} lines={[r.reason, r.job?.job_code ?? '', date(r.created_at)].filter(Boolean)} />
  )
  const waiting = requests.filter((r) => r.status === 'pending')
  const give = requests.filter(toBeGiven)

  return (
    <Screen subtitle={holders ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {waiting.length ? heading('To approve') : null}
      {waiting.map((r) => (
        <View key={r.id} style={{ gap: 8 }}>
          {card(r, r.amount)}
          <Button label="Approve" busy={busy} onPress={() => act(() => decideFloat(r.id, true))} />
          <Button label="Reject" quiet busy={busy} onPress={() => act(() => decideFloat(r.id, false))} />
        </View>
      ))}
      {give.length ? heading('Approved, to be given') : null}
      {give.length ? <Choice label="Given as" value={mode} onChange={setMode}
        options={Object.entries(payModeNames).map(([value, label]) => ({ value: value as PayMode, label }))} /> : null}
      {give.map((r) => (
        <View key={r.id} style={{ gap: 8 }}>
          {card(r, r.approved_amount ?? r.amount)}
          <Button label="Money given" busy={busy} onPress={() => act(() => giveFloat(r.id, mode ?? 'cash', ''))} />
        </View>
      ))}
      {heading('Held by each supervisor')}
      {holders?.map((h) => (
        <Card key={h.supervisor_id} title={`${h.full_name} · ${rupees(h.balance)}`}
          lines={[h.limit_amount === null ? 'No limit set' : `Limit ${rupees(h.limit_amount)}`]} />
      ))}
      {heading('Set a limit')}
      <Choice label="Supervisor" value={who} onChange={setWho} options={(holders ?? []).map((h) => ({ value: h.supervisor_id, label: h.full_name }))} />
      <Field label="Limit (₹)" value={limit} onChangeText={setLimitText} keyboardType="decimal-pad" />
      <Button label="Save limit" quiet busy={busy} onPress={saveLimit} />
    </Screen>
  )
}

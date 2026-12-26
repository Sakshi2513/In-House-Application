import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Text, View } from 'react-native'
import { date } from '../../dates'
import { confirmFloat, entryNames, listEntries, listHolders, listRequests, payModeNames, type Entry, type FloatRequest, type Holder } from '../../float'
import { rupees } from '../../jobs'
import type { ScreenProps } from '../../routes'
import { Button, Card, colors, ErrorNote, Screen, useAction } from '../../ui'

const requestStates = { pending: 'Waiting for Admin', approved: 'Approved', rejected: 'Not approved' }

const unconfirmed = (e: Entry) => e.kind === 'given' && !e.received_at && !e.not_received_at

export function Float({ navigation }: ScreenProps<'Float'>) {
  const [mine, setMine] = useState<Holder>()
  const [entries, setEntries] = useState<Entry[]>([])
  const [requests, setRequests] = useState<FloatRequest[]>([])
  const { busy, error, run } = useAction()

  const load = async () => {
    const [holders, e, r] = await Promise.all([listHolders(), listEntries(), listRequests()])
    setMine(holders[0])
    setEntries(e)
    setRequests(r)
  }
  useFocusEffect(useCallback(() => { run(load) }, []))

  const answer = (id: string, received: boolean) => run(async () => { await confirmFloat(id, received); await load() })
  const heading = (text: string) => <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>{text}</Text>

  return (
    <Screen subtitle={mine ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {mine ? <Card title={`In your hands: ${rupees(mine.balance)}`}
        lines={[mine.limit_amount === null ? 'Admin has not set a limit' : `Limit ${rupees(mine.limit_amount)}`]} /> : null}
      {entries.filter(unconfirmed).map((e) => (
        <View key={e.id} style={{ gap: 8 }}>
          <Card title={`Money from the office: ${rupees(e.amount)}`}
            lines={[`${payModeNames[e.pay_mode ?? 'cash']} · ${date(e.txn_date)}`, 'Tap Received only after the money is with you.']} />
          <Button label="Received" busy={busy} onPress={() => answer(e.id, true)} />
          <Button label="Not received" quiet busy={busy} onPress={() => answer(e.id, false)} />
        </View>
      ))}
      <Button label="Ask for float" onPress={() => navigation.navigate('AskFloat')} />
      <Button label="Spent from the float" quiet onPress={() => navigation.navigate('SpendFloat')} />
      <Button label="Return money to the office" quiet onPress={() => navigation.navigate('ReturnFloat')} />
      {requests.length ? heading('Your requests') : null}
      {requests.slice(0, 5).map((r) => (
        <Card key={r.id} title={`${rupees(r.amount)} · ${requestStates[r.status]}`} lines={[r.reason, r.job?.job_code ?? '', date(r.created_at)].filter(Boolean)} />
      ))}
      {entries.length ? heading('Money in and out') : null}
      {entries.filter((e) => !unconfirmed(e)).map((e) => (
        <Card key={e.id} title={`${e.not_received_at ? 'Not received' : entryNames[e.kind]} · ${rupees(e.amount)}`} lines={[
          [date(e.txn_date), e.job?.job_code, e.purpose].filter(Boolean).join(' · '),
          e.kind === 'spent' && e.no_bill_reason ? `No bill: ${e.no_bill_reason}` : '',
        ].filter(Boolean)} />
      ))}
    </Screen>
  )
}

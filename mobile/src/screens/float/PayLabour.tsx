import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Text, View } from 'react-native'
import { date } from '../../dates'
import { listPayments, listUnpaid, payOutsourced, setWage, undoPayment, type Payment, type UnpaidDay } from '../../float'
import { rupees } from '../../jobs'
import { Button, Card, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

const marked = (d: UnpaidDay) => (d.mark === 'hours' ? `${d.hours} hours` : d.mark === 'half' ? 'Half day' : 'Full day')

export function PayLabour() {
  const [days, setDays] = useState<UnpaidDay[]>()
  const [payments, setPayments] = useState<Payment[]>([])
  // the wage or the undo reason being typed, by the day or payment it is for
  const [typed, setTyped] = useState<Record<string, string>>({})
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [d, p] = await Promise.all([listUnpaid(), listPayments()])
    setDays(d)
    setPayments(p)
  }
  useFocusEffect(useCallback(() => { run(load) }, []))

  const act = (action: () => Promise<unknown>) => run(async () => {
    await action()
    setTyped({})
    await load()
  })

  // one person's unpaid days on one job are paid together
  const byPerson: Record<string, UnpaidDay[]> = {}
  for (const d of days ?? []) (byPerson[`${d.job_id}:${d.person_id}`] ??= []).push(d)
  const groups = Object.values(byPerson)
  const undone = new Set(payments.map((p) => p.correction_of_id))
  const heading = (text: string) => <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>{text}</Text>

  return (
    <Screen subtitle={days ? 'Paid in cash from your float.' : 'Loading…'}>
      <ErrorNote message={error} />
      {days && !groups.length ? <Text style={{ color: colors.mute }}>Nothing is waiting to be paid.</Text> : null}
      {groups.map((group) => {
        const first = group[0]
        return (
          <View key={`${first.job_id}:${first.person_id}`} style={{ gap: 8 }}>
            {heading(`${first.full_name} · ${first.job_code}`)}
            {group.map((d) => (
              <View key={d.id} style={{ gap: 8 }}>
                <Card title={`${date(d.work_date)} · ${marked(d)} · ${rupees(d.wage_amount)}`} lines={[d.work_done ?? ''].filter(Boolean)} />
                <Field label="Change the wage (₹)" value={typed[d.id] ?? ''} onChangeText={(v) => setTyped({ ...typed, [d.id]: v })} keyboardType="decimal-pad" />
                {typed[d.id] ? <Button label="Save wage" quiet busy={busy} onPress={() => act(() => setWage(d.id, Number(typed[d.id])))} /> : null}
              </View>
            ))}
            <Button label={`Paid ${rupees(group.reduce((sum, d) => sum + d.wage_amount, 0))}`} busy={busy}
              onPress={() => act(() => payOutsourced(first.job_id, first.person_id))} />
          </View>
        )
      })}
      {payments.length ? heading('Paid lately') : null}
      {payments.filter((p) => !p.correction_of_id).map((p) => (
        <View key={p.id} style={{ gap: 8 }}>
          <Card title={`${p.txn?.purpose?.replace('Wage: ', '') ?? 'Wage'} · ${rupees(p.amount)}`}
            lines={[`${p.job?.job_code ?? ''} · ${date(p.paid_at)}`, undone.has(p.id) ? 'Undone' : ''].filter(Boolean)} />
          {undone.has(p.id) ? null : (
            <>
              <Field label="Reason, to undo" value={typed[p.id] ?? ''} onChangeText={(v) => setTyped({ ...typed, [p.id]: v })} autoCapitalize="sentences" />
              <Button label="Undo this payment" quiet busy={busy}
                onPress={() => (typed[p.id]?.trim() ? act(() => undoPayment(p.id, typed[p.id])) : setError('Write the reason'))} />
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

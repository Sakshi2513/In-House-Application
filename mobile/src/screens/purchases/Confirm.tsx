import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Image, Text, View } from 'react-native'
import { listWaitingPurchases, purchaseLines, reviewPurchase } from '../../purchases'
import { Button, Card, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function Confirm({ myId, isAdmin }: { myId: string; isAdmin: boolean }) {
  const [data, setData] = useState<Awaited<ReturnType<typeof listWaitingPurchases>>>()
  // the purchase opened for a decision
  const [openId, setOpenId] = useState<string>()
  const [amount, setAmount] = useState('')
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => setData(await listWaitingPurchases(myId, isAdmin))
  useFocusEffect(useCallback(() => { run(load) }, [myId]))

  const open = (id: string) => {
    setOpenId(openId === id ? undefined : id)
    setAmount('')
    setReason('')
    setError('')
  }

  const decide = (id: string, approve: boolean) => {
    if (!approve && !reason.trim()) return setError('Write the reason')
    // left empty means the whole bill
    const approved = amount.trim() ? Number(amount.replace(',', '.')) : null
    if (approve && approved !== null && !(approved > 0)) return setError('Check the amount')
    run(async () => {
      await reviewPurchase(id, approve, approved, reason)
      setOpenId(undefined)
      await load()
    })
  }

  return (
    <Screen subtitle={data ? `${data.purchases.length} waiting` : 'Loading…'}>
      <ErrorNote message={error} />
      {data?.purchases.map((p) => (
        <View key={p.id} style={{ gap: 8 }}>
          <Card title={`${p.user?.full_name ?? 'Team member'} · ${p.item_name} · ${p.visit?.job?.job_code ?? ''}`} lines={purchaseLines(p)} onPress={() => open(p.id)} />
          {p.duplicate_of_id ? <Text style={{ color: colors.bad }}>Check: the same shop, bill number and amount was sent before</Text> : null}
          {openId !== p.id ? null : (
            <>
              {p.bill && data.links[p.bill.path] ? <Image source={{ uri: data.links[p.bill.path] }} style={{ width: '100%', height: 360, borderRadius: 10 }} resizeMode="contain" /> : null}
              <Field label="Approve a different amount (optional)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" placeholder={String(p.amount)} />
              <Field label="Reason (needed to send back)" value={reason} onChangeText={setReason} autoCapitalize="sentences" />
              <Button label="Approve" busy={busy} onPress={() => decide(p.id, true)} />
              <Button label="Send back" quiet busy={busy} onPress={() => decide(p.id, false)} />
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

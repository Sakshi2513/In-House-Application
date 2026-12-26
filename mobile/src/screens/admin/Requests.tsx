import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Image, View } from 'react-native'
import { decideExtra, decideHandover, listAdminRequests } from '../../jobActions'
import { rupees } from '../../jobs'
import { Button, Card, ErrorNote, Field, Screen, useAction } from '../../ui'

export function Requests() {
  const [data, setData] = useState<Awaited<ReturnType<typeof listAdminRequests>>>()
  // the reason typed against one extra-work request
  const [note, setNote] = useState<{ id: string; text: string }>()
  const { busy, error, setError, run } = useAction()

  const load = async () => setData(await listAdminRequests())
  useFocusEffect(useCallback(() => { run(load) }, []))

  const decide = (action: () => Promise<unknown>) => run(async () => {
    await action()
    setNote(undefined)
    await load()
  })

  const waiting = data ? data.extras.length + data.handovers.length : 0

  return (
    <Screen subtitle={data ? `${waiting} waiting` : 'Loading…'}>
      <ErrorNote message={error} />
      {data?.extras.map((e) => {
        const text = note?.id === e.id ? note.text : ''
        return (
          <View key={e.id} style={{ gap: 8 }}>
            <Card title={`Extra work · ${e.job?.job_code ?? ''}`} lines={[e.description, `Estimate ${rupees(e.amount)}`, `Found by ${e.reporter?.full_name ?? 'the supervisor'}`]} />
            {e.photo && data.links[e.photo.path] ? <Image source={{ uri: data.links[e.photo.path] }} style={{ width: 140, height: 140, borderRadius: 10 }} /> : null}
            <Field label="Note (needed to decline)" value={text} onChangeText={(value) => setNote({ id: e.id, text: value })} autoCapitalize="sentences" />
            <Button label="Add as extra work" busy={busy} onPress={() => decide(() => decideExtra(e.id, true, text))} />
            <Button label="Decline" quiet busy={busy} onPress={() => (text.trim() ? decide(() => decideExtra(e.id, false, text)) : setError('Write the reason'))} />
          </View>
        )
      })}
      {data?.handovers.map((h) => (
        <View key={h.id} style={{ gap: 8 }}>
          <Card title={`Handover · ${h.job?.job_code ?? ''}`} lines={[`${h.from?.full_name} → ${h.to?.full_name}`, h.reason]} />
          <Button label="Confirm handover" busy={busy} onPress={() => decide(() => decideHandover(h.id, true))} />
          <Button label="Do not hand over" quiet busy={busy} onPress={() => decide(() => decideHandover(h.id, false))} />
        </View>
      ))}
    </Screen>
  )
}

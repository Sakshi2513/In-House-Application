import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { View } from 'react-native'
import { date, time } from '../../dates'
import { decideRequest, listWaitingRequests, type WaitingRequest } from '../../jobRequests'
import { Button, Card, ErrorNote, Field, Screen, useAction } from '../../ui'

export function JoinRequests() {
  const [requests, setRequests] = useState<WaitingRequest[]>()
  // the reason typed against one request
  const [note, setNote] = useState<{ id: string; text: string }>()
  const { busy, error, setError, run } = useAction()

  const load = async () => setRequests(await listWaitingRequests())
  useFocusEffect(useCallback(() => { run(load) }, []))

  const decide = (id: string, accept: boolean, reason: string) => run(async () => {
    await decideRequest(id, accept, reason)
    setNote(undefined)
    await load()
  })

  return (
    <Screen subtitle={requests ? `${requests.length} waiting` : 'Loading…'}>
      <ErrorNote message={error} />
      {requests?.map((r) => {
        const text = note?.id === r.id ? note.text : ''
        return (
          <View key={r.id} style={{ gap: 8 }}>
            <Card title={`${r.full_name} → ${r.job_code} · ${r.site}`} lines={[r.reason, `Asked ${date(r.created_at)} ${time(r.created_at)}`]} />
            <Field label="Reason (needed to refuse)" value={text} onChangeText={(value) => setNote({ id: r.id, text: value })} autoCapitalize="sentences" />
            <Button label="Accept" busy={busy} onPress={() => decide(r.id, true, '')} />
            <Button label="Refuse" quiet busy={busy} onPress={() => (text.trim() ? decide(r.id, false, text) : setError('Write the reason'))} />
          </View>
        )
      })}
    </Screen>
  )
}

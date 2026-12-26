import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Image, Text, View } from 'react-native'
import { closeJourney, flagNames, listWaitingJourneys, reviewJourney, type Journey } from '../../journeys'
import { photoLinks } from '../../proof'
import { Button, colors, ErrorNote, Field, Screen, useAction } from '../../ui'
import { JourneyCard } from './JourneyCard'

// start, end, and any fare receipt or fuel bills
const photosOf = (j: Journey) => [j.start_photo?.path, j.end_photo?.path, j.fare_photo?.path, ...j.fuel.map((f) => f.bill?.path)]
  .filter((path): path is string => !!path)

export function Review({ myId, isAdmin }: { myId: string; isAdmin: boolean }) {
  const [data, setData] = useState<{ journeys: Journey[]; links: Record<string, string> }>()
  // the journey opened for a decision
  const [openId, setOpenId] = useState<string>()
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    // a supervisor's own journeys go to Admin, so another supervisor's are not offered here
    const journeys = (await listWaitingJourneys(myId)).filter((j) => isAdmin || j.user?.role === 'worker')
    const links = await photoLinks(journeys.flatMap(photosOf))
    setData({ journeys, links })
  }
  useFocusEffect(useCallback(() => { run(load) }, [myId]))

  const decide = (action: () => Promise<unknown>) => run(async () => {
    await action()
    setOpenId(undefined)
    setReason('')
    await load()
  })
  const withReason = (action: () => Promise<unknown>) => (reason.trim() ? decide(action) : setError('Write the reason'))

  return (
    <Screen subtitle={data ? `${data.journeys.length} waiting` : 'Loading…'}>
      <ErrorNote message={error} />
      {data?.journeys.map((j) => (
        <View key={j.id} style={{ gap: 8 }}>
          <JourneyCard journey={j} name={j.user?.full_name} onPress={() => { setOpenId(openId === j.id ? undefined : j.id); setReason('') }} />
          {j.flags.length ? <Text style={{ color: colors.bad }}>Check: {j.flags.map((f) => flagNames[f] ?? f).join(', ')}</Text> : null}
          {openId !== j.id ? null : (
            <>
              <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
                {photosOf(j).map((path) => (data.links[path]
                  ? <Image key={path} source={{ uri: data.links[path] }} style={{ width: 140, height: 140, borderRadius: 10 }} /> : null))}
              </View>
              <Field label={j.ended_at ? 'Reason (needed to reject)' : 'Reason for closing'} value={reason} onChangeText={setReason} autoCapitalize="sentences" />
              {j.ended_at ? (
                <>
                  <Button label="Approve" busy={busy} onPress={() => decide(() => reviewJourney(j.id, true, ''))} />
                  <Button label="Reject" quiet busy={busy} onPress={() => withReason(() => reviewJourney(j.id, false, reason))} />
                </>
              ) : <Button label="Close this journey" quiet busy={busy} onPress={() => withReason(() => closeJourney(j.id, reason))} />}
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Alert, Linking, View } from 'react-native'
import { calculateDistance, cancelJourney, endJourney, listMyJourneys, setToll, type Journey } from '../../journeys'
import { FareForm, FuelForm } from './Bills'
import { PermissionOff } from '../../place'
import type { ScreenProps } from '../../routes'
import { Button, ErrorNote, Field, Screen, useAction } from '../../ui'
import { JourneyCard } from './JourneyCard'

export function Journeys({ navigation, myId }: ScreenProps<'Journeys'> & { myId: string }) {
  const [journeys, setJourneys] = useState<Journey[]>()
  // the journey whose toll is being typed
  const [tollFor, setTollFor] = useState<string>()
  const [toll, setTollText] = useState('')
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  const load = async () => setJourneys(await listMyJourneys(myId))
  useFocusEffect(useCallback(() => { run(load) }, [myId]))

  // reloads even after a failure: a journey is saved although its distance could not be worked out
  const change = (action: () => Promise<unknown>) => run(async () => {
    setPermissionOff(false)
    try {
      await action()
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    } finally {
      await load()
    }
  })

  const askCancel = () => Alert.alert('Cancel this journey', 'It stays on record and nothing is paid for it.', [
    { text: 'Keep it', style: 'cancel' },
    { text: 'Cancel journey', onPress: () => change(cancelJourney) },
  ])

  const saveToll = (id: string) => {
    const amount = Number(toll.replace(',', '.'))
    if (!toll.trim() || !(amount >= 0)) return setError('Enter the toll amount')
    change(async () => {
      await setToll(id, amount)
      setTollFor(undefined)
      setTollText('')
    })
  }

  const open = journeys?.find((j) => !j.ended_at)

  return (
    <Screen subtitle={journeys ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      {!journeys ? null : open ? (
        <>
          <JourneyCard journey={open} />
          <Button label="End journey (take a photo)" busy={busy} onPress={() => change(() => endJourney(myId))} />
          <Button label="Cancel journey" quiet onPress={askCancel} />
        </>
      ) : <Button label="Start a journey" onPress={() => navigation.navigate('StartJourney')} />}
      {journeys?.filter((j) => j.ended_at).map((j) => (
        <View key={j.id} style={{ gap: 8 }}>
          <JourneyCard journey={j} />
          {j.closed_by || j.claim_status !== 'submitted' ? null : (
            <>
              {j.distance_km === null ? <Button label="Calculate distance again" quiet busy={busy} onPress={() => change(() => calculateDistance(j.id))} /> : null}
              {tollFor === j.id ? (
                <>
                  <Field label="Toll (₹)" value={toll} onChangeText={setTollText} keyboardType="decimal-pad" />
                  <Button label="Save toll" busy={busy} onPress={() => saveToll(j.id)} />
                </>
              ) : <Button label={j.toll_amount ? 'Change toll' : 'Add toll'} quiet onPress={() => { setTollFor(j.id); setTollText('') }} />}
              {j.vehicle_type === 'hired' ? <FareForm journey={j} myId={myId} onSaved={() => run(load)} /> : null}
              {j.vehicle_type === 'company' ? <FuelForm journey={j} myId={myId} onSaved={() => run(load)} /> : null}
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

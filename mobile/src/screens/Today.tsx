// The day card on Home for site workers and supervisors.
import { useEffect, useState } from 'react'
import { Alert, Linking } from 'react-native'
import { endDay, loadDay, startDay, type Day } from '../day'
import { PermissionOff } from '../place'
import { Button, Card, ErrorNote, useAction } from '../ui'
import { Sites } from './Sites'

const time = (iso: string | null) => (iso ? new Date(iso).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' }) : '')
const at = (iso: string | null, place: string | null) => [time(iso), place].filter(Boolean).join(' · ')

export function Today({ userId, isWorker }: { userId: string; isWorker: boolean }) {
  // undefined while loading, null when today has not started
  const [day, setDay] = useState<Day | null>()
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, run } = useAction()

  const load = async () => setDay(await loadDay(userId))
  useEffect(() => { run(load) }, [userId])

  const mark = (action: (userId: string) => Promise<void>) => run(async () => {
    setPermissionOff(false)
    try {
      await action(userId)
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
    await load()
  })

  const askEnd = () => Alert.alert('End your day', 'Take your selfie to finish for today.', [
    { text: 'Cancel', style: 'cancel' },
    { text: 'Take selfie', onPress: () => mark(endDay) },
  ])

  return (
    <>
      {day === undefined ? null : day === null ? (
        <Card title="Your day: not started" lines={['Take your selfie to start.', 'Your selfie and location are saved only when you start and end the day.']} />
      ) : day.status === 'working' ? (
        <Card title="Working" lines={[`Started ${at(day.start_at, day.start_place)}`]} />
      ) : (
        <Card title="Day ended" lines={[`Started ${at(day.start_at, day.start_place)}`, `Ended ${at(day.end_at, day.end_place)}`, `${day.hours_worked} hours`]} />
      )}
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      {day === undefined ? (error ? <Button label="Try again" quiet busy={busy} onPress={() => run(load)} /> : null)
        : day === null ? <Button label="Start your day" busy={busy} onPress={() => mark(startDay)} />
        : day.status === 'working' ? <Button label="End your day" busy={busy} onPress={askEnd} />
        : null}
      <Sites userId={userId} working={day?.status === 'working'} isWorker={isWorker} />
    </>
  )
}

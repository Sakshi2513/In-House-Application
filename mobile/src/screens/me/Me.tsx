import { useEffect, useState } from 'react'
import { Linking } from 'react-native'
import { roleNames, type Me as Account } from '../../account'
import { showDate } from '../../dates'
import { loadProfile } from '../../me'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'

export function Me({ navigation, me }: ScreenProps<'Me'> & { me: Account }) {
  const [data, setData] = useState<Awaited<ReturnType<typeof loadProfile>>>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setData(await loadProfile(me.id)))
  useEffect(() => { load() }, [me.id])

  const marksDay = me.role === 'worker' || me.role === 'supervisor'
  const p = data?.profile

  return (
    <Screen subtitle={data || error ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {error ? <Button label="Try again" quiet busy={busy} onPress={load} /> : null}
      {p ? (
        <Card title={me.full_name} lines={[
          `${roleNames[me.role]} · ID ${p.employee_code}`,
          `Mobile: ${me.mobile_number}`,
          data.supervisor ? `Works under ${data.supervisor.full_name}` : '',
          `Joined: ${showDate(p.joined_on)}`,
          p.address ? `Address: ${p.address}` : '',
          p.emergency_contact_name ? `Emergency: ${p.emergency_contact_name} ${p.emergency_contact_phone ?? ''}` : '',
        ].filter(Boolean)} />
      ) : null}
      {data?.supervisor ? <Button label="Call my supervisor" quiet onPress={() => Linking.openURL(`tel:${data.supervisor!.mobile_number}`)} /> : null}
      {marksDay ? <Button label="My attendance" onPress={() => navigation.navigate('Attendance')} /> : null}
      {marksDay ? <Button label="Ask for leave" quiet onPress={() => navigation.navigate('Leave')} /> : null}
      <Button label="Change password" quiet onPress={() => navigation.navigate('ChangePassword')} />
      {marksDay ? (
        <Card title="What the app records" lines={[
          'A selfie with time and place when you start and end the day.',
          'Your place when you arrive at a site, and at the start and end of a journey.',
          'Photos of work, bills and receipts that you take.',
        ]} />
      ) : null}
    </Screen>
  )
}

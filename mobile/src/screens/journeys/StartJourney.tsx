import { useEffect, useState } from 'react'
import { Linking } from 'react-native'
import { startJourney, vehicleNames, type Vehicle } from '../../journeys'
import { PermissionOff } from '../../place'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'
import { listSites, type Site } from '../../visits'

export function StartJourney({ navigation, myId }: ScreenProps<'StartJourney'> & { myId: string }) {
  const [sites, setSites] = useState<Site[]>([])
  const [from, setFrom] = useState('Home')
  // a job's id, or 'other' when the place is typed
  const [to, setTo] = useState<string | null>(null)
  const [other, setOther] = useState('')
  const [vehicle, setVehicle] = useState<Vehicle | null>(null)
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  useEffect(() => { run(async () => setSites(await listSites())) }, [])

  const start = () => {
    const job = sites.find((s) => s.id === to)
    const destination = job ? `${job.job_code} ${job.site.name}` : other.trim()
    if (!from.trim()) return setError('Say where you are starting from')
    if (!to || !destination) return setError('Say where you are going')
    if (!vehicle) return setError('Choose the vehicle')
    run(async () => {
      setPermissionOff(false)
      try {
        if (await startJourney(myId, job?.id ?? null, vehicle, from, destination)) navigation.goBack()
      } catch (e) {
        setPermissionOff(e instanceof PermissionOff)
        throw e
      }
    })
  }

  return (
    <Screen subtitle="A photo and your location are saved now and when you end.">
      <Field label="From" value={from} onChangeText={setFrom} autoCapitalize="sentences" />
      <Choice label="To" options={[...sites.map((s) => ({ value: s.id, label: `${s.job_code} ${s.site.name}` })), { value: 'other', label: 'Other place' }]} value={to} onChange={setTo} />
      {to === 'other' ? <Field label="Place" value={other} onChangeText={setOther} autoCapitalize="sentences" /> : null}
      <Choice label="Vehicle" options={Object.entries(vehicleNames).map(([value, label]) => ({ value: value as Vehicle, label }))} value={vehicle} onChange={setVehicle} />
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Take photo and start" busy={busy} onPress={start} />
    </Screen>
  )
}

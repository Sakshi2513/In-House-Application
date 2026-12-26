import { useEffect, useState } from 'react'
import { Linking } from 'react-native'
import { listVehicles, startJourney, vehicleNames, type CompanyVehicle, type Vehicle } from '../../journeys'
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
  const [vehicles, setVehicles] = useState<CompanyVehicle[]>([])
  const [vehicleId, setVehicleId] = useState<string | null>(null)
  const [withName, setWithName] = useState('')
  const [withPhone, setWithPhone] = useState('')
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  useEffect(() => {
    run(async () => {
      const [s, v] = await Promise.all([listSites(), listVehicles()])
      setSites(s)
      setVehicles(v)
    })
  }, [])

  const start = () => {
    const job = sites.find((s) => s.id === to)
    const destination = job ? `${job.job_code} ${job.site.name}` : other.trim()
    if (!from.trim()) return setError('Say where you are starting from')
    if (!to || !destination) return setError('Say where you are going')
    if (!vehicle) return setError('Choose the vehicle')
    if (vehicle === 'company' && !vehicleId) return setError('Choose the company vehicle')
    run(async () => {
      setPermissionOff(false)
      try {
        const trip = { jobId: job?.id ?? null, from, to: destination, vehicle, vehicleId: vehicle === 'company' ? vehicleId : null, withName, withPhone }
        if (await startJourney(myId, trip)) navigation.goBack()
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
      {vehicle === 'company' ? (
        <Choice label="Which vehicle" options={vehicles.map((v) => ({ value: v.id, label: `${v.name} · ${v.reg_number}` }))} value={vehicleId} onChange={setVehicleId} />
      ) : null}
      {vehicle === 'company' && !vehicles.length ? <ErrorNote message="No company vehicle yet. Admin adds them under Vehicles." /> : null}
      <Field label="Travelled with (optional)" value={withName} onChangeText={setWithName} autoCapitalize="words" placeholder="Name" />
      {withName.trim() ? <Field label="Their mobile number" value={withPhone} onChangeText={setWithPhone} keyboardType="phone-pad" /> : null}
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Take photo and start" busy={busy} onPress={start} />
    </Screen>
  )
}

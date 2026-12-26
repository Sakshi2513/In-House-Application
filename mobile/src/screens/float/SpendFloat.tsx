import { useEffect, useState } from 'react'
import { Image, Linking } from 'react-native'
import { noBillReasons, spendFloat } from '../../float'
import { listJobs, type Job } from '../../jobs'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'

export function SpendFloat({ navigation, myId }: ScreenProps<'SpendFloat'> & { myId: string }) {
  const [jobs, setJobs] = useState<Job[]>([])
  // a job's id, or 'company' for spending that belongs to no job
  const [jobId, setJobId] = useState<string | null>(null)
  const [purpose, setPurpose] = useState('')
  const [amount, setAmount] = useState('')
  const [photo, setPhoto] = useState<Proof | null>(null)
  const [noBill, setNoBill] = useState<string | null>(null)
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  useEffect(() => { run(async () => setJobs((await listJobs()).filter((j) => j.status === 'new' || j.status === 'running'))) }, [])

  const addPhoto = () => run(async () => {
    setPermissionOff(false)
    try {
      const taken = await takeProof(myId, 'back')
      if (taken) {
        setPhoto(taken)
        setNoBill(null)
      }
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
  })

  const save = () => {
    if (!jobId) return setError('Choose the job, or Company')
    if (!purpose.trim()) return setError('Write what for')
    if (!(Number(amount) > 0)) return setError('Enter the amount')
    if (!photo && !noBill) return setError('Add the bill photo, or say why there is no bill')
    run(async () => {
      await spendFloat(jobId === 'company' ? null : jobId, purpose, Number(amount), noBill ?? '', photo)
      navigation.goBack()
    })
  }

  return (
    <Screen>
      <Choice label="Spent for" value={jobId} onChange={setJobId}
        options={[{ value: 'company', label: 'Company' }, ...jobs.map((j) => ({ value: j.id, label: `${j.job_code} ${j.site.name}` }))]} />
      <Field label="What for" value={purpose} onChangeText={setPurpose} autoCapitalize="sentences" placeholder="For example, Sealant" />
      <Field label="Amount (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
      {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
      <Button label={photo ? 'Take the photo again' : 'Add the bill photo'} quiet busy={busy} onPress={addPhoto} />
      {photo ? null : <Choice label="No bill? Say why" options={noBillReasons.map((r) => ({ value: r, label: r }))} value={noBill} onChange={setNoBill} />}
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Save" busy={busy} onPress={save} />
    </Screen>
  )
}

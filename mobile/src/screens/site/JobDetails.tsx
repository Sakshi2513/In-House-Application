import { useEffect, useState } from 'react'
import { Linking } from 'react-native'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'
import { loadJobDetails, type JobDetails as Details } from '../../visits'

const call = (phone: string) => Linking.openURL(`tel:${phone}`)

export function JobDetails({ route }: ScreenProps<'JobDetails'>) {
  const [job, setJob] = useState<Details | null>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setJob(await loadJobDetails(route.params.jobId)))
  useEffect(() => { load() }, [route.params.jobId])

  // the saved map place when the supervisor has set it, else the written address
  const openMap = (details: Details) => Linking.openURL(
    `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(details.lat === null ? details.address : `${details.lat},${details.lng}`)}`)

  return (
    <Screen subtitle={job === undefined && !error ? 'Loading…' : undefined}>
      <ErrorNote message={error} />
      {error ? <Button label="Try again" quiet busy={busy} onPress={load} /> : null}
      {job === null ? <ErrorNote message="This job is not given to you now." /> : null}
      {job ? (
        <>
          <Card title={`${job.job_code} · ${job.site}`} lines={[job.address, `Work: ${job.work_type}`, job.description ?? ''].filter(Boolean)} />
          <Button label="Open in maps" onPress={() => openMap(job)} />
          <Card title="Customer" lines={[`${job.customer} · ${job.customer_phone}`]} />
          <Button label="Call the customer" quiet onPress={() => call(job.customer_phone)} />
          <Card title="Supervisor" lines={[job.supervisor ?? 'None']} />
          {job.supervisor_phone ? <Button label="Call the supervisor" quiet onPress={() => call(job.supervisor_phone!)} /> : null}
          <Card title="Team on this job" lines={job.team.length ? job.team : ['Nobody added yet']} />
        </>
      ) : null}
    </Screen>
  )
}

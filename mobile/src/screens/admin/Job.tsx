import { useEffect, useState } from 'react'
import { loadJob, rupees, statusNames, type Job as JobRecord } from '../../jobs'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'

export function Job({ route }: ScreenProps<'Job'>) {
  const [job, setJob] = useState<JobRecord>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setJob(await loadJob(route.params.id)))

  useEffect(() => { load() }, [route.params.id])

  return (
    <Screen subtitle={job || error ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {error ? <Button label="Try again" onPress={load} busy={busy} quiet /> : null}
      {job ? (
        <Card title={`${job.job_code} · ${job.site.name}`} lines={[
          `Client: ${job.client.name}`,
          `Address: ${job.site.address}`,
          `Work: ${job.work_type.name}`,
          `Sales Order No.: ${job.sales_order_no ?? 'None'}`,
          `Supervisor: ${job.supervisor?.full_name ?? 'None'}`,
          `Status: ${statusNames[job.status]}`,
          `Job value: ${job.job_value === null ? 'Not set' : rupees(job.job_value)}`,
          job.source === 'admin' ? 'Created by Admin' : 'From the inspection app',
        ]} />
      ) : null}
    </Screen>
  )
}

import { useEffect, useState } from 'react'
import { Image, View } from 'react-native'
import { date, time } from '../../dates'
import { decisionNames, shareNames } from '../../days'
import { listDays, type PastDay } from '../../me'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'

const summary = (d: PastDay) => [
  d.status === 'ended' ? `${d.hours_worked} hours · ${decisionNames[d.approval_status]}` : 'Not ended',
  `${d.site_visits.length} site visits`,
]

export function Attendance({ myId }: { myId: string }) {
  const [data, setData] = useState<Awaited<ReturnType<typeof listDays>>>()
  const [openDate, setOpenDate] = useState<string>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setData(await listDays(myId)))
  useEffect(() => { load() }, [myId])

  return (
    <Screen subtitle={data ? `Last ${data.days.length} days` : error ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {error ? <Button label="Try again" quiet busy={busy} onPress={load} /> : null}
      {data?.days.map((d) => (
        <View key={d.work_date} style={{ gap: 8 }}>
          <Card title={date(d.work_date)} lines={summary(d)} onPress={() => setOpenDate(openDate === d.work_date ? undefined : d.work_date)} />
          {openDate !== d.work_date ? null : (
            <>
              <Card title="Day" lines={[
                d.start_at ? `Started ${time(d.start_at)}${d.start_place ? ` · ${d.start_place}` : ''}` : '',
                d.end_at ? `Ended ${time(d.end_at)}${d.end_place ? ` · ${d.end_place}` : ''}` : '',
                ...d.site_visits.map((v) => `${v.job?.job_code ?? 'Job'}: ${time(v.arrived_at)}${v.left_at ? ` to ${time(v.left_at)}` : ''}${v.day_share ? ` · ${shareNames[v.day_share]}` : ''}`),
                ...d.attendance_edits.map((e) => `Hours ${e.old_value === null ? '' : `changed from ${e.old_value} `}to ${e.new_value}: ${e.reason}`),
                ...d.approvals.flatMap((a) => (a.reason ? [`Supervisor: ${a.reason}`] : [])),
              ].filter(Boolean)} />
              <View style={{ flexDirection: 'row', gap: 8 }}>
                {[d.start_selfie?.path, d.end_selfie?.path].map((path) => (path && data.links[path]
                  ? <Image key={path} source={{ uri: data.links[path] }} style={{ width: 140, height: 140, borderRadius: 10 }} /> : null))}
              </View>
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

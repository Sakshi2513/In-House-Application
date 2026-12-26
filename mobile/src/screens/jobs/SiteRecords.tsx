// What the team wrote at this site: work done, material and problems, with photos.
import { useEffect, useState } from 'react'
import { Image, Text, View } from 'react-native'
import { materialLines } from '../../material'
import { listHelperDays, markText, type HelperDay } from '../../outsourced'
import { itemName } from '../../stock'
import { Button, Card, colors, ErrorNote, useAction } from '../../ui'
import { loadSiteRecords, workStatusNames } from '../../work'

const day = (iso: string) => new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })

export function SiteRecords({ jobId }: { jobId: string }) {
  const [records, setRecords] = useState<Awaited<ReturnType<typeof loadSiteRecords>>>()
  const [helpers, setHelpers] = useState<HelperDay[]>([])
  const { busy, error, run } = useAction()
  const load = () => run(async () => {
    const [site, days] = await Promise.all([loadSiteRecords(jobId), listHelperDays(jobId)])
    setRecords(site)
    setHelpers(days)
  })

  useEffect(() => { load() }, [jobId])

  const photos = (paths: (string | undefined)[]) => (
    <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
      {paths.map((path) => (path && records?.links[path] ? <Image key={path} source={{ uri: records.links[path] }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null))}
    </View>
  )

  return (
    <View style={{ gap: 8 }}>
      <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>Work, material and problems</Text>
      <ErrorNote message={error} />
      {helpers.map((h) => (
        <Card key={h.id} title={`Outsourced: ${h.person.full_name} · ${day(h.work_date)}`}
          lines={[`${h.person.skill} · ${markText(h.mark, h.hours)} · ₹ ${h.wage_amount}`, h.work_done ?? ''].filter(Boolean)} />
      ))}
      {records?.visits.length === 0 && !helpers.length ? <Text style={{ color: colors.mute }}>Nothing written yet.</Text> : null}
      {records?.visits.map((visit) => (
        <View key={visit.id} style={{ gap: 8 }}>
          {visit.work_logs.map((work) => (
            <View key={work.id} style={{ gap: 8 }}>
              <Card title={`${visit.user?.full_name ?? 'Team member'} · ${day(visit.arrived_at)}`}
                lines={[`${work.work_type.name} · ${work.quantity} ${work.unit} · ${workStatusNames[work.work_status]}`, work.description]} />
              {photos(work.work_log_photos.map((p) => p.file?.path))}
            </View>
          ))}
          {visit.material_issues.map((issue) => (
            <View key={issue.id} style={{ gap: 8 }}>
              <Card title={`Material: ${itemName(issue.item)}`}
                lines={[`${visit.user?.full_name ?? 'Team member'} · ${day(visit.arrived_at)}`, ...materialLines(issue)]} />
              {photos(issue.material_returns.map((r) => r.photo?.path))}
            </View>
          ))}
          {visit.problems.map((problem) => (
            <View key={problem.id} style={{ gap: 8 }}>
              <Card title={`Problem: ${problem.category}${problem.stops_work ? ' · work stopped' : ''}`}
                lines={[`${visit.user?.full_name ?? 'Team member'} · ${day(visit.arrived_at)}`, problem.description]} />
              {photos([problem.photo?.path])}
            </View>
          ))}
        </View>
      ))}
      <Button label="Refresh" quiet busy={busy} onPress={load} />
    </View>
  )
}

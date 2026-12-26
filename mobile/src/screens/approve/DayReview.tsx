import { useEffect, useState } from 'react'
import { Image, Text, View } from 'react-native'
import { date, time } from '../../dates'
import { closeDay, correctDay, decisionNames, loadTeamDay, reviewDay, shareNames, type DayDetail, type Share } from '../../days'
import { materialLines } from '../../material'
import type { ScreenProps } from '../../routes'
import { itemName } from '../../stock'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'
import { workStatusNames } from '../../work'

// a starting point the supervisor can change: the day split evenly between the visits
const suggested = (visits: DayDetail['site_visits']) => {
  const even: Share | undefined = visits.length === 1 ? 'full' : visits.length === 2 ? 'half' : visits.length <= 4 ? 'quarter' : undefined
  return Object.fromEntries(visits.flatMap((v) => { const share = v.day_share ?? even; return share ? [[v.id, share]] : [] }))
}

export function DayReview({ route, navigation }: ScreenProps<'DayReview'>) {
  const [data, setData] = useState<Awaited<ReturnType<typeof loadTeamDay>>>()
  const [shares, setShares] = useState<Record<string, Share>>({})
  const [hours, setHours] = useState('')
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const loaded = await loadTeamDay(route.params.id)
    setData(loaded)
    setShares(suggested(loaded.day.site_visits))
    setHours('')
    setReason('')
  }
  useEffect(() => { run(load) }, [route.params.id])

  const day = data?.day
  const photos = (paths: (string | undefined)[]) => (
    <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
      {paths.map((path) => (path && data?.links[path] ? <Image key={path} source={{ uri: data.links[path] }} style={{ width: 120, height: 120, borderRadius: 10 }} /> : null))}
    </View>
  )

  const approve = () => run(async () => {
    await reviewDay(route.params.id, true, reason, shares)
    navigation.goBack()
  })
  const sendBack = () => (reason.trim() ? run(async () => {
    await reviewDay(route.params.id, false, reason, {})
    navigation.goBack()
  }) : setError('Write the reason'))

  const saveHours = (action: typeof correctDay) => {
    const value = Number(hours.replace(',', '.'))
    if (!hours.trim() || !(value >= 0)) return setError('Enter the hours')
    if (!reason.trim()) return setError('Write the reason')
    run(async () => {
      await action(route.params.id, value, reason)
      await load()
    })
  }

  return (
    <Screen subtitle={day || error ? undefined : 'Loading…'}>
      {day ? (
        <>
          <Card title={`${day.user?.full_name ?? 'Team member'} · ${date(day.work_date)}`} lines={[
            `Started ${time(day.start_at)}${day.start_place ? ` · ${day.start_place}` : ''}`,
            day.end_at ? `Ended ${time(day.end_at)}${day.end_place ? ` · ${day.end_place}` : ''}` : 'Not ended',
            day.status === 'ended' ? `${day.hours_worked} hours · ${decisionNames[day.approval_status]}` : '',
            day.is_flagged ? 'Check: fake location was on' : '',
            ...day.attendance_edits.map((e) => (e.old_value === null ? `Closed with ${e.new_value} hours: ${e.reason}` : `Hours ${e.old_value} → ${e.new_value}: ${e.reason}`)),
            ...day.approvals.flatMap((a) => (a.reason ? [`Note: ${a.reason}`] : [])),
          ].filter(Boolean)} />
          {photos([day.start_selfie?.path, day.end_selfie?.path])}
          {day.site_visits.length === 0 ? <Text style={{ color: colors.mute }}>No site visit on this day.</Text> : null}
          {day.site_visits.map((v) => (
            <View key={v.id} style={{ gap: 8 }}>
              <Card title={v.job?.job_code ?? 'Another supervisor’s job'} lines={[
                `${time(v.arrived_at)}${v.left_at ? ` to ${time(v.left_at)}` : ' · not left'}`,
                v.is_far ? `Far from the site: ${v.far_reason}` : '',
                ...v.work_logs.map((w) => `Work: ${w.description} · ${w.quantity} ${w.unit} · ${workStatusNames[w.work_status]}`),
                ...v.problems.map((p) => `Problem (${p.category}): ${p.description}`),
                ...v.material_issues.map((i) => `Material: ${itemName(i.item)} · ${materialLines(i).join(', ')}`),
              ].filter(Boolean)} />
              {photos(v.work_logs.flatMap((w) => w.work_log_photos.map((p) => p.file?.path)))}
              {day.status === 'ended' ? (
                <Choice label="Share of the day" options={Object.entries(shareNames).map(([value, label]) => ({ value: value as Share, label }))}
                  value={shares[v.id] ?? null} onChange={(share) => setShares({ ...shares, [v.id]: share })} />
              ) : null}
            </View>
          ))}
          <Field label="Reason (to send back, change or close)" value={reason} onChangeText={setReason} autoCapitalize="sentences" />
          <ErrorNote message={error} />
          {day.status === 'ended' ? (
            <>
              <Button label={day.approval_status === 'approved' ? 'Approve again' : 'Approve'} busy={busy} onPress={approve} />
              <Button label="Send back" quiet busy={busy} onPress={sendBack} />
              <Field label="Correct the hours" value={hours} onChangeText={setHours} keyboardType="decimal-pad" placeholder={String(day.hours_worked)} />
              <Button label="Save the hours" quiet busy={busy} onPress={() => saveHours(correctDay)} />
            </>
          ) : (
            <>
              <Field label="Hours actually worked (up to 12)" value={hours} onChangeText={setHours} keyboardType="decimal-pad" />
              <Button label="Close this day" busy={busy} onPress={() => saveHours(closeDay)} />
            </>
          )}
        </>
      ) : <ErrorNote message={error} />}
    </Screen>
  )
}

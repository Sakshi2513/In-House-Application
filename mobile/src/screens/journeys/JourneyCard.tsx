// One journey as a card, the same for the traveller and the person approving.
import { rupees } from '../../jobs'
import { statusNames, type Journey } from '../../journeys'
import { Card } from '../../ui'

const when = (iso: string) => new Date(iso).toLocaleString('en-IN', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' })

export function JourneyCard({ journey, name, onPress }: { journey: Journey; name?: string; onPress?: () => void }) {
  const j = journey
  const money = j.distance_km === null ? (j.ended_at && !j.closed_by ? 'Distance not calculated yet' : '')
    : `${j.distance_km} km × ₹ ${j.ta_rate}${j.toll_amount ? ` + toll ${rupees(j.toll_amount)}` : ''} = ${rupees(j.amount ?? 0)}`
  return (
    <Card title={`${name ? `${name} · ` : ''}${j.from_label} → ${j.to_label}`} onPress={onPress} lines={[
      `Started ${when(j.started_at)}${j.start_place ? ` · ${j.start_place}` : ''}`,
      j.ended_at ? `Ended ${when(j.ended_at)}${j.end_place ? ` · ${j.end_place}` : ''}` : 'On the way',
      money,
      j.ended_at ? `${statusNames[j.claim_status]}${j.reject_reason ? `: ${j.reject_reason}` : ''}` : '',
    ].filter(Boolean)} />
  )
}

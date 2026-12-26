// One journey as a card, the same for the traveller and the person approving.
import { rupees } from '../../jobs'
import { payModeNames, statusNames, vehicleNames, type Journey } from '../../journeys'
import { Card } from '../../ui'

const when = (iso: string) => new Date(iso).toLocaleString('en-IN', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' })

export function JourneyCard({ journey, name, onPress }: { journey: Journey; name?: string; onPress?: () => void }) {
  const j = journey
  const toll = j.toll_amount ? ` + toll ${rupees(j.toll_amount)}` : ''
  const money = !j.ended_at || j.closed_by ? ''
    : j.vehicle_type === 'hired' ? (j.fare_amount === null ? 'Fare not added yet' : `Fare ${rupees(j.fare_amount)}${toll} = ${rupees(j.amount ?? 0)}`)
    : j.distance_km === null ? 'Distance not calculated yet'
    : j.vehicle_type === 'company' ? `${j.distance_km} km · no per km money${j.toll_amount ? ` · toll ${rupees(j.toll_amount)}` : ''}`
    : `${j.distance_km} km × ₹ ${j.ta_rate}${toll} = ${rupees(j.amount ?? 0)}`
  return (
    <Card title={`${name ? `${name} · ` : ''}${j.from_label} → ${j.to_label}`} onPress={onPress} lines={[
      `Started ${when(j.started_at)}${j.start_place ? ` · ${j.start_place}` : ''}`,
      j.ended_at ? `Ended ${when(j.ended_at)}${j.end_place ? ` · ${j.end_place}` : ''}` : 'On the way',
      `${vehicleNames[j.vehicle_type]}${j.vehicle ? ` · ${j.vehicle.reg_number}` : ''}`,
      ...j.companions.map((c) => `With ${c.name}${c.contact_number ? ` · ${c.contact_number}` : ''}`),
      money,
      ...j.fuel.map((f) => `Fuel ${f.litres} L · ${rupees(f.amount)} · ${payModeNames[f.pay_mode]} · ${f.odometer_km} km`),
      j.ended_at ? `${statusNames[j.claim_status]}${j.reject_reason ? `: ${j.reject_reason}` : ''}` : '',
    ].filter(Boolean)} />
  )
}

import { useEffect, useState } from 'react'
import { Text } from 'react-native'
import { listAllowances, setLeaveSetup, weekDays, weeklyOff, type Allowance } from '../../holidays'
import type { ScreenProps } from '../../routes'
import { Button, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function PersonLeave({ navigation, route }: ScreenProps<'PersonLeave'>) {
  const { id, name } = route.params
  const thisYear = new Date().getFullYear()
  const [allowances, setAllowances] = useState<Allowance[]>([])
  const [offDay, setOffDay] = useState<string | null>(null)
  const [year, setYear] = useState(String(thisYear))
  const [days, setDays] = useState('')
  const [compOff, setCompOff] = useState('0')
  const { busy, error, setError, run } = useAction()

  // fills the boxes with what is saved for the chosen year
  const show = (list: Allowance[], chosen: string) => {
    const saved = list.find((a) => String(a.year) === chosen)
    setYear(chosen)
    setDays(saved ? String(saved.allowed_days) : '')
    setCompOff(saved ? String(saved.comp_off_earned) : '0')
  }
  useEffect(() => {
    run(async () => {
      const [list, profile] = await Promise.all([listAllowances(id), weeklyOff(id)])
      setAllowances(list)
      setOffDay(String(profile.weekly_off))
      show(list, String(thisYear))
    })
  }, [id])

  const save = () => {
    if (offDay === null) return setError('Choose the weekly off')
    if (!days.trim() || !(Number(days) >= 0) || !(Number(compOff) >= 0)) return setError('Enter the number of days')
    run(async () => {
      await setLeaveSetup(id, Number(offDay), Number(year), Number(days), Number(compOff))
      navigation.goBack()
    })
  }

  return (
    <Screen subtitle={name}>
      <Choice label="Weekly off" value={offDay} onChange={setOffDay} options={weekDays.map((label, i) => ({ value: String(i), label }))} />
      <Choice label="Year" value={year} onChange={(chosen) => show(allowances, chosen)}
        options={[thisYear, thisYear + 1].map((y) => ({ value: String(y), label: String(y) }))} />
      <Field label="Leave days in the year" value={days} onChangeText={setDays} keyboardType="decimal-pad" />
      <Field label="Comp off days earned" value={compOff} onChangeText={setCompOff} keyboardType="decimal-pad" />
      <Text style={{ color: colors.mute }}>Leave recorded in the app is taken off these figures.</Text>
      <ErrorNote message={error} />
      <Button label="Save" busy={busy} onPress={save} />
    </Screen>
  )
}

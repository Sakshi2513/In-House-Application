import { useEffect, useState } from 'react'
import { Text, View } from 'react-native'
import { addHelper, listHelpers, markHelper, markNames, markText, type Helper, type Mark } from '../../outsourced'
import type { ScreenProps } from '../../routes'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

const number = (text: string) => Number(text.replace(',', '.'))

export function Labour({ route }: ScreenProps<'Labour'>) {
  const { visitId } = route.params
  const [people, setPeople] = useState<Helper[]>()
  // the person being marked
  const [openId, setOpenId] = useState<string>()
  const [mark, setMark] = useState<Mark | null>(null)
  const [hours, setHours] = useState('')
  const [work, setWork] = useState('')
  const [adding, setAdding] = useState(false)
  const [name, setName] = useState('')
  const [phone, setPhone] = useState('')
  const [skill, setSkill] = useState('')
  const [wage, setWage] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => setPeople(await listHelpers(visitId))
  useEffect(() => { run(load) }, [])

  const open = (person: Helper) => {
    setOpenId(openId === person.id ? undefined : person.id)
    setMark(person.mark)
    setHours(person.hours === null ? '' : String(person.hours))
    setWork('')
    setError('')
  }

  const saveMark = (personId: string) => {
    if (!mark) return setError('Choose present or absent')
    if (mark === 'hours' && !(number(hours) > 0)) return setError('Enter the hours')
    run(async () => {
      await markHelper(visitId, personId, mark, mark === 'hours' ? number(hours) : null, work)
      setOpenId(undefined)
      await load()
    })
  }

  const savePerson = () => {
    if (!name.trim() || !skill.trim()) return setError('Write the name and the skill')
    if (!(number(wage) > 0)) return setError('Enter the daily wage')
    run(async () => {
      await addHelper(visitId, name, phone, skill, number(wage))
      setName('')
      setPhone('')
      setSkill('')
      setWage('')
      setAdding(false)
      await load()
    })
  }

  return (
    <Screen subtitle={people ? 'Tap a name to mark today. The supervisor checks it.' : 'Loading…'}>
      <ErrorNote message={error} />
      {adding ? (
        <>
          <Field label="Name" value={name} onChangeText={setName} autoCapitalize="words" />
          <Field label="Mobile number (optional)" value={phone} onChangeText={setPhone} keyboardType="phone-pad" />
          <Field label="Skill" value={skill} onChangeText={setSkill} autoCapitalize="sentences" placeholder="Mason, helper, painter" />
          <Field label="Daily wage (₹)" value={wage} onChangeText={setWage} keyboardType="decimal-pad" />
          <Button label="Add to the list" busy={busy} onPress={savePerson} />
          <Button label="Cancel" quiet onPress={() => setAdding(false)} />
        </>
      ) : <Button label="Add a person" onPress={() => setAdding(true)} />}
      {people?.length === 0 ? <Text style={{ color: colors.mute }}>Nobody on the list yet.</Text> : null}
      {people?.map((person) => (
        <View key={person.id} style={{ gap: 8 }}>
          <Card title={person.full_name} onPress={() => open(person)} lines={[
            `${person.skill} · ₹ ${person.daily_wage} a day`,
            person.mark ? `Today: ${markText(person.mark, person.hours)} · ₹ ${person.wage_amount}` : 'Not marked today',
          ]} />
          {openId !== person.id ? null : (
            <>
              <Choice label="Today" options={Object.entries(markNames).map(([value, label]) => ({ value: value as Mark, label }))} value={mark} onChange={setMark} />
              {mark === 'hours' ? <Field label="Hours (up to 8)" value={hours} onChangeText={setHours} keyboardType="decimal-pad" /> : null}
              <Field label="Work done (optional)" value={work} onChangeText={setWork} autoCapitalize="sentences" />
              <Button label="Save" busy={busy} onPress={() => saveMark(person.id)} />
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

import { useState } from 'react'
import { Image, Linking } from 'react-native'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'
import { problemCategories, reportProblem, type ProblemCategory } from '../../work'

export function Problem({ route, navigation, myId }: ScreenProps<'Problem'> & { myId: string }) {
  const [category, setCategory] = useState<ProblemCategory | null>(null)
  const [description, setDescription] = useState('')
  const [stops, setStops] = useState<'no' | 'yes' | null>(null)
  const [photo, setPhoto] = useState<Proof | null>(null)
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  const addPhoto = () => run(async () => {
    setPermissionOff(false)
    try {
      const taken = await takeProof(myId, 'back')
      if (taken) setPhoto(taken)
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
  })

  const save = () => {
    if (!category) return setError('Choose what happened')
    if (!description.trim()) return setError('Write what happened')
    if (!stops) return setError('Say whether this stops work')
    run(async () => {
      await reportProblem(route.params.visitId, category, description, stops === 'yes', photo)
      navigation.goBack()
    })
  }

  return (
    <Screen>
      <Choice label="What happened?" options={problemCategories.map((c) => ({ value: c, label: c }))} value={category} onChange={setCategory} />
      <Field label="Note" value={description} onChangeText={setDescription} autoCapitalize="sentences" multiline placeholder="For example, customer is not at home" />
      <Choice label="Does this stop work?" options={[{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }]} value={stops} onChange={setStops} />
      {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
      <Button label={photo ? 'Take the photo again' : 'Add a photo (optional)'} quiet busy={busy} onPress={addPhoto} />
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Report problem" busy={busy} onPress={save} />
    </Screen>
  )
}

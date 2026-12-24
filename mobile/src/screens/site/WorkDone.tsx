import { useEffect, useState } from 'react'
import { Image, Linking, Pressable, View } from 'react-native'
import { listWorkTypes, type WorkType } from '../../jobs'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'
import { saveWork, workStatusNames, type WorkStatus } from '../../work'

export function WorkDone({ route, navigation, myId }: ScreenProps<'WorkDone'> & { myId: string }) {
  const [types, setTypes] = useState<WorkType[]>([])
  const [typeId, setTypeId] = useState<string | null>(null)
  const [description, setDescription] = useState('')
  const [quantity, setQuantity] = useState('')
  const [status, setStatus] = useState<WorkStatus | null>(null)
  const [photos, setPhotos] = useState<Proof[]>([])
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  useEffect(() => {
    run(async () => {
      const list = await listWorkTypes()
      setTypes(list)
      setTypeId(list.find((t) => t.name === route.params.workType)?.id ?? null)
    })
  }, [])

  const addPhoto = () => run(async () => {
    setPermissionOff(false)
    try {
      const photo = await takeProof(myId, 'back')
      if (photo) setPhotos((old) => [...old, photo])
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
  })

  const amount = Number(quantity.replace(',', '.'))
  const unit = types.find((t) => t.id === typeId)?.default_unit

  const save = () => {
    if (!typeId) return setError('Choose the type of work')
    if (!description.trim()) return setError('Write what was done')
    if (!quantity.trim() || !(amount >= 0)) return setError('Enter the quantity done')
    if (!status) return setError('Choose the status')
    if (!photos.length) return setError('Add at least one photo')
    run(async () => {
      await saveWork(route.params.visitId, typeId, description, amount, status, photos)
      navigation.goBack()
    })
  }

  return (
    <Screen>
      <Choice label="Type of work" options={types.map((t) => ({ value: t.id, label: t.name }))} value={typeId} onChange={setTypeId} />
      <Field label="What was done" value={description} onChangeText={setDescription} autoCapitalize="sentences" multiline />
      <Field label={unit ? `Quantity done (${unit})` : 'Quantity done'} value={quantity} onChangeText={setQuantity} keyboardType="decimal-pad" />
      <Choice label="Status" options={Object.entries(workStatusNames).map(([value, label]) => ({ value: value as WorkStatus, label }))} value={status} onChange={setStatus} />
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
        {photos.map((photo) => (
          <Pressable key={photo.path} onLongPress={() => setPhotos((old) => old.filter((p) => p !== photo))} accessibilityLabel="Photo. Hold to remove.">
            <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} />
          </Pressable>
        ))}
      </View>
      <Button label={photos.length ? 'Add another photo (hold one to remove)' : 'Add a photo of the work'} quiet busy={busy} onPress={addPhoto} />
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Save work" busy={busy} onPress={save} />
    </Screen>
  )
}

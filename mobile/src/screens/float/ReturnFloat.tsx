import { useState } from 'react'
import { Image, Linking } from 'react-native'
import { returnFloat } from '../../float'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import type { ScreenProps } from '../../routes'
import { Button, ErrorNote, Field, Screen, useAction } from '../../ui'

export function ReturnFloat({ navigation, myId }: ScreenProps<'ReturnFloat'> & { myId: string }) {
  const [amount, setAmount] = useState('')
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

  const send = () => {
    if (!(Number(amount) > 0)) return setError('Enter the amount')
    if (!photo) return setError('Add a photo of the handover')
    run(async () => {
      await returnFloat(Number(amount), photo)
      navigation.goBack()
    })
  }

  return (
    <Screen subtitle="Money you hand back to the office.">
      <Field label="Amount (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
      {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
      <Button label={photo ? 'Take the photo again' : 'Photo of the handover'} quiet busy={busy} onPress={addPhoto} />
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Send" busy={busy} onPress={send} />
    </Screen>
  )
}

import { useEffect, useState } from 'react'
import { Image, Linking, Text, View } from 'react-native'
import { backNames, listTaken, materialLines, returnMaterial, stillWithYou, takeMaterial, type Back, type Issue } from '../../material'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import type { ScreenProps } from '../../routes'
import { itemName, listStock, type Item } from '../../stock'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

const number = (text: string) => Number(text.replace(',', '.'))

export function Material({ route, myId }: ScreenProps<'Material'> & { myId: string }) {
  const { visitId, jobId } = route.params
  const [items, setItems] = useState<Item[]>([])
  const [taken, setTaken] = useState<Issue[]>()
  const [itemId, setItemId] = useState<string | null>(null)
  const [quantity, setQuantity] = useState('')
  // the material something is being recorded against
  const [openId, setOpenId] = useState<string>()
  const [kind, setKind] = useState<Back | null>(null)
  const [backQuantity, setBackQuantity] = useState('')
  const [reason, setReason] = useState('')
  const [photo, setPhoto] = useState<Proof | null>(null)
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [stock, mine] = await Promise.all([listStock(), listTaken(myId, jobId)])
    setItems(stock)
    setTaken(mine)
  }
  useEffect(() => { run(load) }, [])

  const item = items.find((i) => i.id === itemId)

  const take = () => {
    if (!itemId) return setError('Choose the item')
    if (!(number(quantity) > 0)) return setError('Enter the quantity')
    run(async () => {
      await takeMaterial(visitId, itemId, number(quantity))
      setItemId(null)
      setQuantity('')
      await load()
    })
  }

  const open = (id: string) => {
    setOpenId(openId === id ? undefined : id)
    setKind(null)
    setBackQuantity('')
    setReason('')
    setPhoto(null)
    setError('')
  }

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

  const save = (issueId: string) => {
    if (!kind) return setError('Choose what happened')
    if (!(number(backQuantity) > 0)) return setError('Enter the quantity')
    if (kind === 'damaged' && !reason.trim()) return setError('Say how it was damaged')
    run(async () => {
      await returnMaterial(visitId, issueId, kind, number(backQuantity), reason, photo)
      setOpenId(undefined)
      await load()
    })
  }

  return (
    <Screen subtitle={taken ? undefined : 'Loading…'}>
      <Choice label="Item from godown" value={itemId} onChange={setItemId}
        options={items.filter((i) => i.quantity > 0).map((i) => ({ value: i.id, label: `${itemName(i)} (${i.quantity} ${i.unit})` }))} />
      <Field label={item ? `Quantity taken (${item.unit})` : 'Quantity taken'} value={quantity} onChangeText={setQuantity} keyboardType="decimal-pad" />
      <Button label="Save material taken" busy={busy} onPress={take} />
      <Text style={{ color: colors.mute }}>Not in the list? Ask Admin to add it to the godown.</Text>
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      {taken?.length ? <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>Taken for this job (tap to return or report damage)</Text> : null}
      {taken?.map((issue) => (
        <View key={issue.id} style={{ gap: 8 }}>
          <Card title={itemName(issue.item)} lines={materialLines(issue)} onPress={stillWithYou(issue) > 0 ? () => open(issue.id) : undefined} />
          {openId !== issue.id ? null : (
            <>
              <Choice label="What happened?" options={Object.entries(backNames).map(([value, label]) => ({ value: value as Back, label }))} value={kind} onChange={setKind} />
              <Field label={`Quantity (${issue.item.unit})`} value={backQuantity} onChangeText={setBackQuantity} keyboardType="decimal-pad" />
              <Field label={kind === 'damaged' ? 'Reason' : 'Reason (optional)'} value={reason} onChangeText={setReason} autoCapitalize="sentences" />
              {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
              <Button label={photo ? 'Take the photo again' : 'Add a photo (optional)'} quiet busy={busy} onPress={addPhoto} />
              <Button label="Save" busy={busy} onPress={() => save(issue.id)} />
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

import { useEffect, useState } from 'react'
import { Image, Linking, Text } from 'react-native'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import { addPurchase, listMyPurchases, noBillReasons, paidFromNames, purchaseLines, type PaidFrom, type Purchase } from '../../purchases'
import type { ScreenProps } from '../../routes'
import { units } from '../../stock'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

const number = (text: string) => Number(text.replace(',', '.'))

export function Buy({ route, myId }: ScreenProps<'Buy'> & { myId: string }) {
  const [mine, setMine] = useState<Purchase[]>()
  const [item, setItem] = useState('')
  const [quantity, setQuantity] = useState('')
  const [unit, setUnit] = useState<string | null>(null)
  const [amount, setAmount] = useState('')
  const [shop, setShop] = useState('')
  const [billNumber, setBillNumber] = useState('')
  const [paidFrom, setPaidFrom] = useState<PaidFrom | null>(null)
  const [photo, setPhoto] = useState<Proof | null>(null)
  const [noBill, setNoBill] = useState<string | null>(null)
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  const load = async () => setMine(await listMyPurchases(myId))
  useEffect(() => { run(load) }, [])

  const addPhoto = () => run(async () => {
    setPermissionOff(false)
    try {
      const taken = await takeProof(myId, 'back')
      if (taken) {
        setPhoto(taken)
        setNoBill(null)
      }
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
  })

  const save = () => {
    if (!item.trim() || !shop.trim()) return setError('Write what was bought and the shop')
    if (!(number(quantity) > 0) || !unit) return setError('Enter the quantity and choose the unit')
    if (!(number(amount) > 0)) return setError('Enter the amount')
    if (!paidFrom) return setError('Choose who paid')
    if (!photo && !noBill) return setError('Add the bill photo, or say why there is no bill')
    run(async () => {
      await addPurchase({ visitId: route.params.visitId, item, quantity: number(quantity), unit, shop, billNumber, amount: number(amount), paidFrom, noBillReason: noBill ?? '', photo })
      setItem('')
      setQuantity('')
      setUnit(null)
      setAmount('')
      setShop('')
      setBillNumber('')
      setPaidFrom(null)
      setPhoto(null)
      setNoBill(null)
      await load()
    })
  }

  return (
    <Screen subtitle={mine ? undefined : 'Loading…'}>
      <Field label="What was bought" value={item} onChangeText={setItem} autoCapitalize="sentences" placeholder="For example, Sealant" />
      <Field label="Quantity" value={quantity} onChangeText={setQuantity} keyboardType="decimal-pad" />
      <Choice label="Unit" options={units} value={unit} onChange={setUnit} />
      <Field label="Amount (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
      <Field label="Shop" value={shop} onChangeText={setShop} autoCapitalize="words" />
      <Field label="Bill number (if any)" value={billNumber} onChangeText={setBillNumber} autoCapitalize="characters" />
      <Choice label="Paid from" options={Object.entries(paidFromNames).map(([value, label]) => ({ value: value as PaidFrom, label }))} value={paidFrom} onChange={setPaidFrom} />
      {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
      <Button label={photo ? 'Take the photo again' : 'Add the bill photo'} quiet busy={busy} onPress={addPhoto} />
      {photo ? null : <Choice label="No bill? Say why" options={noBillReasons.map((r) => ({ value: r, label: r }))} value={noBill} onChange={setNoBill} />}
      <ErrorNote message={error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
      <Button label="Save purchase" busy={busy} onPress={save} />
      {mine?.length ? <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>Your purchases</Text> : null}
      {mine?.map((p) => <Card key={p.id} title={`${p.item_name} · ${p.visit?.job?.job_code ?? ''}`} lines={purchaseLines(p)} />)}
    </Screen>
  )
}

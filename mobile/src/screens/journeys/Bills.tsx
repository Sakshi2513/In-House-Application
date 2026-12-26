// Added after a journey: the fare of a hired ride, or fuel put into a company vehicle, each with its bill photo.
import { useState } from 'react'
import { Image, Linking } from 'react-native'
import { addFuel, payModeNames, setFare, type Journey, type PayMode } from '../../journeys'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import { Button, Choice, ErrorNote, Field, useAction } from '../../ui'

type Props = { journey: Journey; myId: string; onSaved: () => void }

const number = (text: string) => Number(text.replace(',', '.'))

// the bill photo and its camera button, shared by both forms
function useBill(myId: string) {
  const [photo, setPhoto] = useState<Proof | null>(null)
  const [permissionOff, setPermissionOff] = useState(false)
  const action = useAction()
  const take = () => action.run(async () => {
    setPermissionOff(false)
    try {
      const taken = await takeProof(myId, 'back')
      if (taken) setPhoto(taken)
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
  })
  const view = (label: string) => (
    <>
      {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
      <Button label={photo ? 'Take the photo again' : label} quiet busy={action.busy} onPress={take} />
      <ErrorNote message={action.error} />
      {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
    </>
  )
  return { ...action, photo, setPhoto, view }
}

export function FareForm({ journey, myId, onSaved }: Props) {
  const [open, setOpen] = useState(false)
  const [amount, setAmount] = useState('')
  const bill = useBill(myId)

  const save = () => {
    if (!(number(amount) > 0)) return bill.setError('Enter the fare you paid')
    const { photo } = bill
    if (!photo) return bill.setError('Add a photo of the receipt or payment')
    bill.run(async () => {
      await setFare(journey.id, number(amount), photo)
      setOpen(false)
      onSaved()
    })
  }

  if (!open) return <Button label={journey.fare_amount === null ? 'Add fare and receipt' : 'Change fare'} quiet onPress={() => setOpen(true)} />
  return (
    <>
      <Field label="Fare paid (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
      {bill.view('Photo of receipt or payment')}
      <Button label="Save fare" busy={bill.busy} onPress={save} />
    </>
  )
}

export function FuelForm({ journey, myId, onSaved }: Props) {
  const [open, setOpen] = useState(false)
  const [litres, setLitres] = useState('')
  const [amount, setAmount] = useState('')
  const [odometer, setOdometer] = useState('')
  const [payMode, setPayMode] = useState<PayMode | null>(null)
  const bill = useBill(myId)

  const save = () => {
    if (!(number(litres) > 0) || !(number(amount) > 0) || !(number(odometer) > 0)) return bill.setError('Enter litres, amount and odometer')
    if (!payMode) return bill.setError('Choose how it was paid')
    const { photo } = bill
    if (!photo) return bill.setError('Add a photo of the fuel bill')
    bill.run(async () => {
      await addFuel(journey.id, number(litres), number(amount), number(odometer), payMode, photo)
      setOpen(false)
      setLitres('')
      setAmount('')
      setOdometer('')
      bill.setPhoto(null)
      onSaved()
    })
  }

  if (!open) return <Button label="Add fuel" quiet onPress={() => setOpen(true)} />
  return (
    <>
      <Field label="Litres" value={litres} onChangeText={setLitres} keyboardType="decimal-pad" />
      <Field label="Amount (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
      <Field label="Odometer (km)" value={odometer} onChangeText={setOdometer} keyboardType="decimal-pad" />
      <Choice label="Paid by" options={Object.entries(payModeNames).map(([value, label]) => ({ value: value as PayMode, label }))} value={payMode} onChange={setPayMode} />
      {bill.view('Photo of the fuel bill')}
      <Button label="Save fuel" busy={bill.busy} onPress={save} />
    </>
  )
}

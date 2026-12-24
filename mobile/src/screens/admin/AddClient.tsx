// A new client with their first site, or one more site for a client already added.
import { useState } from 'react'
import { addClient, addSite } from '../../jobs'
import type { ScreenProps } from '../../routes'
import { Button, ErrorNote, Field, Screen, useAction } from '../../ui'

export function AddClient({ route, navigation }: ScreenProps<'AddClient'>) {
  const client = route.params
  const [name, setName] = useState('')
  const [phone, setPhone] = useState('')
  const [siteName, setSiteName] = useState('')
  const [address, setAddress] = useState('')
  const { busy, error, setError, run } = useAction()

  function submit() {
    if (!client && (!name.trim() || !phone.trim())) return setError('Enter the client’s name and phone')
    if (!siteName.trim() || !address.trim()) return setError('Enter the site’s name and address')
    run(async () => {
      if (client) await addSite(client.clientId, siteName.trim(), address.trim())
      else await addClient(name.trim(), phone.trim(), siteName.trim(), address.trim())
      navigation.goBack()
    })
  }

  return (
    <Screen subtitle={client ? `New site for ${client.clientName}` : undefined}>
      {client ? null : (
        <>
          <Field label="Client name" value={name} onChangeText={setName} autoCapitalize="words" placeholder="For example, Mr. Patil" />
          <Field label="Phone" value={phone} onChangeText={setPhone} keyboardType="phone-pad" maxLength={15} />
        </>
      )}
      <Field label="Site name" value={siteName} onChangeText={setSiteName} autoCapitalize="words" placeholder="For example, Patil Villa" />
      <Field label="Site address" value={address} onChangeText={setAddress} autoCapitalize="words" multiline />
      <ErrorNote message={error} />
      <Button label="Save" onPress={submit} busy={busy} />
    </Screen>
  )
}

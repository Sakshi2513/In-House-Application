import { useEffect, useState } from 'react'
import { View } from 'react-native'
import { addItem, addStock, itemName, listStock, units, type Item } from '../../stock'
import { Button, Card, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'

// empty means not given; anything that is not a number stays NaN and is refused
const optional = (text: string) => (text.trim() ? Number(text.replace(',', '.')) : null)

const lines = (item: Item) => [
  `${item.quantity} ${item.unit}`,
  item.reorder_level !== null && item.quantity <= item.reorder_level ? 'Low stock' : '',
].filter(Boolean)

export function Stock() {
  const [items, setItems] = useState<Item[]>()
  const [search, setSearch] = useState('')
  // the item that stock is being added to
  const [openId, setOpenId] = useState<string>()
  const [quantity, setQuantity] = useState('')
  const [rate, setRate] = useState('')
  const [adding, setAdding] = useState(false)
  const [name, setName] = useState('')
  const [brand, setBrand] = useState('')
  const [unit, setUnit] = useState<string | null>(null)
  const [lowLevel, setLowLevel] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => setItems(await listStock())
  useEffect(() => { run(load) }, [])

  const open = (id: string) => {
    setOpenId(openId === id ? undefined : id)
    setQuantity('')
    setRate('')
    setError('')
  }

  const saveStock = (id: string) => {
    const amount = optional(quantity)
    const price = optional(rate)
    if (amount === null || !(amount > 0)) return setError('Enter the quantity')
    if (price !== null && !(price >= 0)) return setError('Check the price')
    run(async () => {
      await addStock(id, amount, price)
      setOpenId(undefined)
      await load()
    })
  }

  const saveItem = () => {
    const low = optional(lowLevel)
    if (!name.trim() || !unit) return setError('Enter the name and choose the unit')
    if (low !== null && !(low >= 0)) return setError('Check the low stock level')
    run(async () => {
      await addItem(name.trim(), brand.trim() || null, unit, low)
      setName('')
      setBrand('')
      setUnit(null)
      setLowLevel('')
      setAdding(false)
      await load()
    })
  }

  const shown = items?.filter((i) => itemName(i).toLowerCase().includes(search.trim().toLowerCase()))

  return (
    <Screen subtitle={items ? `${items.length} items` : 'Loading…'}>
      <ErrorNote message={error} />
      {adding ? (
        <>
          <Field label="Item name" value={name} onChangeText={setName} autoCapitalize="sentences" placeholder="For example, Tile adhesive" />
          <Field label="Brand (optional)" value={brand} onChangeText={setBrand} autoCapitalize="words" />
          <Choice label="Counted in" options={units} value={unit} onChange={setUnit} />
          <Field label="Low stock at (optional)" value={lowLevel} onChangeText={setLowLevel} keyboardType="decimal-pad" />
          <Button label="Save item" busy={busy} onPress={saveItem} />
          <Button label="Cancel" quiet onPress={() => setAdding(false)} />
        </>
      ) : <Button label="Add a new item" onPress={() => setAdding(true)} />}
      {items && items.length > 8 ? <Field label="Search" value={search} onChangeText={setSearch} /> : null}
      {shown?.map((item) => (
        <View key={item.id} style={{ gap: 8 }}>
          <Card title={itemName(item)} lines={lines(item)} onPress={() => open(item.id)} />
          {openId !== item.id ? null : (
            <>
              <Field label={`Quantity that arrived (${item.unit})`} value={quantity} onChangeText={setQuantity} keyboardType="decimal-pad" />
              <Field label={`Price per ${item.unit} (₹, optional)`} value={rate} onChangeText={setRate} keyboardType="decimal-pad" />
              <Button label="Add stock" busy={busy} onPress={() => saveStock(item.id)} />
            </>
          )}
        </View>
      ))}
    </Screen>
  )
}

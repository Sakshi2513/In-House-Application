// The godown: the item list and how much of each item there is.
import { ask } from './jobs'
import { supabase } from './supabase'

export type Item = { id: string; name: string; brand: string | null; unit: string; quantity: number; reorder_level: number | null }

export const units = ['bag', 'kg', 'litre', 'nos', 'box', 'roll'].map((unit) => ({ value: unit, label: unit }))
export const itemName = (item: { name: string; brand: string | null }) => (item.brand ? `${item.name} · ${item.brand}` : item.name)

export const listStock = () => ask<Item[]>(supabase.rpc('stock_list'))
export const addItem = (name: string, brand: string | null, unit: string, lowLevel: number | null) =>
  ask(supabase.from('items').insert({ name, brand, unit, reorder_level: lowLevel }))
export const addStock = (itemId: string, quantity: number, rate: number | null) =>
  ask(supabase.rpc('add_stock', { p_item: itemId, p_quantity: quantity, p_rate: rate }))

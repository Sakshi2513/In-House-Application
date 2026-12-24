// People type and read dates as DD-MM-YYYY; the database keeps YYYY-MM-DD.
export const showDate = (iso: string) => iso.split('-').reverse().join('-')

export const readDate = (typed: string) => {
  const match = /^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$/.exec(typed.trim())
  return match ? `${match[3]}-${match[2].padStart(2, '0')}-${match[1].padStart(2, '0')}` : ''
}

export const today = () => {
  const now = new Date()
  return `${now.getDate()}-${now.getMonth() + 1}-${now.getFullYear()}`
}

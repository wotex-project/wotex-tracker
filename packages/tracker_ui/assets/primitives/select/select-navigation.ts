export interface SelectOption { value: string; label: string; disabled?: boolean }

export const selectIndex = (options: SelectOption[], current: number, key: string): number => {
  const enabled = options.flatMap((option, index) => option.disabled ? [] : [index])
  if (!enabled.length) return -1
  if (key === "Home") return enabled[0]
  if (key === "End") return enabled[enabled.length - 1]
  const position = enabled.indexOf(current)
  const backwards = key === "ArrowUp"
  if (position < 0) return backwards ? enabled[enabled.length - 1] : enabled[0]
  return enabled[(position + (backwards ? -1 : 1) + enabled.length) % enabled.length]
}

export const matchOption = (options: SelectOption[], current: number, query: string): number => {
  for (let step = 1; step <= options.length; step++) {
    const index = (Math.max(-1, current) + step) % options.length
    if (!options[index].disabled && options[index].label.toLocaleLowerCase().startsWith(query.toLocaleLowerCase())) return index
  }
  return current
}

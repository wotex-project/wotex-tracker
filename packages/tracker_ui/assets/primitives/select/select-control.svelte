<script lang="ts">
  import { tick } from "svelte"
  import Button from "$lib/primitives/button/button.svelte"
  import { matchOption, selectIndex, type SelectOption } from "./select-navigation.ts"

  let { id, name, value = "", options, disabled = false, required = false, onchange }: {
    id: string; name?: string; value?: string; options: SelectOption[]
    disabled?: boolean; required?: boolean; onchange?: (value: string) => void
  } = $props()

  let current = $state("")
  let open = $state(false)
  let active = $state(-1)
  let root: HTMLDivElement
  let trigger = $state<HTMLButtonElement>()
  let popup: HTMLDivElement
  let query = "", searchedAt = 0
  const selected = $derived(options.find(option => option.value === current))

  $effect(() => {
    current = value
    active = options.findIndex(option => option.value === value && !option.disabled)
    open = false
  })

  const position = () => {
    if (!popup || !trigger) return
    const box = trigger.getBoundingClientRect()
    const width = Math.min(Math.max(box.width, 160), window.innerWidth - 16)
    popup.style.width = width + "px"
    const height = Math.min(popup.scrollHeight, 260, window.innerHeight - 16)
    const above = window.innerHeight - box.bottom - 8 < height && box.top > window.innerHeight - box.bottom
    popup.style.left = Math.max(8, Math.min(box.left, window.innerWidth - width - 8)) + "px"
    popup.style.top = (above ? Math.max(8, box.top - height - 4) : box.bottom + 4) + "px"
    popup.style.maxHeight = Math.max(80, Math.min(260, above ? box.top - 12 : window.innerHeight - box.bottom - 12)) + "px"
  }

  $effect(() => {
    if (!open || !popup) { if (popup?.matches(":popover-open")) popup.hidePopover(); return }
    let cancelled = false
    tick().then(() => {
      if (cancelled) return
      popup.showPopover?.()
      position()
    })
    window.addEventListener("resize", position)
    window.addEventListener("scroll", position, true)
    return () => { cancelled = true; window.removeEventListener("resize", position); window.removeEventListener("scroll", position, true); if (popup?.matches(":popover-open")) popup.hidePopover() }
  })

  const choose = (index: number) => {
    const option = options[index]
    if (!option || option.disabled || disabled) return
    current = option.value
    active = index
    open = false
    trigger?.focus({ preventScroll: true })
    onchange?.(current)
  }

  const toggle = () => {
    if (disabled) return
    active = options.findIndex(option => option.value === current && !option.disabled)
    if (active < 0) active = selectIndex(options, -1, "Home")
    open = !open
  }

  const keys = (event: KeyboardEvent) => {
    if (disabled) return
    if (event.key === "Tab") { open = false; return }
    if (event.key === "Escape" && open) { event.preventDefault(); event.stopPropagation(); open = false; return }
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault()
      if (open) choose(active); else toggle()
      return
    }
    if (["ArrowDown", "ArrowUp", "Home", "End"].includes(event.key)) {
      event.preventDefault()
      active = selectIndex(options, active, event.key)
      open = true
      return
    }
    if (event.key.length === 1 && !event.metaKey && !event.ctrlKey && !event.altKey) {
      event.preventDefault()
      query = Date.now() - searchedAt > 700 ? event.key : query + event.key
      searchedAt = Date.now()
      active = matchOption(options, active, query)
      open = true
    }
  }

  const outside = (event: PointerEvent) => { if (open && !root.contains(event.target as Node)) open = false }
</script>

<svelte:window onpointerdown={outside} />
<div bind:this={root} class="tracker-select-widget">
  {#if name}
    {#each options as option, index (option.value)}
      <input type="radio" class="sr-only" tabindex="-1" aria-hidden="true" aria-label={option.label}
        id={`${id}-value-${index}`} {name} value={option.value} checked={current === option.value} disabled={disabled || option.disabled} {required} />
    {/each}
  {/if}
  <Button unstyled bind:element={trigger} type="button" {id} role="combobox" class="tracker-select-trigger"
    aria-haspopup="listbox" aria-expanded={open} aria-controls={`${id}-listbox`}
    aria-activedescendant={open && active >= 0 ? `${id}-choice-${active}` : undefined}
    disabled={disabled || !options.some(option => !option.disabled)} onclick={toggle} onkeydown={keys}>
    <span>{selected?.label ?? "Choose…"}</span><img src="/assets/icons/chevron-down.svg" width="14" height="14" alt="" />
  </Button>
  <div bind:this={popup} id={`${id}-listbox`} role="listbox" aria-labelledby={id}
    popover="manual" hidden={!open} class="tracker-select-popover" data-open={open}>
    {#each options as option, index (option.value)}
      <Button unstyled type="button" role="option" id={`${id}-choice-${index}`} tabindex={-1}
        class="tracker-select-option" aria-selected={current === option.value} disabled={option.disabled}
        data-active={active === index} onpointerdown={event => event.preventDefault()}
        onpointermove={() => { if (!option.disabled) active = index }} onclick={() => choose(index)}>
        <span>{option.label}</span><span aria-hidden="true" class="tracker-select-check">{current === option.value ? "✓" : ""}</span>
      </Button>
    {/each}
  </div>
</div>

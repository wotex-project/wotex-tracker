import { mount, unmount } from "svelte"
import { createLiveViewHook } from "$lib/live-view-hook.ts"
import SelectControl from "$lib/primitives/select/select-control.svelte"
import type { SelectOption } from "$lib/primitives/select/select-navigation.ts"

interface Context { el: HTMLElement }
const read = (el: HTMLElement) => Array.from(el.querySelectorAll<HTMLLabelElement>("[data-select-option]")).map(label => {
  const input = label.querySelector<HTMLInputElement>("input")!
  return { value: input.value, label: label.querySelector("span")!.textContent!.replace(/\s+/g, " ").trim(), disabled: input.disabled }
})

const instances = new WeakMap<Context, {
  component: ReturnType<typeof mount>; serverValue: string; signature: string
  props: { id: string; value: string; disabled: boolean; required: boolean; options: SelectOption[]; onchange: (value: string) => void }
}>()

export const TrackerSelectHook = createLiveViewHook<Context>({
  mounted: hook => {
    const id = hook.el.id.replace(/-control$/, "")
    const options = read(hook.el)
    const props = $state({ id, options, value: hook.el.dataset.value ?? "", disabled: hook.el.dataset.disabled === "true",
      required: hook.el.dataset.required === "true", onchange: (value: string) => {
        const input = Array.from(hook.el.querySelectorAll<HTMLInputElement>("input[type=radio]")).find(input => input.value === value && !input.disabled)
        if (!input) return
        input.checked = true
        props.value = value
        input.dispatchEvent(new Event("change", { bubbles: true }))
      } })
    const target = hook.el.querySelector<HTMLElement>("[phx-update=ignore]")!
    target.replaceChildren()
    const component = mount(SelectControl, { target, props })
    instances.set(hook, { component, props, serverValue: props.value, signature: JSON.stringify(options) })
  },
  updated: hook => {
    const instance = instances.get(hook)
    if (!instance) return
    const options = read(hook.el), signature = JSON.stringify(options)
    if (signature !== instance.signature) { instance.props.options = options; instance.signature = signature }
    const serverValue = hook.el.dataset.value ?? ""
    if (serverValue !== instance.serverValue) { instance.props.value = serverValue; instance.serverValue = serverValue }
    instance.props.disabled = hook.el.dataset.disabled === "true"
    const selected = Array.from(hook.el.querySelectorAll<HTMLInputElement>("input[type=radio]")).find(input => input.value === instance.props.value)
    if (selected) selected.checked = true
  },
  destroyed: async hook => {
    const instance = instances.get(hook)
    if (instance) await unmount(instance.component)
    instances.delete(hook)
  },
})

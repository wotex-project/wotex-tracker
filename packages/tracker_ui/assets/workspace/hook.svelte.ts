import { mount, unmount } from "svelte"
import { createLiveViewHook } from "$lib/live-view-hook.ts"
import Map from "$lib/workspace/map.svelte"
import { readScene, type Scene } from "$lib/workspace/protocol.ts"

interface Context {
  el: HTMLElement
  pushEvent: (name: string, payload: unknown) => void
}

const instances = new WeakMap<Context, {
  component: ReturnType<typeof mount>
  props: { scene: Scene; connected: boolean; valid: boolean; onselect: (asset: string) => void;
    onzone: (zone: { latitude: number; longitude: number; radius: number }) => void
    onreview: (report: { id: string; cause: "selection" | "playback" | "pause" }) => void }
}>()

export const TrackerMapHook = createLiveViewHook<Context>({
  mounted: (hook) => {
    try {
      const scene = readScene(hook.el.dataset.scene ?? "")
      const props = $state({ scene, connected: true, valid: true,
        onselect: (asset: string) => hook.pushEvent("workspace:select", { asset }),
        onzone: (zone: { latitude: number; longitude: number; radius: number }) => hook.pushEvent("workspace:zone", zone),
        onreview: (report: { id: string; cause: "selection" | "playback" | "pause" }) => hook.pushEvent("history:map-report", report) })
      const component = mount(Map, { target: hook.el, props })
      instances.set(hook, { component, props })
    } catch {
      hook.el.replaceChildren()
    }
  },
  updated: (hook) => {
    const instance = instances.get(hook)
    if (instance) {
      try { instance.props.scene = readScene(hook.el.dataset.scene ?? ""); instance.props.connected = true; instance.props.valid = true } catch {
        instance.props.connected = false
        instance.props.valid = false
      }
    }
  },
  disconnected: (hook) => { const value = instances.get(hook); if (value) value.props.connected = false },
  reconnected: (hook) => { const value = instances.get(hook); if (value) value.props.connected = false; hook.pushEvent("workspace:resync", {}) },
  destroyed: async (hook) => {
    const value = instances.get(hook)
    if (value) await unmount(value.component)
    instances.delete(hook)
  },
})

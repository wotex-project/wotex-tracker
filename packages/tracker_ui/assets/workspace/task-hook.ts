import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface Context { el: HTMLElement }
interface TaskState { stage?: string; selection?: string; view?: string }
const states = new WeakMap<Context, TaskState>()
const read = (hook: Context): TaskState => {
  const history = hook.el.querySelector<HTMLElement>(".tracker-history")
  return { stage: hook.el.dataset.taskStage, selection: history?.dataset.mapSelection, view: history?.dataset.reportView }
}
const focus = (element: HTMLElement | null) => { if (element) { element.tabIndex = -1; element.focus({ preventScroll: true }) } }

export const TrackerTaskHook = createLiveViewHook<Context>({
  mounted: hook => { states.set(hook, read(hook)) },
  updated: hook => {
    const previous = states.get(hook), next = read(hook)
    states.set(hook, next)
    if (previous?.stage !== next.stage) {
      hook.el.scrollTop = 0
      focus(hook.el.querySelector<HTMLElement>("main h1"))
      return
    }
    if (previous?.view !== next.view && next.view === "report") {
      hook.el.scrollTop = 0
      focus(hook.el.querySelector<HTMLElement>("#history-report-title"))
      return
    }
    const row = hook.el.querySelector<HTMLElement>(".history-timeline > li[data-selected=true]")
    if (next.selection !== undefined && previous?.selection !== next.selection) row?.scrollIntoView({ block: "nearest" })
    if (previous?.view === "report" && next.view === "segment") {
      row?.scrollIntoView({ block: "nearest" })
      row?.querySelector<HTMLElement>("button.history-segment")?.focus({ preventScroll: true })
    }
  },
  destroyed: hook => { states.delete(hook) },
})

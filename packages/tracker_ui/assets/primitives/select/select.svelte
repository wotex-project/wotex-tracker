<script lang="ts">
  import SelectControl from "$lib/primitives/select/select-control.svelte"

  export interface SelectOption {
    label: string
    value: string
    disabled?: boolean
  }

  let {
    id,
    name,
    label,
    value = "",
    options,
    disabled = false,
    required = false,
    onchange,
  }: {
    id: string
    name: string
    label: string
    value?: string
    options: SelectOption[]
    disabled?: boolean
    required?: boolean
    onchange?: (value: string) => void
  } = $props()

</script>

<div class="wl-control">
  <label for={id}>{label}</label>
  <SelectControl
    {id}
    {name}
    {value}
    {options}
    {disabled}
    {required}
    {onchange}
  />
</div>

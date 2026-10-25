import assert from 'node:assert/strict'
import { test } from 'node:test'
import { matchOption, selectIndex } from '../primitives/select/select-navigation.ts'

const options = [
  { value: 'system', label: 'System' },
  { value: 'light', label: 'Light', disabled: true },
  { value: 'dark', label: 'Dark' },
  { value: 'contrast', label: 'Contrast' },
]

test('listbox keyboard navigation wraps and skips disabled options', () => {
  assert.equal(selectIndex(options, 0, 'ArrowDown'), 2)
  assert.equal(selectIndex(options, 0, 'ArrowUp'), 3)
  assert.equal(selectIndex(options, 3, 'ArrowDown'), 0)
  assert.equal(selectIndex(options, 2, 'Home'), 0)
  assert.equal(selectIndex(options, 0, 'End'), 3)
  assert.equal(selectIndex([], 0, 'ArrowDown'), -1)
  assert.equal(selectIndex(options.map(o => ({ ...o, disabled: true })), 0, 'Home'), -1)
})

test('listbox typeahead searches labels without selecting disabled choices', () => {
  assert.equal(matchOption(options, 0, 'd'), 2)
  assert.equal(matchOption(options, 0, 'CON'), 3)
  assert.equal(matchOption(options, 0, 'light'), 0)
  assert.equal(matchOption(options, 2, 'missing'), 2)
  assert.equal(matchOption([], -1, 'd'), -1)
})

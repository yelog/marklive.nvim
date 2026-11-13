# Table Column Insertion Implementation Plan

**Goal:** Allow inserting columns from a Markdown table header, separator, or body.

**Architecture:** Column insertion already updates every table row and copies the
current column's separator cell to preserve alignment. Remove the body-row guard
from the two column insertion functions, matching column movement and deletion.
Keep the guard on operations that insert, move, or delete body rows.

**Tech Stack:** Lua, Neovim, vusted, StyLua.

---

### Task 1: Reproduce the restriction

**Files:** Create `test/table_action_spec.lua`.

Add deterministic tests through the public `marklive` API for left and right
insertion from header, separator, and body rows. Assert the complete table contents,
preserved separator alignment, and equal display widths with Chinese text.
Cover header-only tables, first and last columns, indentation, short body rows,
invalid cursor positions, disabled actions, and protected header/separator rows.

Run `vusted ./test/table_action_spec.lua` before changing the implementation.
Expect header and separator insertion cases to fail with
`Cursor must be on table body row`, while body insertion still succeeds.

### Task 2: Correct column insertion validation

**Files:** Modify `lua/marklive/action.lua`.

In both `table_insert_col_right()` and `table_insert_col_left()`, replace:

```lua
if not ctx or not ensure_body_row(ctx) then return end
```

with:

```lua
if not ctx then return end
```

Reuse the existing column lookup, whole-table insertion, separator template,
normalization, and formatting. Run the focused regression tests again.

### Task 3: Document and verify

**Files:** Modify `README.md`.

Document which rows support column actions and retain the body-row restriction
for row actions. Remove “table body” from both column insertion key descriptions.
Run `vusted ./test`, check formatting on the new spec and changed function ranges,
and run `git diff --check`. Report pre-existing failures separately.

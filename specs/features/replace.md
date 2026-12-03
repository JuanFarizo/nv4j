# Feature: find and replace in the current buffer, like an IDE

Priority: P4. Status: BUILT 2026-12-02. Code `nvim/lua/nv4j/replace.lua`, keys in `config/keymaps.lua`, check `tests/checks/121_replace.lua` (22 cases), keys listed in `docs/KEYS.md`, README section "Find and replace in the buffer", recipe 8c in `docs/GUIDE.md`. Asked by the user: "how to use replace: replace one word, replace all the words in a buffer (open tab), similar to how IntelliJ works".

## Problem

Today the only way is Vim's `:%s#/dev/#/qa/#g` (typed by hand, escaping or custom delimiters, no match counter, no "replace this one and go to the next"). Real case that started this: a JSON file where every path property had to change from `/dev/` to `/qa/`. Nv4J has no replace UI of its own (`grep` for grug-far / spectre / substitute in `nvim/` finds nothing; LazyVim's own `<leader>sr` project-wide search and replace is not documented in `docs/KEYS.md`).

## What IntelliJ does (the behaviour to copy: Cmd+R "Replace in file")

1. A small panel opens at the top of the editor with two fields: Search and Replace. If text is selected (or the cursor is on a word), it fills the Search field.
2. Every match in the buffer is highlighted at once; the current one is highlighted stronger. A counter shows "3/17".
3. Toggles: Match case, Words (whole word), Regex, Preserve case, In selection.
4. Buttons / keys: Next (Enter), Previous (Shift+Enter), **Replace** (replaces the current match and moves to the next), **Replace all**, Exclude (skip this match).
5. With Regex on, the Replace field accepts `$1`, `$2` groups; an invalid regex is shown in red, not as an error.
6. Esc closes the panel and keeps the cursor on the last match. The whole "replace all" is one undo step.

## Wanted in Nv4J

### Level 1: buffer (this spec)

| Action | Wanted behaviour |
|--------|------------------|
| Open | One key (proposal `<leader>sR` in normal mode, and a visual-mode version that uses the selection as the search text and the "in selection" scope). Cmd+R on Mac / Alt+R on Linux can follow the existing `vim.g.nv4j_mod` pattern. Check for conflicts with `docs/KEYS.md` before choosing. |
| Fields | Search, then Replace. Prefilled with the visual selection, else the word under the cursor. Empty Replace is allowed (delete matches). |
| Live feedback | All matches highlighted while typing (`hlsearch` style, current match different), counter `n/total` in the panel or `vim.ui.input` prompt, "no matches" shown without an error message. |
| Replace one | Replaces the current match, jumps to the next one, counter updates. Skip (without replacing) also moves on. |
| Replace all | Replaces every match in the buffer (or the selection), notifies "Replaced N matches in M lines", one `u` undoes all of it. |
| Options | Match case (DEFAULT OFF, like IntelliJ: user ruling 2026-12-02 "match IntelliJ's default", it replaces the earlier "case sensitive by default"; `vim.g.nv4j_replace_match_case = true` flips it), whole word, regex, scope. Plain text is the default: a `/` or `.` in the search is literal, no escaping needed (this is the `/dev/` problem). |
| Close | Esc: clears the highlights, restores the cursor. |

Implementation notes (not decided):

- Do not shell out to `:s`; keep an own match list (plain `string.find` with `plain = true` unless regex is on, `vim.regex` for regex) and `nvim_buf_set_text` per match, wrapped in one undojoin so replace-all is one undo step. Highlights through an extmark namespace.
- UI: DECIDED 2026-12-02, floating window with two lines (Search, Replace) and a toggle row, like IntelliJ. (Rejected: two `vim.ui.input` prompts; a `:substitute` helper.)
- Works on any buffer (JSON, YAML, XML, Java): no LSP involved. For Java symbols the answer stays `<leader>rn` (LSP rename), and the panel should say so in its help line.

### Level 2: all open buffers (DECIDED 2026-12-02: include, as a toggle)

"Replace in all open buffers": same panel with a scope toggle (current buffer, all open buffers, selection). Per-buffer results listed, nothing saved automatically (buffers stay modified, like `<leader>cI` does for dirty buffers, see `organize-imports-dir.md`).

### Level 3: project / folder (out of scope here)

IntelliJ's Cmd+Shift+R. LazyVim already ships grug-far on `<leader>sr`; decide later whether to document and keep it, not to build another one.

## Test design (when built)

Pure check, headless, no LSP (like `101_mermaid`): temp buffer with a JSON text containing `/dev/` in 5 properties and one `/devops/`.
Cases: `plain_literal` (`/dev/` with no escaping, `/devops/` untouched), `count` (counter equals matches), `replace_one_moves_next`, `skip_moves_next`, `replace_all_one_undo` (`u` restores the exact original text), `whole_word`, `match_case`, `regex_groups` (`$1`), `invalid_regex_no_error`, `selection_scope` (matches outside the selection stay), `empty_replace`, `keys` (real key presses in a private tmux or headless `feedkeys`, as the user requires for features). Controls that must fail: replace-all done as one undo step per match, regex used when plain is selected, selection scope ignored.

## Decisions (user, 2026-12-02)

1. UI: floating panel.
2. Keys: `<leader>sR`, Cmd+R (Mac), Alt+R (Linux, `vim.g.nv4j_mod`).
3. Scope: "all open buffers" included if cheap; it is a toggle in the panel (off = current buffer only, which is the default). Same toggle row as case / word / regex, so it can be switched on and off at any time while the panel is open. Nothing is saved automatically.
4. Case: FINAL ruling (same day, after the first answer): match IntelliJ's default, so case is IGNORED until the "Match case" toggle (`<C-l>`) is on. `vim.g.nv4j_replace_match_case = true` starts with it on.

## Built (2026-12-02)

Keys: `<leader>sR` and Cmd+R (Mac) / Alt+R (Linux), normal and visual (`vim.g.nv4j_mod`). `<leader>sR` was LazyVim's telescope "Resume": `plugins/telescope.lua` drops that key (`keys = { { "<leader>sR", false } }`), Resume stays `:Telescope resume`. Without that, lazy.nvim's stub mapping won over ours once Telescope loaded (found by the `keys_mapped` case).

Inside the panel (all buffer-local, modes insert, normal and select): `<CR>` next (Search line) / replace one (Replace line), `<C-n>` next, `<C-p>` / `<S-CR>` previous, `<C-r>` replace one, `<C-a>` replace all, `<Tab>` / `<Down>` / `<Up>` fields, `<C-l>` case, `<C-b>` word, `<C-x>` regex, `<C-o>` all open buffers, `<C-s>` selection, `<Esc>` / `<C-c>` / `q` close. Skip = next.

Design as built: pure functions `pattern`, `compile`, `search`, `replacement`, `apply` (the check drives them through the panel), highlights are extmarks (namespace `nv4j_replace`, at most 3000 painted), the title row is the toggle row (on = `PmenuSel`, off = `Comment`), the footer is the counter (`3/17`, `no matches`, `invalid regex`). Plain text is a `\V` pattern, regex is `\v` (so `$1` groups are matched with `matchlist` on the line), `\c` / `\C` carries the case. Replace all computes every replacement first, then edits bottom-up with `nvim_buf_set_text`: one undo step per buffer. The Search line is prefilled (word under the cursor, or a one-line visual selection) and selected with Select mode, so the first key replaces it. A multi-line visual selection opens with the Selection scope (whole lines). Scope is one value (`buffer`, `selection`, `all`), so "all buffers" and "selection" exclude each other. blink is off in the panel (`vim.b.completion = false`).

Verified: check 121 (15 cases, headless, keys pressed with `nvim_feedkeys`; the check fires `TextChangedI` by hand because `feedkeys` never lets the typeahead run dry, and presses one `i` first because `startinsert` is not applied in a headless script). By hand in a private tmux with a real terminal: panel drawn at the top right, typing, `<Tab>`, `<C-r>` (1/2 then 1/1), `<C-a>`, `<Esc>`, `:w`, file content right; the prefilled word replaced by typing. NOT verified: Cmd+R itself (the key is mapped and checked, but tmux cannot send `<D-r>`; kitty must be tried by hand), Linux, a light theme, regex `$n` against a tricky pattern (`\<` after the start column), a buffer with more than a few thousand matches (counter and replace use all of them, only 3000 are painted).

Not built: preserve case, multi-line search, exact selection columns (whole lines only), "exclude this match" as a separate action from skip, a history of earlier searches, project-wide replace (level 3, LazyVim's grug-far on `<leader>sr`).

## Round 2 (2026-12-02, user): the options must be in the panel, not Ctrl keys

User: "if we are making an open panel, why should I combine all these keys inside the panel, it should be configurable from the panel". Done: the panel is now a form (5 lines): Find, Replace, a line of checkboxes (`[x] Match case  [ ] Whole word  [ ] Regex`), a line of radio buttons (`(•) This file  ( ) All open files  ( ) Selection`, Selection only when opened from a multi-line selection) and a line of buttons (`[ Next ]  [ Replace ]  [ Replace all ]`). `<Tab>` / `<S-Tab>` walk through the 2 fields and the 8 items, the focused item is highlighted, `<Space>` / `<CR>` press it, `<LeftMouse>` presses the one clicked (hit-test `M.item_at(line, col)`), a click on Find / Replace puts the cursor there. The form lines are regenerated from the state; typing in them is repaired. The Ctrl keys of the first round stay as optional shortcuts (not in the title or the footer any more). Found while testing: the Replace field and the Replace button had the same focus id, so Tab skipped to the wrong item (fields are now `field_find` / `field_replace`).

Checked: `121_replace` form cases (`form_options`, `form_scope`, `form_selection_item`, `form_buttons`, `form_click`, `form_not_editable`); by hand in tmux: Tab, Space (box ticks), Tab x7, Enter, file saved right. Not verified: a real mouse click (tmux cannot send one here; only the hit-test is checked), the focus highlight colours by eye.

## Round 3 (2026-12-02, user): `<leader>sr` defaults to the file being edited

LazyVim's `<leader>sr` (grug-far, project search and replace) filled Files Filter with the current extension (`*.json` = every JSON file of the project). The user wants the default to be the file in the buffer. Now: `plugins/grug-far.lua` replaces the key, `nv4j/search.lua` opens grug-far with `prefills.paths` = the file (relative to the cwd, spaces escaped; nothing for a buffer that is not a file on disk, so neo-tree, help and terminals still search the project) and no Files Filter. A visual selection still fills Search: grug-far does that itself (verified with real keys in tmux for `v`, `viw`, `V`, `Vj`; a multi-line selection adds `--multiline`). Clear Paths to widen, `<buflist>` for the open files.

Checked: `121_replace` `grug_default_file`; by hand in tmux with two JSON files in one folder: select `/dev/` in one.json, `<leader>sr`, Search `/dev/`, Paths `one.json`, "2 matches in 1 files", replace all, one.json changed and two.json (which also had `/dev/`) untouched.

Facts for the user (from the plugin's docs): Search is a ripgrep regex (a visual selection sets `--fixed-strings`), Replace takes `$1`, `${1}`, `$name`, a literal `$` is `$$`, matching is case sensitive until `-i` is in Flags (IntelliJ ignores case by default). Not changed: those defaults. Not verified: a selection that does not reach grug-far (the user saw an empty Search once; with a keyboard `v` selection it filled in every case tried here, a terminal mouse selection is not a Neovim selection).

## Round 4 (2026-12-03, user): no silent corruption, and replace in the folder without saving

Audit (measured on a 100,000-line buffer, one headless nvim): plain search 42 to 51 ms, regex 139 ms, replace all of 100k matches 242 ms; a single `get_lines` + `string.find` was slower (71 ms). Speed was not the problem; reliability was.

1. **Stale matches corrupted text** (reproduced: insert text before the matches while the panel is open, then replace: `pref/qa/ "/dev/x/qa/ "/dev/y"`). Every match now carries the changedtick of its buffer at search time (`ticks`). `M.apply` skips a buffer that changed since and returns how many it skipped (4th value); `replace_one` refreshes the matches and replaces nothing when the current buffer changed ("press again"); `replace_all` reports the skipped ones and refreshes. A stale cursor position no longer throws out of a key mapping. Checks `stale_apply`, `stale_panel`.
2. **Typing is debounced only when it is slow**: a search that took more than 30 ms makes the next typing wait for a 60 ms pause. Small files keep searching on every key. Changing only the Replace text no longer searches again.
3. **"In folder" scope** (user: the project replace saved the files; wanted the change in memory so it can be reviewed, even for files that are not open). That was grug-far (`<leader>sr`), which rewrites the files on disk (`overwriteFileAsync`); it is unchanged. The panel gets a fourth radio button: ripgrep lists the files containing the text (async, 150 ms debounce, `.gitignore` respected, 2 MB limit, 300 files at most), each file is loaded into a hidden buffer with `noautocmd` (no LSP, no treesitter; the filetype is detected when a window first shows it), the normal search and edit run on those buffers, and nothing is written. After Replace all the changed lines are in the quickfix list (`:copen`); `:wa` saves, `u` per buffer undoes. Files that were only loaded to be searched and not changed are wiped when the panel closes, and a window that was moved onto one of them goes back to where the panel was opened (when nothing was replaced). The folder is `nv4j.root.project(file)` or the cwd; the home folder and anything above is refused (`nv4j.root.too_broad`). Checks `folder_scope` (3 matches in 2 closed files, disk untouched, quickfix, undo), `folder_search_only`, `folder_too_wide`. Controls `tests/lib/control_121.sh` (`nostale`, `noqf`, `nowipe`, `nosave`): all four fail their case.

Not verified: a mouse click on the new radio button (only the hit-test), the look of the 6-line panel by eye, a big folder (300 files), Windows paths, regex patterns that ripgrep and Vim read differently, and whether `<leader>sr` should open this panel instead of grug-far (the user's call).

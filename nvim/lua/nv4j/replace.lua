-- Find and replace in the buffer, IntelliJ style (Cmd+R "Replace in file"): a floating panel with a Search and a Replace
-- line, every match highlighted, a counter, replace one / replace all, toggles for case, whole word, regex and scope
-- (this buffer / selection / all open buffers). Plain text by default: `/`, `.`, `*` need no escaping.
-- Spec: specs/features/replace.md. Keys: `<leader>sR`, Cmd+R (Mac) / Alt+R (Linux), see docs/KEYS.md. Loaded on first use.
-- Check: tests/checks/121_replace.lua. No LSP involved: any buffer (JSON, YAML, XML, Java). For a Java symbol use rename.
local M = {}

local NS = vim.api.nvim_create_namespace("nv4j_replace")
local TITLE = { title = "Replace" }
local MAX_HL = 3000 -- highlights painted at most; the counter and the replace still use every match
local S -- the open panel: nil when closed (the panel code at the end of this file)

local function notify(msg, level) vim.notify(msg, level or vim.log.levels.INFO, TITLE) end

--- Default toggles. IntelliJ ignores case until "Match case" is ticked; `vim.g.nv4j_replace_match_case = true` flips it.
function M.defaults()
  return { case = vim.g.nv4j_replace_match_case == true, word = false, regex = false, scope = "buffer" }
end

-- ── Pure part (used by the panel and by the check) ───────────────────────────────────────────────────────────────

--- Vim regex for a query and the toggles: plain text is `\V` (nothing special but `\`), regex is `\v` (very magic).
--- Returns the pattern, or nil for an empty query.
function M.pattern(query, o)
  if query == nil or query == "" then return nil end
  local body
  if o.regex then
    body = "\\v" .. (o.word and ("<%(" .. query .. ")>") or query)
  else
    local esc = query:gsub("\\", "\\\\")
    body = "\\V" .. (o.word and ("\\<" .. esc .. "\\>") or esc)
  end
  return (o.case and "\\C" or "\\c") .. body
end

--- Compile a query: the regex, the pattern, or nil + a short error (an invalid regex is shown, never thrown).
function M.compile(query, o)
  local pat = M.pattern(query, o)
  if not pat then return nil end
  local ok, re = pcall(vim.regex, pat)
  if not ok then return nil, pat, "invalid regex" end
  return re, pat
end

--- Buffers a scope covers, origin first: "all" = every listed, loaded, editable file buffer; "project" = those plus `extra`
--- (the files of the folder that the panel loaded without a window, see "Folder scope" below).
function M.target_buffers(o, origin, extra)
  if o.scope ~= "all" and o.scope ~= "project" then return { origin } end
  local out, seen = { origin }, { [origin] = true }
  local function add(b)
    if not seen[b] and vim.api.nvim_buf_is_valid(b) and vim.api.nvim_buf_is_loaded(b) and vim.bo[b].buftype == "" and vim.bo[b].modifiable then
      seen[b] = true
      out[#out + 1] = b
    end
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[b].buflisted then add(b) end
  end
  if o.scope == "project" then for _, b in ipairs(extra or {}) do add(b) end end
  return out
end

--- Every match of `query` in the scope: list of { buf, row, col, ecol, ticks } (0-based, bytes, ordered by buffer then position),
--- and an error text when the query is not valid. A match of zero width is skipped. `ticks` is the changedtick of every buffer at
--- search time: `apply` refuses to edit a buffer that changed since (the positions would be wrong).
--- range = { first_row, last_row } (0-based, inclusive) limits the origin buffer when o.scope == "selection".
--- extra = buffers added by the "project" scope.
function M.search(query, o, origin, range, extra)
  local re, _, err = M.compile(query, o)
  if not re then return {}, err end
  local matches, ticks = {}, {}
  for _, buf in ipairs(M.target_buffers(o, origin, extra)) do
    ticks[buf] = vim.api.nvim_buf_get_changedtick(buf)
    local first, last = 0, vim.api.nvim_buf_line_count(buf) - 1
    if o.scope == "selection" and range and buf == origin then first, last = range[1], range[2] end
    for row = first, last do
      local len = #(vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or "")
      local col = 0
      while col <= len do
        local s, e = re:match_line(buf, row, col)
        if not s then break end
        local scol, ecol = col + s, col + e
        if ecol > scol then
          matches[#matches + 1] = { buf = buf, row = row, col = scol, ecol = ecol, ticks = ticks }
          col = ecol
        else
          col = scol + 1
        end
      end
    end
  end
  return matches
end

--- The text that replaces a match: the Replace field as typed; in regex mode `$0` (whole match) and `$1`..`$9` (groups).
function M.replacement(m, query, repl, o)
  if not o.regex or not repl:find("$", 1, true) then return repl end
  local line = vim.api.nvim_buf_get_lines(m.buf, m.row, m.row + 1, false)[1] or ""
  local pat = M.pattern(query, o)
  local caps = vim.fn.matchlist(line, pat, m.col)
  if #caps == 0 then return repl end
  caps[1] = line:sub(m.col + 1, m.ecol)
  return (repl:gsub("%$(%d)", function(d) return caps[tonumber(d) + 1] or "" end))
end

--- Replace matches (all of them by default) in one go: bottom-up inside each buffer, replacements computed before the
--- first edit. Returns the number replaced, the buffers and the lines touched, and the number of matches SKIPPED because their
--- buffer changed since the search (or went read-only): positions of a changed buffer are wrong, editing there corrupts text.
--- One `u` undoes a buffer's part. Nothing is saved: the buffers stay modified.
function M.apply(matches, query, repl, o)
  local stale = {} -- buf -> true when it changed since the search
  for _, m in ipairs(matches) do
    if stale[m.buf] == nil then
      stale[m.buf] = not vim.api.nvim_buf_is_valid(m.buf) or (m.ticks ~= nil and vim.api.nvim_buf_get_changedtick(m.buf) ~= m.ticks[m.buf])
        or not vim.bo[m.buf].modifiable
    end
  end
  local texts = {}
  for i, m in ipairs(matches) do
    if not stale[m.buf] then texts[i] = M.replacement(m, query, repl, o) end
  end
  local bufs, rows, done, skipped = {}, {}, 0, 0
  for i = #matches, 1, -1 do
    local m = matches[i]
    if stale[m.buf] then
      skipped = skipped + 1
    else
      vim.api.nvim_buf_set_text(m.buf, m.row, m.col, m.row, m.ecol, { texts[i] })
      bufs[m.buf] = true
      rows[m.buf .. ":" .. m.row] = true
      done = done + 1
    end
  end
  local changed = {} -- { buf, row } of every line touched, in buffer order (for the quickfix list)
  for key in pairs(rows) do
    local b, r = key:match("^(%d+):(%d+)$")
    changed[#changed + 1] = { buf = tonumber(b), row = tonumber(r) }
  end
  table.sort(changed, function(a, b) if a.buf ~= b.buf then return a.buf < b.buf end return a.row < b.row end)
  return done, vim.tbl_count(bufs), vim.tbl_count(rows), skipped, changed
end

-- ── Folder scope ("In folder") ──────────────────────────────────────────────────────────────────────────────────────
-- Replace in the files of the project folder WITHOUT saving and without opening them: `rg -l` lists the files that contain the
-- query, each one is loaded into a hidden buffer (no autocmds: no LSP attach, no treesitter, nothing for 100 files), the normal
-- buffer search / edit runs on those buffers, and the buffers stay MODIFIED. Nothing is written to disk: you review (quickfix
-- list `:copen`, or open a file), `:wa` saves, `u` in a buffer or `:e!` discards. Unchanged buffers are wiped when the panel closes.

M.MAX_FILES = 300 -- more files than this: the panel asks to narrow the search instead of loading them all
M.MAX_FILESIZE = "2M"

--- The folder of the origin buffer: its project root (nv4j.root), else the cwd. Returns the folder, or nil + why when it is too wide.
function M.folder(buf)
  local name = buf and vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) or ""
  local root = name ~= "" and require("nv4j.root").project(name) or nil
  root = root or vim.uv.cwd()
  if not root then return nil, "no folder" end
  if require("nv4j.root").too_broad(root) then return nil, "folder too wide: " .. root end
  return root
end

--- ripgrep arguments listing the files under `root` that contain the query (the Vim-regex query is handed to rg as is: simple
--- patterns mean the same in both, exotic ones may not; the matches themselves always come from Vim's own regex on the buffer).
function M.rg_args(query, o, root)
  local a = { "rg", "--files-with-matches", "--max-filesize", M.MAX_FILESIZE, o.case and "--case-sensitive" or "--ignore-case" }
  if not o.regex then a[#a + 1] = "--fixed-strings" end
  if o.word then a[#a + 1] = "--word-regexp" end
  vim.list_extend(a, { "-e", query, "--", root })
  return a
end

--- A hidden, listed, loaded buffer for a file (the one that already exists when there is one). No autocmds run, so the filetype is
--- detected when a window first shows it (BufWinEnter). Returns the buffer and whether this call created it.
function M.load_file(path, byname)
  local b = byname[path]
  if b and vim.api.nvim_buf_is_loaded(b) then return b, false end
  local created = b == nil
  b = b or vim.fn.bufadd(path)
  if created then vim.bo[b].swapfile = false end -- no E325 prompt for a file another Neovim has open; turned back on when shown
  vim.cmd("noautocmd silent! call bufload(" .. b .. ")")
  if created then
    vim.b[b].nv4j_replace_pending = true
    vim.api.nvim_create_autocmd("BufWinEnter", {
      group = vim.api.nvim_create_augroup("nv4j_replace_ft", { clear = false }), buffer = b, once = true,
      callback = function(ev)
        if vim.b[ev.buf].nv4j_replace_pending then
          vim.b[ev.buf].nv4j_replace_pending = nil
          vim.bo[ev.buf].swapfile = true
          vim.api.nvim_buf_call(ev.buf, function() vim.cmd("filetype detect") end)
        end
      end,
    })
  end
  return b, created
end

-- ── Panel ─────────────────────────────────────────────────────────────────────────────────────────────────────────
-- A small form in a float: line 1 Search, line 2 Replace, then the options (checkboxes), the scope (radio buttons) and the
-- buttons. Tab / Shift-Tab walk through all of them, Space or Enter presses the focused one, a mouse click works too. The
-- Ctrl keys (see KEYS.md) are optional shortcuts for the same actions.

local function setup_hl()
  vim.api.nvim_set_hl(0, "Nv4jReplaceMatch", { link = "Search", default = true })
  vim.api.nvim_set_hl(0, "Nv4jReplaceCurrent", { link = "CurSearch", default = true })
  vim.api.nvim_set_hl(0, "Nv4jReplaceFocus", { link = "PmenuSel", default = true })
  vim.api.nvim_set_hl(0, "Nv4jReplaceButton", { link = "Title", default = true })
end

local PANEL_NS = vim.api.nvim_create_namespace("nv4j_replace_panel")
local FORM_FIRST = 3 -- 1-based line of the first form line (lines 1 and 2 are the two text fields)

local function order(buf)
  for i, b in ipairs(S.bufs) do if b == buf then return i end end
  return math.huge
end

--- true when position a is before b ({ buf, row, col })
local function before(a, b)
  local oa, ob = order(a.buf), order(b.buf)
  if oa ~= ob then return oa < ob end
  if a.row ~= b.row then return a.row < b.row end
  return a.col < b.col
end

local function fields()
  local l = vim.api.nvim_buf_get_lines(S.buf, 0, 2, false)
  return l[1] or "", l[2] or ""
end

--- The form lines under the two fields and the focusable items on them: { id, line (1-based), c1, c2 (0-based byte cols) }.
local function build_form()
  local o = S.opts
  local lines, items = {}, {}
  local function row(parts)
    local text, line = "", FORM_FIRST + #lines
    for _, p in ipairs(parts) do
      if p.id then items[#items + 1] = { id = p.id, line = line, c1 = #text, c2 = #text + #p.text } end
      text = text .. p.text
    end
    lines[#lines + 1] = text
  end
  local function box(id, label, on) return { id = id, text = (on and "[x] " or "[ ] ") .. label } end
  local function radio(id, label, on) return { id = id, text = (on and "(•) " or "( ) ") .. label } end
  row({ box("case", "Match case", o.case), { text = "  " }, box("word", "Whole word", o.word), { text = "  " }, box("regex", "Regex", o.regex) })
  local scope = { radio("scope_buffer", "This file", o.scope == "buffer"), { text = "  " }, radio("scope_all", "All open files", o.scope == "all") }
  if S.range then scope[#scope + 1] = { text = "  " }; scope[#scope + 1] = radio("scope_selection", "Selection", o.scope == "selection") end
  row(scope)
  row({ radio("scope_project", "In folder (not saved, files stay closed)", o.scope == "project") })
  row({ { id = "next", text = "[ Next ]" }, { text = "  " }, { id = "replace", text = "[ Replace ]" }, { text = "  " }, { id = "all", text = "[ Replace all ]" } })
  return lines, items
end

local function item_active(id)
  local o = S.opts
  if id == "case" or id == "word" or id == "regex" then return o[id] end
  if id:find("^scope_") then return o.scope == id:sub(7) end
  return false
end

local function footer_chunks()
  if S.err then return { { " " .. S.err .. " ", "DiagnosticError" } } end
  if S.query == "" then return { { " type to search ", "Comment" } } end
  local n = #S.matches
  if S.opts.scope == "project" and S.project.pending then return { { " searching files… ", "Comment" } } end
  if S.opts.scope == "project" and S.project.note then return { { " " .. S.project.note .. " ", "DiagnosticWarn" } } end
  if n == 0 then return { { " no matches ", "DiagnosticWarn" } } end
  local text = (" %d/%d "):format(S.idx, n)
  if S.opts.scope == "all" or S.opts.scope == "project" then
    local seen = {}
    for _, m in ipairs(S.matches) do seen[m.buf] = true end
    text = text .. ("in %d files "):format(vim.tbl_count(seen))
  end
  return { { text, "FloatFooter" } }
end

--- Focus order: the two fields, then every item of the form.
local function focus_list()
  local l = { "field_find", "field_replace" }
  for _, it in ipairs(S.items) do l[#l + 1] = it.id end
  return l
end

local function item_by_id(id)
  for _, it in ipairs(S.items) do if it.id == id then return it end end
end

local function paint_form()
  if not (S.win and vim.api.nvim_win_is_valid(S.win)) then return end
  local lines, items = build_form()
  S.items = items
  local cur = vim.api.nvim_buf_get_lines(S.buf, FORM_FIRST - 1, -1, false)
  if not vim.deep_equal(cur, lines) then vim.api.nvim_buf_set_lines(S.buf, FORM_FIRST - 1, -1, false, lines) end
  vim.api.nvim_buf_clear_namespace(S.buf, PANEL_NS, 0, -1)
  for _, it in ipairs(items) do
    local hl = (it.id == S.focus) and "Nv4jReplaceFocus" or (it.id:find("^scope_") or it.id == "case" or it.id == "word" or it.id == "regex") and (item_active(it.id) and "Special" or nil)
      or "Nv4jReplaceButton"
    if hl then vim.api.nvim_buf_set_extmark(S.buf, PANEL_NS, it.line - 1, it.c1, { end_col = it.c2, hl_group = hl, priority = 100 }) end
  end
  vim.api.nvim_win_set_config(S.win, {
    title = { { " Replace ", "FloatTitle" }, { " Tab: next  Space: press  Esc: close ", "Comment" } }, title_pos = "left",
    footer = footer_chunks(), footer_pos = "right",
  })
end

local function clear_marks()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then vim.api.nvim_buf_clear_namespace(b, NS, 0, -1) end
  end
end

--- Move the origin window to the current match (switching its buffer in the "all open files" scope).
local function show_current()
  local m = S.matches[S.idx]
  if not m or not vim.api.nvim_win_is_valid(S.origin_win) then return end
  if vim.api.nvim_win_get_buf(S.origin_win) ~= m.buf then
    -- folder scope: a buffer the panel loaded silently is shown only when it holds the current match (it gets its filetype then)
    vim.api.nvim_win_set_buf(S.origin_win, m.buf)
  end
  -- a stale position (the buffer changed under the panel) must not throw out of a key mapping
  if not pcall(vim.api.nvim_win_set_cursor, S.origin_win, { m.row + 1, m.col }) then return end
  vim.api.nvim_win_call(S.origin_win, function()
    if m.row + 1 < vim.fn.line("w0") or m.row + 1 > vim.fn.line("w$") then vim.cmd("normal! zz") end
  end)
end

local function paint()
  clear_marks()
  for i, m in ipairs(S.matches) do
    if i > MAX_HL then break end
    vim.api.nvim_buf_set_extmark(m.buf, NS, m.row, m.col, {
      end_row = m.row, end_col = m.ecol, hl_group = i == S.idx and "Nv4jReplaceCurrent" or "Nv4jReplaceMatch", priority = i == S.idx and 300 or 200,
    })
  end
  local cur = S.matches[S.idx]
  if cur and S.idx > MAX_HL then
    vim.api.nvim_buf_set_extmark(cur.buf, NS, cur.row, cur.col, { end_row = cur.row, end_col = cur.ecol, hl_group = "Nv4jReplaceCurrent", priority = 300 })
  end
  paint_form()
end

--- Search again (query, options or text changed) and pick the first match at or after the anchor, wrapping to the first.
local refresh

--- Folder scope: list the files that contain the query (rg, async, debounced while typing), load them as hidden buffers, then
--- search again. Called when the query or an option changed, not after a replace.
local function collect_folder()
  local Sref = S -- the panel instance this search belongs to: a late rg answer must not touch a closed or reopened panel
  local P = S.project
  P.token = P.token + 1
  local token = P.token
  P.note = nil
  if P.timer then pcall(function() P.timer:stop(); P.timer:close() end); P.timer = nil end
  if S.opts.scope ~= "project" or S.query == "" or S.err then P.pending = false; return end
  local root, why = M.folder(S.origin_buf)
  if not root then P.pending = false; P.note = why; return end
  if vim.fn.executable("rg") ~= 1 then P.pending = false; P.note = "ripgrep (rg) not found: the folder scope needs it"; return end
  P.pending = true
  P.timer = vim.uv.new_timer()
  P.timer:start(150, 0, vim.schedule_wrap(function()
    if S ~= Sref or token ~= P.token then return end
    local started = pcall(vim.system, M.rg_args(S.query, S.opts, root), { text = true }, function(r)
      vim.schedule(function()
        if S ~= Sref or token ~= P.token then return end
        P.pending = false
        if r.code == 2 and (r.stdout or "") == "" then
          P.note = "rg could not search this: " .. vim.trim((r.stderr or ""):match("[^\n]+") or "error") -- e.g. Vim regex syntax rg does not read
        end
        local files = {}
        for f in (r.stdout or ""):gmatch("[^\n]+") do files[#files + 1] = f end
        if #files > M.MAX_FILES then
          P.note = ("%d files contain it: narrow the search (max %d)"):format(#files, M.MAX_FILES)
          files = {}
        end
        local function key(p) return vim.fs.normalize(vim.uv.fs_realpath(p) or p) end -- symlinks and relative names are one file
        local byname = {}
        for _, b in ipairs(vim.api.nvim_list_bufs()) do
          local n = vim.api.nvim_buf_get_name(b)
          if n ~= "" then byname[key(n)] = b end
        end
        P.bufs = {} -- only the files of THIS query are searched; the ones loaded before stay in P.loaded for the cleanup
        for _, f in ipairs(files) do
          local ok, b, created = pcall(M.load_file, key(f), byname)
          if ok and b then
            P.bufs[#P.bufs + 1] = b
            if created then P.loaded[b] = true end
          end
        end
        refresh(true)
      end)
    end)
    if not started then P.pending = false; P.note = "could not start ripgrep"; refresh(true) end
  end))
end

function refresh(no_collect)
  local t0 = vim.uv.hrtime()
  S.query, S.repl = fields()
  S.project.bufs = vim.tbl_filter(function(b) return vim.api.nvim_buf_is_valid(b) end, S.project.bufs)
  S.bufs = M.target_buffers(S.opts, S.origin_buf, S.project.bufs)
  S.matches, S.err = M.search(S.query, S.opts, S.origin_buf, S.range, S.project.bufs)
  S.idx = #S.matches > 0 and 1 or 0
  for i, m in ipairs(S.matches) do
    if not before(m, S.anchor) then S.idx = i; break end
  end
  S.slow = (vim.uv.hrtime() - t0) / 1e6 > 30 -- a big buffer: typing is debounced from now on
  paint()
  show_current()
  if not no_collect then collect_folder() end
end

local function go(step)
  local n = #S.matches
  if n == 0 then return end
  S.idx = (S.idx - 1 + step) % n + 1
  local m = S.matches[S.idx]
  S.anchor = { buf = m.buf, row = m.row, col = m.col }
  paint()
  show_current()
end

local function editable()
  local m = S.matches[S.idx]
  if m and not vim.bo[m.buf].modifiable then notify("Buffer is read-only", vim.log.levels.WARN); return false end
  return true
end

local function replace_one()
  local m = S.matches[S.idx]
  if not m or not editable() then return end
  -- the buffer changed since the search (another window, an LSP edit, a reload): the position is wrong, search again first
  if m.ticks and vim.api.nvim_buf_get_changedtick(m.buf) ~= m.ticks[m.buf] then
    refresh(true)
    return notify("The buffer changed since the search: matches refreshed, nothing replaced. Press again.", vim.log.levels.WARN)
  end
  local text = M.replacement(m, S.query, S.repl, S.opts)
  vim.api.nvim_buf_set_text(m.buf, m.row, m.col, m.row, m.ecol, { text })
  S.edited = true
  S.anchor = { buf = m.buf, row = m.row, col = m.col + #text }
  refresh(true)
end

--- Quickfix list of the lines a multi-file replace changed (their NEW text), so the change can be reviewed: `:copen`.
local function changed_to_qf(changed, title)
  local items = {}
  for _, c in ipairs(changed) do
    if vim.api.nvim_buf_is_valid(c.buf) then
      items[#items + 1] = { bufnr = c.buf, lnum = c.row + 1, text = vim.api.nvim_buf_get_lines(c.buf, c.row, c.row + 1, false)[1] or "" }
    end
  end
  vim.fn.setqflist({}, " ", { title = title, items = items })
end

local function replace_all()
  if #S.matches == 0 then return notify("No matches", vim.log.levels.WARN) end
  local scope = S.opts.scope
  local n, nbuf, nlines, skipped, changed = M.apply(S.matches, S.query, S.repl, S.opts)
  if n > 0 then S.edited = true end
  S.anchor = { buf = S.origin_buf, row = 0, col = 0 }
  refresh(true)
  local multi = (scope == "all" or scope == "project") and nbuf > 1 or scope == "project"
  if multi and #changed > 0 then changed_to_qf(changed, ("Replace: %s -> %s"):format(S.query, S.repl)) end
  local msg = ("Replaced %d match%s in %d line%s%s (not saved: `:w`%s, `u` undoes%s)"):format(
    n, n == 1 and "" or "es", nlines, nlines == 1 and "" or "s", nbuf > 1 and (", " .. nbuf .. " files") or "",
    nbuf > 1 and " or `:wa`" or "", multi and "; changed lines in the quickfix list: `:copen`" or "")
  if skipped > 0 then
    msg = msg .. ("\n%d match%s NOT replaced: that buffer changed since the search. The matches were refreshed; press replace all again."):format(skipped, skipped == 1 and "" or "es")
  end
  notify(msg, skipped > 0 and vim.log.levels.WARN or vim.log.levels.INFO)
end

local function toggle(key)
  S.opts[key] = not S.opts[key]
  local m = S.matches[S.idx]
  S.anchor = m and { buf = m.buf, row = m.row, col = m.col } or S.anchor
  refresh()
end

local function set_scope(scope)
  if scope == "selection" and not S.range then return end
  if scope == "project" then
    local root, why = M.folder(S.origin_buf)
    if not root then return notify("Folder scope refused: " .. why, vim.log.levels.WARN) end
  end
  S.opts.scope = scope
  refresh()
end

--- Press an item of the form (checkbox, radio button or button).
local function press_item(id)
  if id == "case" or id == "word" or id == "regex" then toggle(id)
  elseif id:find("^scope_") then set_scope(id:sub(7))
  elseif id == "next" then go(1)
  elseif id == "replace" then replace_one()
  elseif id == "all" then replace_all() end
end

--- Put the focus on a field or an item: fields get the cursor in Insert mode, items the cursor on their first column in Normal mode.
local function focus(id)
  S.focus = id
  if id == "field_find" or id == "field_replace" then
    local row = id == "field_find" and 1 or 2
    local line = vim.api.nvim_buf_get_lines(S.buf, row - 1, row, false)[1] or ""
    vim.api.nvim_win_set_cursor(S.win, { row, #line })
    paint_form()
    vim.cmd("startinsert!")
  else
    local it = item_by_id(id)
    if not it then return end
    vim.cmd("stopinsert")
    vim.api.nvim_win_set_cursor(S.win, { it.line, it.c1 })
    paint_form()
  end
end

local function cycle(step)
  local l = focus_list()
  local at = 1
  for i, id in ipairs(l) do if id == S.focus then at = i end end
  focus(l[(at - 1 + step) % #l + 1])
end

--- The item at a form line and byte column, nil elsewhere.
function M.item_at(line, col)
  if not S then return nil end
  for _, it in ipairs(S.items) do
    if it.line == line and col >= it.c1 and col < it.c2 then return it.id end
  end
end

local function on_click()
  local pos = vim.fn.getmousepos()
  if not (S and pos.winid == S.win) then
    -- a click outside the panel: leave it to Neovim (the panel stays open)
    vim.api.nvim_feedkeys(vim.keycode("<LeftMouse>"), "ni", false)
    return
  end
  if pos.line <= 2 then
    S.focus = pos.line == 1 and "field_find" or "field_replace"
    vim.api.nvim_win_set_cursor(S.win, { pos.line, math.max(0, pos.column - 1) })
    paint_form()
    vim.cmd("startinsert")
    return
  end
  local id = M.item_at(pos.line, math.max(0, pos.column - 1))
  if id then focus(id); press_item(id) end
end

function M.close()
  if not S then return end
  local s = S
  S = nil
  pcall(vim.api.nvim_del_augroup_by_id, s.group)
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then vim.api.nvim_buf_clear_namespace(b, NS, 0, -1) end
  end
  -- folder scope: stop a pending search, wipe the files that were only loaded to be searched and were not changed (a changed
  -- one stays: it holds the replacement, unsaved)
  -- nothing was replaced and the window is showing a file that was only loaded to be searched: go back to where the panel was opened
  if not s.edited and vim.api.nvim_win_is_valid(s.origin_win) then
    local shown = vim.api.nvim_win_get_buf(s.origin_win)
    if shown ~= s.origin_buf and s.project.loaded[shown] and not vim.bo[shown].modified and vim.api.nvim_buf_is_valid(s.origin_buf) then
      pcall(vim.api.nvim_win_set_buf, s.origin_win, s.origin_buf)
      pcall(vim.api.nvim_win_set_cursor, s.origin_win, s.cursor0)
    end
  end
  s.project.token = s.project.token + 1
  if s.project.timer then pcall(function() s.project.timer:stop(); s.project.timer:close() end) end
  if s.debounce then pcall(function() s.debounce:stop(); s.debounce:close() end) end
  for b in pairs(s.project.loaded) do
    if vim.api.nvim_buf_is_valid(b) and not vim.bo[b].modified and #vim.fn.win_findbuf(b) == 0 then pcall(vim.api.nvim_buf_delete, b, {}) end
  end
  vim.cmd.stopinsert()
  if vim.api.nvim_win_is_valid(s.win) then pcall(vim.api.nvim_win_close, s.win, true) end
  if vim.api.nvim_win_is_valid(s.origin_win) then pcall(vim.api.nvim_set_current_win, s.origin_win) end
end

--- Open the panel. args: { text = prefilled search, range = { first_row, last_row } (0-based) for a selection scope,
--- scope = initial scope, opts = options to override }.
function M.open(args)
  args = args or {}
  if S then M.close() end
  setup_hl()
  local origin_win, origin_buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  local cur = vim.api.nvim_win_get_cursor(origin_win)
  local opts = vim.tbl_extend("force", M.defaults(), args.opts or {})
  if args.range then opts.scope = args.scope or "selection" elseif args.scope then opts.scope = args.scope end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype, vim.bo[buf].bufhidden, vim.bo[buf].swapfile, vim.bo[buf].filetype = "nofile", "wipe", false, "nv4j_replace"
  vim.b[buf].completion = false -- no blink menu inside the panel
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { args.text or "", "" })
  local width = math.max(44, math.min(64, vim.o.columns - 4))
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", anchor = "NE", row = 1, col = vim.o.columns, width = width, height = 6, style = "minimal",
    border = "rounded", title = " Replace ", title_pos = "left", zindex = 60,
  })
  vim.wo[win].statuscolumn = "%#Comment#%{v:lnum==1?'Find    ':v:lnum==2?'Replace ':'        '}%*"
  vim.wo[win].cursorline = false

  S = {
    buf = buf, win = win, origin_win = origin_win, origin_buf = origin_buf, opts = opts, range = args.range, focus = "field_find", items = {},
    anchor = { buf = origin_buf, row = cur[1] - 1, col = cur[2] }, matches = {}, idx = 0, query = "", repl = "", bufs = { origin_buf },
    project = { bufs = {}, loaded = {}, token = 0, pending = false },
    cursor0 = { cur[1], cur[2] }, edited = false,
    group = vim.api.nvim_create_augroup("nv4j_replace_" .. buf, { clear = true }),
  }
  if not vim.bo[origin_buf].modifiable then notify("Buffer is read-only: search only", vim.log.levels.WARN) end
  paint_form() -- writes the form lines under the two fields

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = S.group, buffer = buf,
    callback = function()
      if not S then return end
      -- the form lines are not editable text: any other line count (a deleted line, a paste with newlines) is folded back
      local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      local f, r = lines[1] or "", lines[2] or ""
      if #lines ~= FORM_FIRST - 1 + #build_form() then
        f, r = f:gsub("\n", " "), r:gsub("\n", " ")
        vim.api.nvim_buf_set_lines(buf, 0, -1, false, { f, r })
        vim.api.nvim_win_set_cursor(win, { 1, #f })
        paint_form()
      end
      local f2, r2 = fields()
      if f2 == S.query and r2 ~= S.repl then
        S.repl = r2 -- only the Replace text changed: the matches are the same, nothing to search again
        paint_form()
      elseif f2 ~= S.query then
        if S.slow then
          -- a big buffer made the last search slow: wait for a pause in typing (60 ms) instead of searching on every key
          if S.debounce then pcall(function() S.debounce:stop(); S.debounce:close() end) end
          S.debounce = vim.uv.new_timer()
          S.debounce:start(60, 0, vim.schedule_wrap(function() if S then refresh() end end))
        else
          refresh()
        end
      else
        paint_form()
      end
    end,
  })
  vim.api.nvim_create_autocmd("WinClosed", { group = S.group, pattern = tostring(win), callback = function() M.close() end })

  local function k(modes, lhs, fn, desc) vim.keymap.set(modes, lhs, fn, { buffer = buf, nowait = true, silent = true, desc = "Replace: " .. desc }) end
  local all = { "i", "n", "s" }
  local function on_form_line() return vim.api.nvim_win_get_cursor(win)[1] >= FORM_FIRST end
  local function item_here()
    local pos = vim.api.nvim_win_get_cursor(win)
    return S.focus ~= "field_find" and S.focus ~= "field_replace" and S.focus or M.item_at(pos[1], pos[2])
  end
  k(all, "<Esc>", M.close, "close")
  k("n", "q", M.close, "close")
  k(all, "<C-c>", M.close, "close")
  k(all, "<Tab>", function() cycle(1) end, "next field or option")
  k(all, "<S-Tab>", function() cycle(-1) end, "previous field or option")
  k(all, "<CR>", function()
    if on_form_line() then local id = item_here(); if id then press_item(id) end
    elseif vim.api.nvim_win_get_cursor(win)[1] == 1 then go(1) else replace_one() end
  end, "press the focused option or button / next match / replace this one")
  k("n", "<Space>", function() local id = on_form_line() and item_here(); if id then press_item(id) end end, "press the focused option or button")
  k("n", "<Down>", function() cycle(1) end, "next")
  k("n", "<Up>", function() cycle(-1) end, "previous")
  k("n", "j", function() cycle(1) end, "next")
  k("n", "k", function() cycle(-1) end, "previous")
  k("n", "<LeftMouse>", on_click, "click")
  k("i", "<LeftMouse>", on_click, "click")
  -- shortcuts for the same actions (the form above is the main way)
  k(all, "<C-n>", function() go(1) end, "next match (skip)")
  k(all, "<C-p>", function() go(-1) end, "previous match")
  k(all, "<S-CR>", function() go(-1) end, "previous match")
  k(all, "<C-r>", replace_one, "replace this match, go to the next")
  k(all, "<C-a>", replace_all, "replace all")
  k(all, "<C-l>", function() toggle("case") end, "match case")
  k(all, "<C-b>", function() toggle("word") end, "whole word")
  k(all, "<C-x>", function() toggle("regex") end, "regex")
  k(all, "<C-o>", function() set_scope(S.opts.scope == "all" and "buffer" or "all") end, "all open files")
  k(all, "<C-s>", function() set_scope(S.opts.scope == "selection" and "buffer" or "selection") end, "selection only")

  refresh()
  -- IntelliJ selects the prefilled text so the first key replaces it: Select mode over the Search line
  vim.api.nvim_win_set_cursor(win, { 1, 0 })
  vim.cmd("startinsert")
  if (args.text or "") ~= "" then vim.api.nvim_feedkeys(vim.keycode("<Esc>0vg_<C-g>"), "n", false) end
  return S
end

--- The panel state (for the check), nil when closed.
function M.state() return S end

--- Key entry: normal mode prefills the word under the cursor, visual mode the selected text (one line) or a selection scope
--- (several lines).
function M.here(visual)
  local args = {}
  if visual then
    local a, b = vim.fn.getpos("v"), vim.fn.getpos(".")
    local r1, r2 = a[2], b[2]
    if r1 > r2 then r1, r2 = r2, r1 end
    if r1 == r2 then
      args.text = table.concat(vim.fn.getregion(a, b, { type = vim.fn.mode() }), "")
    else
      args.range = { r1 - 1, r2 - 1 }
    end
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  else
    args.text = vim.fn.expand("<cword>")
  end
  return M.open(args)
end

return M

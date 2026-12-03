-- Find and replace panel (specs/features/replace.md): pure, headless, no LSP, real key presses into the panel (feedkeys).
-- Text: a JSON file with `/dev/` in 5 property values and `/devops/` once (plus "DEV" upper case).
--  plain_literal      : `/dev/` typed as is (no escaping), `/devops/` untouched, 5 matches
--  default_ignore_case: IntelliJ default: case ignored until "Match case" is on; vim.g.nv4j_replace_match_case flips the default
--  count              : the footer counter says 1/5, the state holds 5 matches
--  replace_one_next   : <C-r> replaces the current match, the next one becomes current, the counter drops to 4
--  skip_next          : <C-n> moves on without replacing; <C-p> goes back
--  replace_all_undo   : <C-a> replaces all 5, `u` once restores the exact original text
--  whole_word / match_case : toggles <C-b> and <C-l> change what matches
--  regex_groups       : regex on, `$1` in the Replace field
--  invalid_regex      : an invalid regex gives an error text in the footer, no Lua error, no matches
--  selection_scope    : a line range limits the matches; matches outside stay
--  all_buffers        : <C-o> adds the other open buffer (toggle on and off), replace all touches both, one undo each
--  empty_replace      : an empty Replace field deletes the matches
--  esc_closes         : <Esc> closes the panel and clears the highlights
--  form_options / form_scope / form_selection_item / form_buttons / form_click / form_not_editable: the form (Tab, Space, Enter, mouse hit-test), no Ctrl keys
--  keys_mapped        : <leader>sR and the app key (Cmd+R / Alt+R) are mapped in normal and visual mode
local lsp = require("lsp")
local P = "121_replace."
local function rep(name, ok, detail) lsp.report(P .. name, ok and true or false, detail) end
-- keymaps and autocmds load on VeryLazy, after -c commands: load them now (LazyVim defaults first, then the user file)
pcall(require, "lazyvim.config.keymaps")
pcall(require, "config.keymaps")
local R = require("nv4j.replace")

local TEXT = {
  "{",
  '  "dataDir": "/dev/data",',
  '  "logDir": "/dev/log",',
  '  "tmp": "/dev/tmp",',
  '  "cache": "/dev/cache",',
  '  "ops": "/devops/tool",',
  '  "upper": "/DEV/x",',
  '  "last": "/dev/last"',
  "}",
}
local function fresh()
  R.close()
  vim.cmd("silent! %bwipeout!")
  vim.cmd("enew")
  local b = vim.api.nvim_get_current_buf()
  vim.bo[b].buflisted = true
  vim.api.nvim_buf_set_lines(b, 0, -1, false, vim.deepcopy(TEXT))
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  vim.bo[b].modified = false
  vim.bo[b].undolevels = -1 -- no history of the setup text: one `u` goes back to it
  vim.bo[b].undolevels = vim.go.undolevels
  return b
end
local function press(keys) vim.api.nvim_feedkeys(vim.keycode(keys), "tx", false) end
local function lines(b) return vim.api.nvim_buf_get_lines(b, 0, -1, false) end
local function text(b) return table.concat(lines(b), "\n") end
local ORIGINAL = table.concat(TEXT, "\n")
local function fields()
  local s = R.state()
  return vim.api.nvim_buf_get_lines(s.buf, 0, 2, false)
end
-- open the panel and type the Search and Replace fields with real keys
local function panel(q, r, args)
  R.open(args)
  -- startinsert only takes effect once the main loop runs (never inside a headless script), and feedkeys "x" ends Insert mode
  -- when its typeahead is empty: so one `i` + both fields in a single call; later presses run in Normal mode (same mappings).
  press("i" .. q .. (r ~= nil and ("<Tab>" .. r) or ""))
  -- TextChangedI fires when the typeahead runs dry, which feedkeys never lets happen: fire it like a pause in typing would
  vim.api.nvim_exec_autocmds("TextChangedI", { buffer = R.state().buf })
  return R.state()
end

vim.g.nv4j_replace_match_case = nil

-- plain_literal: the user's case. Case on, so the upper-case /DEV/ is not part of it.
do
  local b = fresh()
  local s = panel("/dev/", "/qa/")
  press("<C-l>") -- match case on
  local n = #s.matches
  local fl = fields()
  press("<C-a>")
  local out = text(b)
  local ok = n == 5 and fl[1] == "/dev/" and fl[2] == "/qa/" and not out:find("/dev/", 1, true) and out:find("/devops/tool", 1, true) ~= nil
    and out:find("/DEV/x", 1, true) ~= nil and select(2, out:gsub("/qa/", "")) == 5
  rep("plain_literal", ok, ("matches=%d fields=%s|%s devops kept=%s qa count=%d"):format(n, fl[1], fl[2], tostring(out:find("/devops/tool", 1, true) ~= nil), select(2, out:gsub("/qa/", ""))))
  R.close()
end

-- default_ignore_case: IntelliJ's default is "Match case" off, so /DEV/ matches too (6 of the 7 /dev/ spellings; /devops/ has no closing match)
do
  fresh()
  local s = panel("/dev/", "")
  local n_default = #s.matches
  local case_default = s.opts.case
  R.close()
  vim.g.nv4j_replace_match_case = true
  fresh()
  s = R.open()
  local flipped = s.opts.case
  R.close()
  vim.g.nv4j_replace_match_case = nil
  rep("default_ignore_case", n_default == 6 and case_default == false and flipped == true, ("default matches=%d case=%s, with the option case=%s"):format(n_default, tostring(case_default), tostring(flipped)))
end

-- count + replace_one_next + skip_next
do
  local b = fresh()
  local s = panel("/dev/", "/qa/")
  press("<C-l>")
  local n0, i0 = #s.matches, s.idx
  rep("count", n0 == 5 and i0 == 1, ("matches=%d idx=%d"):format(n0, i0))
  -- skip: <C-n> moves to 2, the text is unchanged; <C-p> back to 1
  press("<C-n>")
  local i1, same = s.idx, text(b) == ORIGINAL
  press("<C-p>")
  rep("skip_next", i1 == 2 and same and s.idx == 1, ("after next idx=%d unchanged=%s, after prev idx=%d"):format(i1, tostring(same), s.idx))
  -- replace one: the first match changes, the next is current
  press("<C-r>")
  local l = lines(b)
  local ok = l[2] == '  "dataDir": "/qa/data",' and l[3] == '  "logDir": "/dev/log",' and #s.matches == 4 and s.idx == 1
    and s.matches[1].row == 2
  rep("replace_one_next", ok, ("line2=%s matches=%d idx=%d current row=%s"):format(l[2], #s.matches, s.idx, tostring(s.matches[1] and s.matches[1].row)))
  R.close()
end

-- replace_all_undo: one `u` restores everything
do
  local b = fresh()
  panel("/dev/", "/qa/")
  press("<C-l><C-a>")
  local changed = text(b) ~= ORIGINAL
  R.close()
  vim.api.nvim_buf_call(b, function() vim.cmd("undo") end)
  rep("replace_all_undo", changed and text(b) == ORIGINAL, ("changed=%s restored by one undo=%s"):format(tostring(changed), tostring(text(b) == ORIGINAL)))
end

-- whole_word / match_case
do
  local b = fresh()
  local s = panel("dev", "")
  local sub = #s.matches -- /dev/ x5 + /devops/ + /DEV/ + last = ignore case: dev in 6 + devops 1 + DEV 1... counted below
  press("<C-b>")
  local word = #s.matches
  press("<C-l>")
  local word_case = #s.matches
  press("<C-b>")
  local case_only = #s.matches
  rep("whole_word", sub == 7 and word == 6 and word_case == 5, ("substring=%d word=%d word+case=%d (want 7, 6, 5)"):format(sub, word, word_case))
  rep("match_case", case_only == 6 and s.opts.case == true, ("case only=%d (want 6: /DEV/ excluded)"):format(case_only))
  R.close()
  _ = b
end

-- regex_groups + invalid_regex
do
  local b = fresh()
  local s = panel("/(dev|DEV)/(\\w+)", "/qa/$2-$1")
  press("<C-x>")
  local n = #s.matches
  press("<C-a>")
  local out = text(b)
  local ok = n == 6 and out:find('"/qa/data-dev"', 1, true) and out:find('"/qa/x-DEV"', 1, true) and out:find("/devops/tool", 1, true)
  rep("regex_groups", ok and true or false, ("matches=%d dataDir line=%s"):format(n, lines(b)[2]))
  R.close()
  fresh()
  s = panel("(unclosed", "x")
  press("<C-x>")
  local err, nm = s.err, #s.matches
  local still = R.state() ~= nil
  rep("invalid_regex", err == "invalid regex" and nm == 0 and still, ("err=%s matches=%d panel open=%s"):format(tostring(err), nm, tostring(still)))
  R.close()
end

-- selection_scope: rows 2..3 (0-based 1..2) only
do
  local b = fresh()
  local s = panel("/dev/", "/qa/", { range = { 1, 2 } })
  press("<C-l>")
  local n, scope = #s.matches, s.opts.scope
  press("<C-a>")
  local out = lines(b)
  local ok = scope == "selection" and n == 2 and out[2]:find("/qa/", 1, true) and out[3]:find("/qa/", 1, true) and out[4]:find("/dev/", 1, true)
  rep("selection_scope", ok and true or false, ("scope=%s matches=%d line4=%s"):format(scope, n, out[4]))
  R.close()
end

-- all_buffers: toggle on, replace all in both buffers, toggle off again
do
  local b1 = fresh()
  local b2 = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_lines(b2, 0, -1, false, { '{ "x": "/dev/other", "y": "/dev/more" }' })
  vim.bo[b2].modified = false
  vim.bo[b2].undolevels = -1
  vim.bo[b2].undolevels = vim.go.undolevels
  vim.api.nvim_set_current_buf(b1)
  local s = panel("/dev/", "/qa/")
  press("<C-l>")
  local one = #s.matches
  press("<C-o>")
  local both, scope_on = #s.matches, s.opts.scope
  press("<C-o>")
  local back, scope_off = #s.matches, s.opts.scope
  press("<C-o>")
  press("<C-a>")
  local t2 = text(b2)
  local ok = one == 5 and both == 7 and scope_on == "all" and back == 5 and scope_off == "buffer" and not t2:find("/dev/", 1, true) and select(2, t2:gsub("/qa/", "")) == 2
    and not text(b1):find("/dev/", 1, true)
  R.close()
  vim.api.nvim_buf_call(b2, function() vim.cmd("undo") end)
  rep("all_buffers", ok and text(b2):find("/dev/other", 1, true) ~= nil, ("buffer=%d all=%d off again=%d, b2 after=%s"):format(one, both, back, t2))
end

-- empty_replace
do
  local b = fresh()
  panel("/dev/", "")
  press("<C-l><C-a>")
  local l = lines(b)
  rep("empty_replace", l[2] == '  "dataDir": "data",' and l[6] == '  "ops": "/devops/tool",', "line2=" .. l[2])
  R.close()
end

-- esc_closes: the panel goes, the highlights go
do
  local b = fresh()
  panel("dev", "")
  local marks_open = #vim.api.nvim_buf_get_extmarks(b, vim.api.nvim_create_namespace("nv4j_replace"), 0, -1, {})
  press("<Esc>")
  local marks_closed = #vim.api.nvim_buf_get_extmarks(b, vim.api.nvim_create_namespace("nv4j_replace"), 0, -1, {})
  rep("esc_closes", R.state() == nil and marks_open > 0 and marks_closed == 0, ("marks open=%d closed=%d state=%s"):format(marks_open, marks_closed, tostring(R.state())))
end

-- The form (no Ctrl keys): Tab walks Search, Replace, the options, the scope and the buttons; Space or Enter presses the focused one.
local function focus_to(id)
  for _ = 1, 14 do
    if R.state().focus == id then return true end
    press("<Tab>")
  end
  return R.state().focus == id
end

-- form_options: Tab to "Match case", Space turns it on (the checkbox text changes, the match count follows), Enter on "Regex" too
do
  local b = fresh()
  local s = panel("/dev/", "/qa/")
  local n_off = #s.matches
  local on_case = focus_to("case")
  press("<Space>")
  local line3 = vim.api.nvim_buf_get_lines(s.buf, 2, 3, false)[1]
  local n_on = #s.matches
  local on_regex = focus_to("regex")
  press("<CR>")
  local regex_on = s.opts.regex
  press("<Space>")
  rep("form_options", on_case and n_off == 6 and n_on == 5 and line3:find("[x] Match case", 1, true) ~= nil and on_regex and regex_on and not s.opts.regex,
    ("focus case=%s matches %d -> %d line3=%q regex on by Enter=%s, off by Space=%s"):format(tostring(on_case), n_off, n_on, line3, tostring(regex_on), tostring(not s.opts.regex)))
  R.close()
end

-- form_scope: radio buttons: "All open files" then back to "This file"; Selection only exists with a selection
do
  local b1 = fresh()
  local b2 = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_lines(b2, 0, -1, false, { '"/dev/other"' })
  vim.api.nvim_set_current_buf(b1)
  local s = panel("/dev/", "/qa/")
  press("<C-l>") -- case on: 5 in b1
  focus_to("scope_all")
  press("<Space>")
  local all, scope1 = #s.matches, s.opts.scope
  local line = vim.api.nvim_buf_get_lines(s.buf, 3, 4, false)[1]
  focus_to("scope_buffer")
  press("<Space>")
  local one, scope2 = #s.matches, s.opts.scope
  local no_sel = R.item_at(4, 0) ~= nil and not line:find("Selection", 1, true)
  rep("form_scope", all == 6 and scope1 == "all" and one == 5 and scope2 == "buffer" and line:find("(•) All open files", 1, true) ~= nil and no_sel,
    ("all=%d scope=%s, back: %d scope=%s, line4=%q"):format(all, scope1, one, scope2, line))
  R.close()
  s = panel("/dev/", "", { range = { 1, 2 } })
  local has_sel = focus_to("scope_selection")
  rep("form_selection_item", has_sel and R.state().opts.scope == "selection", "Selection radio exists only with a selection: " .. tostring(has_sel))
  R.close()
end

-- form_buttons: the buttons do what the shortcuts do: Next, Replace, Replace all
do
  local b = fresh()
  local s = panel("/dev/", "/qa/")
  press("<C-l>")
  focus_to("next")
  press("<CR>")
  local idx_next = s.idx
  focus_to("replace")
  press("<Space>")
  local l = lines(b)
  local replaced_second = l[3]:find("/qa/", 1, true) ~= nil and l[2]:find("/dev/", 1, true) ~= nil
  focus_to("all")
  press("<CR>")
  local done = not text(b):find("/dev/", 1, true)
  R.close()
  rep("form_buttons", idx_next == 2 and replaced_second and done,
    ("next idx=%d replace hit the 2nd=%s all done=%s"):format(idx_next, tostring(replaced_second), tostring(done)))
end

-- form_click: the hit-test a mouse click uses (line, byte column) finds each option and button, nothing between them
do
  fresh()
  local s = panel("x", "y")
  local ids = {}
  for _, it in ipairs(s.items) do
    ids[#ids + 1] = it.id
    if R.item_at(it.line, it.c1) ~= it.id or R.item_at(it.line, it.c2 - 1) ~= it.id then ids.bad = it.id end
  end
  local first = s.items[1]
  rep("form_click", ids.bad == nil and #ids == 9 and R.item_at(first.line, first.c2) == nil and R.item_at(1, 0) == nil,
    ("items=%s bad=%s"):format(table.concat(ids, ","), tostring(ids.bad)))
  R.close()
end

-- form_not_editable: deleting or typing in the form lines is repaired, the two fields keep their text
do
  local b = fresh()
  local s = panel("/dev/", "/qa/")
  vim.api.nvim_buf_set_lines(s.buf, 2, -1, false, { "junk" })
  vim.api.nvim_exec_autocmds("TextChanged", { buffer = s.buf })
  local l = vim.api.nvim_buf_get_lines(s.buf, 0, -1, false)
  rep("form_not_editable", #l == 6 and l[1] == "/dev/" and l[2] == "/qa/" and l[3]:find("Match case", 1, true) ~= nil, ("lines=%d line1=%s line3=%s"):format(#l, l[1], l[3]))
  R.close()
end

-- grug_default_file: <leader>sr (grug-far, project search) opens with Paths = the current file; a non-file buffer gets no Paths
do
  local S = require("nv4j.search")
  local dir = "/tmp/nv4j/d121-" .. vim.fn.getpid()
  vim.fn.mkdir(dir, "p")
  local file = dir .. "/with space.json"
  vim.fn.writefile({ "{}" }, file)
  vim.cmd("edit " .. vim.fn.fnameescape(file))
  local p1 = S.file_path(0)
  local want_abs = vim.api.nvim_buf_get_name(0):gsub(" ", "\\ ") -- macOS resolves /tmp to /private/tmp
  local opened
  local real = package.loaded["grug-far"]
  package.loaded["grug-far"] = { open = function(o) opened = o end }
  S.open()
  package.loaded["grug-far"] = real
  vim.cmd("enew")
  local p2 = S.file_path(0)
  local term = vim.api.nvim_create_buf(false, true)
  vim.bo[term].buftype = "nofile"
  local p3 = S.file_path(term)
  vim.fn.delete(dir, "rf")
  rep("grug_default_file", p1 == want_abs and opened and opened.prefills.paths == p1 and opened.transient == true and p2 == nil and p3 == nil,
    ("paths=%s (want %s) opened=%s empty buffer=%s nofile=%s"):format(tostring(p1), want_abs, tostring(opened and opened.prefills.paths), tostring(p2), tostring(p3)))
end

-- keys_mapped: <leader>sR and the app key (<D-r> on a Mac, <A-r> elsewhere) are OURS in normal and visual mode, also after telescope
-- has loaded (LazyVim's extra maps <leader>sR to "Resume" with a lazy stub)
do
  local mod = vim.g.nv4j_mod or (vim.uv.os_uname().sysname == "Darwin" and "D" or "A")
  pcall(vim.cmd, "Lazy! load telescope.nvim")
  local missing = {}
  for _, lhs in ipairs({ "<leader>sR", ("<%s-r>"):format(mod) }) do
    for _, mode in ipairs({ "n", "x" }) do
      local m = vim.fn.maparg(lhs, mode, false, true)
      if not m or not m.callback or not (m.desc or ""):find("Replace in", 1, true) then missing[#missing + 1] = mode .. " " .. lhs .. " (" .. tostring(m and m.desc) .. ")" end
    end
  end
  rep("keys_mapped", #missing == 0, #missing == 0 and "ok" or ("not ours: " .. table.concat(missing, ", ")))
end

-- stale_apply: matches found, then the buffer changes (text inserted before them: every column is wrong). apply must edit nothing
-- in that buffer and say how many it skipped. (Before: it wrote the replacement into the wrong columns and corrupted the line.)
do
  local b = fresh()
  local o = R.defaults()
  o.case = true
  local ms = R.search("/dev/", o, b)
  vim.api.nvim_buf_set_text(b, 1, 0, 1, 0, { "PREFIX-" })
  local before = text(b)
  local done, _, _, skipped = R.apply(ms, "/dev/", "/qa/", o)
  rep("stale_apply", done == 0 and skipped == #ms and #ms == 5 and text(b) == before, ("done=%d skipped=%d of %d, text unchanged=%s"):format(done, skipped, #ms, tostring(text(b) == before)))
end

-- stale_panel: the panel is open, another window / an LSP edit changes the origin buffer, then a replace key: nothing is written over
-- the changed text, the matches are refreshed, and the next press works on the new positions (scenario 1: replace one, 2: replace all).
do
  local b = fresh()
  local s = panel("/dev/", "/qa/")
  press("<C-l>")
  vim.api.nvim_buf_set_text(b, 1, 0, 1, 0, { "PREFIX-" })
  local before = text(b)
  press("<C-r>")
  local one_untouched = text(b) == before
  local one_fresh = #s.matches == 5 and vim.api.nvim_buf_get_changedtick(b) == s.matches[1].ticks[b]
  press("<C-a>")
  local t = text(b)
  local one_ok = one_untouched and one_fresh and not t:find("/dev/", 1, true) and select(2, t:gsub("/qa/", "")) == 5
  R.close()
  b = fresh()
  s = panel("/dev/", "/qa/")
  press("<C-l>")
  vim.api.nvim_buf_set_text(b, 1, 0, 1, 0, { "PREFIX-" })
  before = text(b)
  press("<C-a>")
  local all_untouched = text(b) == before
  local all_fresh = #s.matches == 5 and vim.api.nvim_buf_get_changedtick(b) == s.matches[1].ticks[b]
  press("<C-a>")
  t = text(b)
  local all_ok = all_untouched and all_fresh and not t:find("/dev/", 1, true) and select(2, t:gsub("/qa/", "")) == 5
  rep("stale_panel", one_ok and all_ok, ("one: untouched=%s refreshed=%s ok=%s | all: untouched=%s refreshed=%s ok=%s"):format(tostring(one_untouched), tostring(one_fresh), tostring(one_ok), tostring(all_untouched), tostring(all_fresh), tostring(all_ok)))
  R.close()
end

-- folder_scope: files of a folder that are NOT open: found with rg, replaced in memory, nothing written to disk, listed in the
-- quickfix list, one `u` per buffer undoes it, and a search that replaces nothing leaves no extra buffer behind.
do
  local dir = vim.fn.resolve("/tmp/nv4j") .. "/d121f-" .. vim.fn.getpid()
  vim.fn.delete(dir, "rf")
  vim.fn.mkdir(dir .. "/sub", "p")
  local files = {
    [dir .. "/a.json"] = { '{ "p": "/dev/a1", "q": "/dev/a2" }' },
    [dir .. "/sub/b.json"] = { '{ "p": "/dev/b1" }' },
    [dir .. "/c.txt"] = { "nothing here" },
  }
  local original = {}
  for f, l in pairs(files) do vim.fn.writefile(l, f); original[f] = l[1] end
  vim.cmd("cd " .. vim.fn.fnameescape(dir))
  local b = fresh() -- an unnamed buffer: the folder is the cwd
  vim.api.nvim_buf_set_lines(b, 0, -1, false, { "" })
  local listed_before = #vim.fn.getbufinfo({ buflisted = 1 })
  local s = panel("/dev/", "/qa/")
  press("<C-l>")
  R.open = R.open -- (the panel is open already)
  s.opts.scope = "project"
  vim.api.nvim_exec_autocmds("TextChangedI", { buffer = s.buf }) -- no-op; the scope change is what starts the search
  -- same path the form takes when the radio button is pressed
  press("<Esc>")
  R.close()
  s = panel("/dev/", "/qa/", { scope = "project" })
  press("<C-l>")
  vim.wait(8000, function() return not s.project.pending and #s.matches >= 3 end, 50)
  local found = #s.matches
  local nfiles = vim.tbl_count((function() local t = {} for _, m in ipairs(s.matches) do t[m.buf] = true end return t end)())
  press("<C-a>")
  local disk_ok = true
  for f, l in pairs(original) do if vim.fn.readfile(f)[1] ~= l then disk_ok = false end end
  local a_buf = vim.fn.bufnr(dir .. "/a.json")
  local bb_buf = vim.fn.bufnr(dir .. "/sub/b.json")
  local mem_ok = a_buf > 0 and bb_buf > 0 and vim.api.nvim_buf_get_lines(a_buf, 0, -1, false)[1] == '{ "p": "/qa/a1", "q": "/qa/a2" }'
    and vim.api.nvim_buf_get_lines(bb_buf, 0, -1, false)[1] == '{ "p": "/qa/b1" }' and vim.bo[a_buf].modified and vim.bo[bb_buf].modified
  local qf = vim.fn.getqflist()
  local qf_ok = #qf == 2 and qf[1].text:find("/qa/", 1, true) ~= nil
  R.close()
  local c_buf = vim.fn.bufnr(dir .. "/c.txt")
  local kept = vim.api.nvim_buf_is_valid(a_buf) and vim.api.nvim_buf_is_loaded(a_buf) -- changed: kept for review
  local undone = false
  if vim.api.nvim_buf_is_valid(a_buf) and vim.api.nvim_buf_is_loaded(a_buf) then
    vim.api.nvim_buf_call(a_buf, function() vim.cmd("undo") end)
    undone = vim.api.nvim_buf_get_lines(a_buf, 0, -1, false)[1] == original[dir .. "/a.json"]
  end
  rep("folder_scope", found == 3 and nfiles == 2 and disk_ok and mem_ok and qf_ok and kept and undone and c_buf == -1,
    ("matches=%d files=%d disk untouched=%s in memory=%s quickfix=%s kept=%s undo=%s c.txt buffer=%d"):format(found, nfiles, tostring(disk_ok), tostring(mem_ok), tostring(qf_ok), tostring(kept), tostring(undone), c_buf))
  vim.cmd("silent! %bwipeout!")
  vim.fn.delete(dir, "rf")
end

-- folder_search_only: a search in the folder that replaces nothing leaves no extra buffer (the loaded files are wiped on close)
do
  local dir = vim.fn.resolve("/tmp/nv4j") .. "/d121g-" .. vim.fn.getpid()
  vim.fn.delete(dir, "rf")
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "alpha /dev/x" }, dir .. "/one.txt")
  vim.cmd("cd " .. vim.fn.fnameescape(dir))
  local ob = fresh()
  vim.api.nvim_buf_set_lines(ob, 0, -1, false, { "" })
  local before = #vim.api.nvim_list_bufs()
  local s = panel("/dev/", "/qa/", { scope = "project" })
  vim.wait(8000, function() return not s.project.pending and #s.matches >= 1 end, 50)
  local found = #s.matches
  R.close()
  local after = #vim.api.nvim_list_bufs()
  rep("folder_search_only", found == 1 and after == before and vim.fn.bufnr(dir .. "/one.txt") == -1, ("found=%d buffers before=%d after=%d"):format(found, before, after))
  vim.cmd("silent! %bwipeout!")
  vim.fn.delete(dir, "rf")
end

-- folder_rg_errors: a regex rg cannot read says so (no silent "no matches"); a missing rg is named, not an endless "searching".
do
  local dir = vim.fn.resolve("/tmp/nv4j") .. "/d121h-" .. vim.fn.getpid()
  vim.fn.delete(dir, "rf"); vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "foobar" }, dir .. "/one.txt")
  vim.cmd("cd " .. vim.fn.fnameescape(dir))
  local ob = fresh(); vim.api.nvim_buf_set_lines(ob, 0, -1, false, { "" })
  local s = panel("foo\\ebar", "x", { scope = "project" })
  press("<C-x>") -- regex on
  vim.wait(8000, function() return not s.project.pending end, 50)
  local note = s.project.note
  local dbg = ("err=%s regex=%s scope=%s q=%s pending=%s"):format(tostring(s.err), tostring(s.opts.regex), s.opts.scope, tostring(s.query), tostring(s.project.pending))
  R.close()
  s = panel("foobar", "x", { scope = "project" })
  local path = vim.env.PATH
  vim.env.PATH = "/nonexistent"
  press("<C-l>"); press("<C-l>") -- toggles case twice: runs the collect again with no rg on PATH
  vim.wait(500, function() return s.project.note ~= nil end, 20)
  local nornote, pend = s.project.note, s.project.pending
  vim.env.PATH = path
  R.close()
  rep("folder_rg_errors", note ~= nil and note:find("rg could not search", 1, true) ~= nil and nornote ~= nil and nornote:find("not found", 1, true) ~= nil and not pend,
    ("bad regex note=%s [%s] | no rg note=%s pending=%s"):format(tostring(note), dbg, tostring(nornote), tostring(pend)))
  vim.cmd("silent! %bwipeout!"); vim.fn.delete(dir, "rf")
end

-- folder_old_files_dropped: files found by an earlier query are not searched after the query changes
do
  local dir = vim.fn.resolve("/tmp/nv4j") .. "/d121i-" .. vim.fn.getpid()
  vim.fn.delete(dir, "rf"); vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "alpha" }, dir .. "/a.txt"); vim.fn.writefile({ "beta" }, dir .. "/b.txt")
  vim.cmd("cd " .. vim.fn.fnameescape(dir))
  local ob = fresh(); vim.api.nvim_buf_set_lines(ob, 0, -1, false, { "" })
  local s = panel("alpha", "x", { scope = "project" })
  vim.wait(8000, function() return not s.project.pending and #s.matches == 1 end, 50)
  local first = #s.matches
  local fb = vim.api.nvim_buf_get_lines(s.buf, 0, 1, false)
  vim.api.nvim_buf_set_lines(s.buf, 0, 1, false, { "beta" })
  vim.api.nvim_exec_autocmds("TextChangedI", { buffer = s.buf })
  vim.wait(8000, function() return not s.project.pending and #s.matches == 1 and vim.api.nvim_buf_get_name(s.matches[1].buf):find("b.txt", 1, true) end, 50)
  local only_b = #s.matches == 1 and #s.project.bufs == 1
  R.close()
  rep("folder_old_files_dropped", first == 1 and only_b, ("first=%d only b.txt=%s"):format(first, tostring(only_b)))
  vim.cmd("silent! %bwipeout!"); vim.fn.delete(dir, "rf")
end

-- folder_too_wide: the home folder (or above) is refused: no search, a note, no buffers loaded
do
  fresh()
  vim.cmd("cd " .. vim.fn.fnameescape(vim.uv.os_homedir()))
  local root, why = R.folder(vim.api.nvim_get_current_buf())
  rep("folder_too_wide", root == nil and why ~= nil and why:find("too wide", 1, true) ~= nil, "root=" .. tostring(root) .. " why=" .. tostring(why))
  vim.cmd("cd /tmp")
end


lsp.finish()

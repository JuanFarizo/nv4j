-- Breakpoints that survive the session (IntelliJ keeps them with the project) and a window to manage them
-- (specs/features/debug-run.md "Round 3"; check 126_breakpoints).
--  * Saved to <data>/nv4j/breakpoints.json (path -> entries), outside the repo: never committed. Saved after every change
--    (debounced) and on exit. Files not loaded in this session keep their saved entries.
--  * Restored when jdt.ls attaches to a project (only that project's files): the files are loaded hidden, breakpoints set.
--  * `<leader>dv` window: list (enable/disable, delete, jump, condition, log message, hit count) + details and code preview.
-- nvim-dap has no "disabled" state: a disabled breakpoint is removed from dap and kept here (M.disabled), saved as enabled=false.
local M = {}

M.STORE = vim.fn.stdpath("data") .. "/nv4j/breakpoints.json"
M.disabled = {} -- path -> list of entries { line, condition, logMessage, hitCondition }
M.MAX_FILES = 200

local function bps() return require("dap.breakpoints") end
local function norm(p) return vim.fs.normalize(vim.uv.fs_realpath(p) or p) end

local function read_store()
  local f = io.open(M.STORE, "r")
  if not f then return {} end
  local s = f:read("*a"); f:close()
  local ok, d = pcall(vim.json.decode, s)
  return ok and type(d) == "table" and not vim.islist(d) and d or {}
end

local function write_store(d)
  vim.fn.mkdir(vim.fs.dirname(M.STORE), "p")
  local tmp = M.STORE .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then return end
  f:write(vim.json.encode(d, { indent = "  ", sort_keys = true }), "\n"); f:close()
  os.rename(tmp, M.STORE) -- atomic: a crash never leaves half a file
end

--- Live breakpoints of every loaded buffer: path -> entries (enabled), sorted by line.
function M.live()
  local out = {}
  for buf, list in pairs(bps().get()) do
    local name = vim.api.nvim_buf_get_name(buf)
    if name ~= "" then
      local path = norm(name)
      out[path] = out[path] or {}
      for _, b in ipairs(list) do
        out[path][#out[path] + 1] = { line = b.line, condition = b.condition, logMessage = b.logMessage, hitCondition = b.hitCondition, buf = buf }
      end
      table.sort(out[path], function(a, b) return a.line < b.line end)
    end
  end
  return out
end

local wipe = false -- "clear all" was used: the saved file is emptied too, not only the loaded buffers' part

function M.save()
  local data = wipe and {} or read_store()
  wipe = false
  local live = M.live()
  -- every loaded named buffer is authoritative for its own file
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    local n = vim.api.nvim_buf_get_name(b)
    if n ~= "" and vim.api.nvim_buf_is_loaded(b) and vim.bo[b].buftype == "" then data[norm(n)] = nil end
  end
  for path, list in pairs(live) do
    data[path] = {}
    for _, e in ipairs(list) do data[path][#data[path] + 1] = { line = e.line, condition = e.condition, logMessage = e.logMessage, hitCondition = e.hitCondition } end
  end
  for path, list in pairs(M.disabled) do
    for _, e in ipairs(list) do
      data[path] = data[path] or {}
      data[path][#data[path] + 1] = vim.tbl_extend("force", {}, e, { enabled = false })
    end
  end
  for path, list in pairs(data) do if #list == 0 then data[path] = nil end end
  write_store(data)
end

local timer
local function save_soon()
  if timer then pcall(function() timer:stop(); timer:close() end) end
  timer = vim.uv.new_timer()
  timer:start(300, 0, vim.schedule_wrap(function() pcall(M.save) end))
end
M.save_soon = save_soon

--- Hook nvim-dap's breakpoint functions so every change is saved. Safe to call twice.
function M.setup()
  if M._wrapped then return end
  M._wrapped = true
  local B = bps()
  for _, fn in ipairs({ "toggle", "remove", "remove_by_id" }) do
    local orig = B[fn]
    B[fn] = function(...) local r = orig(...); save_soon(); return r end
  end
  local oclear = B.clear
  B.clear = function() oclear(); M.disabled = {}; wipe = true; save_soon() end
  vim.api.nvim_create_autocmd("VimLeavePre", { group = vim.api.nvim_create_augroup("nv4j_breakpoints", { clear = true }), callback = function() pcall(M.save) end })
end

local function load_buf(path)
  local byname = {}
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    local n = vim.api.nvim_buf_get_name(b)
    if n ~= "" then byname[norm(n)] = b end
  end
  local b, created = require("nv4j.replace").load_file(path, byname)
  if created then vim.bo[b].buflisted = false end -- a silent restore must not fill the buffer list
  return b
end

local function put(buf, e)
  local last = vim.api.nvim_buf_line_count(buf)
  bps().set({ condition = e.condition, log_message = e.logMessage, hit_condition = e.hitCondition }, buf, math.min(math.max(e.line, 1), last))
end

--- Restore the saved breakpoints of the files under `root`. Returns how many were set.
function M.restore(root)
  local data = read_store()
  local prefix = norm(root) .. "/"
  local n, files = 0, 0
  for path, list in pairs(data) do
    if path:sub(1, #prefix) == prefix and vim.fn.filereadable(path) == 1 and files < M.MAX_FILES then
      files = files + 1
      local buf
      local have = {}
      for _, b in ipairs(bps().get()[vim.fn.bufnr(path)] or {}) do have[b.line] = true end
      for _, e in ipairs(list) do
        if e.enabled == false then
          M.disabled[path] = M.disabled[path] or {}
          table.insert(M.disabled[path], { line = e.line, condition = e.condition, logMessage = e.logMessage, hitCondition = e.hitCondition })
        elseif not have[e.line] then
          buf = buf or load_buf(path)
          put(buf, e); n = n + 1
        end
      end
    end
  end
  return n
end

-- ── window ────────────────────────────────────────────────────────────────────────────────────

--- All entries, enabled and disabled, sorted by path and line.
function M.entries()
  local out = {}
  for path, list in pairs(M.live()) do
    for _, e in ipairs(list) do out[#out + 1] = vim.tbl_extend("force", e, { path = path, enabled = true }) end
  end
  for path, list in pairs(M.disabled) do
    for _, e in ipairs(list) do out[#out + 1] = vim.tbl_extend("force", e, { path = path, enabled = false }) end
  end
  table.sort(out, function(a, b) if a.path ~= b.path then return a.path < b.path end return a.line < b.line end)
  return out
end

local function sync(buf)
  local ok, dap = pcall(require, "dap")
  if not ok then return end
  for _, s in pairs(dap.sessions()) do pcall(s.set_breakpoints, s, bps().get(buf)) end
end

local function remove_disabled(e)
  local l = M.disabled[e.path] or {}
  for i, d in ipairs(l) do if d.line == e.line then table.remove(l, i); break end end
end

function M.set_enabled(e, on)
  if on == e.enabled then return end
  if e.enabled then
    bps().remove(e.buf, e.line)
    M.disabled[e.path] = M.disabled[e.path] or {}
    table.insert(M.disabled[e.path], { line = e.line, condition = e.condition, logMessage = e.logMessage, hitCondition = e.hitCondition })
    sync(e.buf)
  else
    remove_disabled(e)
    local buf = load_buf(e.path)
    put(buf, e); sync(buf)
  end
  save_soon()
end

function M.delete(e)
  if e.enabled then bps().remove(e.buf, e.line); sync(e.buf) else remove_disabled(e) end
  save_soon()
end

--- Change condition / logMessage / hitCondition (value "" clears it).
function M.edit(e, field, value)
  value = value ~= "" and value or nil
  e[field] = value
  if e.enabled then
    put(e.buf, e); sync(e.buf)
  else
    for _, d in ipairs(M.disabled[e.path] or {}) do if d.line == e.line then d[field] = value end end
  end
  save_soon()
end

local W -- window state

--- One line for the winbar of the preview: file:line, state, condition, log, hits.
local function detail(e)
  local p = { vim.fn.fnamemodify(e.path, ":~:."):gsub("^.*/src/", "src/") .. ":" .. e.line, e.enabled and "enabled" or "DISABLED" }
  if e.condition then p[#p + 1] = "if " .. e.condition end
  if e.logMessage then p[#p + 1] = "log: " .. e.logMessage end
  if e.hitCondition then p[#p + 1] = "hit " .. e.hitCondition end
  return " " .. table.concat(p, "  ·  ")
end

local function label(e)
  local extra = {}
  if e.condition then extra[#extra + 1] = "if " .. e.condition end
  if e.logMessage then extra[#extra + 1] = "log: " .. e.logMessage end
  if e.hitCondition then extra[#extra + 1] = "hit " .. e.hitCondition end
  return ("[%s] %s:%d%s"):format(e.enabled and "x" or " ", vim.fs.basename(e.path), e.line, #extra > 0 and ("   " .. table.concat(extra, "  ")) or "")
end

local function render(only_details)
  if not W then return end
  if not only_details then W.items = M.entries() end
  if not only_details then
    local lines = { "Line breakpoints (" .. #W.items .. ")" }
    W.first = #lines + 1
    for _, e in ipairs(W.items) do lines[#lines + 1] = label(e) end
    if #W.items == 0 then lines[#lines + 1] = "  none: <leader>db on a line adds one" end
    vim.bo[W.lbuf].modifiable = true
    vim.api.nvim_buf_set_lines(W.lbuf, 0, -1, false, lines)
    vim.bo[W.lbuf].modifiable = false
  end
  -- the file itself in the right window (real buffer: treesitter colors, LSP signs), details in its winbar
  local row = vim.api.nvim_win_get_cursor(W.lwin)[1] - W.first + 1
  local e = W.items[row]
  if not e then vim.wo[W.rwin].winbar = ""; return end
  local buf = load_buf(e.path)
  if vim.api.nvim_win_get_buf(W.rwin) ~= buf then vim.api.nvim_win_set_buf(W.rwin, buf) end
  vim.wo[W.rwin].number = true
  vim.wo[W.rwin].cursorline = true
  vim.wo[W.rwin].wrap = false
  vim.wo[W.rwin].winbar = "%#Title#" .. W.detail(e):gsub("%%", "%%%%")
  pcall(vim.api.nvim_win_set_cursor, W.rwin, { math.min(e.line, vim.api.nvim_buf_line_count(buf)), 0 })
  vim.api.nvim_win_call(W.rwin, function() vim.cmd("normal! zz") end)
end

local function current()
  local row = vim.api.nvim_win_get_cursor(W.lwin)[1] - W.first + 1
  return W.items[row], row
end

function M.close()
  if not W then return end
  for _, w in ipairs({ W.lwin, W.rwin }) do if vim.api.nvim_win_is_valid(w) then vim.api.nvim_win_close(w, true) end end
  W = nil
end

function M.open()
  if W then M.close() end
  local cols, rows = vim.o.columns, vim.o.lines
  local w, h = math.floor(cols * 0.9), math.floor(rows * 0.7)
  local r0, c0 = math.floor((rows - h) / 2), math.floor((cols - w) / 2)
  local lw = math.max(40, math.floor(w * 0.45))
  W = { lbuf = vim.api.nvim_create_buf(false, true), rbuf = vim.api.nvim_create_buf(false, true), detail = detail }
  for _, b in ipairs({ W.lbuf, W.rbuf }) do vim.bo[b].bufhidden = "wipe"; vim.bo[b].modifiable = false end -- rbuf is only the placeholder until a file is shown
  W.lwin = vim.api.nvim_open_win(W.lbuf, true, { relative = "editor", row = r0, col = c0, width = lw, height = h, style = "minimal", border = "rounded",
    title = " Breakpoints ", footer = " <Space> enable  dd delete  <CR> go  c condition  l log  h hits  q close ", footer_pos = "left" })
  W.rwin = vim.api.nvim_open_win(W.rbuf, false, { relative = "editor", row = r0, col = c0 + lw + 2, width = w - lw - 2, height = h, style = "minimal", border = "rounded", title = " Code ", focusable = false })
  vim.wo[W.lwin].cursorline = true
  W.first = 2
  render()
  vim.api.nvim_win_set_cursor(W.lwin, { math.min(W.first, vim.api.nvim_buf_line_count(W.lbuf)), 0 })
  render()
  local function map(lhs, fn, desc) vim.keymap.set("n", lhs, fn, { buffer = W.lbuf, nowait = true, desc = desc }) end
  local function after(f) return function() local e = current(); if e then f(e); render() end end end
  map("q", M.close, "Close"); map("<Esc>", M.close, "Close")
  map("<Space>", after(function(e) M.set_enabled(e, not e.enabled) end), "Enable / disable")
  map("x", after(function(e) M.set_enabled(e, not e.enabled) end), "Enable / disable")
  map("dd", function()
    local e, row = current()
    if e then M.delete(e); render(); pcall(vim.api.nvim_win_set_cursor, W.lwin, { math.min(row + W.first - 1, vim.api.nvim_buf_line_count(W.lbuf)), 0 }); render() end
  end, "Delete")
  map("<CR>", function()
    local e = current()
    if not e then return end
    M.close()
    vim.cmd("edit " .. vim.fn.fnameescape(e.path))
    pcall(vim.api.nvim_win_set_cursor, 0, { e.line, 0 })
    vim.cmd("normal! zz")
  end, "Go to the breakpoint")
  for _, k in ipairs({ { "c", "condition", "Condition: " }, { "l", "logMessage", "Log message ({expr}): " }, { "h", "hitCondition", "Stop on hit (3, >5, %2): " } }) do
    map(k[1], function()
      local e = current()
      if not e then return end
      local function apply(v)
        if v ~= nil and W then M.edit(e, k[2], v); render() end
      end
      if k[2] == "hitCondition" then return vim.ui.input({ prompt = k[3], default = e[k[2]] or "" }, apply) end
      -- condition and log message: an input float that completes locals, fields and members at the breakpoint's line
      require("nv4j.exprcomplete").prompt({ title = k[3], default = e[k[2]] or "", path = e.path, line = e.line, kind = k[2] == "logMessage" and "log" or "expr", bool = k[2] == "condition" }, apply)
    end, "Edit " .. k[2])
  end
  vim.api.nvim_create_autocmd("CursorMoved", { buffer = W.lbuf, callback = function() render(true) end })
  return W
end

function M.state() return W end

return M

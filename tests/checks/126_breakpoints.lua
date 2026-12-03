-- Persistent breakpoints and the breakpoints window (nv4j/breakpoints.lua). Pure: temp files, store redirected to /tmp, no jdt.ls.
--  roundtrip   : breakpoints with condition / log message / hit count are saved, wiped from dap, restored (same lines and fields).
--  other_root  : restore(root) touches only files under that root.
--  unloaded    : a saved entry for a file not loaded in this session survives another save.
--  clear_wipes : clear all (the dap function) empties the saved file too.
--  disable     : disabling removes the breakpoint from dap, keeps it (enabled=false) in the store; enabling puts it back.
--  window      : <leader>dv lists them, x disables, dd deletes, <CR> jumps to file and line.
--  edit        : c/l/h edit fields through M.edit; "" clears.
--  wiring      : jdt.ls attach calls restore; <leader>dv is mapped.
-- Controls: tests/lib/control_126.sh.
vim.o.confirm = false
local lsp = require("lsp")
local P = "126_breakpoints."
local function rep(n, ok, d) lsp.report(P .. n, ok and true or false, d) end
pcall(vim.cmd, "Lazy! load nvim-dap nvim-dap-ui")
pcall(vim.cmd, "doautocmd User VeryLazy")
local B = require("nv4j.breakpoints")
local bps = require("dap.breakpoints")
local T = vim.fn.resolve("/tmp/nv4j") .. "/d126-" .. vim.fn.getpid()
vim.fn.delete(T, "rf"); vim.fn.mkdir(T .. "/projA/src", "p"); vim.fn.mkdir(T .. "/projB", "p")
B.STORE = T .. "/store.json"
B.setup()
local function lines(n) local t = {} for i = 1, n do t[i] = "line " .. i end return t end
local A1, A2, B1 = T .. "/projA/src/One.java", T .. "/projA/src/Two.java", T .. "/projB/Other.java"
for _, f in ipairs({ A1, A2, B1 }) do vim.fn.writefile(lines(30), f) end
local function open(f) vim.cmd("edit " .. f); return vim.api.nvim_get_current_buf() end
local function find(buf, line) for _, b in ipairs(bps.get(buf)[buf] or {}) do if b.line == line then return b end end end

local b1 = open(A1)
bps.set({}, b1, 5); bps.set({ condition = "x > 1" }, b1, 10); bps.set({ log_message = "hi {x}" }, b1, 12); bps.set({ hit_condition = ">2" }, b1, 20)
local b3 = open(B1); bps.set({}, b3, 7)
B.save()
local saved_copy = vim.fn.readfile(B.STORE)
bps.clear() -- the wrapper empties the store on clear (that flag is consumed by a save): save, then put the copy back = a new session
B.save()
vim.fn.writefile(saved_copy, B.STORE)
B.disabled = {}
vim.cmd("silent! %bwipeout!")
local n = B.restore(T .. "/projA")
local rb = vim.fn.bufnr(A1)
local c, l, h = find(rb, 10), find(rb, 12), find(rb, 20)
rep("roundtrip", n == 4 and find(rb, 5) ~= nil and c and c.condition == "x > 1" and l and l.logMessage == "hi {x}" and h and h.hitCondition == ">2",
  ("restored=%d cond=%s log=%s hit=%s"):format(n, c and c.condition, l and l.logMessage, h and h.hitCondition))
rep("other_root", vim.fn.bufnr(B1) == -1 or not find(vim.fn.bufnr(B1), 7), "projB untouched: " .. tostring(vim.fn.bufnr(B1)))

-- unloaded: B1 is not loaded now; saving must keep its saved entry
B.save()
local saved = vim.json.decode(table.concat(vim.fn.readfile(B.STORE), "\n"))
local kept = false
for p, list in pairs(saved) do if p:find("Other.java", 1, true) and #list == 1 and list[1].line == 7 then kept = true end end
rep("unloaded", kept, vim.inspect(vim.tbl_keys(saved)))

-- disable / enable
local e5
for _, e in ipairs(B.entries()) do if e.path:find("One.java", 1, true) and e.line == 5 then e5 = e end end
B.set_enabled(e5, false)
local gone = find(rb, 5) == nil and #B.disabled[e5.path] == 1
B.save()
local st = vim.json.decode(table.concat(vim.fn.readfile(B.STORE), "\n"))
local dis = false
for p, list in pairs(st) do if p:find("One.java", 1, true) then for _, e in ipairs(list) do if e.line == 5 and e.enabled == false then dis = true end end end end
local e5b
for _, e in ipairs(B.entries()) do if e.line == 5 and e.path:find("One.java", 1, true) then e5b = e end end
B.set_enabled(e5b, true)
rep("disable", gone and dis and find(rb, 5) ~= nil and #(B.disabled[e5.path] or {}) == 0, ("gone=%s stored=%s back=%s"):format(tostring(gone), tostring(dis), tostring(find(rb, 5) ~= nil)))

-- edit
local e10
for _, e in ipairs(B.entries()) do if e.line == 10 and e.path:find("One.java", 1, true) then e10 = e end end
B.edit(e10, "condition", "y == 2"); local a = find(rb, 10).condition
B.edit(e10, "condition", ""); local z = find(rb, 10).condition
rep("edit", a == "y == 2" and z == nil, tostring(a) .. " / " .. tostring(z))

-- window
open(A2)
B.open()
local W = B.state()
local txt = table.concat(vim.api.nvim_buf_get_lines(W.lbuf, 0, -1, false), "\n")
local listed = txt:find("One.java:5", 1, true) and txt:find("One.java:12", 1, true) and txt:find("log: hi {x}", 1, true) and txt:find("hit >2", 1, true)
vim.api.nvim_win_set_cursor(W.lwin, { W.first, 0 }) -- first item: One.java:5
vim.api.nvim_exec_autocmds("CursorMoved", { buffer = W.lbuf })
local pb = vim.api.nvim_win_get_buf(W.rwin)
local preview = vim.api.nvim_buf_get_name(pb):find("One.java", 1, true) and vim.api.nvim_win_get_cursor(W.rwin)[1] == 5 and vim.wo[W.rwin].winbar:find("One.java:5", 1, true) ~= nil and vim.wo[W.rwin].number == true
vim.api.nvim_feedkeys(vim.keycode("x"), "x", false)
local off = find(rb, 5) == nil
local first = vim.api.nvim_buf_get_lines(W.lbuf, W.first - 1, W.first, false)[1]
vim.api.nvim_feedkeys(vim.keycode("dd"), "x", false)
local deleted = #(B.disabled[e5.path] or {}) == 0
-- <CR> on the first remaining item: line 10 of One.java
vim.api.nvim_win_set_cursor(W.lwin, { W.first, 0 })
vim.api.nvim_feedkeys(vim.keycode("<CR>"), "x", false)
local here = vim.api.nvim_buf_get_name(0):find("One.java", 1, true) and vim.api.nvim_win_get_cursor(0)[1]
rep("window", listed and preview and off and first:find("[ ]", 1, true) and deleted and here == 10 and B.state() == nil, ("listed=%s off=%s first=%q deleted=%s jumped=%s closed=%s"):format(tostring(listed), tostring(off), tostring(first), tostring(deleted), tostring(here), tostring(B.state() == nil)))

-- clear wipes
require("dap.breakpoints").clear()
B.save()
local after = vim.json.decode(table.concat(vim.fn.readfile(B.STORE), "\n"))
rep("clear_wipes", vim.tbl_isempty(after) and vim.tbl_isempty(B.disabled), vim.inspect(vim.tbl_keys(after)))

local j = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lua/plugins/java.lua"), "\n")
rep("wiring", j:find('require("nv4j.breakpoints").restore(root)', 1, true) ~= nil and vim.fn.maparg("<leader>dv", "n", false, true).desc == "Breakpoints window", "java.lua + key")
vim.fn.delete(T, "rf")
lsp.finish()

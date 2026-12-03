-- Debug extras (nv4j/debugplus.lua, plugins/debug.lua). Pure: no jdt.ls, no debuggee, no session.
--  keys       : <leader>dL dh dE dA dq dX are mapped, and LazyVim's own da / dl are untouched.
--  logpoint   : sets a breakpoint with a logMessage on the cursor line.
--  hit_count  : sets a breakpoint with hitCondition.
--  list_clear : list puts every breakpoint in the quickfix; clear removes them all.
--  exceptions : each mode reaches nvim-dap (filters), a bad mode is refused, mode is remembered.
--  attach     : host:port parsed into a java attach configuration; garbage is refused and starts nothing.
--  signs      : five distinct sign glyphs defined once nvim-dap is loaded.
--  ui_layout  : dap-ui has the left stack and a bottom layout with clickable controls on the REPL.
-- Controls: tests/lib/control_122.sh (nolog, nohit, noclear).
vim.o.confirm = false
local lsp = require("lsp")
local P = "122_debug_plus."
local function rep(name, ok, detail) lsp.report(P .. name, ok and true or false, detail) end
pcall(vim.cmd, "Lazy! load nvim-dap nvim-dap-ui")
pcall(vim.cmd, "doautocmd User VeryLazy")
local D = require("nv4j.debugplus")
local dap = require("dap")
local bps = require("dap.breakpoints")

local f = "/tmp/nv4j/d122-" .. vim.fn.getpid() .. ".java"
vim.fn.writefile({ "class A {", "  void m() {", "    int x = 1;", "  }", "}" }, f)
vim.cmd("edit " .. f)
local buf = vim.api.nvim_get_current_buf()
local function at(line) vim.api.nvim_win_set_cursor(0, { line, 0 }) end
local function bp(line) return bps.get(buf)[buf] and vim.tbl_filter(function(b) return b.line == line end, bps.get(buf)[buf])[1] end

local miss = {}
for _, k in ipairs({ "<leader>dL", "<leader>dh", "<leader>dE", "<leader>dA", "<leader>dq", "<leader>dX", "<leader>dD" }) do
  if vim.fn.maparg(k, "n", false, true).desc == nil then miss[#miss + 1] = k end
end
local da, dl = vim.fn.maparg("<leader>da", "n", false, true).desc, vim.fn.maparg("<leader>dl", "n", false, true).desc
rep("keys", #miss == 0 and da == "Run with Args" and dl == "Run Last", ("missing=%s da=%s dl=%s"):format(table.concat(miss, ","), tostring(da), tostring(dl)))

at(3); D.logpoint("x is {x}")
local b3 = bp(3)
rep("logpoint", b3 ~= nil and b3.logMessage == "x is {x}", vim.inspect(b3))

at(2); D.hit_count(">2")
local b2 = bp(2)
rep("hit_count", b2 ~= nil and b2.hitCondition == ">2", vim.inspect(b2))

local n = D.list(false)
D.clear()
local left = vim.tbl_count(bps.get())
rep("list_clear", n == 2 and left == 0, ("qf=%d after clear=%d"):format(n, left))

local seen
local orig = dap.set_exception_breakpoints
dap.set_exception_breakpoints = function(f2) seen = f2 end
local ok = true
for _, mw in ipairs({ { "both", 2 }, { "uncaught", 1 }, { "caught", 1 }, { "off", 0 } }) do
  local mode, want = mw[1], mw[2]
  seen = nil; D.exceptions(mode)
  ok = ok and seen ~= nil and #seen == want and D.exc_mode == mode
end
seen = nil; D.exceptions("bogus")
dap.set_exception_breakpoints = orig
rep("exceptions", ok and seen == nil and D.exc_mode == "off", "last mode=" .. D.exc_mode)

local ran
local orun = dap.run
dap.run = function(c) ran = c end
local c = D.attach("10.0.0.5:5006")
local good = ran and ran.request == "attach" and ran.type == "java" and ran.hostName == "10.0.0.5" and ran.port == 5006
ran = nil; D.attach("nonsense")
local refused = ran == nil
local d = D.attach("5005")
dap.run = orun
local v6 = (function() local r2; local o2 = dap.run; dap.run = function(c) r2 = c end; D.attach("[::1]:5007"); dap.run = o2; return r2 end)()
rep("attach", good and refused and v6 and v6.hostName == "::1" and v6.port == 5007 and d.hostName == "localhost" and d.port == 5005, vim.inspect(c))

local names = {}
for k in pairs(D.SIGNS) do names[#names + 1] = k end
D.signs()
local glyphs, okg = {}, true
for _, k in ipairs(names) do
  local def = vim.fn.sign_getdefined(k)[1]
  okg = okg and def ~= nil; if def then glyphs[def.text:gsub("%s", "")] = true end
end
rep("signs", okg and vim.tbl_count(glyphs) == 5, "glyphs=" .. vim.tbl_count(glyphs))

local cfg = require("lazy.core.config").plugins["nvim-dap-ui"]
local o = cfg and require("lazy.core.plugin").values(cfg, "opts", false) or {}
rep("ui_layout", o.layouts and #o.layouts == 2 and o.layouts[1].position == "left" and o.layouts[2].position == "bottom" and o.controls and o.controls.enabled == true, vim.inspect(o.controls))

-- eval_enter: <leader>de and A-F8 open the eval float AND enter it (fields of an object can be opened with <CR>)
do
  local K = require("nv4j.debugkeys")
  local ui = require("dapui")
  local got
  local oe = ui.eval
  ui.eval = function(e, a) got = a end
  D.map_eval()
  local m = vim.fn.maparg("<leader>de", "n", false, true)
  if m.callback then m.callback() end
  ui.eval = oe
  local src = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lua/nv4j/debugkeys.lua"), "\n")
  local pl = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lua/plugins/debug.lua"), "\n")
  rep("eval_enter", got ~= nil and pl:find("dp().map_eval()", 1, true) ~= nil and got.enter == true and K.EVAL_OPTS.enter == true and src:find("eval, expr, M.EVAL_OPTS", 1, true) ~= nil, vim.inspect(got))
end

-- disconnect: no session = no call; with a session it detaches and does NOT terminate the program
do
  local calls = {}
  local os_, od = dap.session, dap.disconnect
  dap.disconnect = function(a) calls[#calls + 1] = a end
  dap.session = function() return nil end
  D.disconnect()
  local none = #calls
  dap.session = function() return {} end
  D.disconnect()
  dap.session, dap.disconnect = os_, od
  rep("disconnect", none == 0 and #calls == 1 and calls[1].terminateDebuggee == false, vim.inspect(calls))
end

-- completion wiring (pure part; the jdt.ls part is check 127): word conversion, <leader>dB, the REPL autocmd, the window prompts
do
  local E = require("nv4j.exprcomplete")
  local w = E.to_words({ { label = "getName() : String", kind = 2, insertText = "getName", detail = "String" }, { label = "count", kind = 6, textEdit = { newText = "count" } }, { label = "<snippet>", insertText = "$0" } })
  local ok_words = #w == 2 and w[1].word == "getName(" and w[2].word == "count"
  D.map_eval()
  local m = vim.fn.maparg("<leader>dB", "n", false, true)
  vim.cmd("edit " .. f)
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  D.condition("x > 1")
  local cb = bp(3)
  D.repl_completion()
  local au = #vim.api.nvim_get_autocmds({ group = "nv4j_repl_complete", event = "FileType" }) > 0
  local bsrc = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lua/nv4j/breakpoints.lua"), "\n")
  rep("completion_wiring", ok_words and m.desc == "Breakpoint condition (completes)" and cb ~= nil and cb.condition == "x > 1" and au and bsrc:find("exprcomplete\").prompt", 1, true) ~= nil,
    ("words=%s dB=%s cond=%s autocmd=%s"):format(tostring(ok_words), tostring(m.desc), cb and cb.condition, tostring(au)))
  bps.clear()
end

-- clear_condition: the input is prefilled with the existing condition; accepting it EMPTY removes the condition (breakpoint stays),
-- and an empty answer on a line without a breakpoint creates nothing. Same for the logpoint message.
do
  vim.cmd("edit " .. f)
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  bps.clear()
  D.condition("x > 1")
  local p = D.condition()
  local prefilled = vim.api.nvim_buf_get_lines(p.buf, 0, 1, false)[1]
  vim.api.nvim_buf_set_lines(p.buf, 0, -1, false, { "" })
  p.accept()
  local kept = bp(3)
  local cleared = kept ~= nil and kept.condition == nil
  vim.api.nvim_win_set_cursor(0, { 4, 0 })
  local p2 = D.condition()
  vim.api.nvim_buf_set_lines(p2.buf, 0, -1, false, { "" })
  p2.accept()
  local none = bp(4) == nil
  vim.api.nvim_win_set_cursor(0, { 3, 0 })
  dap.set_breakpoint(nil, nil, "hello {x}")
  local lp = D.logpoint()
  local lprefilled = vim.api.nvim_buf_get_lines(lp.buf, 0, 1, false)[1]
  vim.api.nvim_buf_set_lines(lp.buf, 0, -1, false, { "" })
  lp.accept()
  local lkept = bp(3)
  rep("clear_condition", prefilled == "x > 1" and cleared and none and lprefilled == "hello {x}" and lkept ~= nil and lkept.logMessage == nil,
    ("prefilled=%q cleared=%s none=%s log prefilled=%q log cleared=%s"):format(tostring(prefilled), tostring(cleared), tostring(none), tostring(lprefilled), tostring(lkept and lkept.logMessage == nil)))
  bps.clear()
end

-- hints: the key line sits in the winbar of a dapui_console window, with the platform breakpoint key, and the % in it is escaped
D.setup_hints()
vim.cmd("botright 5split")
local hb = vim.api.nvim_create_buf(false, true)
vim.api.nvim_win_set_buf(0, hb)
vim.bo[hb].filetype = "dapui_console"
local wb = vim.wo[vim.api.nvim_get_current_win()].winbar
rep("hints", wb:find("F8 over", 1, true) and wb:find("<leader>dt stop", 1, true) and (wb:find("D-F8", 1, true) or wb:find("C-F8", 1, true)) and not D.hints():find("%%"), wb)
vim.cmd("close")

vim.fn.delete(f)
lsp.finish()

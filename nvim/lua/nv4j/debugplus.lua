-- Debug extras (specs/features/debug-run.md "Round 2"; check 122_debug_plus): logpoint, hit count, exception breakpoints,
-- attach to a running JVM, breakpoint list in the quickfix, clear all, signs. Pure nvim-dap calls, no jdt.ls needed.
local M = {}

local function dap() return require("dap") end
local function note(msg, lvl) vim.notify(msg, lvl or vim.log.levels.INFO, { title = "Nv4J Debug" }) end

--- The breakpoint on `line` of `buf`, or nil.
local function bp_at(buf, line)
  for _, b in ipairs(require("dap.breakpoints").get(buf)[buf] or {}) do if b.line == line then return b end end
end
M.bp_at = bp_at

--- Logpoint on the cursor line: prints `msg` ({expr} is evaluated) without stopping.
function M.logpoint(msg)
  if msg == nil then
    -- no text yet: ask in the completing input float (locals and members at this line); the breakpoint is set when it is accepted
    local buf, line = vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)[1]
    local cur = bp_at(buf, line)
    return require("nv4j.exprcomplete").prompt({ title = "Log message ({expr} is evaluated; empty removes it)", default = cur and cur.logMessage or "", path = vim.api.nvim_buf_get_name(buf), line = line, kind = "log" }, function(v)
      if v == "" and not (cur and cur.logMessage) then return end
      vim.api.nvim_buf_call(buf, function() vim.api.nvim_win_set_cursor(0, { line, 0 }); dap().set_breakpoint(nil, nil, v ~= "" and v or nil) end)
    end)
  end
  if msg == "" then return end
  dap().set_breakpoint(nil, nil, msg)
  return msg
end


--- Conditional breakpoint on the cursor line, condition typed in the completing input float.
function M.condition(cond)
  if cond == nil then
    local buf, line = vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)[1]
    local cur = bp_at(buf, line)
    return require("nv4j.exprcomplete").prompt({ title = "Condition (empty removes it)", default = cur and cur.condition or "", path = vim.api.nvim_buf_get_name(buf), line = line, kind = "expr", bool = true }, function(v)
      if v == "" and not (cur and cur.condition) then return end -- nothing to remove, and no breakpoint is created by an empty answer
      vim.api.nvim_buf_call(buf, function() vim.api.nvim_win_set_cursor(0, { line, 0 }); dap().set_breakpoint(v ~= "" and v or nil) end)
    end)
  end
  dap().set_breakpoint(cond)
  return cond
end

--- Breakpoint that stops only on the Nth hit (hitCondition): "3" stops on the 3rd, ">5" after the 5th.
function M.hit_count(cond)
  if cond == nil then cond = vim.fn.input("Stop on hit (3, >5, %2): ") end
  if cond == "" then return end
  dap().set_breakpoint(nil, cond)
  return cond
end

M.EXC = { off = {}, uncaught = { "uncaught" }, caught = { "caught" }, both = { "caught", "uncaught" } }
M.exc_mode = "off"

--- Stop on exceptions: uncaught / caught / both / off. Remembered by nvim-dap and sent to the next session too.
function M.exceptions(mode)
  if mode == nil then
    return vim.ui.select({ "uncaught", "caught", "both", "off" }, { prompt = "Stop on exceptions (now: " .. M.exc_mode .. ")" }, function(c)
      if c then M.exceptions(c) end
    end)
  end
  if not M.EXC[mode] then return note("exceptions: uncaught | caught | both | off", vim.log.levels.WARN) end
  dap().set_exception_breakpoints(M.EXC[mode])
  M.exc_mode = mode
  note("stop on exceptions: " .. mode)
  return mode
end

--- Attach to a JVM started with -agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005.
function M.attach(target)
  if target == nil then target = vim.fn.input("Attach to host:port ", "localhost:5005") end
  local t = target or ""
  local host, port = t:match("^%s*%[([%x:.]+)%]:(%d+)%s*$") -- [::1]:5005
  if not port then host, port = t:match("^%s*([^:%s]+):(%d+)%s*$") end
  if not port then port = t:match("^%s*(%d+)%s*$") end
  host = host or "localhost"
  if not port then return note("attach: expected host:port, e.g. localhost:5005", vim.log.levels.WARN) end
  local cfg = { type = "java", request = "attach", name = "Attach " .. host .. ":" .. port,
    hostName = host, port = tonumber(port) }
  dap().run(cfg)
  return cfg
end

--- Every breakpoint in the quickfix list (file, line, kind), opened. Returns the item count.
function M.list(open)
  dap().list_breakpoints(open ~= false)
  return #vim.fn.getqflist()
end

--- Detach the debugger and leave the program running (an attached JVM keeps serving). `<leader>dt` is the one that ends the program.
function M.disconnect()
  local d = dap()
  if not d.session() then return note("no debug session", vim.log.levels.WARN) end
  d.disconnect({ terminateDebuggee = false })
  pcall(function() require("dapui").close({}) end)
  note("disconnected: the program keeps running")
end

function M.clear()
  dap().clear_breakpoints()
  note("all breakpoints cleared")
end

--- Signs: one glyph per kind, so a conditional, a logpoint or a rejected breakpoint is not a plain red dot.
M.SIGNS = {
  DapBreakpoint = { text = "●", texthl = "DiagnosticError" },
  DapBreakpointCondition = { text = "◆", texthl = "DiagnosticWarn" },
  DapLogPoint = { text = "◇", texthl = "DiagnosticInfo" },
  DapBreakpointRejected = { text = "○", texthl = "DiagnosticHint" },
  DapStopped = { text = "▶", texthl = "DiagnosticOk", linehl = "CursorLine", numhl = "DiagnosticOk" },
}
function M.signs()
  for name, s in pairs(M.SIGNS) do vim.fn.sign_define(name, s) end
end

--- One line of the keys that work during a session, shown under the icons: the winbar of the dap-ui console window (the icons are the
--- winbar of the REPL next to it). `%%` escapes keep the statusline parser from reading text as items.
function M.hints()
  local bp = require("nv4j.debugkeys").bpkey():gsub("[<>]", "")
  return "  F7 into  F8 over  S-F8 out  F9 resume  A-F9 to cursor  A-F8 eval  " .. bp .. " breakpoint  <leader>dt stop"
end

function M.hint_window(win)
  if not (win and vim.api.nvim_win_is_valid(win)) then return end
  vim.wo[win].winbar = "%#Comment#" .. M.hints():gsub("%%", "%%%%")
end

function M.setup_hints()
  vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter" }, {
    group = vim.api.nvim_create_augroup("nv4j_debug_hints", { clear = true }),
    callback = function(a)
      if vim.bo[a.buf].filetype ~= "dapui_console" then return end
      for _, w in ipairs(vim.fn.win_findbuf(a.buf)) do M.hint_window(w) end
    end,
  })
end

--- The debug REPL and the watches complete locals, fields and members at the line where the program is stopped (jdt.ls, virtual copy).
function M.repl_completion()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("nv4j_repl_complete", { clear = true }),
    pattern = { "dap-repl", "dapui_watches" },
    callback = function(a)
      require("nv4j.exprcomplete").attach(a.buf, function()
        local s = require("dap").session()
        local f = s and s.current_frame
        if f and f.source and f.source.path then return { path = f.source.path, line = f.line } end
      end, function(b)
        local line = vim.api.nvim_get_current_line()
        if vim.bo[b].buftype == "prompt" then line = line:sub(#vim.fn.prompt_getprompt(b) + 1) end
        local col = vim.api.nvim_win_get_cursor(0)[2] - (#vim.api.nvim_get_current_line() - #line)
        return line, math.max(col, 0)
      end)
    end,
  })
end

--- <leader>de: LazyVim's key opens the eval float without entering it; here it enters (set after nvim-dap loads, so it wins).
function M.map_eval()
  -- LazyVim's <leader>dB asks with a plain input; ours completes (set here, after nvim-dap loads, so it wins like <leader>de)
  vim.keymap.set("n", "<leader>dB", function() M.condition() end, { desc = "Breakpoint condition (completes)" })
  vim.keymap.set({ "n", "x" }, "<leader>de", function() require("dapui").eval(nil, require("nv4j.debugkeys").EVAL_OPTS) end, { desc = "Eval (enters the float)" })
end

return M

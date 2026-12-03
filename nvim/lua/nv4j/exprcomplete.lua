-- Expressions typed outside a Java buffer: a breakpoint condition, the {expr} of a logpoint, the debug REPL and the watches
-- (specs/features/debug-run.md "Round 4/5"; checks 127, 128). Like IntelliJ / Eclipse / STS they are COMPILED in the context of the
-- line: jdt.ls gets a VIRTUAL copy of the file (never written, never the real buffer) with `boolean __nv4jExpr1 = (<text>);` (condition)
-- or `Object __nv4jExpr1 = (<text>);` inserted before the line. From that one document come
--   completion  : locals, parameters, fields, methods in scope there, and `x.` members;
--   validation  : jdt.ls errors on the inserted line (unknown name, syntax, "cannot convert from int to boolean");
--   colors      : the Java treesitter query on the text (no LSP needed).
local M = {}

local NS = vim.api.nvim_create_namespace("nv4j_expr") -- colors
local ERR = vim.api.nvim_create_namespace("nv4j_expr_err") -- error underlines
local sessions = {} -- virtual uri -> session, for the diagnostics that jdt.ls publishes for it

local function client_for(path)
  for _, c in ipairs(vim.lsp.get_clients({ name = "jdtls" })) do
    local root = c.config.root_dir
    if root and path:sub(1, #root + 1) == root .. "/" then return c end
  end
end

local function source_lines(path)
  local b = vim.fn.bufnr(path)
  if b > 0 and vim.api.nvim_buf_is_loaded(b) then return vim.api.nvim_buf_get_lines(b, 0, -1, false) end
  local ok, l = pcall(vim.fn.readfile, path)
  return ok and l or nil
end

-- jdt.ls publishes diagnostics for the virtual document like for any file; Neovim would create a buffer for it. Those go to the
-- session instead and never reach the default handler (no buffer, no diagnostic in the UI).
local function route(handlers)
  local orig = handlers["textDocument/publishDiagnostics"]
  if orig and M._routed and M._routed[orig] then return end
  local function h(err, result, ctx, config)
    local s = result and sessions[result.uri]
    if s then return s.on_publish(result) end
    if orig then return orig(err, result, ctx, config) end
  end
  M._routed = M._routed or {}
  M._routed[h] = true
  handlers["textDocument/publishDiagnostics"] = h
end

--- A session for expressions evaluated at `path`:`line` (1-based). `mode` = "bool" (a condition) or "obj" (any expression).
--- nil when jdt.ls does not serve the file.
function M.session(path, line, mode)
  path = vim.fs.normalize(path or "")
  local client = client_for(path)
  local lines = source_lines(path)
  if not (client and lines) then return nil end
  local type_ = mode == "bool" and "boolean" or "Object"
  local s = { client = client, path = path, line = math.min(math.max(line, 1), #lines + 1), version = 0, opened = false, token = 0,
    pending = false, errors = nil, mode = mode or "obj" }
  s.uri = vim.uri_from_fname(vim.fs.dirname(path) .. "/__Nv4jExpr.java")
  sessions[s.uri] = s
  route(vim.lsp.handlers)
  if rawget(client.handlers or {}, "textDocument/publishDiagnostics") then route(client.handlers) end

  local function prefix(i) return ("%s __nv4jExpr%d = ("):format(type_, i) end

  --- Send `pieces` (a list of expression texts, one per inserted line). `active`/`col`: piece index and byte column of the cursor, with
  --- `cb(items)` to get completion items for it. Marks the session pending until jdt.ls publishes the diagnostics of this version.
  function s.update(pieces, active, col, cb)
    s.version = s.version + 1
    s.pieces, s.pending, s.errors = pieces, true, nil
    local t = vim.list_slice(lines, 1, s.line - 1)
    for i, p in ipairs(pieces) do t[#t + 1] = prefix(i) .. p .. ");" end
    for i = s.line, #lines do t[#t + 1] = lines[i] end
    local body = table.concat(t, "\n")
    if not s.opened then
      s.opened = true
      client:notify("textDocument/didOpen", { textDocument = { uri = s.uri, languageId = "java", version = s.version, text = body } })
    else
      client:notify("textDocument/didChange", { textDocument = { uri = s.uri, version = s.version }, contentChanges = { { text = body } } })
    end
    if cb and active then
      s.token = s.token + 1
      local mine = s.token
      client:request("textDocument/completion", { textDocument = { uri = s.uri },
        position = { line = s.line - 1 + active - 1, character = #prefix(active) + col } }, function(err, res)
        if mine == s.token and not err then cb(res and (res.items or res) or {}) end
      end)
    end
  end

  --- Compatibility: one expression.
  function s.complete(text, col, cb) s.update({ text }, 1, col, cb) end

  function s.on_publish(result)
    if result.version and result.version ~= s.version then return end -- an answer for an older text
    local errs = {}
    for _, d in ipairs(result.diagnostics or {}) do
      local row = d.range.start.line - (s.line - 1) + 1 -- piece index
      if (d.severity == nil or d.severity == 1) and row >= 1 and row <= #(s.pieces or {}) then
        local pl = #prefix(row)
        errs[#errs + 1] = { piece = row, col = math.max(d.range.start.character - pl, 0), ecol = math.max(d.range["end"].character - pl, 0), message = d.message }
      end
    end
    s.errors, s.pending = errs, false
    if s.listener then s.listener(errs) end
  end

  --- Wait (the UI stays responsive) until the diagnostics of the last update arrived. Returns true when they did.
  function s.wait(ms) return vim.wait(ms or 3500, function() return not s.pending end, 20) end

  function s.close()
    s.token = s.token + 1
    sessions[s.uri] = nil
    if s.opened then
      s.opened = false
      pcall(client.notify, client, "textDocument/didClose", { textDocument = { uri = s.uri } })
    end
  end
  return s
end

--- LSP items -> `complete()` items: the identifier (methods get "("), the label as the menu text.
function M.to_words(items, limit)
  local out = {}
  for _, it in ipairs(items) do
    local raw = (it.textEdit and it.textEdit.newText) or it.insertText or it.label or ""
    local word = raw:match("^[%a_][%w_$]*")
    if word then
      if it.kind == 2 or it.kind == 3 then word = word .. "(" end
      out[#out + 1] = { word = word, abbr = it.label, menu = it.detail or "", icase = 1, dup = 0 }
      if #out >= (limit or 40) then break end
    end
  end
  return out
end

--- Expression pieces of a text. Condition: the whole text. Log message: what is inside each {...}; an unclosed { is reported.
--- Returns pieces (strings), starts (0-based byte offset of each in the text), unclosed (bool).
function M.pieces(text, kind)
  if kind ~= "log" then return { text }, { 0 }, false end
  local pieces, starts, unclosed = {}, {}, false
  local pos = 1
  while true do
    local o = text:find("{", pos, true)
    if not o then break end
    local c = text:find("}", o + 1, true)
    if not c then
      pieces[#pieces + 1] = text:sub(o + 1); starts[#starts + 1] = o; unclosed = true
      break
    end
    pieces[#pieces + 1] = text:sub(o + 1, c - 1); starts[#starts + 1] = o
    pos = c + 1
  end
  return pieces, starts, unclosed
end

--- Java colors on one buffer line for the expression pieces (treesitter highlights query of `java`, no LSP). `starts` as in M.pieces.
function M.highlight(buf, pieces, starts)
  vim.api.nvim_buf_clear_namespace(buf, NS, 0, 0 + 1)
  local ok_q, query = pcall(vim.treesitter.query.get, "java", "highlights")
  if not ok_q or not query then return 0 end
  local n = 0
  for i, p in ipairs(pieces) do
    local pre = "class X { Object o = ("
    local src = pre .. p .. "); }"
    local ok, parser = pcall(vim.treesitter.get_string_parser, src, "java")
    local tree = ok and parser:parse()[1]
    if tree then
      for id, node in query:iter_captures(tree:root(), src) do
        local sr, sc, er, ec = node:range()
        if sr == 0 and er == 0 and sc >= #pre and ec <= #pre + #p then
          local name = query.captures[id]
          if name and name:sub(1, 1) ~= "_" then
            pcall(vim.api.nvim_buf_set_extmark, buf, NS, 0, starts[i] + sc - #pre, { end_col = starts[i] + ec - #pre, hl_group = "@" .. name .. ".java", priority = 110 })
            n = n + 1
          end
        end
      end
    end
  end
  return n
end

--- Make an insert-mode buffer (REPL, watches) complete expressions. `ctx()` -> { path, line } of the stopped frame (or nil);
--- `expr(buf)` -> text, cursor byte column (or nil).
function M.attach(buf, ctx, expr)
  local timer, sess
  local function stop() if timer then pcall(function() timer:stop(); timer:close() end); timer = nil end end
  local function ensure()
    local c = ctx()
    if not c then return end
    if sess and sess.path == vim.fs.normalize(c.path) and sess.line == c.line then return sess end
    if sess then sess.close() end
    sess = M.session(c.path, c.line, "obj")
    return sess
  end
  local group = vim.api.nvim_create_augroup("nv4j_exprcomplete" .. buf, { clear = true })
  vim.api.nvim_create_autocmd("TextChangedI", { group = group, buffer = buf, callback = function()
    stop()
    timer = vim.uv.new_timer()
    timer:start(120, 0, vim.schedule_wrap(function()
      if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_get_current_buf() ~= buf or vim.fn.mode() ~= "i" then return end
      local s = ensure()
      local text, col = expr(buf)
      if not s or not text then return end
      s.update({ text }, 1, col, function(items)
        if vim.api.nvim_get_current_buf() ~= buf or vim.fn.mode() ~= "i" then return end
        local words = M.to_words(items)
        if #words == 0 then return end
        local before = (vim.api.nvim_get_current_line()):sub(1, vim.api.nvim_win_get_cursor(0)[2])
        local start = before:find("[%w_$]*$")
        vim.schedule(function() if vim.fn.mode() == "i" then vim.fn.complete(start, words) end end)
      end)
    end))
  end })
  vim.api.nvim_create_autocmd({ "BufWipeout", "BufHidden", "InsertLeave" }, { group = group, buffer = buf, callback = function()
    stop()
    if sess then sess.close(); sess = nil end
  end })
  vim.bo[buf].omnifunc = ""
  vim.opt_local.completeopt = "menu,menuone,noselect"
end

local HINT = " <CR> accept  <Tab> pick  <Esc> cancel "

--- One-line input float: Java colors, completion, and validation. `o`: { title, default, path, line, kind = "expr" | "log",
--- bool = true for a condition }. cb(value) on <CR> only when the text compiles (condition: and is boolean); nothing on <Esc>.
function M.prompt(o, cb)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "nv4j-expr"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { o.default or "" })
  local width = math.min(90, vim.o.columns - 6)
  local win = vim.api.nvim_open_win(buf, true, { relative = "editor", row = math.floor(vim.o.lines / 3), col = math.floor((vim.o.columns - width) / 2),
    width = width, height = 1, style = "minimal", border = "rounded", title = " " .. (o.title or "Expression") .. " ", footer = HINT, footer_pos = "left" })
  local P = { buf = buf, win = win, kind = o.kind or "expr" }
  local sess = o.path and M.session(o.path, o.line, o.bool and "bool" or "obj") or nil
  P.session = sess

  local function text() return vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or "" end
  local function footer(chunks) if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_set_config(win, { footer = chunks, footer_pos = "left" }) end end

  local function paint() local ps, st = M.pieces(text(), P.kind); M.highlight(buf, ps, st) end

  local function show_errors(errs)
    vim.api.nvim_buf_clear_namespace(buf, ERR, 0, -1)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local _, starts = M.pieces(text(), P.kind)
    for _, e in ipairs(errs or {}) do
      local base = starts[e.piece] or 0
      pcall(vim.api.nvim_buf_set_extmark, buf, ERR, 0, base + e.col, { end_col = math.max(base + e.ecol, base + e.col + 1), hl_group = "DiagnosticUnderlineError", priority = 200 })
    end
    local first = errs and errs[1]
    footer(first and { { " ✗ " .. first.message:gsub("%s+", " ") .. " ", "DiagnosticError" } } or { { HINT, "FloatFooter" } })
  end

  --- The text changed: colors now, then compile it (completion items when `want_items`).
  local function changed(want_items)
    local t = text()
    local pieces, starts, unclosed = M.pieces(t, P.kind)
    M.highlight(buf, pieces, starts) -- (this clears the namespace: errors are drawn again below)
    P.unclosed = unclosed
    if unclosed then return footer({ { " ✗ unclosed { in the log message ", "DiagnosticError" } }) end
    if not sess or #pieces == 0 or (#pieces == 1 and vim.trim(pieces[1]) == "") then
      footer({ { HINT, "FloatFooter" } }); if sess then sess.pending, sess.errors = false, {} end; return
    end
    -- which piece holds the cursor
    local col, active, acol = vim.api.nvim_win_get_cursor(win)[2], nil, 0
    for i, p in ipairs(pieces) do if col >= starts[i] and col <= starts[i] + #p then active, acol = i, col - starts[i] end end
    footer({ { " checking… ", "Comment" } })
    sess.update(pieces, want_items and active or nil, acol, want_items and function(items)
      if vim.api.nvim_get_current_buf() ~= buf or vim.fn.mode() ~= "i" then return end
      local words = M.to_words(items)
      if #words == 0 then return end
      local before = (vim.api.nvim_get_current_line()):sub(1, vim.api.nvim_win_get_cursor(0)[2])
      local start = before:find("[%w_$]*$")
      vim.schedule(function() if vim.fn.mode() == "i" and vim.api.nvim_get_current_buf() == buf then vim.fn.complete(start, words) end end)
    end or nil)
  end
  P.changed = changed
  if sess then sess.listener = function(errs) vim.schedule(function() if vim.api.nvim_buf_is_valid(buf) then paint(); show_errors(errs) end end) end end

  local timer
  local function stop() if timer then pcall(function() timer:stop(); timer:close() end); timer = nil end end
  local function soon(want)
    stop()
    timer = vim.uv.new_timer()
    timer:start(100, 0, vim.schedule_wrap(function() if vim.api.nvim_buf_is_valid(buf) then changed(want) end end))
  end
  vim.api.nvim_create_autocmd("TextChangedI", { buffer = buf, callback = function() paint(); soon(true) end })
  vim.api.nvim_create_autocmd("TextChanged", { buffer = buf, callback = function() soon(false) end })
  paint()

  local done = false
  local function close()
    if done then return end
    done = true
    stop()
    vim.cmd("stopinsert")
    if sess then sess.close() end
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  end
  P.close = close

  --- <CR>: accept only text that compiles. Returns "ok" | "invalid" | "unchecked" (jdt.ls did not answer: accepted, said so).
  local function try_accept()
    local t = vim.trim(text())
    if t == "" then close(); if cb then cb("") end; return "ok" end -- empty = clear (the caller decides what that means)
    if P.unclosed then footer({ { " ✗ unclosed { in the log message ", "DiagnosticError" } }); return "invalid" end
    local verdict = "ok"
    if sess then
      stop()
      if sess.pending or not sess.pieces then changed(false) end -- the last keystroke may not have been sent yet
      local answered = sess.wait(3500)
      if not answered then
        verdict = "unchecked"
        vim.notify("jdt.ls did not answer in time: accepted without checking", vim.log.levels.WARN, { title = "Nv4J" })
      elseif sess.errors and #sess.errors > 0 then
        show_errors(sess.errors)
        return "invalid"
      end
    end
    close()
    if cb then cb(t) end
    return verdict
  end
  P.accept = try_accept

  local function map(mode, lhs, fn) vim.keymap.set(mode, lhs, fn, { buffer = buf, nowait = true }) end
  map("i", "<CR>", function()
    if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected ~= -1 then return vim.api.nvim_feedkeys(vim.keycode("<C-y>"), "n", false) end
    try_accept()
  end)
  map("n", "<CR>", try_accept)
  map("i", "<Tab>", function()
    if vim.fn.pumvisible() == 1 then return vim.api.nvim_feedkeys(vim.keycode("<C-n>"), "n", false) end
    vim.api.nvim_feedkeys("\t", "n", false)
  end)
  map("i", "<S-Tab>", function() if vim.fn.pumvisible() == 1 then vim.api.nvim_feedkeys(vim.keycode("<C-p>"), "n", false) end end)
  map({ "i", "n" }, "<Esc>", function()
    if vim.fn.pumvisible() == 1 then return vim.api.nvim_feedkeys(vim.keycode("<C-e>"), "n", false) end
    close()
  end)
  map("n", "q", close)
  if (o.default or "") ~= "" then changed(false) end
  vim.cmd("startinsert!")
  return P
end

return M

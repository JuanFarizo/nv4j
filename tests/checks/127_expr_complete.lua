-- Expression completion with a REAL jdt.ls (nv4j/exprcomplete.lua). HEAVY. The Maven fixture is COPIED to /tmp/nv4j (src + pom.xml).
--  locals   : "na" at a line inside run() proposes the local `name`, and "co" proposes `count` (declared before the line).
--  members  : "items." proposes `size` (members of the type of a local).
--  scope    : a local declared AFTER the line is not proposed.
--  untouched: the real buffer is not modified and the virtual document is closed (jdt.ls has no __Nv4jExpr.java open).
--  prompt   : the input float opens with filetype nv4j-expr, <CR> returns the text, <Esc> returns nothing.
local lsp = require("lsp")
local P = "127_expr_complete."
local function rep(n, ok, d) lsp.report(P .. n, ok and true or false, d) end
local E = require("nv4j.exprcomplete")
local fixture = vim.env.NV4J_FIXTURE
local TMP = "/tmp/nv4j/expr127-" .. vim.fn.getpid()
vim.fn.delete(TMP, "rf"); vim.fn.mkdir(TMP, "p")
for _, name in ipairs({ "src", "pom.xml" }) do vim.fn.system({ "cp", "-R", fixture .. "/" .. name, TMP .. "/" }) end
TMP = vim.uv.fs_realpath(TMP)
local file = TMP .. "/src/main/java/demo/ExprDemo.java"
vim.fn.writefile({
  "package demo;", "",
  "import java.util.ArrayList;", "import java.util.List;", "",
  "public class ExprDemo {",
  "    private int total = 5;",
  "    public void run(String arg) {",
  "        String name = \"x\";",
  "        int count = 3;",
  "        List<String> items = new ArrayList<>();",
  "        System.out.println(name);", -- line 12
  "        int later = 1;",
  "    }",
  "}",
}, file)
local buf = lsp.open(file)
local client, why = lsp.wait_ready(buf, 120000)
if not client then rep("locals", false, "jdtls not ready: " .. tostring(why)); lsp.finish(); return end

local function complete(sess, text)
  local got
  sess.complete(text, #text, function(items) got = items end)
  vim.wait(20000, function() return got ~= nil end, 50)
  local words = {}
  for _, it in ipairs(got or {}) do words[it.label:match("^[%w_$]+") or it.label] = true end
  return words, got
end
local s = E.session(file, 12)
local w1 = complete(s, "na")
local w2 = complete(s, "co")
rep("locals", w1.name == true and w2.count == true, ("name=%s count=%s"):format(tostring(w1.name), tostring(w2.count)))
local w3 = complete(s, "items.")
rep("members", w3.size == true and w3.add == true, ("size=%s add=%s"):format(tostring(w3.size), tostring(w3.add)))
local w4 = complete(s, "lat")
local w5 = complete(s, "tot")
rep("scope", w4.later == nil and w5.total == true, ("later=%s total(field)=%s"):format(tostring(w4.later), tostring(w5.total)))
s.close()
vim.wait(500)
local open_virtual = false
for _, d in ipairs(vim.lsp.get_clients({ name = "jdtls" })) do
  for _, b in ipairs(vim.api.nvim_list_bufs()) do if vim.api.nvim_buf_get_name(b):find("__Nv4jExpr", 1, true) then open_virtual = true end end
end
rep("untouched", not vim.bo[buf].modified and not open_virtual and #vim.api.nvim_buf_get_lines(buf, 0, -1, false) == 15, "modified=" .. tostring(vim.bo[buf].modified))

-- prompt without a Java context (plain): opens, <CR> returns, <Esc> cancels
local got
local p = E.prompt({ title = "Condition", default = "abc" }, function(v) got = v end)
local ft = vim.bo[p.buf].filetype
vim.api.nvim_feedkeys(vim.keycode("<CR>"), "x", false)
local cancelled = "unset"
local p2 = E.prompt({ title = "Condition", default = "zzz" }, function(v) cancelled = v end)
vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "x", false)
rep("prompt", ft == "nv4j-expr" and got == "abc" and cancelled == "unset" and not vim.api.nvim_win_is_valid(p2.win), ("ft=%s got=%s cancelled=%s"):format(ft, tostring(got), tostring(cancelled)))

-- validation: type "text" in a condition (bool) or log prompt at line 12, press accept; returns verdict, accepted value, first error
local function try(text, kind, bool)
  local accepted
  local q = E.prompt({ title = "t", default = "", path = file, line = 12, kind = kind, bool = bool }, function(v) accepted = v end)
  vim.api.nvim_buf_set_lines(q.buf, 0, -1, false, { text })
  q.changed(false)
  local hl = #vim.api.nvim_buf_get_extmarks(q.buf, vim.api.nvim_get_namespaces()["nv4j_expr"], 0, -1, {})
  local verdict = q.accept()
  local err = q.session and q.session.errors and q.session.errors[1] and q.session.errors[1].message
  if vim.api.nvim_win_is_valid(q.win) then q.close() end
  return verdict, accepted, err, hl
end
local v1, a1, _, hl1 = try("count > 1 && name != null", "expr", true)
rep("cond_valid", v1 == "ok" and a1 == "count > 1 && name != null" and hl1 >= 3, ("verdict=%s accepted=%s colors=%d"):format(v1, tostring(a1), hl1))
local v2, a2, e2 = try("count", "expr", true)
rep("cond_not_boolean", v2 == "invalid" and a2 == nil and e2 ~= nil, ("verdict=%s accepted=%s err=%s"):format(v2, tostring(a2), tostring(e2)))
local v3, a3, e3 = try("nosuch > 1", "expr", true)
rep("cond_unknown_name", v3 == "invalid" and a3 == nil and e3 ~= nil and e3:find("nosuch", 1, true) ~= nil, ("verdict=%s err=%s"):format(v3, tostring(e3)))
local v4, a4, e4 = try("count >", "expr", true)
rep("cond_syntax", v4 == "invalid" and a4 == nil and e4 ~= nil, ("verdict=%s err=%s"):format(v4, tostring(e4)))
local v5, a5 = try("name + \" has \" + count", "expr", false)
rep("expr_any_type", v5 == "ok" and a5 ~= nil, ("verdict=%s"):format(v5))
local v6, a6 = try("value {name} and {count + 1}", "log", false)
local v7, a7, e7 = try("value {nosuch}", "log", false)
local v8, a8 = try("value {name", "log", false)
rep("log_pieces", v6 == "ok" and a6 ~= nil and v7 == "invalid" and a7 == nil and e7 ~= nil and v8 == "invalid" and a8 == nil, ("valid=%s unknown=%s(%s) unclosed=%s"):format(v6, v7, tostring(e7), v8))
local pc, st, un = E.pieces("a {x} b {y.z}", "log")
rep("pieces", #pc == 2 and pc[1] == "x" and pc[2] == "y.z" and st[1] == 3 and un == false and select(3, E.pieces("a {x", "log")) == true, vim.inspect(pc))
vim.fn.delete(TMP, "rf")
lsp.finish()

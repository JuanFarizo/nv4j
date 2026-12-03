-- `.nv4j` "java" pins the default JDK of a project (nv4j/jdk.lua runtimes). Needs two JDK majors installed; else the case says so.
--  pin      : pom asks for major A, .nv4j says B: the default runtime is B. Pin of an uninstalled major: ignored (falls back to A).
--  no_pin   : without the key the pom's major is the default.
local lsp = require("lsp")
local P = "125_nv4j_java."
local function rep(n, ok, d) lsp.report(P .. n, ok and true or false, d) end
local J = require("nv4j.jdk")
local majors = {}
for _, d in ipairs(J.discover()) do if d.major >= 8 then majors[d.major] = true end end
local list = vim.tbl_keys(majors); table.sort(list)
if #list < 2 then rep("pin", true, "SKIP: only " .. #list .. " JDK major installed: " .. table.concat(list, ",")); lsp.finish(); return end
local A, B = list[1], list[#list]
local T = "/tmp/nv4j/d125-" .. vim.fn.getpid()
vim.fn.delete(T, "rf"); vim.fn.mkdir(T, "p")
vim.fn.writefile({ "<project><properties><maven.compiler.release>" .. A .. "</maven.compiler.release></properties></project>" }, T .. "/pom.xml")
local function default_major()
  local _, d = J.runtimes(T)
  return d
end
local none = default_major()
vim.fn.writefile({ vim.json.encode({ java = B }) }, T .. "/.nv4j")
local pinned = default_major()
vim.fn.writefile({ vim.json.encode({ java = 999 }) }, T .. "/.nv4j")
local bad = default_major()
vim.fn.delete(T, "rf")
rep("no_pin", none == A, ("default=%s want %s"):format(tostring(none), A))
rep("pin", pinned == B and bad == A, ("pinned=%s want %s; uninstalled pin -> %s want %s"):format(tostring(pinned), B, tostring(bad), A))
lsp.finish()

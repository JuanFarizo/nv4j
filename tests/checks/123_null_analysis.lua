-- nv4j/nullanalysis.lua and its use in the jdt.ls settings (plugins/java.lua). Pure.
--  defaults  : mode automatic, Spring/Jakarta/JSpecify/Lombok annotations listed, no empty list.
--  override  : vim.g.nv4j_null_analysis = "disabled" reaches the settings.
--  wired     : plugins/java.lua passes nullAnalysis under java.compile.
local lsp = require("lsp")
local P = "123_null_analysis."
local function rep(n, ok, d) lsp.report(P .. n, ok and true or false, d) end
local N = require("nv4j.nullanalysis")
local s = N.settings()
rep("defaults", s.mode == "automatic" and vim.tbl_contains(s.nullable, "org.springframework.lang.Nullable") and vim.tbl_contains(s.nonnull, "lombok.NonNull") and #s.nonnullbydefault > 0, vim.inspect(s.mode))
vim.g.nv4j_null_analysis = "disabled"
local off = N.settings().mode
vim.g.nv4j_null_analysis = nil
rep("override", off == "disabled", off)
local src = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lua/plugins/java.lua"), "\n")
rep("wired", src:find('compile = { nullAnalysis = require("nv4j.nullanalysis").settings() }', 1, true) ~= nil, "java.lua")
local d = "/tmp/nv4j/d123-" .. vim.fn.getpid()
vim.fn.mkdir(d, "p")
vim.fn.writefile({ vim.json.encode({ null_analysis = "disabled" }) }, d .. "/.nv4j")
vim.g.nv4j_null_analysis = "interactive"
local from_file, other = N.settings(d).mode, N.settings("/tmp/nv4j/nonexistent-123").mode
vim.g.nv4j_null_analysis = nil
vim.fn.writefile({ vim.json.encode({ null_analysis = "bogus" }) }, d .. "/.nv4j")
local bad = N.settings(d).mode
vim.fn.delete(d, "rf")
rep("project_file", from_file == "disabled" and other == "interactive" and bad == "automatic", ("file=%s no-file=%s bogus=%s"):format(from_file, other, bad))
local j = table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lua/plugins/java.lua"), "\n")
rep("wired_root", j:find("settings(config.root_dir)", 1, true) ~= nil, "java.lua")
lsp.finish()

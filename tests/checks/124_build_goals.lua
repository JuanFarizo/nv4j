-- nv4j/buildgoals.lua (<leader>rm). Pure: temp project trees, nothing is run.
--  module   : nearest pom / gradle file upward; pom wins when both; none = nil.
--  tool     : executable wrapper found in a parent (multi-module), else bare mvn / gradle; a non-executable wrapper is skipped.
--  command  : "clean install -DskipTests" splits into argv after the tool.
--  key      : <leader>rm is mapped (the module itself is only required when the key is pressed).
local lsp = require("lsp")
local P = "124_build_goals."
local function rep(n, ok, d) lsp.report(P .. n, ok and true or false, d) end
pcall(require, "config.keymaps")
local B = require("nv4j.buildgoals")
local T = vim.fn.resolve("/tmp/nv4j") .. "/d124-" .. vim.fn.getpid()
vim.fn.delete(T, "rf")
vim.fn.mkdir(T .. "/app/src/main", "p"); vim.fn.mkdir(T .. "/lib", "p"); vim.fn.mkdir(T .. "/both", "p"); vim.fn.mkdir(T .. "/none", "p")
vim.fn.writefile({ "<project/>" }, T .. "/app/pom.xml")
vim.fn.writefile({ "" }, T .. "/lib/build.gradle")
vim.fn.writefile({ "<project/>" }, T .. "/both/pom.xml"); vim.fn.writefile({ "" }, T .. "/both/build.gradle")
local d1, k1 = B.module(T .. "/app/src/main/A.java")
local d2, k2 = B.module(T .. "/lib/B.java")
local _, k3 = B.module(T .. "/both/C.java")
rep("module", d1 == T .. "/app" and k1 == "maven" and d2 == T .. "/lib" and k2 == "gradle" and k3 == "maven", ("%s %s | %s %s | %s"):format(tostring(d1), k1, tostring(d2), k2, k3))

vim.fn.writefile({ "#!/bin/sh" }, T .. "/mvnw"); vim.uv.fs_chmod(T .. "/mvnw", tonumber("755", 8))
vim.fn.writefile({ "#!/bin/sh" }, T .. "/lib/gradlew") -- no exec bit
rep("tool", B.tool(T .. "/app", "maven") == T .. "/mvnw" and B.tool(T .. "/lib", "gradle") == "gradle", B.tool(T .. "/app", "maven") .. " " .. B.tool(T .. "/lib", "gradle"))

local c = B.command(T .. "/app", "maven", "clean install -DskipTests")
rep("command", #c == 4 and c[1] == T .. "/mvnw" and c[2] == "clean" and c[4] == "-DskipTests", vim.inspect(c))

rep("key", vim.fn.maparg("<leader>rm", "n", false, true).desc == "Maven goal / Gradle task picker", "mapped")
vim.fn.delete(T, "rf")
lsp.finish()

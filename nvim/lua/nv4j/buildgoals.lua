-- <leader>rm: pick a Maven goal or Gradle task for the module of the current file and run it in the run split.
-- Loaded only when the key is pressed (no startup cost, no background work). The wrapper (mvnw / gradlew) is preferred.
local M = {}

M.MAVEN = { "clean", "compile", "test", "package", "verify", "clean install", "clean install -DskipTests", "dependency:tree", "spring-boot:run", "versions:display-dependency-updates" }
M.GRADLE = { "clean", "build", "test", "assemble", "build -x test", "dependencies", "bootRun", "tasks" }

--- Nearest dir up from `path` holding a build file. Returns dir, "maven"|"gradle" (pom wins when both exist).
function M.module(path)
  local start = vim.fs.dirname(vim.fs.normalize(path))
  local hit = vim.fs.find({ "pom.xml", "build.gradle", "build.gradle.kts" }, { path = start, upward = true })[1]
  if not hit then return nil end
  return vim.fs.dirname(hit), vim.fs.basename(hit) == "pom.xml" and "maven" or "gradle"
end

--- Wrapper executable searched from `dir` upward (multi-module projects keep it at the top), else the bare tool.
function M.tool(dir, kind)
  local w = kind == "maven" and "mvnw" or "gradlew"
  for d in vim.fs.parents(dir .. "/x") do
    if vim.fn.executable(d .. "/" .. w) == 1 then return d .. "/" .. w end
  end
  return kind == "maven" and "mvn" or "gradle"
end

--- argv for a goal line ("clean install -DskipTests" is split on spaces; an argument with spaces needs the custom entry).
function M.command(dir, kind, goal)
  local cmd = { M.tool(dir, kind) }
  vim.list_extend(cmd, vim.split(vim.trim(goal), "%s+"))
  return cmd
end

function M.pick(path)
  path = path or vim.api.nvim_buf_get_name(0)
  local dir, kind = M.module(path ~= "" and path or (vim.uv.cwd() .. "/x"))
  if not dir then return vim.notify("No pom.xml or build.gradle above this file", vim.log.levels.WARN, { title = "Nv4J" }) end
  local items = vim.list_extend({}, kind == "maven" and M.MAVEN or M.GRADLE)
  items[#items + 1] = "custom..."
  vim.ui.select(items, { prompt = (kind == "maven" and "Maven" or "Gradle") .. " in " .. vim.fn.fnamemodify(dir, ":~") }, function(goal)
    if not goal then return end
    if goal == "custom..." then goal = vim.fn.input("Goals / tasks: ") end
    if vim.trim(goal) == "" then return end
    local cmd = M.command(dir, kind, goal)
    require("nv4j.run").start_terminal({ cmd = cmd, cwd = dir, name = table.concat(cmd, " ", 2) })
  end)
end

return M

-- `<leader>sr`: LazyVim's project search and replace (grug-far), but scoped to the FILE YOU ARE EDITING by default: the Paths
-- field is prefilled with that file. Clear the Paths field (or type a folder) to search a wider place. A visual selection still
-- fills Search (grug-far does that itself when it is opened from visual mode). A buffer that is not a file on disk (neo-tree, help,
-- a terminal) gets no Paths, so the whole project is searched as before. Spec: specs/features/replace.md "Round 3".
local M = {}

--- The Paths prefill for a buffer: its file path relative to the cwd (absolute outside it), spaces escaped like grug-far wants; nil
--- when the buffer is not a file on disk.
function M.file_path(buf)
  buf = buf or 0
  if vim.bo[buf].buftype ~= "" then return nil end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or vim.fn.filereadable(name) == 0 then return nil end
  return (vim.fn.fnamemodify(name, ":."):gsub("\\", "\\\\"):gsub(" ", "\\ "))
end

function M.open()
  local grug = require("grug-far")
  local path = M.file_path(0)
  grug.open({
    transient = true,
    -- Files Filter stays empty: Paths already narrows it to one file (a filter like *.json would be redundant)
    prefills = { paths = path },
  })
end

return M

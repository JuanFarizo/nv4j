return {
  "MagicDuck/grug-far.nvim",
  -- LazyVim's <leader>sr searches the whole project with a Files Filter of the current extension. Nv4J: the file being edited is the
  -- default (Paths prefilled), clear Paths to widen it. A visual selection fills Search. See nv4j/search.lua.
  keys = {
    { "<leader>sr", function() require("nv4j.search").open() end, mode = { "n", "x" }, desc = "Search and replace (this file; clear Paths for the project)" },
  },
}

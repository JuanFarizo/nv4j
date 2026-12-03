return {
  "nvim-telescope/telescope.nvim",
  -- LazyVim's telescope extra maps <leader>sR to "Resume"; Nv4J uses it for the replace panel (nv4j/replace.lua, config/keymaps.lua).
  -- Resume stays available as :Telescope resume.
  keys = { { "<leader>sR", false } },
  opts = {
    defaults = {
      path_display = { "filename_first" },
      layout_strategy = "vertical",
      -- Default cutoff (40 lines) silently hides the preview in shorter windows.
      layout_config = { vertical = { preview_height = 0.65, preview_cutoff = 1, mirror = true } },
    },
  },
}

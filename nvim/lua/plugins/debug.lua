-- Debug UI and the extra debug keys (nv4j/debugplus.lua). LazyVim's dap extra provides nvim-dap and nvim-dap-ui.
local function dp() return require("nv4j.debugplus") end
return {
  {
    "mfussenegger/nvim-dap",
    keys = {
      { "<leader>dL", function() dp().logpoint() end, desc = "Logpoint (print, no stop)" },
      { "<leader>dh", function() dp().hit_count() end, desc = "Breakpoint on Nth hit" },
      { "<leader>dE", function() dp().exceptions() end, desc = "Stop on exceptions" },
      { "<leader>dA", function() dp().attach() end, desc = "Attach to JVM (host:port)" },
      { "<leader>dq", function() dp().list() end, desc = "Breakpoints in quickfix" },
      { "<leader>dv", function() require("nv4j.breakpoints").open() end, desc = "Breakpoints window" },
      { "<leader>dD", function() dp().disconnect() end, desc = "Disconnect (program keeps running)" },
      { "<leader>dX", function() dp().clear() end, desc = "Clear all breakpoints" },
    },
    -- not `config`: that would replace LazyVim's own (mason-nvim-dap, launch.json). LazyLoad fires after it ran.
    init = function()
      vim.api.nvim_create_autocmd("User", {
        pattern = "LazyLoad",
        callback = function(a) if a.data == "nvim-dap" then dp().signs(); dp().setup_hints(); dp().map_eval(); dp().repl_completion(); require("nv4j.breakpoints").setup(); return true end end,
      })
    end,
  },
  {
    "rcarriga/nvim-dap-ui",
    opts = {
      -- left: what the program holds; bottom: what it prints. Controls (play, step, stop) sit in the REPL's winbar and are clickable.
      layouts = {
        { elements = { { id = "scopes", size = 0.4 }, { id = "watches", size = 0.2 }, { id = "stacks", size = 0.25 }, { id = "breakpoints", size = 0.15 } }, size = 48, position = "left" },
        { elements = { { id = "repl", size = 0.5 }, { id = "console", size = 0.5 } }, size = 12, position = "bottom" },
      },
      controls = { enabled = true, element = "repl" },
    },
  },
}

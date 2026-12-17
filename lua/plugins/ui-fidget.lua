-- https://github.com/j-hui/fidget.nvim
return {
  {
    "j-hui/fidget.nvim",
    opts = {
      -- options
    },
  },
  -- LSP progress is shown by fidget, don't show it twice.
  {
    "folke/noice.nvim",
    opts = { lsp = { progress = { enabled = false } } },
  },
}

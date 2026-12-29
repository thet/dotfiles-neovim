return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      -- Added to the parsers which LazyVim and its language extras install.
      ensure_installed = {
        "cmake",
        "cpp",
        "css",
        "dockerfile",
        "gitcommit",
        "gitignore",
        "go",
        "gomod",
        "gosum",
        "latex",
        "make",
        "ninja",
        "rst",
        "rust",
        "scss",
        "sql",
        "svelte",
      },
      -- Folding is handled in config/folds.lua.
      folds = { enable = false },
    },
    init = function()
      -- Neovim's default is "xhtml", which is used for page templates only.
      vim.filetype.add({ extension = { xhtml = "html" } })
    end,
  },
}

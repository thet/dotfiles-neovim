-- Language servers.
--
-- Being listed here does not start a server. Neovim starts one when the first
-- buffer with a matching filetype is opened. Servers which are only useful in
-- some projects additionally need the config file of their tool.
--
-- To disable a server: `name = { enabled = false }`.
-- To stop a running one: `:lsp stop name`.
-- ty (Python) is set up in config/ty.lua, Copilot in config/copilot.lua.

---Start a server only if `has_config` finds something to work with.
local function only_with(has_config)
  return function(bufnr, on_dir)
    local root = has_config(vim.api.nvim_buf_get_name(bufnr))
    if root then
      on_dir(root)
    end
  end
end

---Closest parent directory where `file` contains the plain text `text`.
local function root_with_text(path, file, text)
  for dir in vim.fs.parents(path) do
    local handle = io.open(vim.fs.joinpath(dir, file), "r")
    if handle then
      local content = handle:read("*a")
      handle:close()
      if content:find(text, 1, true) then
        return dir
      end
    end
  end
end

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      -- Folding is handled in config/folds.lua.
      folds = { enabled = false },
      servers = {
        ["*"] = {
          keys = {
            { "<leader>cl", false }, -- used for copying the file path
          },
        },

        -- By filetype
        html = {},
        cssls = {},
        bashls = {},
        yamlls = {},
        dockerls = {},
        gopls = {},
        rust_analyzer = {},
        robotcode = {},

        -- By filetype and project config
        biome = {}, -- nvim-lspconfig already requires a biome config
        ruff = {
          root_dir = only_with(function(path)
            return vim.fs.root(path, { { "ruff.toml", ".ruff.toml" } })
              or root_with_text(path, "pyproject.toml", "[tool.ruff")
          end),
        },
        sqlls = {
          root_dir = only_with(function(path)
            return vim.fs.root(path, ".sqllsrc.json")
          end),
        },
        tailwindcss = {
          root_dir = only_with(function(path)
            return vim.fs.root(path, {
              { "tailwind.config.js", "tailwind.config.cjs", "tailwind.config.mjs", "tailwind.config.ts" },
            }) or root_with_text(path, "package.json", '"tailwindcss"')
          end),
        },
      },
    },
  },
}

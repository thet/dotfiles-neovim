-- Copilot completion, off by default and only on demand for the current session.
--
-- While it is off, no Copilot process runs and nothing is sent. The completions
-- are shown by blink.cmp (see plugins/cmp-blink.lua).
-- First time: enable it, then sign in with `:LspCopilotSignIn`.

local M = {}

local secrets = require("utils").is_secrets_file

function M.is_enabled()
  return vim.lsp.is_enabled("copilot")
end

function M.toggle()
  if M.is_enabled() then
    vim.lsp.enable("copilot", false) -- also stops the server
    vim.notify("Copilot disabled", vim.log.levels.INFO)
    return
  end

  require("lazy").load({ plugins = { "nvim-lspconfig" } }) -- provides the server config
  vim.lsp.config("copilot", {
    -- 🔐 Never attach to secret files.
    root_dir = function(bufnr, on_dir)
      local path = vim.api.nvim_buf_get_name(bufnr)
      if path ~= "" and not secrets(path) then
        on_dir(vim.fs.root(bufnr, ".git"))
      end
    end,
  })
  vim.lsp.enable("copilot")
  vim.notify("Copilot enabled for this session", vim.log.levels.INFO)
end

return M

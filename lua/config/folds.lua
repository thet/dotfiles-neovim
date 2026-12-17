-- Folding: indent everywhere, treesitter where the indentation says nothing
-- about the structure, and a key to switch the current window to another method.

local M = {}

-- Filetypes which start with treesitter folds.
local treesitter_filetypes = { "html", "xml", "xhtml", "markdown" }

local methods = {
  indent = { method = "indent", expr = "0" },
  treesitter = { method = "expr", expr = "v:lua.vim.treesitter.foldexpr()" },
  lsp = { method = "expr", expr = "v:lua.vim.lsp.foldexpr()" },
}

local function set(name)
  vim.wo[0][0].foldmethod = methods[name].method
  vim.wo[0][0].foldexpr = methods[name].expr
end

local function available(name)
  if name == "treesitter" then
    local lang = vim.treesitter.language.get_lang(vim.bo.filetype)
    return lang ~= nil and vim.treesitter.language.add(lang) == true and vim.treesitter.query.get(lang, "folds") ~= nil
  elseif name == "lsp" then
    return #vim.lsp.get_clients({ bufnr = 0, method = "textDocument/foldingRange" }) > 0
  end
  return true
end

local function current()
  if vim.wo.foldmethod == "expr" then
    return vim.wo.foldexpr == methods.lsp.expr and "lsp" or "treesitter"
  end
  return "indent"
end

---Switch to the next available method: indent -> treesitter -> lsp -> indent
function M.cycle()
  local order = { "indent", "treesitter", "lsp" }
  local index = vim.fn.index(order, current()) + 1
  for step = 1, #order do
    local name = order[(index + step - 1) % #order + 1]
    if available(name) then
      set(name)
      vim.notify("Folding: " .. name, vim.log.levels.INFO)
      return
    end
  end
end

function M.setup()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("config_folds", { clear = true }),
    pattern = treesitter_filetypes,
    callback = function()
      if available("treesitter") then
        set("treesitter")
      end
    end,
    desc = "Treesitter folding for markup",
  })
end

return M

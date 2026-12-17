local M = {}

-- Keep the shell's fnm selection; GUI launches can fall back to fnm's default.
function M.setup_path()
  local paths = { vim.fn.expand("~/node_modules/.bin") }
  if vim.fn.executable("node") == 0 then
    local node_bin = vim.fn.expand("~/.local/share/fnm/aliases/default/bin")
    if vim.fn.executable(node_bin .. "/node") == 1 then
      table.insert(paths, node_bin)
    end
  end
  for _, path in ipairs(vim.split(vim.env.PATH or "", ":", { plain = true })) do
    if not vim.tbl_contains(paths, path) then
      table.insert(paths, path)
    end
  end
  vim.env.PATH = table.concat(paths, ":")
end

return M

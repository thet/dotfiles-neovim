-- Automatic session management
-- https://github.com/folke/persistence.nvim

-- load the last session
vim.keymap.set("n", "<leader>>", function()
  require("persistence").select()
end, { desc = "Select session" })

return {
  {
    "folke/persistence.nvim",
    event = "BufReadPre", -- this will only start session saving when an actual file was opened
    opts = {
      -- add any custom options here
    },
  },
}
---- load the session for the current directory
--vim.keymap.set("n", "<leader>qs", function() require("persistence").load() end)
--
---- select a session to load
--vim.keymap.set("n", "<leader>qS", function() require("persistence").select() end)
--
---- load the last session
--vim.keymap.set("n", "<leader>ql", function() require("persistence").load({ last = true }) end)
--
---- stop Persistence => session won't be saved on exit
--vim.keymap.set("n", "<leader>qd", function() require("persistence").stop() end)

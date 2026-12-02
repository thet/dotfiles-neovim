-- https://github.com/akinsho/bufferline.nvim
-- Alternatives:
--   https://github.com/pacha/vem-tabline

-- Custom bufferline icons per filetype: { icon, highlight group }.
local filetype_icons = {
  codecompanion = { "󰚩", "Special" }, -- nf-md-robot
}

return {
  {
    "akinsho/bufferline.nvim",
    keys = {
      { "<C-Right>", "<Cmd>BufferLineCycleNext<CR>", desc = "Next tab" },
      { "<C-Left>", "<Cmd>BufferLineCyclePrev<CR>", desc = "Prev tab" },
      { "<S-Right>", "<Cmd>BufferLineMoveNext<CR>", desc = "Move tab right" },
      { "<S-Left>", "<Cmd>BufferLineMovePrev<CR>", desc = "Move tab left" },
    },
    opts = {
      options = {
        diagnostics = "nvim_lsp",
        show_buffer_close_icons = false,
        show_close_icon = false,
        persist_buffer_sort = false,
        sort_by = "insert_after_current",
        -- Returning nil falls back to the default (devicons) lookup.
        get_element_icon = function(element)
          local entry = filetype_icons[element.filetype]
          if entry then
            return entry[1], entry[2]
          end
        end,
      },
    },
  },
}

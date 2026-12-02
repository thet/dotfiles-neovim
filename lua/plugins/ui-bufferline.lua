-- https://github.com/akinsho/bufferline.nvim
-- Alternatives:
--   https://github.com/pacha/vem-tabline

-- Custom bufferline icons per filetype: { icon, highlight group }.
local filetype_icons = {
  codecompanion = { "󰚩", "Special" }, -- nf-md-robot
}

-- Sidebar-like windows whose buffer must not be replaced when cycling buffers.
-- CodeCompanion chat buffers are listed (see ai-codecompanion.lua), so the
-- chat window itself is a regular window you can cycle in.
local sidebar_filetypes = {
  codecompanion_input = true, -- codecompanion-ui.nvim input box
}

local function is_sidebar_win(win)
  local buf = vim.api.nvim_win_get_buf(win)
  return sidebar_filetypes[vim.bo[buf].filetype] or vim.wo[win].winfixbuf
end

--- Cycle buffers, but never inside a sidebar window: first jump to the
--- previous (or any other) regular window and cycle there.
local function cycle(cmd)
  return function()
    if is_sidebar_win(0) then
      -- From a CodeCompanion input box, cycle its own chat window; the input
      -- follows along (see config/codecompanion_ui.lua).
      local chat_win = require("config.codecompanion_ui").chat_win_for_input(vim.api.nvim_get_current_win())
      if chat_win then
        vim.api.nvim_set_current_win(chat_win)
        vim.cmd(cmd)
        return
      end
      local prev = vim.fn.win_getid(vim.fn.winnr("#"))
      if prev ~= 0 and not is_sidebar_win(prev) then
        vim.api.nvim_set_current_win(prev)
      else
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if not is_sidebar_win(win) and vim.api.nvim_win_get_config(win).relative == "" then
            vim.api.nvim_set_current_win(win)
            break
          end
        end
      end
      if is_sidebar_win(0) then
        return -- no regular window to cycle in
      end
    end
    vim.cmd(cmd)
  end
end

return {
  {
    "akinsho/bufferline.nvim",
    keys = {
      { "<C-Right>", cycle("BufferLineCycleNext"), desc = "Next tab" },
      { "<C-Left>", cycle("BufferLineCyclePrev"), desc = "Prev tab" },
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

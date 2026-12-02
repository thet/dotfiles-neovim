-- Keep the codecompanion-ui input window paired with the chat shown above it.
--
-- Chat buffers are listed (see ai-codecompanion.lua), so a chat window can be
-- cycled to another chat with :bnext. codecompanion-ui only swaps its input
-- window on CodeCompanionChatOpened/Hidden, which buffer switching doesn't
-- fire. Without this, the input window would keep sending to the previous
-- chat while a different one is shown.
--
-- When a chat buffer enters a window, the input of any other chat in that
-- window is detached (its draft is kept by codecompanion-ui) and this chat's
-- input is attached (restoring its draft). Switching the chat window to a
-- regular file leaves the input split in place.
--
-- Uses codecompanion-ui internals (codecompanion-ui.layout/state), which are
-- not a public API and may change.

local M = {}

local function sync(chat_bufnr, winid)
  local ok_cc, cc = pcall(require, "codecompanion")
  local ok_layout, Layout = pcall(require, "codecompanion-ui.layout")
  local ok_state, State = pcall(require, "codecompanion-ui.state")
  if not (ok_cc and ok_layout and ok_state) then
    return
  end

  if not vim.api.nvim_win_is_valid(winid) or vim.api.nvim_win_get_buf(winid) ~= chat_bufnr then
    return -- switched away again before we ran
  end

  local chat = cc.buf_get_chat(chat_bufnr)
  if not chat then
    return
  end

  local session = State.get(chat.id)
  if session and session.input_winid and vim.api.nvim_win_is_valid(session.input_winid) then
    State.active_session_id = chat.id
    return -- already paired (e.g. normal open via CodeCompanionChatOpened)
  end

  local prev_win = vim.api.nvim_get_current_win()

  for id, other in pairs(State.sessions) do
    if id ~= chat.id and other.chat_winid == winid then
      Layout.detach(id)
    end
  end

  Layout.attach(chat_bufnr, chat.id)

  -- attach() focuses the input window; stay where the user was unless that
  -- window was the input we just closed.
  if vim.api.nvim_win_is_valid(prev_win) then
    vim.api.nvim_set_current_win(prev_win)
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("config_codecompanion_ui_pairing", { clear = true })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(ev)
      if vim.bo[ev.buf].filetype ~= "codecompanion" then
        return
      end
      local winid = vim.api.nvim_get_current_win()
      -- Defer: splitting windows from inside BufWinEnter is fragile, and on a
      -- normal open CodeCompanionChatOpened attaches right after this event.
      vim.schedule(function()
        sync(ev.buf, winid)
      end)
    end,
  })
end

--- Chat window paired with the given input window, if any.
---@param winid number
---@return number|nil
function M.chat_win_for_input(winid)
  local ok, State = pcall(require, "codecompanion-ui.state")
  if not ok then
    return nil
  end
  for _, session in pairs(State.sessions) do
    if session.input_winid == winid and vim.api.nvim_win_is_valid(session.chat_winid) then
      return session.chat_winid
    end
  end
  return nil
end

return M

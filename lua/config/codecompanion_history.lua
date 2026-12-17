local M = {}

---Turn the history extension's Snacks chat picker into a live full-text search.
---@param opts table Snacks picker options built by the history extension
---@param history_picker CodeCompanion.History.SnacksPicker
local function configure_picker(opts, history_picker)
  local contents = {}
  local function content(history, save_id)
    if not contents[save_id] then
      local chat = history.load_chat(save_id)
      local messages = {}
      for _, message in ipairs(chat and chat.messages or {}) do
        if message.role ~= "system" and type(message.content) == "string" then
          messages[#messages + 1] = message.content
        end
      end
      contents[save_id] = vim.fn.tolower(table.concat(messages, "\n"))
    end
    return contents[save_id]
  end

  local function contains_all(text, words)
    for _, word in ipairs(words) do
      if not text:find(word, 1, true) then
        return false
      end
    end
    return true
  end

  local function copy_item(item)
    return vim.tbl_extend("force", {}, item)
  end

  opts.live = true
  -- Keep the finder's ordering: title matches first, then message matches, each by recency.
  opts.matcher = vim.tbl_extend("force", opts.matcher or {}, { sort = false })
  opts.format = function(item)
    local entry = history_picker:format_entry(item)
    if item.message_count then
      entry = entry .. string.format("  %d msgs", item.message_count)
    end
    return { { entry } }
  end
  opts.finder = function(_, ctx)
    local words = vim.split(vim.fn.tolower(ctx.filter.search), "%s+", { trimempty = true })
    if #words == 0 then
      return vim.tbl_map(copy_item, opts.items)
    end

    return function(add)
      local remaining = {}
      for _, item in ipairs(opts.items) do
        if contains_all(vim.fn.tolower(item.title), words) then
          add(copy_item(item))
        else
          remaining[#remaining + 1] = item
        end
      end

      -- Every word must appear somewhere in the title or the non-system messages.
      local history = require("codecompanion").extensions.history
      local yield = require("snacks.picker.util.async").yielder(2)
      for _, item in ipairs(remaining) do
        local title = vim.fn.tolower(item.title)
        local text = content(history, item.save_id)
        local matched = true
        for _, word in ipairs(words) do
          if not (title:find(word, 1, true) or text:find(word, 1, true)) then
            matched = false
            break
          end
        end
        if matched then
          add(copy_item(item))
        end
        yield()
      end
    end
  end
end

---Hook into the history extension's Snacks picker for chats (not summaries).
local function install_picker_search()
  local SnacksPicker = require("codecompanion._extensions.history.pickers.snacks")
  if SnacksPicker._full_text_search_installed then
    return
  end
  local browse = SnacksPicker.browse
  SnacksPicker.browse = function(self)
    if self.config.item_type ~= "chat" then
      return browse(self)
    end
    -- browse() builds its options inline; adjust them on their way into Snacks.
    local snacks_picker = require("snacks.picker")
    local pick = snacks_picker.pick
    snacks_picker.pick = function(opts)
      snacks_picker.pick = pick
      configure_picker(opts, self)
      return pick(opts)
    end
    local ok, err = pcall(browse, self)
    snacks_picker.pick = pick
    if not ok then
      error(err, 0)
    end
  end
  SnacksPicker._full_text_search_installed = true
end

local project_markers = {
  "pyproject.toml",
  "setup.cfg",
  "setup.py",
  "package.json",
  "Cargo.toml",
  "go.mod",
  "pom.xml",
  ".git",
  "buildout.cfg",
  "mx.ini",
}

local function find_root(path)
  local root = vim.fs.root(path, { project_markers })
  -- A manifest in the home directory does not make every subdirectory a project.
  if root == vim.uv.os_homedir() and vim.fs.abspath(path) ~= root then
    return nil
  end
  return root
end

local function project_root(chat)
  if chat.opts.cwd then
    return find_root(chat.opts.cwd) or chat.opts.cwd
  end

  local context = chat.buffer_context
  if context and context.buftype == "" and context.path and context.path ~= "" then
    local root = find_root(context.path)
    if root then
      return root
    end
  end

  local cwd = vim.fn.getcwd()
  return find_root(cwd) or cwd
end

-- Read metadata without importing or running the project's Python code.
local read_project_name = [[
import ast
import configparser
import json
import sys
from pathlib import Path

try:
    import tomllib
except ImportError:
    tomllib = None

root = Path(sys.argv[1])

def toml_name(path, *sections):
    if tomllib is None:
        return None
    data = tomllib.loads(path.read_text(encoding="utf-8"))
    for section in sections:
        value = data
        for key in section:
            value = value.get(key) if isinstance(value, dict) else None
        if isinstance(value, dict) and isinstance(value.get("name"), str) and value["name"].strip():
            return value["name"]

def setup_cfg_name(path):
    config = configparser.ConfigParser(interpolation=None)
    config.read_string(path.read_text(encoding="utf-8"))
    return config.get("metadata", "name", fallback=None)

def setup_py_name(path):
    for node in ast.walk(ast.parse(path.read_bytes())):
        if not isinstance(node, ast.Call):
            continue
        if not (isinstance(node.func, ast.Name) and node.func.id == "setup"
                or isinstance(node.func, ast.Attribute) and node.func.attr == "setup"):
            continue
        for keyword in node.keywords:
            if (keyword.arg == "name" and isinstance(keyword.value, ast.Constant)
                    and isinstance(keyword.value.value, str) and keyword.value.value.strip()):
                return keyword.value.value

def package_json_name(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    return data.get("name") if isinstance(data, dict) else None

for filename, reader in [
    ("pyproject.toml", lambda p: toml_name(p, ("project",), ("tool", "poetry"))),
    ("setup.cfg", setup_cfg_name),
    ("setup.py", setup_py_name),
    ("package.json", package_json_name),
    ("Cargo.toml", lambda p: toml_name(p, ("package",))),
]:
    path = root / filename
    if not path.is_file():
        continue
    try:
        name = reader(path)
    except (OSError, ValueError, SyntaxError, configparser.Error):
        continue
    if isinstance(name, str) and name.strip():
        print(" ".join(name.split()))
        break
]]

local function project_name(root)
  local metadata = { "pyproject.toml", "setup.cfg", "setup.py", "package.json", "Cargo.toml" }
  local has_metadata = vim.iter(metadata):any(function(file)
    return vim.uv.fs_stat(vim.fs.joinpath(root, file)) ~= nil
  end)
  if has_metadata and vim.fn.executable("python3") == 1 then
    local result = vim.system({ "python3", "-I", "-S", "-c", read_project_name, root }, { text = true }):wait(1000)
    local name = vim.trim(result.stdout or "")
    if result.code == 0 and name ~= "" then
      return name
    end
  end
  return vim.fs.basename(root)
end

local function with_project(root, title)
  local prefix = project_name(root) .. ": "
  return vim.startswith(title, prefix) and title or prefix .. title
end

---Use the title an ACP agent generates for a new chat, once. Titles which were
---set manually, refreshed or restored from the history are never replaced.
local function install_agent_titles()
  local Subagents = require("codecompanion.acp.subagents")
  local handle = Subagents.handle_session_update
  Subagents.handle_session_update = function(self, opts)
    local title = opts.update.sessionUpdate == "session_info_update" and opts.update.title
    local chat = type(title) == "string" and self.connection:get_chat(opts.session_id)
    if not chat then
      return handle(self, opts)
    end
    local current = chat.opts.title or chat.title
    if title ~= "" and (not current or current == "" or current == chat.opts._auto_title) then
      chat.opts._auto_title = nil
      chat:set_title(with_project(project_root(chat), title))
    end
    return true -- handled, CodeCompanion must not set the title itself
  end
end

function M.setup()
  install_picker_search()

  local generator = require("codecompanion._extensions.history.title_generator")
  if generator._project_prefix_installed then
    return
  end
  install_agent_titles()

  local generate = generator.generate
  generator.generate = function(self, chat, callback, is_refresh, opts)
    -- History's format_title receives no chat context. Resolve the root before the async request.
    local root = project_root(chat)
    return generate(self, chat, function(title, err)
      local in_progress = title == "Deciding title..." or title == "Refreshing title..."
      if err or in_progress or not title or title == "" then
        return callback(title, err)
      end
      if not is_refresh and chat.opts.title then
        return callback(chat.opts.title) -- named while the request was running
      end
      -- Small models like to wrap titles in Markdown emphasis or quotes.
      title = with_project(root, vim.trim((title:gsub('[*"`]', ""))))
      if not is_refresh then
        chat.opts._auto_title = title
      end
      callback(title)
    end, is_refresh, opts)
  end

  generator._project_prefix_installed = true
end

return M

local M = {}

local project_markers = {
  "pyproject.toml",
  "setup.cfg",
  "setup.py",
  "package.json",
  "Cargo.toml",
  "go.mod",
  "pom.xml",
  ".git",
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

function M.setup()
  local generator = require("codecompanion._extensions.history.title_generator")
  if generator._context_filter_installed then
    return
  end

  local function without_context(chat)
    -- History still checks the older message metadata fields.
    local filtered = vim.tbl_extend("force", {}, chat)
    filtered.messages = vim.tbl_filter(function(message)
      return not message.context and not (message._meta and message._meta.tag)
    end, chat.messages or {})
    return filtered
  end

  local generate = generator.generate
  generator.generate = function(self, chat, callback, is_refresh)
    if is_refresh or chat.opts.title then
      return generate(self, without_context(chat), callback, is_refresh)
    end

    -- History's format_title receives no chat context. Resolve the root before the async request.
    local root = project_root(chat)
    return generate(self, without_context(chat), function(title, err)
      if not chat.opts.title and not err and title and title ~= "" and title ~= "Deciding title..." then
        local name = project_name(root)
        if name and name ~= "" then
          title = name .. ": " .. title
        end
      end
      if not chat.opts.title then
        return callback(title, err)
      end
    end, is_refresh)
  end

  local count_user_messages = generator._count_user_messages
  generator._count_user_messages = function(self, chat)
    return count_user_messages(self, without_context(chat))
  end

  generator._context_filter_installed = true
end

return M

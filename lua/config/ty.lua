-- Find the Python environment and source paths of a project for ty.
--
-- Projects with a ty.toml or a [tool.ty] section in pyproject.toml are left
-- alone, ty reads these files itself. `:TyConfig` creates a ty.toml from the
-- detected paths, for projects where the detection is not good enough.

local M = {}

-- First match wins.
local venvs = { ".venv", "venv", "py3", "backend/.venv", "backend/venv" }
-- All existing ones are used. Packages installed in the venv don't need this.
local sources = { "src", "sources", "backend/src", "backend/sources" }

local function exists(...)
  return vim.uv.fs_stat(vim.fs.joinpath(...)) ~= nil
end

local function read(path)
  local file = io.open(path, "r")
  if not file then
    return ""
  end
  local text = file:read("*a")
  file:close()
  return text or ""
end

local function find_venv(root)
  for _, name in ipairs(venvs) do
    -- fs_stat follows symlinks, so a venv with a removed Python is skipped.
    if exists(root, name, "bin/python") then
      return vim.fs.joinpath(root, name)
    end
  end
end

---The config file which makes the detection unnecessary, if there is one.
local function config_file(root)
  if exists(root, "ty.toml") then
    return vim.fs.joinpath(root, "ty.toml")
  end
  local pyproject = vim.fs.joinpath(root, "pyproject.toml")
  if ("\n" .. read(pyproject)):find("\n%[tool%.ty[%.%]]") then
    return pyproject
  end
end

---Project root: the closest directory with an environment. That is usually above
---the package checkout, which has its own pyproject.toml and .git.
function M.root(path)
  local home = vim.uv.os_homedir()
  for dir in vim.fs.parents(path) do
    if dir == home then
      break
    end
    if config_file(dir) or find_venv(dir) or exists(dir, "bin/instance") then
      return dir
    end
  end
  return vim.fs.root(path, { { "pyproject.toml", "setup.py", "setup.cfg" }, ".git" })
end

---Whether the directory is a namespace package, and if ty recognizes it as one.
local function namespace(dir)
  local text = read(vim.fs.joinpath(dir, "__init__.py"))
  local is_namespace = text:find("declare_namespace", 1, true) ~= nil
  return is_namespace, ("\n" .. text):find("\n__import__%(['\"]pkg_resources['\"]%)%.declare_namespace") ~= nil
end

---Mirror `source` with symlinks, but with namespace declarations ty understands.
local function mirror(source, target)
  local stat = vim.uv.fs_lstat(target)
  if stat and stat.type == "link" then
    vim.uv.fs_unlink(target) -- from an earlier run, never write through it
  end
  vim.fn.mkdir(target, "p")
  for name in vim.fs.dir(source) do
    local from, to = vim.fs.joinpath(source, name), vim.fs.joinpath(target, name)
    if namespace(from) then
      mirror(from, to)
      vim.fn.writefile({ '__import__("pkg_resources").declare_namespace(__name__)' }, to .. "/__init__.py")
    elseif name ~= "__init__.py" then
      vim.uv.fs_symlink(from, to) -- fails if it exists, which is fine
    end
  end
end

---Old Plone and Zope packages share namespaces like `plone`. ty only supports that
---for a plain `__import__("pkg_resources").declare_namespace(__name__)`. A single
---package declaring it differently, e.g. within try/except, hides the namespace of
---all others. Use a mirror in the cache directory for these.
local function fix_namespaces(path)
  local function is_broken(dir, depth)
    for name, type in vim.fs.dir(dir) do
      if type == "directory" then
        local sub = vim.fs.joinpath(dir, name)
        local is_namespace, recognized = namespace(sub)
        if is_namespace and (not recognized or depth < 2 and is_broken(sub, depth + 1)) then
          return true
        end
      end
    end
    return false
  end
  if not is_broken(path, 1) then
    return path
  end
  local target = vim.fs.joinpath(vim.fn.stdpath("cache"), "ty-namespaces", vim.fn.sha256(path):sub(1, 16))
  mirror(path, target)
  return target
end

---The sys.path entries buildout writes into bin/instance.
local function buildout_paths(root)
  local block = read(vim.fs.joinpath(root, "bin/instance")):match("sys%.path%[0:0%]%s*=%s*%[(.-)\n%s*%]")
  local paths = {}
  for _, path in (block or ""):gmatch("(['\"])(.-)%1") do
    path = vim.startswith(path, "/") and path or vim.fs.joinpath(root, path)
    if vim.fn.isdirectory(path) == 1 then
      table.insert(paths, fix_namespaces(path))
    end
  end
  return paths
end

---@return table environment ty's `environment` settings
function M.detect(root)
  local paths = buildout_paths(root)
  if #paths == 0 then
    for _, name in ipairs(sources) do
      local dir = vim.fs.joinpath(root, name)
      if vim.fn.isdirectory(dir) == 1 then
        table.insert(paths, dir)
        -- Checkouts: sources/<package>/src
        vim.list_extend(paths, vim.fn.glob(dir .. "/*/src", true, true))
      end
    end
    if exists(root, "parts/omelette") then
      table.insert(paths, vim.fs.joinpath(root, "parts/omelette"))
    end
  end
  return { python = find_venv(root), ["extra-paths"] = #paths > 0 and paths or nil }
end

---Add the detected environment to the settings of a starting ty server.
function M.before_init(_, config)
  local root = config.root_dir
  local environment = root and not config_file(root) and M.detect(root) or {}
  -- Also reset it: `:lsp restart` reuses the settings of the previous start.
  config.settings.ty.configuration.environment = next(environment) and environment or nil
end

---Open the ty config of the project, or a new one prefilled with the detected paths.
function M.edit_config()
  local root = M.root(vim.api.nvim_buf_get_name(0)) or vim.fn.getcwd()
  local existing = config_file(root)
  vim.cmd.edit(vim.fn.fnameescape(existing or vim.fs.joinpath(root, "ty.toml")))
  if existing or vim.api.nvim_buf_line_count(0) > 1 then
    return
  end

  local function quote(path)
    local relative = vim.fs.relpath(root, path)
    return vim.json.encode(relative and "./" .. relative or path, { escape_slash = false })
  end
  local environment = M.detect(root)
  local lines = { "# https://docs.astral.sh/ty/reference/configuration/", "[environment]" }
  table.insert(lines, environment.python and "python = " .. quote(environment.python) or '# python = "./.venv"')
  table.insert(lines, "extra-paths = [")
  for _, path in ipairs(environment["extra-paths"] or {}) do
    table.insert(lines, "  " .. quote(path) .. ",")
  end
  table.insert(lines, "]")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

function M.setup()
  vim.lsp.config("ty", {
    root_dir = function(bufnr, on_dir)
      on_dir(M.root(vim.api.nvim_buf_get_name(bufnr)))
    end,
    before_init = M.before_init,
    settings = {
      ty = {
        configuration = {
          rules = {
            ["unresolved-reference"] = "warn",
          },
        },
      },
    },
  })
  vim.lsp.enable("ty")

  vim.api.nvim_create_user_command("TyConfig", M.edit_config, { desc = "Open or create the ty.toml of the project" })
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = vim.api.nvim_create_augroup("config_ty", { clear = true }),
    pattern = "ty.toml",
    callback = function()
      if #vim.lsp.get_clients({ name = "ty" }) > 0 then
        vim.cmd("lsp restart ty")
      end
    end,
    desc = "Restart ty when its project config changed",
  })
end

return M

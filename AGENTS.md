# Neovim configuration (LazyVim)

See README.md for setup and keymaps.

## Paths

- Installed plugin source: `~/.local/share/nvim/lazy/` (check options against this, not from memory)
- Logs: `~/.local/state/nvim/logs/`
- CodeCompanion chats: `~/.local/share/nvim/codecompanion-history/`
- MCP servers: `~/mcpservers.json`

## Conventions

- Commits: `filename.lua: What changed.`, one per plugin or functional change.
- Leader is `,`. Check for conflicts with LazyVim's default keymaps before adding one.
- Plugin files: `lua/plugins/<category>-<name>.lua`. Disabled ones start with `if true then return {} end`.
- Document new keymaps and commands in README.md.
- Never send the contents of secret files to AI tools, see `lua/utils.lua`.

## Testing

- Test changes with `nvim --headless`. Don't run `:Lazy sync` or update plugins without asking.

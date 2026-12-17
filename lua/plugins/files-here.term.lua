-- https://github.com/jaimecgomezz/here.term
return {
  {
    "jaimecgomezz/here.term",
    lazy = false, -- its window keys should work in all terminals
    opts = {
      mappings = {
        -- The plugin would also map these in insert mode, where typing a comma
        -- then waits for the next key.
        enable = false,
      },
    },
    -- stylua: ignore
    keys = {
      { "<leader>;", function() require("here-term").toggle_terminal() end, mode = { "n", "t" }, desc = "Toggle terminal" },
      { "<leader>:", function() require("here-term").kill_terminal() end, mode = { "n", "t" }, desc = "Kill terminal" },
    },
  },
}

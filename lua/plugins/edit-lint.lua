-- https://github.com/mfussenegger/nvim-lint
-- https://github.com/stylelint/stylelint
-- https://stylelint.io/
return {
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters = {
        markdownlint = {
          -- Allow repeated blank lines and long lines, as in the formatter.
          args = { "--stdin", "--disable", "MD012", "MD013", "MD034", "MD047" },
        },
      },
      linters_by_ft = {
        ["*"] = { "editorconfig-checker" }, -- Report .editorconfig violations in every filetype.
        css = { "stylelint" },
        scss = { "stylelint" },
        less = { "stylelint" },
        markdown = { "markdownlint" },
      },
    },
  },
}

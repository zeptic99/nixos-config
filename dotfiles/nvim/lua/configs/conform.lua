local options = {
  formatters_by_ft = {
    lua = { "stylua" },
    -- java formatting is handled via jdtls LSP fallback
  },
  default_format_opts = {
    lsp_format = "fallback",
  },
}

return options

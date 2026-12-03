-- load defaults i.e lua_lsp
require("nvchad.configs.lspconfig").defaults()

-- Note: jdtls is managed by nvim-jdtls in ftplugin/java.lua
local servers = { "html", "cssls", "clangd", "bashls", "pylsp", "nil_ls" }

local rust_settings = {
  ["rust-analyzer"] = {
    cargo = { allFeatures = true },
    checkOnSave = { command = "clippy" },
  },
}

if vim.lsp.config and vim.lsp.enable then
  vim.lsp.config("rust_analyzer", {
    settings = rust_settings,
  })
  table.insert(servers, "rust_analyzer")
  vim.lsp.enable(servers)
else
  local lspconfig = require "lspconfig"
  local nvlsp = require "nvchad.configs.lspconfig"

  for _, lsp in ipairs(servers) do
    lspconfig[lsp].setup {
      on_attach = nvlsp.on_attach,
      on_init = nvlsp.on_init,
      capabilities = nvlsp.capabilities,
    }
  end

  lspconfig.rust_analyzer.setup {
    on_attach = nvlsp.on_attach,
    on_init = nvlsp.on_init,
    capabilities = nvlsp.capabilities,
    settings = rust_settings,
  }
end

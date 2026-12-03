local status, jdtls = pcall(require, "jdtls")
if not status then
  return
end

if vim.fn.executable "jdtls" ~= 1 then
  return
end

local ok_nix, nix_paths = pcall(require, "nix_paths")
nix_paths = ok_nix and nix_paths or {}

local home = os.getenv "HOME"
local workspace_path = home .. "/.local/share/nvim/jdtls-workspace/"
local project_name = vim.fn.fnamemodify(vim.fn.getcwd(), ":p:h:t")
local workspace_dir = workspace_path .. project_name

local bundles = {}
local mason_path = vim.fn.stdpath "data" .. "/mason/"
local function add_glob(pattern)
  for _, jar in ipairs(vim.fn.glob(pattern, true, true)) do
    if jar ~= "" then
      table.insert(bundles, jar)
    end
  end
end
add_glob(mason_path .. "packages/java-test/extension/server/*.jar")
add_glob(mason_path .. "packages/java-debug-adapter/extension/server/com.microsoft.java.debug.plugin-*.jar")

local cmd = {
  "jdtls",
  "--jvm-arg=-Xms1g",
}

local lombok_jar = nix_paths.lombok or (mason_path .. "packages/jdtls/lombok.jar")
if lombok_jar and vim.uv.fs_stat(lombok_jar) then
  table.insert(cmd, "--jvm-arg=-javaagent:" .. lombok_jar)
end
table.insert(cmd, "-data")
table.insert(cmd, workspace_dir)

local runtimes = {}
if nix_paths.jdk and vim.uv.fs_stat(nix_paths.jdk) then
  table.insert(runtimes, {
    name = "JavaSE-21",
    path = nix_paths.jdk,
    default = true,
  })
end

local config = {
  cmd = cmd,
  root_dir = require("jdtls.setup").find_root { ".git", "mvnw", "gradlew", "pom.xml", "build.gradle" },

  settings = {
    java = {
      eclipse = {
        downloadSources = true,
      },
      configuration = {
        updateBuildConfiguration = "interactive",
        runtimes = runtimes,
      },
      maven = {
        downloadSources = true,
      },
      referencesCodeLens = {
        enabled = true,
      },
      references = {
        includeDecompiledSources = true,
      },
      inlayHints = {
        parameterNames = {
          enabled = "all",
        },
      },
      format = {
        enabled = true,
      },
    },
    signatureHelp = { enabled = true },
  },
  init_options = {
    bundles = bundles,
  },
}

config["on_attach"] = function(client, bufnr)
  pcall(vim.lsp.codelens.refresh)
  if #bundles > 0 then
    pcall(jdtls.setup_dap, { hotcodereplace = "auto" })
    local status_ok, jdtls_dap = pcall(require, "jdtls.dap")
    if status_ok then
      pcall(jdtls_dap.setup_dap_main_class_configs)
    end
  end
end

vim.api.nvim_create_autocmd({ "BufWritePost" }, {
  pattern = { "*.java" },
  callback = function()
    pcall(vim.lsp.codelens.refresh)
  end,
})

jdtls.start_or_attach(config)

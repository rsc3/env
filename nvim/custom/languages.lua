------------------------------------------
-- Configuration for language servers and linters
-- This file is shared between Neovim and install.sh
--
-- local: rewritten from wilson/env's languages.lua for the languages used here
-- (Python, Bash, WDL, JSON/YAML/TOML, Markdown, OWL/Turtle). Binaries come from mise
-- (conf.d/10-neovim.toml) and `uv tool`.
------------------------------------------

local M = {}

-- Language servers enabled via native vim.lsp.enable()
M.language_servers = {
  "lua_ls",             -- Lua (this config and wezterm.lua): mise lua-language-server
  "pyright",            -- Python: mise npm:pyright
  "bashls",             -- Bash: mise npm:bash-language-server (uses shellcheck RPM)
  "jsonls",             -- JSON: mise npm:vscode-langservers-extracted
  "yamlls",             -- YAML: mise npm:yaml-language-server
  "tombi",              -- TOML: mise tombi
}

-- Linters configured for nvim-lint
-- Lua is checked by lua_ls diagnostics (and `make lint` runs lua-language-server --check).
M.linters = {
  "ruff",         -- Python linter: `uv tool install ruff`
  "shellcheck",   -- Shell script linter: Fedora RPM
  "womtool",      -- WDL validator: the womtool wrapper in bin/ (lints on save only; JVM start-up)
}

-- Mapping of linters to file types
M.linters_by_ft = {
  python = {"ruff"},
  sh = {"shellcheck"},
  bash = {"shellcheck"},
  wdl = {"womtool"},
}

-- Additional Tree-sitter parsers to install via tree-sitter-manager.nvim
-- (Neovim 0.13+ bundles c, diff, lua, markdown, markdown_inline, query, vim, and vimdoc)
-- WDL has no Tree-sitter parser here; broadinstitute/vim-wdl (packages.lua) supplies syntax.
M.treesitter_parsers = {
  -- Programming languages
  "python", "bash", "make", "dockerfile",
  -- Config and data formats
  "json", "toml", "yaml", "xml", "csv", "tsv",
  -- Semantic web (proviso, owlmake)
  "turtle", "sparql",
  -- Git formats
  "gitcommit", "git_rebase", "gitattributes", "gitignore",
}

-- Pick the interpreter pyright resolves imports against: the project's own .venv
-- (uv projects), else an activated venv, else the host-wide sci venv (python-tiers.md).
local function python_for_root(root_dir)
  local candidates = {}
  if root_dir then
    candidates[#candidates + 1] = vim.fs.joinpath(root_dir, ".venv", "bin", "python")
  end
  if vim.env.VIRTUAL_ENV then
    candidates[#candidates + 1] = vim.fs.joinpath(vim.env.VIRTUAL_ENV, "bin", "python")
  end
  candidates[#candidates + 1] = vim.fs.joinpath(vim.env.HOME, ".venvs", "sci", "bin", "python")
  for _, path in ipairs(candidates) do
    if vim.fn.executable(path) == 1 then
      return path
    end
  end
  return nil
end

-- Server-specific configurations for LSP
-- These will be passed to the respective language server setup
M.server_settings = {
  -- Lua language server configuration
  lua_ls = {
    settings = {
      Lua = {
        runtime = {
          version = "LuaJIT",
        },
        diagnostics = {
          globals = { "vim" },  -- Recognize vim global
        },
        workspace = {
          checkThirdParty = false,
        },
        telemetry = {
          enable = false,
        },
      },
    },
  },
  -- Python configuration
  pyright = {
    settings = {
      python = {
        analysis = {
          autoSearchPaths = true,
          -- local: upstream uses "workspace"; open files only matches Pylance's default
          -- and keeps memory bounded in large repos.
          diagnosticMode = "openFilesOnly",
          useLibraryCodeForTypes = true,
        },
      },
    },
    before_init = function(_, config)
      local python = python_for_root(config.root_dir)
      if python then
        config.settings = vim.tbl_deep_extend("force", config.settings or {},
          { python = { pythonPath = python } })
      end
    end,
  },
  -- JSON configuration with schema support
  jsonls = {
    settings = {
      json = {
        validate = { enable = true },
      },
    },
    setup = function(server)
      -- Check if schemastore plugin is available
      local schemastore = _G.require_and_setup("schemastore", false)
      -- Only apply schema settings if schemastore is available
      if schemastore then
        -- Ensure server.settings.json exists
        server.settings = server.settings or {}
        server.settings.json = server.settings.json or {}
        -- Apply schemas
        server.settings.json.schemas = schemastore.json.schemas()
      end
    end,
  },
  -- YAML configuration
  yamlls = {
    -- Limit to standard 'yaml' filetype to avoid unknown compound filetypes
    -- (yaml.docker-compose, yaml.gitlab, yaml.helm-values) from nvim-lspconfig
    filetypes = { "yaml" },
    settings = {
      yaml = {
        schemaStore = {
          enable = true,
          url = "https://www.schemastore.org/api/json/catalog.json",
        },
      },
    },
    setup = function(server)
      -- Will only be used if schemastore plugin is installed
      local schemastore = _G.require_and_setup("schemastore", false)
      if schemastore then
        -- Ensure settings.yaml exists
        server.settings = server.settings or {}
        server.settings.yaml = server.settings.yaml or {}
        -- Disable yamlls's built-in schemaStore when using schemastore.nvim
        server.settings.yaml.schemaStore = { enable = false, url = "" }
        -- Apply schemas
        server.settings.yaml.schemas = schemastore.yaml.schemas()
      end
    end,
  },
  -- TOML configuration
  tombi = {
    settings = {
      tombi = {
        lsp = {
          diagnostic = {
            enabled = true,
          },
          formatting = {
            enabled = true,
          },
        },
      },
    },
  },
  -- Bash language server
  bashls = {
    filetypes = { "sh", "bash" },
    settings = {
      bashIde = {
        shellcheckPath = "shellcheck",
      },
    },
  },
}

return M

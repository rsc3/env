-- Headless smoke test for the Neovim config: nvim --headless -S scripts/nvim-smoke.lua
-- (`make test-nvim` runs it after a plain headless start, so plugins are already installed).
-- Checks that LSP servers attach, snacks pickers return results, key maps exist, the womtool
-- linter reports a syntax error, and nvim-dap-python has an adapter. Optional pieces whose
-- tools are missing on this machine are reported as SKIP, not FAIL.
local failures = 0

local function report(status, name, detail)
  print(string.format("%-4s %s%s", status, name, detail and (" - " .. detail) or ""))
  if status == "FAIL" then failures = failures + 1 end
end

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, "p")
local function write(name, lines)
  local path = dir .. "/" .. name
  vim.fn.writefile(lines, path)
  return path
end

-- 1. LSP servers attach (file, expected client)
local cases = {
  { write("a.lua", { "local x = 1", "print(x)" }), "lua_ls", "lua-language-server" },
  { write("a.sh", { "#!/bin/bash", "echo $FOO" }), "bashls", "bash-language-server" },
  { write("a.toml", { "a = 1" }), "tombi", "tombi" },
  { write("a.json", { '{"a":1}' }), "jsonls", "vscode-json-language-server" },
  { write("a.yml", { "a: 1" }), "yamlls", "yaml-language-server" },
  { write("a.py", { "import os", "x = 1" }), "pyright", "pyright-langserver" },
}
for _, c in ipairs(cases) do
  local file, client, bin = c[1], c[2], c[3]
  if vim.fn.executable(bin) ~= 1 then
    report("SKIP", "LSP " .. client, bin .. " not installed")
  else
    vim.cmd("edit " .. vim.fn.fnameescape(file))
    vim.cmd("doautocmd FileType")
    local ok = vim.wait(15000, function()
      for _, cl in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
        if cl.name == client then return true end
      end
      return false
    end, 200)
    report(ok and "PASS" or "FAIL", "LSP " .. client .. " attaches")
  end
end

-- 2. snacks pickers
local ok_snacks, snacks = pcall(require, "snacks")
if not ok_snacks then
  report("FAIL", "snacks loads")
else
  local repo = vim.fn.getcwd()
  local files = snacks.picker.files({ cwd = repo })
  vim.wait(5000, function() return files:count() > 0 end, 100)
  report(files:count() > 0 and "PASS" or "FAIL", "snacks files picker returns results", tostring(files:count()))
  files:close()
  local grep = snacks.picker.grep({ cwd = repo, search = "tools.toml" })
  vim.wait(5000, function() return grep:count() > 0 end, 100)
  report(grep:count() > 0 and "PASS" or "FAIL", "snacks grep picker returns results", tostring(grep:count()))
  grep:close()
end

-- 3. key maps
vim.cmd("edit " .. vim.fn.fnameescape(write("a.lua", { "local x = 1" })))
for _, lhs in ipairs({ "<leader>sf", "<leader>sg", "<leader>e", "<leader>gg", "<leader>db", "<leader>dc" }) do
  local map = vim.fn.maparg(lhs, "n", false, true)
  report(map.lhs and "PASS" or "FAIL", "key map " .. lhs)
end

-- 4. jupyter_ascending loads on a *.sync.py buffer
vim.cmd("edit " .. vim.fn.fnameescape(write("demo.sync.py", { "# %%", "x = 1" })))
vim.wait(1500)
local jmap = vim.fn.maparg("<leader>jx", "n", false, true)
report(jmap.lhs and "PASS" or "FAIL", "jupyter_ascending key map <leader>jx on *.sync.py")

-- 5. womtool linter on a WDL syntax error (line 12 is the broken call)
if vim.fn.executable("womtool") ~= 1 then
  report("SKIP", "womtool linter", "womtool not installed")
else
  local wdl = write("bad.wdl", {
    "version 1.0", "", "task t {", "  input {", "    String s", "  }", "  command <<<",
    "    echo ~{s}", "  >>>", "  output {", "    String o = read_string(stdout()", "  }", "}",
  })
  vim.cmd("edit " .. vim.fn.fnameescape(wdl))
  vim.cmd("doautocmd FileType")
  require("lint").try_lint()
  local got = vim.wait(30000, function() return #vim.diagnostic.get(0) > 0 end, 200)
  local d = vim.diagnostic.get(0)[1]
  report(got and d.source == "womtool" and d.lnum == 11 and "PASS" or "FAIL", "womtool reports the WDL syntax error on line 12")
end

-- 6. nvim-dap-python adapter
if vim.fn.isdirectory(vim.fn.expand("~/.local/share/uv/tools/debugpy")) == 0 then
  report("SKIP", "dap python adapter", "debugpy uv tool not installed")
else
  vim.cmd("edit " .. vim.fn.fnameescape(write("a.py", { "x = 1" })))
  vim.cmd("doautocmd FileType")
  local ok_dap, dap = pcall(require, "dap")
  report(ok_dap and dap.adapters.python ~= nil and "PASS" or "FAIL", "dap python adapter configured")
end

print(failures == 0 and "ALL PASSED" or (failures .. " FAILED"))
vim.cmd(failures == 0 and "qa!" or "cquit")

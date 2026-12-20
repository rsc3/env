------------------------------------------
-- All keymaps not provided directly by packages
------------------------------------------
local M = {}
local utils = _G.require_and_setup("custom.utils", false)

function M.setup()
  vim.keymap.set('n', '<leader>w', vim.diagnostic.open_float, { noremap = true, silent = true, desc = "Show diagnostics float" })
  vim.keymap.set('n', '<leader>W', vim.diagnostic.setloclist, { noremap = true, silent = true, desc = "Show diagnostics list" })
  vim.keymap.set('n', '<leader>cd', function()
    vim.cmd('lcd %:p:h')
  end, { desc = "Change local working dir to location of file" })

  vim.keymap.set('n', '<leader>p', function()
    return 'A <esc>"' .. vim.v.register .. 'p'
  end, { expr = true, desc = "Paste at end of line with leading space" })

  vim.keymap.set('n', '<leader>bd', '<Cmd>w|bd<CR>', { desc = 'Write and delete buffer' })

  -- snacks.nvim: search (<leader>s), explorer, git. These stay off <leader>f, which formats.
  local function snacks(fn)
    return function()
      local ok, s = pcall(require, 'snacks')
      if ok then fn(s) end
    end
  end
  vim.keymap.set('n', '<leader>sf', snacks(function(s) s.picker.files() end), { desc = 'Find files' })
  vim.keymap.set('n', '<leader>sg', snacks(function(s) s.picker.grep() end), { desc = 'Grep' })
  vim.keymap.set('n', '<leader>sw', snacks(function(s) s.picker.grep_word() end), { desc = 'Grep word under cursor' })
  vim.keymap.set('n', '<leader>sb', snacks(function(s) s.picker.buffers() end), { desc = 'Buffers' })
  vim.keymap.set('n', '<leader>sr', snacks(function(s) s.picker.recent() end), { desc = 'Recent files' })
  vim.keymap.set('n', '<leader>sd', snacks(function(s) s.picker.diagnostics() end), { desc = 'Diagnostics' })
  vim.keymap.set('n', '<leader>ss', snacks(function(s) s.picker.lsp_symbols() end), { desc = 'LSP symbols' })
  vim.keymap.set('n', '<leader>sh', snacks(function(s) s.picker.help() end), { desc = 'Help pages' })
  vim.keymap.set('n', '<leader>e', snacks(function(s) s.explorer() end), { desc = 'File explorer' })
  vim.keymap.set('n', '<leader>gg', snacks(function(s) s.lazygit() end), { desc = 'Lazygit' })
  vim.keymap.set('n', '<leader>gl', snacks(function(s) s.picker.git_log() end), { desc = 'Git log' })
  vim.keymap.set('n', '<leader>gb', snacks(function(s) s.picker.git_branches() end), { desc = 'Git branches' })

  if utils and utils.is_gui_environment() then
    -- Map Cmd-w to close the current buffer
    vim.keymap.set(
      {'n', 'v', 'i'},
      '<D-w>',
      '<Cmd>bd<CR>',
      { desc = 'Delete buffer' }
    )
  end
end

-- Invoked on-attach by the LSP package.
function M.setup_lsp(bufnr)
  local opts = { noremap = true, silent = true, buf = bufnr }
  -- Add a description key to the map of options
  local function add_desc(desc)
    return vim.tbl_extend('force', opts, { desc = desc })
  end

  vim.keymap.set('n', 'gd', vim.lsp.buf.definition, add_desc('Go to definition'))
  vim.keymap.set('n', 'K', vim.lsp.buf.hover, add_desc('Hover documentation'))
  vim.keymap.set('n', '<leader>rn', vim.lsp.buf.rename, add_desc('Rename symbol'))
  vim.keymap.set('n', '<leader>ca', vim.lsp.buf.code_action, add_desc('Code action'))
  vim.keymap.set('n', '<leader>f', function() vim.lsp.buf.format { async = true } end, add_desc('Format buffer'))
end

return M

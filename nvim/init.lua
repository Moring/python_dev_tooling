vim.g.mapleader = ' '
vim.g.maplocalleader = ' '
vim.g.python3_host_prog = '/opt/tools/bin/python'
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.termguicolors = true
vim.opt.signcolumn = 'yes'
vim.opt.expandtab = true
vim.opt.shiftwidth = 4
vim.opt.tabstop = 4
vim.opt.smartindent = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.undofile = true
vim.opt.updatetime = 250
vim.opt.timeoutlen = 400
vim.opt.scrolloff = 8
vim.opt.completeopt = { 'menu', 'menuone', 'noselect' }
vim.opt.clipboard = 'unnamedplus'
local plugin_root = vim.env.WORKBENCH_BUILD == 'true' and '/opt/nvim/lazy'
  or vim.fn.stdpath('data') .. '/lazy'
vim.opt.rtp:prepend(plugin_root .. '/lazy.nvim')
vim.opt.rtp:prepend('/opt/nvim/parsers')
vim.diagnostic.config({ virtual_text = true, severity_sort = true, float = { border = 'rounded' } })

require('lazy').setup({ { import = 'plugins' } }, {
  root = plugin_root,
  lockfile = vim.fn.stdpath('config') .. '/lazy-lock.json',
  defaults = { lazy = false },
  checker = { enabled = false },
  change_detection = { notify = false },
  install = { missing = false },
})

local map = vim.keymap.set
map('n', '<leader>w', '<cmd>write<cr>', { desc = 'Save' })
map('n', '<leader>q', '<cmd>quit<cr>', { desc = 'Quit' })
map('n', '<Esc>', '<cmd>nohlsearch<cr>')
map('n', '<leader>tt', '<cmd>botright split | terminal<cr>', { desc = 'Terminal' })
map('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Leave terminal mode' })
map('n', '<leader>ld', vim.diagnostic.open_float, { desc = 'Diagnostic' })

vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(event)
    local function key(lhs, rhs, desc)
      map('n', lhs, rhs, { buffer = event.buf, desc = desc })
    end
    key('gd', vim.lsp.buf.definition, 'Definition')
    key('gr', vim.lsp.buf.references, 'References')
    key('K', vim.lsp.buf.hover, 'Documentation')
    key('<leader>lr', vim.lsp.buf.rename, 'Rename')
    key('<leader>la', vim.lsp.buf.code_action, 'Code action')
  end,
})

-- OSC 52 lets the terminal carry copies back to the host clipboard.
if not vim.env.DISPLAY and not vim.env.WAYLAND_DISPLAY then
  vim.g.clipboard = {
    name = 'OSC 52',
    copy = {
      ['+'] = require('vim.ui.clipboard.osc52').copy('+'),
      ['*'] = require('vim.ui.clipboard.osc52').copy('*'),
    },
    paste = { ['+'] = function() return { {}, 'v' } end, ['*'] = function() return { {}, 'v' } end },
  }
end

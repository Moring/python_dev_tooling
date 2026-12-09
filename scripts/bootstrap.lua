vim.g.mapleader = ' '
vim.opt.rtp:prepend('/opt/nvim/lazy/lazy.nvim')
vim.opt.rtp:prepend('/opt/workbench/defaults/nvim')
require('lazy').setup({ { import = 'plugins' } }, {
  root = '/opt/nvim/lazy',
  lockfile = vim.fn.stdpath('config') .. '/lazy-lock.json',
  defaults = { lazy = true },
  install = { missing = false },
  checker = { enabled = false },
  change_detection = { enabled = false },
})

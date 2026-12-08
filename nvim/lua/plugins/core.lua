return {
  {
    'folke/tokyonight.nvim',
    priority = 1000,
    opts = { style = 'night' },
    config = function(_, opts)
      require('tokyonight').setup(opts)
      vim.cmd.colorscheme('tokyonight-night')
    end,
  },
  { 'nvim-lua/plenary.nvim' },
  { 'nvim-tree/nvim-web-devicons' },
  { 'MunifTanjim/nui.nvim' },
  { 'nvim-neotest/nvim-nio' },
  { 'folke/which-key.nvim', opts = {} },
  { 'nvim-lualine/lualine.nvim', opts = { options = { theme = 'tokyonight' } } },
  { 'lewis6991/gitsigns.nvim', opts = {} },
  {
    'nvim-tree/nvim-tree.lua',
    opts = { view = { width = 32 }, filters = { dotfiles = false } },
    keys = { { '<leader>e', '<cmd>NvimTreeToggle<cr>', desc = 'File explorer' } },
  },
  {
    'nvim-telescope/telescope.nvim',
    opts = { defaults = { file_ignore_patterns = { '.venv/', '__pycache__/', 'node_modules/' } } },
    keys = {
      { '<leader>ff', '<cmd>Telescope find_files<cr>', desc = 'Find files' },
      { '<leader>fg', '<cmd>Telescope live_grep<cr>', desc = 'Search text' },
      { '<leader>fb', '<cmd>Telescope buffers<cr>', desc = 'Buffers' },
      { '<leader>fh', '<cmd>Telescope help_tags<cr>', desc = 'Help' },
      { '<leader>fp', '<cmd>Telescope find_files cwd=/workspace/projects<cr>', desc = 'Find across projects' },
    },
  },
  { 'numToStr/Comment.nvim', opts = {} },
  { 'windwp/nvim-autopairs', opts = {} },
  { 'kylechui/nvim-surround', opts = {} },
  { 'folke/trouble.nvim', opts = {}, keys = {
    { '<leader>xx', '<cmd>Trouble diagnostics toggle<cr>', desc = 'Diagnostics list' },
  } },
  {
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    config = function()
      require('nvim-treesitter').setup({ install_dir = '/opt/nvim/parsers' })
      vim.api.nvim_create_autocmd('FileType', {
        pattern = { 'python', 'lua', 'vim', 'bash', 'sh', 'json', 'yaml', 'toml', 'html', 'css', 'javascript', 'typescript', 'markdown' },
        callback = function(event)
          if pcall(vim.treesitter.start, event.buf) then
            vim.bo[event.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },
}

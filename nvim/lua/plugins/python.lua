return {
  {
    'hrsh7th/nvim-cmp',
    dependencies = {
      'hrsh7th/cmp-nvim-lsp', 'hrsh7th/cmp-buffer', 'hrsh7th/cmp-path',
      'saadparwaiz1/cmp_luasnip', 'L3MON4D3/LuaSnip', 'rafamadriz/friendly-snippets',
    },
    config = function()
      local cmp = require('cmp')
      local luasnip = require('luasnip')
      require('luasnip.loaders.from_vscode').lazy_load()
      cmp.setup({
        snippet = { expand = function(args) luasnip.lsp_expand(args.body) end },
        mapping = cmp.mapping.preset.insert({
          ['<C-Space>'] = cmp.mapping.complete(),
          ['<CR>'] = cmp.mapping.confirm({ select = false }),
          ['<Tab>'] = cmp.mapping(function(fallback)
            if cmp.visible() then cmp.select_next_item()
            elseif luasnip.expand_or_jumpable() then luasnip.expand_or_jump()
            else fallback() end
          end, { 'i', 's' }),
          ['<S-Tab>'] = cmp.mapping(function(fallback)
            if cmp.visible() then cmp.select_prev_item()
            elseif luasnip.jumpable(-1) then luasnip.jump(-1)
            else fallback() end
          end, { 'i', 's' }),
        }),
        sources = cmp.config.sources({ { name = 'nvim_lsp' }, { name = 'luasnip' }, { name = 'path' } }, { { name = 'buffer' } }),
      })
    end,
  },
  {
    'neovim/nvim-lspconfig',
    dependencies = { 'hrsh7th/cmp-nvim-lsp' },
    config = function()
      local capabilities = require('cmp_nvim_lsp').default_capabilities()
      vim.lsp.config('*', { capabilities = capabilities })
      vim.lsp.config('pyright', {
        before_init = function(_, config)
          config.settings.python.pythonPath = require('workbench.python').interpreter()
        end,
        settings = {
          python = { analysis = { typeCheckingMode = 'basic', autoSearchPaths = true } },
          pyright = { disableOrganizeImports = true },
        },
      })
      vim.lsp.config('ruff', { on_attach = function(client) client.server_capabilities.hoverProvider = false end })
      vim.lsp.enable({ 'pyright', 'ruff', 'bashls', 'html', 'cssls', 'jsonls', 'yamlls', 'ts_ls' })
    end,
  },
  {
    'stevearc/conform.nvim',
    opts = {
      formatters_by_ft = {
        python = { 'ruff_organize_imports', 'ruff_format' },
        javascript = { 'prettier' }, typescript = { 'prettier' },
        html = { 'prettier' }, css = { 'prettier' }, json = { 'prettier' }, yaml = { 'prettier' },
      },
      format_on_save = { timeout_ms = 3000, lsp_format = 'fallback' },
    },
    keys = { { '<leader>lf', function() require('conform').format({ async = true }) end, desc = 'Format' } },
  },
  {
    'mfussenegger/nvim-dap',
    dependencies = { 'mfussenegger/nvim-dap-python', 'rcarriga/nvim-dap-ui', 'theHamsta/nvim-dap-virtual-text' },
    config = function()
      local dap, ui = require('dap'), require('dapui')
      require('dap-python').setup('/opt/tools/bin/python')
      require('dap-python').resolve_python = require('workbench.python').interpreter
      ui.setup()
      require('nvim-dap-virtual-text').setup()
      dap.listeners.after.event_initialized.workbench = function() ui.open() end
      dap.listeners.before.event_terminated.workbench = function() ui.close() end
      dap.listeners.before.event_exited.workbench = function() ui.close() end
    end,
    keys = {
      { '<F5>', function() require('dap').continue() end, desc = 'Debug / continue' },
      { '<F10>', function() require('dap').step_over() end, desc = 'Step over' },
      { '<F11>', function() require('dap').step_into() end, desc = 'Step into' },
      { '<F12>', function() require('dap').step_out() end, desc = 'Step out' },
      { '<leader>db', function() require('dap').toggle_breakpoint() end, desc = 'Breakpoint' },
      { '<leader>du', function() require('dapui').toggle() end, desc = 'Debugger UI' },
      { '<leader>dx', function() require('dap').terminate() end, desc = 'Stop debug session' },
    },
  },
  {
    'nvim-neotest/neotest',
    dependencies = { 'nvim-neotest/neotest-python', 'nvim-treesitter/nvim-treesitter' },
    config = function()
      require('neotest').setup({ adapters = {
        require('neotest-python')({
          runner = 'pytest', python = require('workbench.python').interpreter,
          dap = { justMyCode = true },
        }),
      } })
    end,
    keys = {
      { '<leader>tn', function() require('neotest').run.run() end, desc = 'Test nearest' },
      { '<leader>tf', function() require('neotest').run.run(vim.fn.expand('%')) end, desc = 'Test file' },
      { '<leader>td', function() require('neotest').run.run({ strategy = 'dap' }) end, desc = 'Debug nearest test' },
      { '<leader>ts', function() require('neotest').summary.toggle() end, desc = 'Test summary' },
      { '<leader>to', function() require('neotest').output.open({ enter = true }) end, desc = 'Test output' },
    },
  },
}

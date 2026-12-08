return {
  {
    'olimorris/codecompanion.nvim',
    version = '^20.0.0',
    dependencies = { 'nvim-lua/plenary.nvim', 'nvim-treesitter/nvim-treesitter' },
    config = function()
      local file = vim.fn.expand('~/state/model')
      local model = vim.fn.filereadable(file) == 1 and vim.fn.readfile(file)[1] or 'qwen2.5-coder:7b'
      require('codecompanion').setup({
        adapters = {
          http = {
            ollama = function()
              local url = vim.env.OLLAMA_URL
              assert(url and url ~= '', 'No model server configured. Set OLLAMA_URL in .env and run task up; Ollama is managed separately.')
              return require('codecompanion.adapters').extend('ollama', {
                env = { url = url:gsub('/+$', '') },
                schema = {
                  model = { default = model },
                  num_ctx = { default = 4096 },
                  num_gpu = { default = 0 },
                  num_thread = { default = tonumber(vim.env.OLLAMA_NUM_THREADS) or 4 },
                },
              })
            end,
          },
        },
        interactions = {
          chat = { adapter = 'ollama' },
          inline = { adapter = 'ollama' },
        },
      })
    end,
    keys = {
      { '<leader>ac', '<cmd>CodeCompanionChat Toggle<cr>', mode = { 'n', 'v' }, desc = 'Local AI chat' },
      { '<leader>aa', '<cmd>CodeCompanionActions<cr>', mode = { 'n', 'v' }, desc = 'AI actions' },
      { '<leader>ai', ':CodeCompanion ', mode = { 'n', 'v' }, desc = 'AI inline prompt' },
    },
  },
}

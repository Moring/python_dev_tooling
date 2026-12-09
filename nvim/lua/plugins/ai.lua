local function enabled()
  return vim.fn.filereadable('/opt/workbench/ai-enabled') == 1
    and vim.fn.readfile('/opt/workbench/ai-enabled')[1] == 'true'
end

return {
  {
    'olimorris/codecompanion.nvim',
    enabled = enabled,
    version = '^20.0.0',
    dependencies = { 'nvim-lua/plenary.nvim', 'nvim-treesitter/nvim-treesitter' },
    config = function()
      local file = vim.fn.expand('~/state/model')
      local saved = vim.fn.filereadable(file) == 1 and vim.fn.readfile(file)[1] or nil
      local provider = vim.env.AI_PROVIDER or 'ollama'
      local model = vim.env.AI_MODEL
      if not model or model == '' then model = saved or 'qwen2.5-coder:7b' end
      require('codecompanion').setup({
        adapters = { http = {
          workbench = function()
            if provider == 'api' or provider == 'openai' then
              local url = vim.env.AI_BASE_URL
              assert(url and url ~= '', 'Set AI_BASE_URL and AI_MODEL before using the remote API.')
              assert(vim.env.AI_MODEL and vim.env.AI_MODEL ~= '', 'Set AI_MODEL for the remote API.')
              return require('codecompanion.adapters').extend('openai_compatible', {
                formatted_name = 'Workbench API',
                env = {
                  url = url:gsub('/+$', ''),
                  chat_url = '/chat/completions',
                  models_endpoint = '/models',
                  api_key = function()
                    local key_file = vim.env.AI_API_KEY_FILE
                    if key_file and key_file ~= '' then
                      assert(vim.fn.filereadable(key_file) == 1, 'AI_API_KEY_FILE is not readable.')
                      return vim.trim(table.concat(vim.fn.readfile(key_file), '\n'))
                    end
                    return vim.env.AI_API_KEY or ''
                  end,
                },
                schema = { model = { default = model, choices = { model } } },
              })
            end
            assert(provider == 'ollama', 'AI_PROVIDER must be ollama or api.')
            local url = vim.env.OLLAMA_URL
            assert(url and url ~= '', 'Set OLLAMA_URL for the independently managed Ollama server.')
            return require('codecompanion.adapters').extend('ollama', {
              env = { url = url:gsub('/+$', '') },
              schema = {
                model = { default = model },
                num_ctx = { default = 4096 }, num_gpu = { default = 0 },
                num_thread = { default = tonumber(vim.env.OLLAMA_NUM_THREADS) or 4 },
              },
            })
          end,
        } },
        interactions = {
          chat = { adapter = 'workbench' }, inline = { adapter = 'workbench' },
        },
      })
    end,
    keys = {
      { '<leader>ac', '<cmd>CodeCompanionChat Toggle<cr>', mode = { 'n', 'v' }, desc = 'AI chat (opt-in)' },
      { '<leader>aa', '<cmd>CodeCompanionActions<cr>', mode = { 'n', 'v' }, desc = 'AI actions (opt-in)' },
      { '<leader>ai', ':CodeCompanion ', mode = { 'n', 'v' }, desc = 'AI inline prompt (opt-in)' },
    },
  },
}

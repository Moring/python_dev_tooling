-- Start after VimEnter so the probe does not hold up editor startup events.
if vim.v.vim_did_enter == 0 then
  vim.api.nvim_create_autocmd('VimEnter', {
    once = true,
    callback = function()
      vim.schedule(function() dofile('/opt/workbench/tests/neovim.lua') end)
    end,
  })
  return
end

local ok, err = pcall(function()
  vim.lsp.log.set_level('debug')
  assert(vim.g.colors_name == 'tokyonight-night', 'Tokyo Night theme is not active')
  for _, module in ipairs({ 'cmp', 'telescope', 'nvim-tree', 'gitsigns', 'conform', 'dap', 'dapui', 'neotest' }) do
    assert(pcall(require, module), 'Plugin unavailable: ' .. module)
  end
  local ai = vim.fn.readfile('/opt/workbench/ai-enabled')[1] == 'true'
  assert(pcall(require, 'codecompanion') == ai, 'AI plugin does not match the image opt-in')
  for _, language in ipairs({ 'python', 'lua', 'json', 'markdown' }) do
    assert(pcall(vim.treesitter.language.add, language), 'Parser unavailable: ' .. language)
  end
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory .. '/.venv/bin', 'p')
  vim.fn.writefile({ '[project]', 'name = "editor-test"', 'version = "0.1.0"' }, directory .. '/pyproject.toml')
  assert(vim.uv.fs_symlink('/opt/tools/bin/python', directory .. '/.venv/bin/python'))
  vim.fn.writefile({ 'value: int = 1', 'print(value)' }, directory .. '/sample.py')
  vim.cmd.edit(directory .. '/sample.py')
  local buffer = vim.api.nvim_get_current_buf()
  assert(require('workbench.python').interpreter() == directory .. '/.venv/bin/python', 'Project interpreter not selected')
  assert(vim.wait(30000, function()
    local pyright = vim.lsp.get_clients({ bufnr = buffer, name = 'pyright' })[1]
    local ruff = vim.lsp.get_clients({ bufnr = buffer, name = 'ruff' })[1]
    return pyright and pyright.initialized and ruff and ruff.initialized
  end, 100), 'Python language servers did not attach')
  local pyright = vim.lsp.get_clients({ bufnr = buffer, name = 'pyright' })[1]
  -- Initialization can finish before the server has processed didOpen.
  assert(vim.wait(30000, function()
    local response = pyright:request_sync('textDocument/hover', {
      textDocument = { uri = vim.uri_from_bufnr(buffer) },
      position = { line = 0, character = 1 },
    }, 1000, buffer)
    return response and response.result and response.result.contents ~= nil
  end, 100), 'Pyright did not load the open document')
  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'value: int = "wrong"', 'print(value)' })
  local diagnosed = vim.wait(30000, function()
    return #vim.diagnostic.get(buffer, { severity = vim.diagnostic.severity.ERROR }) > 0
  end, 100)
  if not diagnosed then
    local lines = vim.fn.readfile(vim.lsp.log.get_filename())
    for index = math.max(1, #lines - 35), #lines do
      print(lines[index]:sub(1, 6000))
    end
  end
  assert(diagnosed, 'Pyright did not report the type error')
  local dap = require('dap')
  assert(dap.adapters.python, 'Python debug adapter missing')
  assert(#dap.configurations.python > 0, 'Python debug configurations missing')
  for _, client in ipairs(vim.lsp.get_clients()) do client:stop(true) end
  vim.fn.delete(directory, 'rf')
end)
if not ok then
  vim.api.nvim_err_writeln(tostring(err))
  vim.cmd('cquit 1')
end
print('Neovim theme, plugins, parsers, project interpreter, Python diagnostics and debugger configuration passed')
vim.cmd('qa!')

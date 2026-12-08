local ok, err = pcall(function()
  assert(vim.g.colors_name == 'tokyonight-night', 'Tokyo Night theme is not active')
  for _, module in ipairs({ 'cmp', 'telescope', 'nvim-tree', 'gitsigns', 'conform', 'dap', 'dapui', 'neotest', 'codecompanion' }) do
    assert(pcall(require, module), 'Plugin unavailable: ' .. module)
  end
  for _, language in ipairs({ 'python', 'lua', 'json', 'markdown' }) do
    assert(pcall(vim.treesitter.language.add, language), 'Parser unavailable: ' .. language)
  end
  local directory = vim.fn.tempname()
  vim.fn.mkdir(directory .. '/.venv/bin', 'p')
  vim.fn.writefile({ '[project]', 'name = "editor-test"', 'version = "0.1.0"' }, directory .. '/pyproject.toml')
  assert(vim.uv.fs_symlink('/opt/tools/bin/python', directory .. '/.venv/bin/python'))
  vim.fn.writefile({ 'value: int = "wrong"', 'print(value)' }, directory .. '/sample.py')
  vim.cmd.edit(directory .. '/sample.py')
  assert(require('workbench.python').interpreter() == directory .. '/.venv/bin/python', 'Project interpreter not selected')
  assert(vim.wait(30000, function()
    return #vim.lsp.get_clients({ bufnr = 0, name = 'pyright' }) > 0
      and #vim.lsp.get_clients({ bufnr = 0, name = 'ruff' }) > 0
  end, 100), 'Python language servers did not attach')
  assert(vim.wait(30000, function()
    return #vim.diagnostic.get(0, { severity = vim.diagnostic.severity.ERROR }) > 0
  end, 100), 'Pyright did not report the type error')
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

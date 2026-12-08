local M = {}

function M.interpreter(bufnr)
  local root = vim.fs.root(bufnr or 0, { 'pyproject.toml', 'uv.lock', '.git' }) or vim.fn.getcwd()
  local python = root .. '/.venv/bin/python'
  if vim.fn.executable(python) == 1 then
    return python
  end
  return '/opt/tools/bin/python'
end

return M

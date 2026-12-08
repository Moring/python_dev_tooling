local languages = { 'python', 'lua', 'vim', 'vimdoc', 'query', 'bash', 'json', 'yaml', 'toml', 'html', 'css', 'javascript', 'typescript', 'markdown', 'markdown_inline', 'diff' }
require('nvim-treesitter').install(languages):wait(300000)
for _, language in ipairs(languages) do
  assert(pcall(vim.treesitter.language.add, language), 'Missing parser: ' .. language)
end
vim.cmd('qa!')

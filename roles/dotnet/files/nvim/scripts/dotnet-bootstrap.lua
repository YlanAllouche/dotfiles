local ok, err = pcall(function()
  require("lazy").load({ plugins = { "nvim-treesitter", "easy-dotnet.nvim", "neo-tree.nvim" } })
  require("nvim-treesitter").install({ "c_sharp", "fsharp", "sql", "json", "xml" }):wait(300000)
  for _, lang in ipairs({ "c_sharp", "fsharp", "sql", "json", "xml" }) do
    assert(pcall(vim.treesitter.language.add, lang), "Missing Treesitter parser: " .. lang)
  end
  assert(vim.list_contains(require("neo-tree").ensure_config().sources, "dotnet-tree"), "Missing dotnet-tree source")
end)
if not ok then
  vim.api.nvim_err_writeln(tostring(err))
  vim.cmd("cquit 1")
end

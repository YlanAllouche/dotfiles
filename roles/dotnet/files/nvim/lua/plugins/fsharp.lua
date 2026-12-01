if vim.fn.executable("dotnet") == 0 or vim.fn.executable("fsautocomplete") == 0 then
  return {}
end

return {
  {
    "neovim/nvim-lspconfig",
    init = function()
      vim.g.filetype_fs = "fsharp"
      local group = vim.api.nvim_create_augroup("fsharp_setup", { clear = true })
      vim.lsp.commands["fsharp.showReferences"] = function(command, context)
        local locations = command.arguments and command.arguments[3] or {}
        local client = vim.lsp.get_client_by_id(context.client_id)
        local encoding = client and client.offset_encoding or "utf-16"
        if #locations == 1 then
          vim.lsp.util.show_document(locations[1], encoding, { focus = true })
        elseif #locations > 1 then
          vim.fn.setqflist({}, " ", {
            title = "References",
            items = vim.lsp.util.locations_to_items(locations, encoding),
          })
          vim.cmd("botright copen")
        end
      end

      local function enable_server()
        vim.lsp.config("fsautocomplete", {
          capabilities = require("cmp_nvim_lsp").default_capabilities(),
        })
        vim.lsp.enable("fsautocomplete")
      end
      local plugin = require("lazy.core.config").plugins["nvim-lspconfig"]
      if plugin and plugin._.loaded then
        enable_server()
      else
        vim.api.nvim_create_autocmd("User", {
          group = group,
          pattern = "LazyLoad",
          callback = function(event)
            if event.data == "nvim-lspconfig" then enable_server(); return true end
          end,
        })
      end
      vim.api.nvim_create_autocmd("LspAttach", {
        group = group,
        callback = function(event)
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          if not client or client.name ~= "fsautocomplete" then return end
          local buffer = event.buf
          vim.lsp.inlay_hint.enable(true, { bufnr = buffer })
          vim.keymap.set("n", "<localleader>h", function()
            local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = buffer })
            vim.lsp.inlay_hint.enable(not enabled, { bufnr = buffer })
          end, { buffer = buffer, desc = "Toggle inlay type hints" })
        end,
      })
      vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = "fsharp",
        callback = function(event)
          vim.schedule(function()
            local loaded, dap = pcall(require, "dap")
            if loaded and dap.configurations.cs then
              dap.configurations.fsharp = dap.configurations.cs
            end
          end)
        end,
      })
    end,
  },
}

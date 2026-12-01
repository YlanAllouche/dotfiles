if vim.fn.executable("dotnet") == 0 then return {} end

local lens_clients = { easy_dotnet = "cs", fsautocomplete = "fsharp" }

local function setup_eol_codelens()
  local namespace = vim.api.nvim_create_namespace("csharp_eol_codelens")
  local lenses = {}

  local function set_highlight()
    local function hl(name) return vim.api.nvim_get_hl(0, { name = name, link = false }) end
    local foreground = hl("Special").fg or 0xc4c3fe
    local background = hl("Normal").bg or hl("Pmenu").bg or 0x1a1a1a
    local function blend(fg, bg, alpha)
      local function channel(color, shift) return math.floor(bit.band(bit.rshift(color, shift), 0xff)) end
      local result = 0
      for _, shift in ipairs({ 16, 8, 0 }) do
        result = result + bit.lshift(math.floor(
          channel(fg, shift) * alpha + channel(bg, shift) * (1 - alpha) + 0.5
        ), shift)
      end
      return result
    end
    vim.api.nvim_set_hl(0, "CsharpCodeLens", {
      fg = foreground, bg = blend(foreground, background, 0.18), italic = true, default = true,
    })
  end
  set_highlight()
  vim.api.nvim_create_autocmd("ColorScheme", { callback = set_highlight })

  local function render(buffer)
    if not vim.api.nvim_buf_is_valid(buffer) then return end
    vim.api.nvim_buf_clear_namespace(buffer, namespace, 0, -1)
    for line, entries in pairs(lenses[buffer] or {}) do
      local titles = {}
      for _, lens in ipairs(entries) do
        if lens.command and lens.command.title ~= "" then
          table.insert(titles, lens.command.title)
        end
      end
      if #titles > 0 and line < vim.api.nvim_buf_line_count(buffer) then
        vim.api.nvim_buf_set_extmark(buffer, namespace, line, 0, {
          -- The reference icon is font-dependent; use a readable text substitute.
          virt_text = { { "  " }, { " [ref] " .. table.concat(titles, " | ") .. " ", "CsharpCodeLens" } },
          virt_text_pos = "eol", hl_mode = "combine",
        })
      end
    end
  end

  local function refresh(client, buffer)
    local tick = vim.b[buffer].changedtick
    local params = { textDocument = vim.lsp.util.make_text_document_params(buffer) }
    client:request("textDocument/codeLens", params, function(err, result)
      if err or not vim.api.nvim_buf_is_valid(buffer) or vim.b[buffer].changedtick ~= tick then return end
      local by_line = {}
      for _, lens in ipairs(result or {}) do
        local line = lens.range.start.line
        by_line[line] = by_line[line] or {}
        table.insert(by_line[line], lens)
        if not lens.command then
          client:request("codeLens/resolve", lens, function(resolve_err, resolved)
            if resolve_err or not resolved or not vim.api.nvim_buf_is_valid(buffer) or vim.b[buffer].changedtick ~= tick then return end
            for index, item in ipairs(by_line[line]) do
              if item == lens then by_line[line][index] = resolved end
            end
            render(buffer)
          end, buffer)
        end
      end
      lenses[buffer] = by_line
      render(buffer)
    end, buffer)
  end

  local refreshers = {}
  local previous_refresh = vim.lsp.handlers["workspace/codeLens/refresh"]
  vim.lsp.handlers["workspace/codeLens/refresh"] = function(err, result, context)
    local client = vim.lsp.get_client_by_id(context.client_id)
    if client and lens_clients[client.name] then
      for _, request_refresh in pairs(refreshers) do request_refresh() end
      return vim.NIL
    end
    if previous_refresh then return previous_refresh(err, result, context) end
    return vim.NIL
  end
  vim.api.nvim_create_autocmd("LspAttach", {
    callback = function(event)
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      if not client or lens_clients[client.name] ~= vim.bo[event.buf].filetype then return end
      local buffer = event.buf
      local timer = assert(vim.uv.new_timer())
      local function request_refresh()
        timer:stop()
        timer:start(300, 0, vim.schedule_wrap(function()
          if vim.api.nvim_buf_is_valid(buffer) and not client:is_stopped() then
            refresh(client, buffer)
          end
        end))
      end
      local group = vim.api.nvim_create_augroup("csharp_eol_codelens_" .. buffer, { clear = true })
      vim.api.nvim_create_autocmd({ "BufEnter", "InsertLeave", "TextChanged", "BufWritePost", "CursorHold" }, {
        group = group, buffer = buffer, callback = request_refresh,
      })
      vim.api.nvim_create_autocmd({ "BufWipeout", "LspDetach" }, {
        group = group, buffer = buffer,
        callback = function(event)
          if event.event == "LspDetach" and event.data.client_id ~= client.id then return end
          lenses[buffer] = nil
          refreshers[buffer] = nil
          timer:stop()
          if not timer:is_closing() then timer:close() end
          vim.api.nvim_del_augroup_by_id(group)
        end,
      })
      vim.keymap.set("n", "<localleader>l", function()
        local line = vim.api.nvim_win_get_cursor(0)[1] - 1
        for _, lens in ipairs((lenses[buffer] or {})[line] or {}) do
          if lens.command and (lens.command.command or "") ~= "" then
            client:exec_cmd(lens.command, { bufnr = buffer })
            return
          end
        end
      end, { buffer = buffer, desc = "Run code lens on this line" })
      refreshers[buffer] = request_refresh
      request_refresh()
    end,
  })
end

return {
  {
    "GustavEikaas/easy-dotnet.nvim",
    commit = "b44a8672706c14298876330bc405271220af6aa0",
    dependencies = { "nvim-lua/plenary.nvim", "nvim-telescope/telescope.nvim", "mfussenegger/nvim-dap" },
    ft = { "cs", "razor", "xml", "fsharp" },
    cmd = "Dotnet",
    opts = function()
      return {
        picker = "telescope",
        lsp = {
          auto_refresh_codelens = false,
          config = { capabilities = require("cmp_nvim_lsp").default_capabilities() },
        },
        test_runner = {
          mappings = {
            run_test_from_buffer = { lhs = "<localleader>r", desc = "run test from buffer" },
            run_all_tests_from_buffer = { lhs = "<localleader>t", desc = "run all tests in file" },
            debug_test_from_buffer = { lhs = "<localleader>d", desc = "debug test from buffer" },
            peek_stack_trace_from_buffer = { lhs = "<localleader>p", desc = "peek stack trace" },
          },
        },
        outdated = {
          mappings = {
            upgrade = { lhs = "<localleader>u", desc = "upgrade package under cursor" },
            upgrade_all = { lhs = "<localleader>U", desc = "upgrade all outdated packages" },
          },
        },
      }
    end,
    config = function(_, opts)
      setup_eol_codelens()
      require("easy-dotnet").setup(opts)
    end,
  },
  {
    "nvim-neo-tree/neo-tree.nvim",
    lazy = false,
    dependencies = { { "alessandropietrobelli/dotnet-tree.nvim", commit = "b9fbc95f1be95764cf7961702f35eb3bd051cbb8" } },
    opts = { sources = { "filesystem", "buffers", "git_status", "dotnet-tree" } },
    init = function()
      vim.keymap.set("n", "<A-N>", "<cmd>Neotree dotnet-tree left toggle reveal<cr>", {
        desc = "Dotnet solution explorer",
      })
    end,
  },
}

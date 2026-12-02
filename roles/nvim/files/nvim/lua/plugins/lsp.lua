-- Honor an explicit profile selection even when Go or gopls is already installed.
-- Standalone copies of this config can use an existing Go installation.
local has_go_support = vim.fn.executable("go") == 1
local managed_features_ok, managed_features = pcall(require, "dotfiles_features")
if managed_features_ok and managed_features.golang ~= nil then
	has_go_support = managed_features.golang == true
end

local function feature(name, fallback)
	if managed_features_ok and managed_features[name] ~= nil then
		return managed_features[name] == true
	end
	return fallback
end

return {
	{
		"williamboman/mason.nvim",
		dependencies = {
			"williamboman/mason-lspconfig.nvim",
			"WhoIsSethDaniel/mason-tool-installer.nvim",
		},
		config = function()
			-- import mason
			local mason = require("mason")

			-- import mason-lspconfig
			local mason_lspconfig = require("mason-lspconfig")

			local mason_tool_installer = require("mason-tool-installer")
			local has_java_support = vim.uv.fs_stat(vim.fn.stdpath("config") .. "/ftplugin/java.lua") ~= nil
			local ensure_installed = {
				"ts_ls",
				"ansiblels",
				"cucumber_language_server",
				-- "html",
				-- "cssls",
				"tailwindcss",
				-- "svelte",
				-- "lua_ls",
				-- "graphql",
				-- "emmet_ls",
				-- "prismals",
				-- "r_language_server",
				-- "fsautocomplete",
				-- "csharp_ls",
				"pyright",
				"ruff",
			}
			local ensure_tools = {
				"prettier", -- prettier formatter
				"stylua", -- lua formatter
				"ruff", -- python formatter/linter/LSP server
				-- "black", -- fallback formatter for Black-only Python repos
				"eslint_d", -- js linter
			}

			if has_go_support then
				table.insert(ensure_installed, "gopls")
			end
			if feature("rust", true) then
				table.insert(ensure_installed, "rust_analyzer")
			end
			local excluded_servers = { "jdtls" }
			for server, enabled in pairs({
				gopls = has_go_support,
				rust_analyzer = feature("rust", true),
				r_language_server = feature("r_lang", true),
				terraformls = feature("terraform", true),
			}) do
				if not enabled then table.insert(excluded_servers, server) end
			end

			if has_java_support then
				table.insert(ensure_installed, "jdtls")
				table.insert(ensure_tools, "google-java-format")
			end

			-- enable mason and configure icons
			mason.setup({
				ui = {
					icons = {
						package_installed = "✓",
						package_pending = "➜",
						package_uninstalled = "✗",
					},
				},
			})

			mason_lspconfig.setup({
				-- list of servers for mason to install
				ensure_installed = ensure_installed,
				-- Only install the explicit list; optional configs must not add tools.
				automatic_installation = false,
				-- jdtls is started by the Java ftplugin; letting mason-lspconfig also
				-- enable it would attach a second, differently configured client.
				automatic_enable = { exclude = excluded_servers },
			})

			mason_tool_installer.setup({
				ensure_installed = ensure_tools,
			})
		end,
	},
	-- {
	--   "williamboman/mason-lspconfig.nvim",
	--   lazy = false,
	--   opts = {
	--     auto_install = true,
	--   },
	-- },
	{
		"neovim/nvim-lspconfig",
		lazy = false,
		config = function()
			local diagnostics_enabled = true
			local cucumber_project_config_directory = ".editor"
			local cucumber_project_config_name = "cucumber-lsp.json"
			local cucumber_project_config_path =
				vim.fs.joinpath(cucumber_project_config_directory, cucumber_project_config_name)
			local cucumber_root_markers = {
				".git",
				"package.json",
				"pyproject.toml",
				"go.mod",
				"pom.xml",
				"Gemfile",
			}
			vim.g.lsp_semantic_tokens_enabled = false

			local function apply_semantic_tokens(bufnr, enabled)
				-- `vim.lsp.semantic_tokens.start/stop` are deprecated since 0.12 and
				-- removed in 0.13; the capability API replaces both.
				vim.lsp.semantic_tokens.enable(enabled, { bufnr = bufnr })
			end

			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("LspSemanticTokensToggle", { clear = true }),
				callback = function(args)
					apply_semantic_tokens(args.buf, vim.g.lsp_semantic_tokens_enabled)

					local client = args.data and vim.lsp.get_client_by_id(args.data.client_id) or nil
					if client and client.name == "ruff" then
						client.server_capabilities.hoverProvider = false
					end
				end,
			})

			if vim.fn.exists(":LspSemanticTokensToggle") == 2 then
				vim.api.nvim_del_user_command("LspSemanticTokensToggle")
			end

			vim.api.nvim_create_user_command("LspSemanticTokensToggle", function()
				vim.g.lsp_semantic_tokens_enabled = not vim.g.lsp_semantic_tokens_enabled
				local enabled = vim.g.lsp_semantic_tokens_enabled

				for _, buf in ipairs(vim.api.nvim_list_bufs()) do
					if vim.api.nvim_buf_is_loaded(buf) then
						apply_semantic_tokens(buf, enabled)
					end
				end

				vim.notify("LSP semantic tokens: " .. (enabled and "ON" or "OFF"), vim.log.levels.INFO)
			end, {})
			--			local function toggle_diagnostics()
			--				diagnostics_enabled = not diagnostics_enabled
			--				if diagnostics_enabled then
			--					vim.diagnostic.enable()
			--					vim.notify("Diagnostics enabled", vim.log.levels.INFO)
			--				else
			--					vim.diagnostic.disable()
			--					vim.notify("Diagnostics disabled", vim.log.levels.INFO)
			--				end
			--			end

			local function toggle_diagnostics()
				diagnostics_enabled = not diagnostics_enabled
				if diagnostics_enabled then
					vim.diagnostic.config({ virtual_text = true })
					vim.notify("Diagnostic virtual text enabled", vim.log.levels.INFO)
				else
					vim.diagnostic.config({ virtual_text = false })
					vim.notify("Diagnostic virtual text disabled", vim.log.levels.INFO)
				end
			end

			vim.diagnostic.config({
				underline = true,
				virtual_text = {
					right_align = true,
					padding = 0,
					prefix = "●", -- You can use '■', '▎', 'x', etc.
					spacing = 20,
					source = "if_many",
					severity = {
						min = vim.diagnostic.severity.HINT,
					},
				},

				float = false,
				signs = true,
				update_in_insert = false,
				severity_sort = true,
			})

			vim.keymap.set("n", "<A-d>d", toggle_diagnostics, { desc = "Toggle diagnostics" })
			vim.keymap.set("i", "<A-d>d", function()
				toggle_diagnostics()
				-- Return to insert mode since the toggle function might exit it
				vim.cmd("startinsert")
			end, { desc = "Toggle diagnostics" })

			vim.api.nvim_create_autocmd("ColorScheme", {
				callback = function()
					vim.cmd([[
      highlight DiagnosticVirtualTextError guibg=#3f0010 guifg=#ff8888
      highlight DiagnosticVirtualTextWarn guibg=#3f3000 guifg=#ffcc88
      highlight DiagnosticVirtualTextInfo guibg=#003f3f guifg=#88ccff
      highlight DiagnosticVirtualTextHint guibg=#2a2a3f guifg=#88aaff
    ]])
				end,
			})

			-- Apply the highlights immediately
			vim.cmd([[
  highlight DiagnosticVirtualTextError guibg=#3f0010 guifg=#ff8888
  highlight DiagnosticVirtualTextWarn guibg=#3f3000 guifg=#ffcc88
  highlight DiagnosticVirtualTextInfo guibg=#003f3f guifg=#88ccff
  highlight DiagnosticVirtualTextHint guibg=#2a2a3f guifg=#88aaff
]])
			local capabilities = require("cmp_nvim_lsp").default_capabilities()

			local function cucumber_manifest_error(config_path, message)
				vim.notify(
					string.format("Invalid Cucumber LSP manifest at %s: %s", config_path, message),
					vim.log.levels.ERROR
				)
			end

			local function validate_cucumber_string_list(value, key)
				if not vim.islist(value) then
					return false, key .. " must be an array of strings"
				end

				for index, item in ipairs(value) do
					if type(item) ~= "string" then
						return false, string.format("%s[%d] must be a string", key, index)
					end
				end

				return true
			end

			local function validate_cucumber_parameter_types(value)
				if not vim.islist(value) then
					return false, "parameterTypes must be an array"
				end

				for index, item in ipairs(value) do
					if type(item) ~= "table" or vim.islist(item) then
						return false, string.format("parameterTypes[%d] must be an object", index)
					end

					for key in pairs(item) do
						if key ~= "name" and key ~= "regexp" then
							return false,
								string.format("parameterTypes[%d].%s is not a supported key", index, key)
						end
					end

					if type(item.name) ~= "string" or item.name == "" then
						return false, string.format("parameterTypes[%d].name must be a non-empty string", index)
					end

					if type(item.regexp) ~= "string" or item.regexp == "" then
						return false, string.format("parameterTypes[%d].regexp must be a non-empty string", index)
					end
				end

				return true
			end

			local function validate_cucumber_project_settings(settings, config_path)
				if type(settings) ~= "table" or vim.islist(settings) then
					cucumber_manifest_error(config_path, "manifest must be a JSON object")
					return nil
				end

				for key, value in pairs(settings) do
					if key == "features" or key == "glue" then
						local ok, reason = validate_cucumber_string_list(value, key)
						if not ok then
							cucumber_manifest_error(config_path, reason)
							return nil
						end
					elseif key == "parameterTypes" then
						local ok, reason = validate_cucumber_parameter_types(value)
						if not ok then
							cucumber_manifest_error(config_path, reason)
							return nil
						end
					elseif key == "snippetTemplates" then
						if type(value) ~= "table" then
							cucumber_manifest_error(config_path, "snippetTemplates must be an object")
							return nil
						end
					else
						cucumber_manifest_error(config_path, string.format("%s is not a supported key", key))
						return nil
					end
				end

				return settings
			end

			local function load_cucumber_project_settings(root_dir)
				if type(root_dir) ~= "string" or root_dir == "" then
					return nil
				end

				local config_path = vim.fs.joinpath(root_dir, cucumber_project_config_path)
				if not vim.uv.fs_stat(config_path) then
					return nil
				end

				local ok_read, lines = pcall(vim.fn.readfile, config_path)
				if not ok_read then
					cucumber_manifest_error(config_path, "failed to read manifest")
					return nil
				end

				local ok_decode, decoded = pcall(vim.json.decode, table.concat(lines, "\n"))
				if not ok_decode then
					cucumber_manifest_error(config_path, decoded)
					return nil
				end

				return validate_cucumber_project_settings(decoded, config_path)
			end

			local function cucumber_root_dir(bufnr, on_dir)
				local start = vim.api.nvim_buf_get_name(bufnr)
				if start == "" or vim.bo[bufnr].buftype ~= "" then
					start = vim.uv.cwd()
				end

				local manifest = vim.fs.find(function(name, path)
					return name == cucumber_project_config_name
						and vim.fs.basename(vim.fs.dirname(path)) == cucumber_project_config_directory
				end, { upward = true, path = start, type = "file", limit = 1 })[1]

				if manifest then
					on_dir(vim.fs.dirname(vim.fs.dirname(manifest)))
					return
				end

				on_dir(vim.fs.root(start, cucumber_root_markers))
			end

			vim.lsp.config.ts_ls = {
				capabilities = capabilities,
				-- require("lsp_signature").on_attach(signature_config, bufnr),
			}
			vim.lsp.enable("ts_ls")

			vim.lsp.config.html = {
				capabilities = capabilities,
			}
			vim.lsp.enable("html")

			vim.lsp.config.lua_ls = {
				capabilities = capabilities,
			}
			vim.lsp.enable("lua_ls")

			vim.lsp.config.ansiblels = {
				capabilities = capabilities,
			}
			vim.lsp.enable("ansiblels")

			vim.lsp.config.cucumber_language_server = {
				capabilities = capabilities,
				cmd = { "cucumber-language-server", "--stdio" },
				root_markers = cucumber_root_markers,
				root_dir = cucumber_root_dir,
				settings = {},
				before_init = function(_, config)
					local project_settings = load_cucumber_project_settings(config.root_dir)
					config.settings = vim.deepcopy(config.settings or {})
					config.settings.cucumber = project_settings
				end,
			}
			vim.lsp.enable("cucumber_language_server")

			vim.lsp.config.r_language_server = {
				capabilities = capabilities,
				-- 				require("lsp_signature").on_attach(signature_config, bufnr),
				cmd = {
					"R",
					"--slave",
					"-e",
					[[
      .libPaths(c(Sys.getenv("R_LIBS_USER"), .libPaths()))
			langserver <- languageserver:::LanguageServer$new("localhost", NULL);
			langserver$run()
		]],
				},
			}

			vim.lsp.config.terraformls = {
				capabilities = capabilities,
			}
			vim.lsp.enable("terraformls", feature("terraform", true))

			vim.lsp.enable("r_language_server", feature("r_lang", true))

			vim.lsp.config.bashls = {
				capabilities = capabilities,
			}
			vim.lsp.enable("bashls")

			vim.lsp.config.pyright = {
				capabilities = capabilities,
				flags = {
					debounce_text_changes = 150,
				},
				settings = {
					python = {
						analysis = {
							autoSearchPaths = true,
							diagnosticMode = "openFilesOnly",
							useLibraryCodeForTypes = true,
						},
					},
				},
			}
			vim.lsp.enable("pyright")

			vim.lsp.config.ruff = {
				capabilities = capabilities,
			}
			vim.lsp.enable("ruff")

			vim.lsp.config.svelte = {
				capabilities = capabilities,
			}
			vim.lsp.enable("svelte")

			vim.lsp.config.gopls = {
				capabilities = capabilities,
			}
			vim.lsp.enable("gopls", has_go_support)

			vim.lsp.config.rust_analyzer = {
				capabilities = capabilities,
				settings = {
					["rust-analyzer"] = {
						diagnostics = {
							enable = true,
						},
					},
				},
			}
			vim.lsp.enable("rust_analyzer", feature("rust", true))

			vim.lsp.config.tailwindcss = {
				capabilities = capabilities,
				filetypes = { "html", "css", "javascript", "jsx", "typescript", "tsx", "svelte", "python" },
				settings = {
					tailwindCSS = {
						includeLanguages = {
							python = "html",
						},
						experimental = {
							configFile = "styles.css",
							classRegex = {
								{ "class_\\s*=\\s*['\"]([^'\"]*)['\"]" },
								{ "_class\\s*=\\s*['\"]([^'\"]*)['\"]" },
							},
						},
					},
				},
			}
			vim.lsp.enable("tailwindcss")

			--.libPaths(new = "~/.local/share/nvim/lsp_servers/r_language_server");

			-- keymap.set(
			-- 	"n",
			-- 	"<leader>ff",
			-- 	"<cmd>Telescope lsp_implementations<cr>",
			-- 	{ desc = "Fuzzy find files in cwd" }
			-- )
			-- keymap.set(
			-- 	"n",
			-- 	"<leader>ff",
			-- 	"<cmd>Telescope lsp_document_symbols<cr>",
			-- 	{ desc = "Fuzzy find files in cwd" }
			-- )
			-- keymap.set(
			-- 	"n",
			-- 	"<leader>ff",
			-- 	"<cmd>Telescope lsp_workspaces_symbols<cr>",
			-- 	{ desc = "Fuzzy find files in cwd" }
			-- )
			vim.keymap.set("n", "<leader>q", vim.lsp.buf.hover, {})
			vim.keymap.set("n", "<A>e", vim.diagnostic.open_float, { desc = "Open floating diagnostic message" })
			-- FIX: Workspace diagnostics currently behave differently on macOS than on Linux.
			vim.keymap.set("n", "<leader>E", "<cmd>Telescope diagnostics<CR>", { desc = "List diagnostics" })
			vim.keymap.set("n", "<leader>e", "<cmd>Telescope diagnostics bufnr=0<CR>", { desc = "Buffer diagnostics" })
			-- as well as easily fix it with exception if needed
			-- code actions in telescope
			-- vim.diagnostic.goto_next()
			vim.keymap.set("n", "<leader>w", vim.lsp.buf.signature_help, {})
			vim.keymap.set("n", "<leader>d", vim.lsp.buf.definition, {})
			vim.keymap.set("n", "<leader>j", vim.lsp.buf.type_definition, {})
			vim.keymap.set("n", "<leader>g", vim.diagnostic.setqflist, {})
			vim.keymap.set("n", "<leader>r", "<cmd>Telescope lsp_references<cr>", {})
			vim.keymap.set("n", "<leader>i", "<cmd>Telescope lsp_implementations<cr>", {})
			vim.keymap.set("n", "<leader>f", "<cmd>Telescope lsp_document_symbols<cr>", {})
			vim.keymap.set("n", "<leader>p", "<cmd>Telescope lsp_workspace_symbols<cr>", {})
			vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, {})
			vim.keymap.set("n", "<leader>cr", vim.lsp.buf.rename, {})
			vim.keymap.set("n", "<leader>ut", "<cmd>LspSemanticTokensToggle<CR>", { desc = "Toggle LSP semantic tokens" })
			-- vim.keymap.set("n", "<leader>r", vim.lsp.buf.references, {})
		end,
	},
}

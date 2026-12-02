-- Run from the repo root: nvim --headless -u NONE -l tests/nvim-go.lua
-- Exercise configuration callbacks without loading plugins or downloading tools.
local original_executable = vim.fn.executable
local original_enable = vim.lsp.enable
local original_notify = vim.notify
local original_cmp = package.loaded.cmp_nvim_lsp
package.loaded.cmp_nvim_lsp = { default_capabilities = function() return {} end }
vim.notify = function() end

local function contains(items, wanted)
	return vim.tbl_contains(items, wanted)
end

local function check(selection, go_installed, expected, optional)
	package.loaded.dotfiles_features = nil
	package.preload.dotfiles_features = function()
		return vim.tbl_extend("force", selection == nil and {} or { golang = selection }, optional or {})
	end
	vim.fn.executable = function(name)
		if name == "go" then return go_installed and 1 or 0 end
		return original_executable(name)
	end
	local mason_options
	local activations = {}
	package.loaded.mason = { setup = function() end }
	package.loaded["mason-lspconfig"] = { setup = function(options) mason_options = options end }
	package.loaded["mason-tool-installer"] = { setup = function() end }
	vim.lsp.enable = function(name, enabled)
		activations[name] = enabled ~= false
	end
	local plugins = dofile("roles/nvim/files/nvim/lua/plugins/lsp.lua")
	plugins[1].config()
	plugins[2].config()
	assert(contains(mason_options.ensure_installed, "gopls") == expected, "wrong gopls installation selection")
	assert(contains(mason_options.automatic_enable.exclude, "gopls") == not expected, "wrong installed gopls activation")
	assert(mason_options.automatic_installation == false, "implicit installation must be disabled")
	assert(activations.gopls == expected, "wrong explicit gopls activation")
	if optional then
		for _, server in ipairs({ "rust_analyzer", "r_language_server", "terraformls" }) do
			assert(activations[server] == false, server .. " must not activate")
			assert(contains(mason_options.automatic_enable.exclude, server), server .. " must not auto-activate")
			assert(not contains(mason_options.ensure_installed, server), server .. " must not install")
		end
		assert(dofile("roles/nvim/files/nvim/lua/plugins/image.lua").enabled == false, "image plugin must be disabled")
	end
end

-- Explicit false wins even if Go and Mason's gopls were previously installed.
check(false, true, false)
check(false, false, false)
check(true, true, true)
check(true, false, true)
-- Unmanaged copies retain support for an existing Go installation.
check(nil, true, true)
check(nil, false, false)
check(false, true, false, { rust = false, r_lang = false, terraform = false, images = false })

vim.fn.executable = original_executable
vim.lsp.enable = original_enable
vim.notify = original_notify
package.loaded.cmp_nvim_lsp = original_cmp
print("Neovim optional language feature checks passed (7 cases)")

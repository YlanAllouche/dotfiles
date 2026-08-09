local M = {}

local function get_hl(name)
	local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false, create = false })
	if not ok or vim.deep_equal(hl, vim.empty_dict()) then
		return {}
	end

	return hl
end

function M.get_hl(name)
	return get_hl(name)
end

function M.inherit(name, extra)
	return vim.tbl_extend("force", get_hl(name), extra or {})
end

function M.get_lushwal_palette()
	if vim.g.colors_name ~= "lushwal" then
		return nil
	end

	local has_lushwal, lushwal = pcall(require, "lushwal")
	local has_convert, convert = pcall(require, "lush.vivid.hsl.convert")
	if not has_lushwal or not has_convert then
		return nil
	end

	local colors = lushwal.colors
	if not colors then
		return nil
	end

	local function to_hex(color)
		return color and convert.hsl_to_hex(color) or nil
	end

	return {
		headings = {
			to_hex(colors.blue),
			to_hex(colors.purple),
			to_hex(colors.green),
			to_hex(colors.orange),
			to_hex(colors.cyan),
			to_hex(colors.pink),
		},
		muted = to_hex(colors.br_grey or colors.grey),
		title = to_hex(colors.blue),
	}
end

return M

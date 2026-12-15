local M = {
	enabled = true,
	groups = {
		"Normal",
		"NormalNC",
		"NormalFloat",
		"FloatBorder",
		"SignColumn",
		"LineNr",
		"CursorLineNr",
		"FoldColumn",
		"EndOfBuffer",
		"MsgArea",
		"WinSeparator",
	},
	prefixes = {
		"GitSigns",
		"DiagnosticSign",
		"MiniPick",
	},
}

local function clear_bg(group)
	local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
	hl.bg = nil
	hl.ctermbg = nil
	vim.api.nvim_set_hl(0, group, hl)
end

function M.apply(reload)
	if reload then M.reload = reload end
	if not M.enabled then return end
	for _, group in ipairs(M.groups) do
		clear_bg(group)
	end
	for name in pairs(vim.api.nvim_get_hl(0, {})) do
		for _, prefix in ipairs(M.prefixes) do
			if vim.startswith(name, prefix) then
				clear_bg(name)
			end
		end
	end
end

vim.api.nvim_create_user_command("TransparentToggle", function()
	M.enabled = not M.enabled
	if M.enabled then
		M.apply()
	else
		M.reload()
	end
end, { desc = "Toggle transparent background" })

return M

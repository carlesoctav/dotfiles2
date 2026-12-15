local KEYS = { "co", "ct", "cb", "c0", "[x", "]x" }
local NS = vim.api.nvim_create_namespace("native_git_conflict")

local function detect_conflicts(lines)
	local conflicts = {}
	local c
	for i, line in ipairs(lines) do
		if line:match("^<<<<<<<") then
			c = { start = i }
		elseif c and line:match("^|||||||") then
			c.base = i
		elseif c and line:match("^=======") then
			c.mid = i
		elseif c and c.mid and line:match("^>>>>>>>") then
			c.finish = i
			conflicts[#conflicts + 1] = c
			c = nil
		end
	end
	return conflicts
end

local function highlight_range(buf, start_row, end_row, hl)
	for row = start_row, end_row do
		vim.api.nvim_buf_set_extmark(buf, NS, row - 1, 0, {
			line_hl_group = hl,
			priority = 10,
		})
	end
end

local function render(buf, conflicts)
	vim.api.nvim_buf_clear_namespace(buf, NS, 0, -1)
	for _, c in ipairs(conflicts) do
		local ours_end = (c.base or c.mid) - 1
		highlight_range(buf, c.start, c.start, "DiffText")
		highlight_range(buf, c.start + 1, ours_end, "DiffAdd")
		if c.base then
			highlight_range(buf, c.base, c.mid - 1, "DiffDelete")
		end
		highlight_range(buf, c.mid, c.mid, "DiffText")
		highlight_range(buf, c.mid + 1, c.finish - 1, "DiffChange")
		highlight_range(buf, c.finish, c.finish, "DiffText")
	end
end

local function detach(buf)
	vim.api.nvim_buf_clear_namespace(buf, NS, 0, -1)
	if not vim.b[buf].conflict_mapped then return end
	for _, lhs in ipairs(KEYS) do
		vim.keymap.del("n", lhs, { buffer = buf })
	end
	vim.b[buf].conflict_mapped = nil
end

local choose

local function sync(buf)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local conflicts = detect_conflicts(lines)
	if #conflicts == 0 then
		detach(buf)
		return
	end
	render(buf, conflicts)
	if vim.b[buf].conflict_mapped then return end
	vim.b[buf].conflict_mapped = true
	local map = function(lhs, rhs, desc)
		vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
	end
	map("co", function() choose("ours") end, "Conflict: choose ours")
	map("ct", function() choose("theirs") end, "Conflict: choose theirs")
	map("cb", function() choose("both") end, "Conflict: choose both")
	map("c0", function() choose("none") end, "Conflict: choose none")
	map("]x", function() vim.fn.search("^<<<<<<<", "w") end, "Conflict: next")
	map("[x", function() vim.fn.search("^<<<<<<<", "bw") end, "Conflict: prev")
end

choose = function(which)
	local buf = vim.api.nvim_get_current_buf()
	local row = vim.api.nvim_win_get_cursor(0)[1]
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local c
	for _, item in ipairs(detect_conflicts(lines)) do
		if row >= item.start and row <= item.finish then
			c = item
			break
		end
	end
	if not c then return end

	local ours = vim.list_slice(lines, c.start + 1, (c.base or c.mid) - 1)
	local theirs = vim.list_slice(lines, c.mid + 1, c.finish - 1)
	local replacement = ({
		ours = ours,
		theirs = theirs,
		both = vim.list_extend(vim.deepcopy(ours), theirs),
		none = {},
	})[which]

	vim.api.nvim_buf_set_lines(buf, c.start - 1, c.finish, false, replacement)
	sync(buf)
end

vim.api.nvim_create_autocmd({ "BufReadPost", "BufEnter", "TextChanged", "TextChangedI" }, {
	group = vim.api.nvim_create_augroup("NativeGitConflict", { clear = true }),
	callback = function(args)
		if vim.bo[args.buf].buftype == "" then sync(args.buf) end
	end,
})

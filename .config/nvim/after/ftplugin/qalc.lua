local kind_names = vim.lsp.protocol.CompletionItemKind
local sbyte = string.byte
local slower = string.lower

local MAX_PREFIX_UNITS = 300

local state = _G._qalc_omnifunc_state
if not state then
	state = {
		cmp_source = require("qalc.integrations.cmp").new(),
		manual_trigger = false,
		detail_cache = {},
		lower_cache = {},
	}
	_G._qalc_omnifunc_state = state
end
state.detail_cache = state.detail_cache or {}
state.lower_cache = state.lower_cache or {}

local function get_lower(s)
	local cache = state.lower_cache
	local l = cache[s]
	if not l then
		l = slower(s)
		cache[s] = l
	end
	return l
end

local function format_detail(detail)
	if not detail then return nil end
	local cache = state.detail_cache
	local cached = cache[detail]
	if cached == nil then
		local trimmed = detail:gsub("[\r\n]+", " "):match("^%s*(.-)%s*$")
		cached = trimmed ~= "" and trimmed or false
		cache[detail] = cached
	end
	return cached or nil
end

local function fuzzy_score(label, lower_label, llen, base_bytes, lower_base_bytes, blen)
	local bi = 1
	local target = lower_base_bytes[1]
	local score = 0
	local prev_match = 0
	local consecutive = 0

	for i = 1, llen do
		if sbyte(lower_label, i) == target then
			score = score + 10
			if prev_match == i - 1 then
				consecutive = consecutive + 1
				score = score + 15 + consecutive * 5
			else
				consecutive = 0
				if prev_match > 0 then
					score = score - (i - prev_match - 1)
				end
			end

			local ob = sbyte(label, i)
			if i == 1 then
				score = score + 20
			else
				local prev_ob = sbyte(label, i - 1)
				if prev_ob == 95 then -- '_'
					score = score + 18
				elseif ob >= 65 and ob <= 90 and prev_ob >= 97 and prev_ob <= 122 then -- camelCase
					score = score + 15
				elseif prev_ob >= 48 and prev_ob <= 57 and not (ob >= 48 and ob <= 57) then -- digit -> alpha
					score = score + 12
				end
			end

			if ob == base_bytes[bi] then
				score = score + 4
			end
			if bi == 1 then
				score = score - i
			end

			prev_match = i
			bi = bi + 1
			if bi > blen then
				return score
			end
			target = lower_base_bytes[bi]
		end
	end

	return nil
end

local function sort_tier(sort_text)
	if sbyte(sort_text, 2) == 95 then -- '_'
		local b1 = sbyte(sort_text, 1)
		if b1 == 48 then return 1 end -- '0_' local symbols
		if b1 == 49 then return 2 end -- '1_' builtins
	end
	return 3 -- 'z_' prefix+units and anything else
end

local function cmp_entries(a, b)
	if a.mrank ~= b.mrank then return a.mrank < b.mrank end
	if a.fscore ~= b.fscore then return a.fscore > b.fscore end
	if a.len ~= b.len then return a.len < b.len end
	if a.lsort ~= b.lsort then return a.lsort < b.lsort end
	return a.sort < b.sort
end

local function cmp_sort_only(a, b)
	if a.lsort ~= b.lsort then return a.lsort < b.lsort end
	return a.sort < b.sort
end

function _G.qalc_omnifunc(findstart, base)
	local col = vim.api.nvim_win_get_cursor(0)[2]
	local before = vim.api.nvim_get_current_line():sub(1, col)
	if findstart == 1 then
		local is_manual = state.manual_trigger
		state.manual_trigger = false
		local start = before:find("[%a_][%w_]*$")
		if start then return start - 1 end
		return is_manual and col or -3
	end

	local raw_items
	state.cmp_source:complete({
		context = {
			bufnr = vim.api.nvim_get_current_buf(),
			cursor_before_line = before .. base,
		},
	}, function(items)
		raw_items = items
	end)
	raw_items = raw_items or {}

	local blen = #base
	local lower_base = slower(base)
	local b1 = blen > 0 and sbyte(base, 1) or 0
	local lb1 = blen > 0 and sbyte(lower_base, 1) or 0
	local base_bytes = {}
	local lower_base_bytes = {}
	for i = 1, blen do
		base_bytes[i] = sbyte(base, i)
		lower_base_bytes[i] = sbyte(lower_base, i)
	end

	local buckets = { {}, {}, {} }
	local z_exact = {}
	local z_by_len = {}
	local z_other = {}
	local z_prefix_count = 0

	for i = 1, #raw_items do
		local item = raw_items[i]
		local sort_text = item.sortText or item.label
		local tier = sort_tier(sort_text)
		local label = item.label
		local llen = #label
		local mrank, fscore, lower_label

		if blen == 0 then
			mrank = 0
			fscore = 0
		elseif llen >= blen then
			if llen == blen and label == base then
				mrank = 0
				fscore = 0
			elseif sbyte(label, 1) == b1 and (blen == 1 or label:sub(1, blen) == base) then
				mrank = 1
				fscore = 0
			else
				lower_label = get_lower(label)
				if sbyte(lower_label, 1) == lb1 and (blen == 1 or lower_label:sub(1, blen) == lower_base) then
					mrank = 2
					fscore = 0
				else
					local fs = fuzzy_score(label, lower_label, llen, base_bytes, lower_base_bytes, blen)
					if fs then
						mrank = 3
						fscore = fs
					end
				end
			end
		end

		if mrank then
			if tier == 3 then
				if mrank == 0 then
					z_exact[#z_exact + 1] = {
						item = item,
						mrank = 0,
						fscore = 0,
						len = llen,
						lsort = get_lower(sort_text),
						sort = sort_text,
					}
				elseif mrank == 1 then
					z_prefix_count = z_prefix_count + 1
					local lb = z_by_len[llen]
					if not lb then
						lb = {}
						z_by_len[llen] = lb
					end
					lb[#lb + 1] = item
				else
					z_other[#z_other + 1] = {
						item = item,
						mrank = mrank,
						fscore = fscore,
						len = llen,
						lsort = get_lower(sort_text),
						sort = sort_text,
					}
				end
			else
				local b = buckets[tier]
				local lsort = lower_label or get_lower(label)
				if #sort_text ~= llen + 2 then
					lsort = get_lower(sort_text)
				end
				b[#b + 1] = {
					item = item,
					mrank = mrank,
					fscore = fscore,
					len = llen,
					lsort = lsort,
					sort = sort_text,
				}
			end
		end
	end

	if #buckets[1] > 1 then table.sort(buckets[1], cmp_entries) end
	if #buckets[2] > 1 then table.sort(buckets[2], cmp_entries) end

	local z_out = buckets[3]
	if #z_exact > 1 then table.sort(z_exact, cmp_entries) end
	for i = 1, #z_exact do
		z_out[#z_out + 1] = z_exact[i]
	end
	if #z_out < MAX_PREFIX_UNITS and z_prefix_count > 0 then
		local lens = {}
		for l in pairs(z_by_len) do
			lens[#lens + 1] = l
		end
		table.sort(lens)
		for _, l in ipairs(lens) do
			local lb = z_by_len[l]
			local tmp = {}
			for i = 1, #lb do
				local it = lb[i]
				local st = it.sortText or it.label
				tmp[i] = { item = it, lsort = get_lower(st), sort = st }
			end
			if #tmp > 1 then table.sort(tmp, cmp_sort_only) end
			for i = 1, #tmp do
				z_out[#z_out + 1] = tmp[i]
				if #z_out >= MAX_PREFIX_UNITS then break end
			end
			if #z_out >= MAX_PREFIX_UNITS then break end
		end
	end
	if #z_out < MAX_PREFIX_UNITS and #z_other > 0 then
		if #z_other > 1 then table.sort(z_other, cmp_entries) end
		for i = 1, #z_other do
			z_out[#z_out + 1] = z_other[i]
			if #z_out >= MAX_PREFIX_UNITS then break end
		end
	end

	local result = {}
	local n = 0
	for t = 1, 3 do
		local b = buckets[t]
		for i = 1, #b do
			local item = b[i].item
			local menu = format_detail(item.detail)
			local doc = item.documentation and item.documentation.value
			if doc == "" then doc = nil end
			local info
			if menu and doc then
				info = menu .. "\n\n" .. doc
			else
				info = doc or menu
			end
			n = n + 1
			result[n] = {
				word = item.insertText,
				kind = kind_names[item.kind],
				menu = menu,
				info = info,
			}
		end
	end
	return { words = result, refresh = "always" }
end

vim.bo.commentstring = "# %s"
vim.bo.omnifunc = "v:lua.qalc_omnifunc"
vim.b.minicompletion_config = {
	fallback_action = "<C-x><C-o>",
}
local function trigger_qalc_complete()
	state.manual_trigger = true
	return "<C-x><C-o>"
end

vim.keymap.set("i", "<C-Space>", trigger_qalc_complete, { buffer = true, expr = true })
vim.keymap.set("i", "<C-@>", trigger_qalc_complete, { buffer = true, expr = true })

vim.api.nvim_create_autocmd("BufReadPost", {
	buffer = 0,
	callback = function(args)
		require("qalc.buffer").hard_reset(args.buf)
	end,
})

local function yank_with_answers(line1, line2)
	local bufnr = vim.api.nvim_get_current_buf()
	local state = require("qalc.buffer").get_state(bufnr)
	local lines = vim.api.nvim_buf_get_lines(bufnr, line1 - 1, line2, false)
	local out = {}
	for i, line in ipairs(lines) do
		local result = state.doc.lines[line1 + i - 1].result
		if result and result ~= "" then
			if result:find("\n", 1, true) then
				out[#out + 1] = line .. " =\n" .. result
			else
				out[#out + 1] = line .. " = " .. result
			end
		else
			out[#out + 1] = line
		end
	end
	local text = table.concat(out, "\n")
	vim.fn.setreg('"', text)
	vim.fn.setreg("+", text)
	vim.notify("Yanked with answers")
end

vim.api.nvim_buf_create_user_command(0, "QalcYankAll", function(opts)
	yank_with_answers(opts.line1, opts.line2)
end, { range = "%" })

vim.keymap.set("n", "<leader>qy", "<cmd>QalcYankAll<cr>", { buffer = true, desc = "Yank qalc buffer with answers" })
vim.keymap.set("x", "<leader>qy", ":QalcYankAll<cr>", { buffer = true, desc = "Yank selection with answers" })

-- Insert-mode signature help
state.sig = state.sig or { win = nil, buf = nil, fn_name = nil, lnum = nil }
local sig = state.sig

local function close_sig_float()
	if sig.win and vim.api.nvim_win_is_valid(sig.win) then
		pcall(vim.api.nvim_win_close, sig.win, true)
	end
	sig.win = nil
	sig.fn_name = nil
	sig.lnum = nil
end

local function find_enclosing_call(before)
	local stack = {}
	local in_quote = nil
	local escaped = false
	for i = 1, #before do
		local ch = before:sub(i, i)
		if in_quote then
			if escaped then
				escaped = false
			elseif ch == "\\" then
				escaped = true
			elseif ch == in_quote then
				in_quote = nil
			end
		else
			if ch == '"' or ch == "'" then
				in_quote = ch
			elseif ch == "#" then
				return nil
			elseif ch == "(" then
				stack[#stack + 1] = i
			elseif ch == ")" then
				if #stack > 0 then
					stack[#stack] = nil
				end
			end
		end
	end
	for k = #stack, 1, -1 do
		local paren_pos = stack[k]
		local fn_name = before:sub(1, paren_pos - 1):match("([%a_][%w_]*)$")
		if fn_name then
			return fn_name
		end
	end
	return nil
end

local function get_sig_doc_lines(bufnr, fn_name)
	local lines = {}
	local qalc_state = require("qalc.buffer").get_state(bufnr)
	local graph = qalc_state and qalc_state.graph
	if graph and graph.owners[fn_name] then
		local stmt = qalc_state.doc:get(graph.owners[fn_name])
		lines[#lines + 1] = "**" .. fn_name .. ":** Local Symbol"
		if stmt and stmt.text then
			lines[#lines + 1] = "**Definition:** `" .. vim.trim(stmt.text) .. "`"
		end
		return lines
	end

	local defs = require("qalc.bridge").get_global_defs_for_word(fn_name)
	if not defs or #defs == 0 then
		return nil
	end

	local func_defs = {}
	for _, def in ipairs(defs) do
		if def.type == kind_names.Function then
			func_defs[#func_defs + 1] = def
		end
	end
	local chosen = #func_defs > 0 and func_defs or defs

	for i, def in ipairs(chosen) do
		if def.documentation then
			for line in def.documentation:gmatch("([^\n]*)\n?") do
				if line ~= "" then
					lines[#lines + 1] = line
				end
			end
		end
		if i < #chosen then
			lines[#lines + 1] = ""
			lines[#lines + 1] = "---"
			lines[#lines + 1] = ""
		end
	end

	if #lines == 0 then
		return nil
	end
	return lines
end

local function show_sig_float(lines)
	if not sig.buf or not vim.api.nvim_buf_is_valid(sig.buf) then
		sig.buf = vim.api.nvim_create_buf(false, true)
		vim.bo[sig.buf].bufhidden = "wipe"
		vim.bo[sig.buf].swapfile = false
		vim.bo[sig.buf].filetype = "markdown"
	end

	vim.bo[sig.buf].modifiable = true
	vim.api.nvim_buf_set_lines(sig.buf, 0, -1, false, lines)
	vim.bo[sig.buf].modifiable = false

	local max_width = math.min(80, math.max(20, vim.o.columns - 4))
	local width = 0
	for _, l in ipairs(lines) do
		local w = vim.fn.strdisplaywidth(l)
		if w > width then width = w end
	end
	width = math.min(math.max(width, 1), max_width)

	local height = 0
	for _, l in ipairs(lines) do
		local w = vim.fn.strdisplaywidth(l)
		height = height + math.max(1, math.ceil(w / width))
	end
	height = math.min(height, 15)

	local screen_row = vim.fn.screenrow()
	local space_above = screen_row - 1
	local space_below = vim.o.lines - vim.o.cmdheight - screen_row

	local anchor, row
	if space_above >= height + 2 or space_above >= space_below then
		anchor = "SW"
		row = 0
		height = math.min(height, math.max(1, space_above - 2))
	else
		anchor = "NW"
		row = 1
		height = math.min(height, math.max(1, space_below - 2))
	end

	local win_opts = {
		relative = "cursor",
		anchor = anchor,
		row = row,
		col = 0,
		width = width,
		height = height,
		border = "rounded",
		focusable = false,
		zindex = 45,
	}

	if sig.win and vim.api.nvim_win_is_valid(sig.win) then
		vim.api.nvim_win_set_config(sig.win, win_opts)
	else
		win_opts.style = "minimal"
		win_opts.noautocmd = true
		sig.win = vim.api.nvim_open_win(sig.buf, false, win_opts)
		vim.wo[sig.win].wrap = true
		vim.wo[sig.win].linebreak = true
		vim.wo[sig.win].conceallevel = 2
		vim.wo[sig.win].concealcursor = "nvic"
	end
end

local function update_sig_help(force)
	local mode = vim.api.nvim_get_mode().mode
	if mode:sub(1, 1) ~= "i" then
		close_sig_float()
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local lnum, col = cursor[1], cursor[2]
	local before = vim.api.nvim_get_current_line():sub(1, col)
	local fn_name = find_enclosing_call(before)

	if not fn_name then
		close_sig_float()
		return
	end

	if not force and fn_name == sig.fn_name and lnum == sig.lnum and sig.win and vim.api.nvim_win_is_valid(sig.win) then
		return
	end

	local bufnr = vim.api.nvim_get_current_buf()
	local lines = get_sig_doc_lines(bufnr, fn_name)
	if not lines then
		close_sig_float()
		return
	end

	show_sig_float(lines)
	sig.fn_name = fn_name
	sig.lnum = lnum
end

local sig_bufnr = vim.api.nvim_get_current_buf()
local sig_augroup = vim.api.nvim_create_augroup("qalc_sig_help_" .. sig_bufnr, { clear = true })
vim.api.nvim_create_autocmd({ "TextChangedI", "CursorMovedI" }, {
	group = sig_augroup,
	buffer = sig_bufnr,
	callback = function()
		update_sig_help(false)
	end,
})
vim.api.nvim_create_autocmd({ "InsertLeave", "BufLeave" }, {
	group = sig_augroup,
	buffer = sig_bufnr,
	callback = close_sig_float,
})

vim.keymap.set("i", "<C-s>", function()
	update_sig_help(true)
end, { buffer = true, desc = "Show qalc signature help" })

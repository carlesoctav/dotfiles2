vim.keymap.set("n", "<leader>rr", "<cmd>Rest run<CR>", { buffer = true, desc = "Rest run" })
vim.keymap.set("n", "<leader>rl", "<cmd>Rest last<CR>", { buffer = true, desc = "Rest last" })
vim.keymap.set("n", "<leader>re", "<cmd>Rest env select<CR>", { buffer = true, desc = "Rest select env" })

local curlconverter_bin = vim.fn.exepath("curlconverter")
if curlconverter_bin == "" then
	curlconverter_bin = vim.fn.expand("~/.bun/bin/curlconverter")
end

local function format_http_from_json(req)
	local lines = {}
	local method = (req.method or "GET"):upper()
	local url = req.raw_url or req.url or ""
	table.insert(lines, method .. " " .. url)

	local headers = req.headers or {}
	if req.auth_type == "basic" and req.auth then
		local user = req.auth.user or ""
		local pass = req.auth.password or ""
		local has_auth = false
		for k in pairs(headers) do
			if k:lower() == "authorization" then
				has_auth = true
				break
			end
		end
		if not has_auth then
			headers["Authorization"] = "Basic " .. vim.base64.encode(user .. ":" .. pass)
		end
	end

	local keys = vim.tbl_keys(headers)
	table.sort(keys)
	local content_type = ""
	for _, k in ipairs(keys) do
		if k:lower() == "content-type" then
			content_type = tostring(headers[k]):lower()
		end
		table.insert(lines, k .. ": " .. tostring(headers[k]))
	end

	if req.data ~= nil then
		table.insert(lines, "")
		if type(req.data) == "table" then
			if content_type:find("application/x%-www%-form%-urlencoded", 1, false) then
				local parts = {}
				local dkeys = vim.tbl_keys(req.data)
				table.sort(dkeys)
				for _, k in ipairs(dkeys) do
					table.insert(parts, tostring(k) .. "=" .. tostring(req.data[k]))
				end
				table.insert(lines, table.concat(parts, "&"))
			else
				for _, l in ipairs(vim.split(vim.json.encode(req.data), "\n", { plain = true })) do
					table.insert(lines, l)
				end
			end
		else
			for _, l in ipairs(vim.split(tostring(req.data), "\n", { plain = true })) do
				table.insert(lines, l)
			end
		end
	end

	return lines
end

local function convert_curl_to_http(curl_cmd)
	if vim.fn.executable(curlconverter_bin) ~= 1 then
		return nil, "curlconverter not found at " .. curlconverter_bin
	end
	local res = vim.system({ curlconverter_bin, "--language", "json", "-" }, {
		stdin = curl_cmd,
		text = true,
	}):wait()
	if res.code ~= 0 then
		return nil, vim.trim(res.stderr or "curlconverter failed")
	end
	local ok, decoded = pcall(vim.json.decode, res.stdout)
	if not ok or type(decoded) ~= "table" then
		return nil, "Failed to parse curlconverter output"
	end
	return format_http_from_json(decoded), nil
end

local function open_curl_float(on_submit)
	local buf = vim.api.nvim_create_buf(false, true)
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].filetype = "sh"

	local width = math.min(90, math.max(50, math.floor(vim.o.columns * 0.7)))
	local height = 10
	local win = vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		row = math.floor((vim.o.lines - height) / 2) - 1,
		col = math.floor((vim.o.columns - width) / 2),
		style = "minimal",
		border = "rounded",
		title = " Paste cURL (q / :q / <C-s> convert, <Esc> cancel) ",
		title_pos = "center",
	})
	vim.wo[win].wrap = true

	local done = false
	local function submit()
		if done then
			return
		end
		done = true
		local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		local text = vim.trim(table.concat(lines, "\n"))
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
		if text ~= "" then
			on_submit(text)
		end
	end

	local function cancel()
		if done then
			return
		end
		done = true
		if vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_close(win, true)
		end
	end

	vim.api.nvim_create_autocmd("QuitPre", {
		buffer = buf,
		once = true,
		callback = function()
			if done then
				return
			end
			done = true
			local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
			local text = vim.trim(table.concat(lines, "\n"))
			if text ~= "" then
				vim.schedule(function()
					on_submit(text)
				end)
			end
		end,
	})

	vim.keymap.set({ "n", "i" }, "<C-s>", function()
		vim.cmd("stopinsert")
		submit()
	end, { buffer = buf, nowait = true })
	vim.keymap.set("n", "q", submit, { buffer = buf, nowait = true })
	vim.keymap.set("n", "<Esc>", cancel, { buffer = buf, nowait = true })

	vim.cmd("startinsert")
end

vim.keymap.set("n", "<leader>rc", function()
	local target_buf = vim.api.nvim_get_current_buf()
	local target_win = vim.api.nvim_get_current_win()
	local row = vim.api.nvim_win_get_cursor(target_win)[1]

	open_curl_float(function(curl_cmd)
		local http_lines, err = convert_curl_to_http(curl_cmd)
		if not http_lines then
			vim.notify("cURL convert error: " .. err, vim.log.levels.ERROR)
			return
		end
		if vim.api.nvim_buf_is_valid(target_buf) then
			vim.api.nvim_buf_set_lines(target_buf, row, row, false, http_lines)
			if vim.api.nvim_win_is_valid(target_win) then
				vim.api.nvim_win_set_cursor(target_win, { row + 1, 0 })
			end
		end
	end)
end, { buffer = true, desc = "Convert cURL to .http" })

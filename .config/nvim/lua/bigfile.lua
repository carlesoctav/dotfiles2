-- Native bigfile handling (replaces LunarVim/bigfile.nvim)
local MAX_SIZE = 1.5 * 1024 * 1024 -- 1.5 MB
local MAX_AVG_LINE_LEN = 1000

vim.filetype.add({
	pattern = {
		[".*"] = {
			function(path, buf)
				if not path or not buf or vim.bo[buf].filetype == "bigfile" then
					return
				end
				if path ~= vim.fs.normalize(vim.api.nvim_buf_get_name(buf)) then
					return
				end
				local size = vim.fn.getfsize(path)
				if size <= 0 then
					return
				end
				if size > MAX_SIZE then
					return "bigfile"
				end
				local lines = vim.api.nvim_buf_line_count(buf)
				if lines > 0 and (size - lines) / lines > MAX_AVG_LINE_LEN then
					return "bigfile"
				end
			end,
		},
	},
})

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("NativeBigfile", { clear = true }),
	pattern = "bigfile",
	callback = function(ev)
		local buf = ev.buf
		vim.b[buf].minipairs_disable = true
		vim.b[buf].miniindentscope_disable = true
		vim.bo[buf].syntax = ""
		vim.bo[buf].swapfile = false
		vim.bo[buf].undofile = false
		vim.bo[buf].undolevels = -1
		pcall(vim.treesitter.stop, buf)

		for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
			vim.lsp.buf_detach_client(buf, client.id)
		end

		vim.schedule(function()
			if not vim.api.nvim_buf_is_valid(buf) then
				return
			end
			for _, win in ipairs(vim.fn.win_findbuf(buf)) do
				vim.wo[win].foldmethod = "manual"
				vim.wo[win].conceallevel = 0
				vim.wo[win].statuscolumn = ""
			end
		end)
	end,
})

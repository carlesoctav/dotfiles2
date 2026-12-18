return {
	"Apeiros-46B/qalc.nvim",
	ft = "qalc",
	cmd = { "Qalc", "QalcReset", "QalcYank", "QalcSet" },
	config = function()
		require("qalc").setup({})
		-- Disable giant 1,200-way dynamic regexes (qalcUnit/qalcFunction/qalcConstant)
		-- that make every redraw ~50x slower in Vim's regex syntax engine.
		require("qalc.bridge").syntax_highlight = function() end

		-- lazy.nvim re-triggers FileType with `buffer = buf` (no pattern), which
		-- sets <amatch> to the filename rather than "qalc", so qalc.nvim's own
		-- `FileType qalc` autocmd misses the first buffer that triggered loading.
		vim.schedule(function()
			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "qalc" then
					require("qalc.buffer").attach(buf)
				end
			end
		end)
	end,
}

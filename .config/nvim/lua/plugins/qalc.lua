return {
	"Apeiros-46B/qalc.nvim",
	ft = "qalc",
	cmd = { "Qalc", "QalcReset", "QalcYank", "QalcSet" },
	config = function()
		require("qalc").setup({})
		-- Disable giant 1,200-way dynamic regexes (qalcUnit/qalcFunction/qalcConstant)
		-- that make every redraw ~50x slower in Vim's regex syntax engine.
		require("qalc.bridge").syntax_highlight = function() end
	end,
}

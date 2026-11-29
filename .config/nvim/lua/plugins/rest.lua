return {
	{
		"rest-nvim/rest.nvim",
		ft = "http",
		dependencies = {
			"nvim-treesitter/nvim-treesitter",
			"nvim-neotest/nvim-nio",
			"j-hui/fidget.nvim",
		},
		init = function()
			local rocks_share = vim.fn.stdpath("data") .. "/rest-rocks/share/lua/5.4"
			package.path = package.path .. ";" .. rocks_share .. "/?.lua;" .. rocks_share .. "/?/init.lua"
		end,
	},
}

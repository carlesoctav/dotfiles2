return {
	{
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		branch = "main",
		build = ":TSUpdate",
		config = function()
			require("plugins_conf.treesitter")
		end,
	},
	{
		"nvim-treesitter/nvim-treesitter-textobjects",
		event = { "BufReadPost", "BufNewFile" },
		branch = "main",
		dependencies = { "nvim-treesitter/nvim-treesitter" },
		config = function()
			require("nvim-treesitter-textobjects").setup({
				move = { set_jumps = true },
				select = { lookahead = true },
			})

			local move = require("nvim-treesitter-textobjects.move")
			-- goto next start
			vim.keymap.set({ "n", "x", "o" }, "gj", function()
				move.goto_next_start("@function.outer", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "]]", function()
				move.goto_next_start("@class.outer", "textobjects")
			end)
			-- goto next end
			vim.keymap.set({ "n", "x", "o" }, "gJ", function()
				move.goto_next_end("@function.outer", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "][", function()
				move.goto_next_end("@class.outer", "textobjects")
			end)
			-- goto previous start
			vim.keymap.set({ "n", "x", "o" }, "gk", function()
				move.goto_previous_start("@function.outer", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "[[", function()
				move.goto_previous_start("@class.outer", "textobjects")
			end)
			-- goto previous end
			vim.keymap.set({ "n", "x", "o" }, "gK", function()
				move.goto_previous_end("@function.outer", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "[]", function()
				move.goto_previous_end("@class.outer", "textobjects")
			end)
			-- jupyter `# %%` cell markers (see after/queries/python/textobjects.scm)
			vim.keymap.set({ "n", "x", "o" }, "]j", function()
				move.goto_next_start("@cell.marker", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "[j", function()
				move.goto_previous_start("@cell.marker", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "]1", function()
				move.goto_next_start("@cell.marker", "textobjects")
			end)
			vim.keymap.set({ "n", "x", "o" }, "[1", function()
				move.goto_previous_start("@cell.marker", "textobjects")
			end)
		end,
	},
}

return {
	{
		"echasnovski/mini.nvim",
		priority = 1000,
		config = function()
			-- Load Material You Base16 palette from ~/.cache/matugen/palette.json (live-reloads on `matugen image`)
			local cache_dir = vim.fn.expand("~/.cache/matugen")
			local palette_path = cache_dir .. "/palette.json"
			local function blend(fg, bg, alpha)
				local f = tonumber(fg:sub(2), 16)
				local b = tonumber(bg:sub(2), 16)
				local r = math.floor((math.floor(f / 65536) % 256) * alpha + (math.floor(b / 65536) % 256) * (1 - alpha) + 0.5)
				local g = math.floor((math.floor(f / 256) % 256) * alpha + (math.floor(b / 256) % 256) * (1 - alpha) + 0.5)
				local bl = math.floor((f % 256) * alpha + (b % 256) * (1 - alpha) + 0.5)
				return string.format("#%02x%02x%02x", r, g, bl)
			end
			local function apply_palette()
				local ok_read, lines = pcall(vim.fn.readfile, palette_path)
				if not ok_read then return end
				local ok_json, palette = pcall(vim.json.decode, table.concat(lines, "\n"))
				if ok_json and type(palette) == "table" then
					require("mini.base16").setup({ palette = palette })
					require("transparent").apply(apply_palette)
					vim.api.nvim_set_hl(0, "DiffAdd", { bg = blend(palette.base0B, palette.base00, 0.22) })
					vim.api.nvim_set_hl(0, "DiffChange", { bg = blend(palette.base0D, palette.base00, 0.18) })
					vim.api.nvim_set_hl(0, "DiffDelete", { bg = blend(palette.base08, palette.base00, 0.22) })
					vim.api.nvim_set_hl(0, "DiffText", { bg = blend(palette.base0A, palette.base00, 0.30) })
				end
			end
			apply_palette()
			if vim.fn.isdirectory(cache_dir) == 1 then
				local watcher = vim.uv.new_fs_event()
				watcher:start(cache_dir, {}, vim.schedule_wrap(function(_, fname)
					if fname == "palette.json" then apply_palette() end
				end))
			end
			require("mini.extra").setup()
			local ai = require("mini.ai")
			ai.setup({
				n_lines = 500,
				custom_textobjects = {
					B = MiniExtra.gen_ai_spec.buffer(),
					f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }),
					c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }),
					b = ai.gen_spec.treesitter({ a = "@block.outer", i = "@block.inner" }),
				},
			})
			require("mini.surround").setup()
			require("mini.pairs").setup()
			require("mini.completion").setup()
			require("mini.statusline").setup()
			require("mini.indentscope").setup()
			require("mini.jump").setup()
			local feed_pick = function(lhs)
				local keys = vim.api.nvim_replace_termcodes(lhs, true, false, true)
				return function()
					vim.api.nvim_feedkeys(keys, "ni", false)
				end
			end
			local send_to_qf = function()
				local matches = MiniPick.get_picker_matches()
				if not matches then return end
				local items = #matches.marked > 0 and matches.marked or matches.all
				if #items == 0 then return end
				MiniPick.default_choose_marked(items)
				vim.fn.setqflist({}, "a", { title = "search" })
				return true
			end
			local copy_path = function()
				local matches = MiniPick.get_picker_matches()
				local cur = matches and matches.current
				if not cur then return end
				local path = type(cur) == "string" and cur:match("^[^%z]+") or (cur.path or cur.text)
				if not path or path == "" then return end
				vim.fn.setreg("+", path)
				vim.fn.setreg('"', path)
				vim.notify("Copied: " .. path)
				return true
			end
			require("mini.pick").setup({
				mappings = {
					page_down = { char = "<PageDown>", func = feed_pick("<C-f>") },
					page_up = { char = "<PageUp>", func = feed_pick("<C-b>") },
					send_to_qf = { char = "<C-q>", func = send_to_qf },
					copy_path = { char = "<C-y>", func = copy_path },
				},
			})
			require("mini.visits").setup()
			require("plugins_conf.pick")
			require("mini.bufremove").setup()
			require("mini.splitjoin").setup(
				{
					mappings = {
					    toggle = '<leader>tj',
					    split = '',
					    join = '',
					},
				}
			)
			vim.keymap.set("n", "<C-q>", function()
				require("mini.bufremove").delete(0, false)
			end)
		end,
	},
	{ "tpope/vim-sleuth" },
	{ "tpope/vim-surround" },
}


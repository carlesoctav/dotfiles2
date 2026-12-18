
require("options")
require("remap")
require("comment")
require("bigfile")
require("conflict")

-- python host for jupyter tools (ipykernel, jupytext, etc.)
vim.g.python3_host_prog = vim.fn.expand("~/.config/nvim/.venv/bin/python")
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g._ts_force_sync_parsing = false


vim.filetype.add {
  extension = {
    wl = 'wolfram',
    wls = 'wolframscript',
  }
}

vim.api.nvim_create_user_command("R", function(opts)
  vim.cmd("enew")
  vim.bo.buftype = "nofile"
  vim.bo.bufhidden = "wipe"
  vim.bo.swapfile = false
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.fn.systemlist(opts.args))
end, { nargs = "+", complete = "shellcmd" })

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
	vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable", -- latest stable release
		lazypath,
	})
end

if vim.g.vscode then
	vim.opt.rtp:prepend(lazypath)
	require("lazy").setup({
		spec = {
			{ import = "plugins.debugprint" },
			{ import = "plugins.others" },
			{ import = "plugins.treesitter" },
		},
	})
else
	vim.opt.rtp:prepend(lazypath)
	require("lazy").setup({
		spec = {
			{ import = "plugins" },
		},
		rocks = {
			enabled = false,
		},
		performance = {
			rtp = {
				disabled_plugins = {
					"gzip",
					"tarPlugin",
					"tohtml",
					"tutor",
					"zipPlugin",
				},
			},
		},
	})

end

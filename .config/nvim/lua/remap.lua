local highlight_group = vim.api.nvim_create_augroup("YankHighlight", { clear = true })
vim.api.nvim_create_autocmd("TextYankPost", {
	callback = function()
		vim.highlight.on_yank()
	end,
	group = highlight_group,
	pattern = "*",
})

vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")

vim.keymap.set("n", "Q", "<nop>")
vim.keymap.set("n", "q", "<nop>")
vim.keymap.set({ 'n', 'v' }, '<Space>', '<Nop>', { silent = true })
vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>')

vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv")
vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv")

vim.keymap.set("n", "J", "mzJ`z")
vim.keymap.set("n", "<PageDown>", "<C-d>zz")
vim.keymap.set("n", "<PageUp>", "<C-u>zz")
vim.keymap.set("v", "<PageDown>", "<C-d>zz")
vim.keymap.set("v", "<PageUp>", "<C-u>zz")

vim.keymap.set('n', '<leader>=', '\'[V\']=') --[[ goat remap ]]
vim.keymap.set('n', '<leader>v', '\'[V\']')

vim.keymap.set("n", "n", "nzzzv")
vim.keymap.set("n", "N", "Nzzzv")
vim.keymap.set("x", "<leader>p", [["_dP]])
vim.keymap.set({ "n", "v" }, "<leader>y", [["+y]])
vim.keymap.set("n", "<leader>Y", [["+Y]])
vim.keymap.set({ "n", "v" }, "<leader>c", [["_c]])
vim.keymap.set("v", "s", [["hy:%s/\<<C-r>h\>/<C-r>h/gI<Left><Left><Left>]])
vim.keymap.set({"v" }, "/", [["hy:/<C-r>h<CR>]])


vim.keymap.set("n", "<leader>x", "<cmd>!chmod +x %<CR>", { silent = true })
vim.keymap.set("n", "<C-f>", "<cmd>silent !tmux neww tmux-sessionizer<CR>")
vim.keymap.set("n", "[b", "<cmd>bprevious<CR>")
vim.keymap.set("n", "]b", "<cmd>bnext<CR>")
-- vim.keymap.set("n", "<C-q>", "<cmd>bdelete<CR>")



vim.keymap.set("n", "<M-h>", "<c-w>5<")
vim.keymap.set("n", "<M-l>", "<c-w>5>")
vim.keymap.set("n", "<M-k>", "<C-W>+")
vim.keymap.set("n", "<M-j>", "<C-W>-")

vim.api.nvim_create_user_command("Ew", function(opts)
	local dir = vim.fn.expand("%:p:h")
	local args = {}
	for _, arg in ipairs(opts.fargs) do
		if arg:match("^[+/~]") then
			args[#args + 1] = arg
		else
			args[#args + 1] = vim.fn.fnameescape(dir .. "/" .. arg)
		end
	end
	if #args == 0 then
		args[1] = vim.fn.fnameescape(dir)
	end
	vim.cmd((opts.bang and "edit! " or "edit ") .. table.concat(args, " "))
end, {
	nargs = "*",
	bang = true,
	complete = function(arglead)
		local dir = vim.fn.expand("%:p:h")
		local prefix = dir .. "/"
		local matches = vim.fn.glob(prefix .. arglead .. "*", false, true)
		return vim.tbl_map(function(path)
			local rel = path:sub(#prefix + 1)
			return vim.fn.isdirectory(path) == 1 and (rel .. "/") or rel
		end, matches)
	end,
})

vim.keymap.set("ca", "ew", function()
	return vim.fn.getcmdtype() == ":" and vim.fn.getcmdline() == "ew" and "Ew" or "ew"
end, { expr = true })




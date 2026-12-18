vim.bo.commentstring = "(* %s *)"

local function send_lines(bufnr, start_line, end_line)
    local lines = vim.api.nvim_buf_get_lines(bufnr, start_line - 1, end_line, false)
    local code = table.concat(lines, "\n")
    if code:match("^%s*$") then
        return
    end
    require("jet.api").get_kernel({ filetype = "wolfram" }, function(k)
        k:term_open(function()
            k:send_lua(code, false)
        end, false)
    end)
end

local function send_current_line()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    send_lines(0, row, row)
end

local function send_paragraph()
    local last = vim.api.nvim_buf_line_count(0)
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    if lines[row]:match("^%s*$") then
        return
    end
    local top, bot = row, row
    while top > 1 and not lines[top - 1]:match("^%s*$") do
        top = top - 1
    end
    while bot < last and not lines[bot + 1]:match("^%s*$") do
        bot = bot + 1
    end
    send_lines(0, top, bot)
end

local function send_visual()
    local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc, "nx", false)
    send_lines(0, vim.fn.line("'<"), vim.fn.line("'>"))
    vim.cmd("normal! gv")
end

local map = function(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = true, silent = true, desc = desc })
end

map("n", "<C-CR>", send_current_line, "woxi: send line to REPL")
map("i", "<C-CR>", send_current_line, "woxi: send line to REPL")
map("v", "<C-CR>", send_visual, "woxi: send selection to REPL")
map("n", "<S-CR>", send_paragraph, "woxi: send paragraph to REPL")
map("i", "<S-CR>", send_paragraph, "woxi: send paragraph to REPL")

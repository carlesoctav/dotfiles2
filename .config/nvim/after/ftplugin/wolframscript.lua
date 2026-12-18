vim.bo.commentstring = "(* %s *)"

local bufnr = vim.api.nvim_get_current_buf()
local ns_cells = vim.api.nvim_create_namespace("wolframscript_cells")

local function marker_rows(buf)
    local rows = {}
    for i, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
        if line:match("^%(%*%s*%%%%") then
            rows[#rows + 1] = i
        end
    end
    return rows
end

local function get_cells(buf)
    local markers = marker_rows(buf)
    if #markers == 0 then
        return {}
    end
    local last = vim.api.nvim_buf_line_count(buf)
    local cells = {}
    for i, m in ipairs(markers) do
        local next_m = markers[i + 1]
        local end_line = next_m and (next_m - 1) or last
        local header = vim.api.nvim_buf_get_lines(buf, m - 1, m, false)[1]
        local kind = header:match("%[markdown%]") and "markdown" or "code"
        local has_body = m < end_line
        cells[i] = {
            index = i,
            start_line = m,
            end_line = end_line,
            body_start = has_body and (m + 1) or m,
            body_end = end_line,
            has_body = has_body,
            kind = kind,
        }
    end
    return cells
end

local function has_cells(buf)
    return #marker_rows(buf) > 0
end

local function current_cell_info(buf)
    local cells = get_cells(buf)
    if #cells == 0 then
        return nil, nil, cells
    end
    local cur = vim.api.nvim_win_get_cursor(0)[1]
    for i, cell in ipairs(cells) do
        if cur >= cell.start_line and cur <= cell.end_line then
            return cell, i, cells
        end
    end
    return nil, nil, cells
end

local function jump_to_cell(cell)
    if not cell then
        return
    end
    local last = vim.api.nvim_buf_line_count(0)
    local target = cell.has_body and cell.body_start or cell.start_line
    -- For markdown cells wrapped in `(* ... *)`, land inside the comment block
    if cell.kind == "markdown" and cell.has_body then
        local first_line = vim.api.nvim_buf_get_lines(0, target - 1, target, false)[1]
        if first_line and first_line:match("^%s*%(%*%s*$") and target < cell.end_line then
            target = target + 1
        end
    end
    vim.api.nvim_win_set_cursor(0, { math.min(target, last), 0 })
    vim.cmd("normal! zz")
end

-- Cell divider rendering (extmarks, matching jupyter.lua) -------------------------
local function get_text_width(buf)
    local win = vim.api.nvim_get_current_win()
    if not (vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == buf) then
        win = vim.fn.win_findbuf(buf)[1]
    end
    if not win or not vim.api.nvim_win_is_valid(win) then
        return 80
    end
    local info = vim.fn.getwininfo(win)[1]
    return math.max(20, vim.api.nvim_win_get_width(win) - ((info and info.textoff) or 0))
end

local function render_cells(buf)
    if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then
        return
    end
    vim.api.nvim_buf_clear_namespace(buf, ns_cells, 0, -1)

    local cells = get_cells(buf)
    if #cells == 0 then
        return
    end

    local divider = string.rep("─", get_text_width(buf))
    for _, cell in ipairs(cells) do
        local badge_hl = cell.kind == "markdown" and "JupyterCellMarkdown" or "JupyterCellCode"
        vim.api.nvim_buf_set_extmark(buf, ns_cells, cell.start_line - 1, 0, {
            virt_lines = { { { divider, "JupyterCellBorder" } } },
            virt_lines_above = true,
            virt_text = {
                { string.format(" [%d] ", cell.index), "JupyterCellIndex" },
                { cell.kind .. " ", badge_hl },
            },
            virt_text_pos = "right_align",
            hl_mode = "combine",
            priority = 100,
        })
    end
end

local render_timer = nil
local function schedule_render(buf, delay_ms)
    if render_timer then
        pcall(function()
            render_timer:stop()
            render_timer:close()
        end)
        render_timer = nil
    end
    local timer = vim.uv.new_timer()
    if not timer then
        render_cells(buf)
        return
    end
    render_timer = timer
    timer:start(
        delay_ms or 80,
        0,
        vim.schedule_wrap(function()
            if render_timer == timer then
                render_timer = nil
            end
            pcall(function()
                timer:stop()
                timer:close()
            end)
            render_cells(buf)
        end)
    )
end

-- Cell creation, toggle, delete, reorder ------------------------------------------
local function insert_cell_below(kind, enter_insert)
    local cell, _, cells = current_cell_info(0)
    local insert_at
    if cell then
        insert_at = cell.end_line
    elseif #cells > 0 then
        insert_at = cells[1].start_line - 1
    else
        insert_at = vim.api.nvim_buf_line_count(0)
    end

    local prev_line = insert_at > 0 and vim.api.nvim_buf_get_lines(0, insert_at - 1, insert_at, false)[1] or ""
    local lines = {}
    if insert_at > 0 and prev_line ~= "" then
        lines[#lines + 1] = ""
    end

    local cursor_offset
    if kind == "markdown" then
        lines[#lines + 1] = "(* %% [markdown] *)"
        lines[#lines + 1] = "(*"
        lines[#lines + 1] = ""
        cursor_offset = #lines
        lines[#lines + 1] = "*)"
    else
        lines[#lines + 1] = "(* %% *)"
        lines[#lines + 1] = ""
        cursor_offset = #lines
    end

    vim.api.nvim_buf_set_lines(0, insert_at, insert_at, false, lines)
    vim.api.nvim_win_set_cursor(0, { insert_at + cursor_offset, 0 })
    render_cells(0)
    vim.cmd("normal! zz")
    if enter_insert then
        vim.cmd("startinsert")
    end
end

local function insert_cell_above()
    local cell, _, cells = current_cell_info(0)
    local insert_at
    if cell then
        insert_at = cell.start_line - 1
    elseif #cells > 0 then
        insert_at = cells[1].start_line - 1
    else
        insert_at = 0
    end

    vim.api.nvim_buf_set_lines(0, insert_at, insert_at, false, { "(* %% *)", "", "" })
    vim.api.nvim_win_set_cursor(0, { insert_at + 2, 0 })
    render_cells(0)
    vim.cmd("normal! zz")
end

local function toggle_cell_type()
    local cell = current_cell_info(0)
    if not cell then
        return
    end
    local lines = vim.api.nvim_buf_get_lines(0, cell.start_line - 1, cell.end_line, false)
    local body = vim.list_slice(lines, 2, #lines)

    local trailing = {}
    while #body > 0 and body[#body]:match("^%s*$") do
        table.insert(trailing, 1, table.remove(body))
    end

    local out = {}
    if cell.kind == "markdown" then
        out[1] = "(* %% *)"
        if #body >= 2 and body[1]:match("^%s*%(%*%s*$") and body[#body]:match("^%s*%*%)%s*$") then
            body = vim.list_slice(body, 2, #body - 1)
        end
        vim.list_extend(out, body)
    else
        out[1] = "(* %% [markdown] *)"
        out[#out + 1] = "(*"
        vim.list_extend(out, body)
        out[#out + 1] = "*)"
    end
    vim.list_extend(out, trailing)

    vim.api.nvim_buf_set_lines(0, cell.start_line - 1, cell.end_line, false, out)
    render_cells(0)
end

local function delete_cell()
    local cell, idx = current_cell_info(0)
    if not cell then
        return
    end
    vim.api.nvim_buf_set_lines(0, cell.start_line - 1, cell.end_line, false, {})
    local remaining = get_cells(0)
    render_cells(0)
    if #remaining == 0 then
        vim.api.nvim_win_set_cursor(0, { math.min(cell.start_line, vim.api.nvim_buf_line_count(0)), 0 })
        return
    end
    jump_to_cell(remaining[math.min(idx, #remaining)])
end

local function move_cell(dir)
    local cell, idx, cells = current_cell_info(0)
    if not cell then
        return
    end
    local target_idx = idx + dir
    if target_idx < 1 or target_idx > #cells then
        return
    end

    local cur_row, cur_col = unpack(vim.api.nvim_win_get_cursor(0))
    local rel_row = cur_row - cell.start_line

    local first_i = math.min(idx, target_idx)
    local second_i = math.max(idx, target_idx)
    local c1, c2 = cells[first_i], cells[second_i]

    local lines1 = vim.api.nvim_buf_get_lines(0, c1.start_line - 1, c1.end_line, false)
    local lines2 = vim.api.nvim_buf_get_lines(0, c2.start_line - 1, c2.end_line, false)

    if second_i == #cells and lines1[#lines1] == "" and lines2[#lines2] ~= "" then
        lines2[#lines2 + 1] = ""
        if #lines1 > 1 then
            table.remove(lines1)
        end
    end

    local combined = {}
    vim.list_extend(combined, lines2)
    vim.list_extend(combined, lines1)

    vim.api.nvim_buf_set_lines(0, c1.start_line - 1, c2.end_line, false, combined)
    local new_start = dir > 0 and (c1.start_line + #lines2) or c1.start_line
    local moved_len = dir > 0 and #lines1 or #lines2
    vim.api.nvim_win_set_cursor(0, { new_start + math.min(rel_row, math.max(0, moved_len - 1)), cur_col })
    render_cells(0)
    vim.cmd("normal! zz")
end

-- Navigation & textobjects --------------------------------------------------------
local function goto_prev_cell()
    local cells = get_cells(0)
    if #cells == 0 then
        return
    end
    local _, idx = current_cell_info(0)
    jump_to_cell(cells[(idx and idx > 1) and (idx - 1) or 1])
end

local function goto_next_cell()
    local cells = get_cells(0)
    if #cells == 0 then
        return
    end
    local _, idx = current_cell_info(0)
    if not idx then
        jump_to_cell(cells[1])
    else
        jump_to_cell(cells[math.min(idx + 1, #cells)])
    end
end

local function page_prev()
    if has_cells(0) then
        goto_prev_cell()
    else
        local keys = vim.api.nvim_replace_termcodes("<C-u>zz", true, false, true)
        vim.api.nvim_feedkeys(keys, "nx", false)
    end
end

local function page_next()
    if has_cells(0) then
        goto_next_cell()
    else
        local keys = vim.api.nvim_replace_termcodes("<C-d>zz", true, false, true)
        vim.api.nvim_feedkeys(keys, "nx", false)
    end
end

local function select_cell_textobj(around)
    local cell, _, cells = current_cell_info(0)
    local s, e
    if cell then
        if around then
            s, e = cell.start_line, cell.end_line
        else
            if not cell.has_body then
                return
            end
            s, e = cell.body_start, cell.body_end
        end
    elseif #cells == 0 then
        s, e = 1, vim.api.nvim_buf_line_count(0)
    else
        s, e = 1, math.max(1, cells[1].start_line - 1)
    end

    if vim.api.nvim_get_mode().mode:match("[vV\22]") then
        vim.cmd("normal! \27")
    end
    vim.api.nvim_win_set_cursor(0, { s, 0 })
    vim.cmd("normal! V")
    vim.api.nvim_win_set_cursor(0, { e, 0 })
end

-- Execution (Jet) -----------------------------------------------------------------
local function send_lines(buf, start_line, end_line)
    local lines = vim.api.nvim_buf_get_lines(buf, start_line - 1, end_line, false)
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

local function run_cell()
    local cell, _, cells = current_cell_info(0)
    if #cells == 0 then
        send_lines(0, 1, vim.api.nvim_buf_line_count(0))
        return
    end
    if not cell or cell.kind == "markdown" or not cell.has_body then
        return
    end
    send_lines(0, cell.body_start, cell.body_end)
end

local function run_cell_next(from_insert)
    local cell, idx, cells = current_cell_info(0)
    if #cells == 0 then
        run_cell()
        insert_cell_below("code", from_insert)
        return
    end
    run_cell()
    if cell then
        if idx < #cells then
            if from_insert then
                vim.cmd("stopinsert")
            end
            jump_to_cell(cells[idx + 1])
        else
            insert_cell_below("code", from_insert)
        end
    else
        if from_insert then
            vim.cmd("stopinsert")
        end
        jump_to_cell(cells[1])
    end
end

local function send_visual()
    local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc, "nx", false)
    send_lines(0, vim.fn.line("'<"), vim.fn.line("'>"))
    vim.cmd("normal! gv")
end

-- Keymaps (parity with *.ipynb in jupyter.lua) ------------------------------------
local map = function(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
end

map("n", "<C-CR>", run_cell, "wls: run cell (jet)")
map("i", "<C-CR>", run_cell, "wls: run cell (jet)")
map("v", "<C-CR>", send_visual, "wls: run selection (jet)")
map("n", "<S-CR>", function()
    run_cell_next(false)
end, "wls: run cell and go to next (or insert below)")
map("i", "<S-CR>", function()
    run_cell_next(true)
end, "wls: run cell and go to next (or insert below)")

map("n", "[1", goto_prev_cell, "wls: previous cell")
map("n", "]1", goto_next_cell, "wls: next cell")
map("n", "<PageUp>", page_prev, "wls: previous cell (or half-page up)")
map("n", "<PageDown>", page_next, "wls: next cell (or half-page down)")

map("n", "<localleader>a", insert_cell_above, "wls: insert code cell above")
map("n", "<localleader>b", function()
    insert_cell_below("code", false)
end, "wls: insert code cell below")
map("n", "<localleader>m", function()
    insert_cell_below("markdown", true)
end, "wls: insert markdown cell below")
map("n", "<localleader>M", toggle_cell_type, "wls: toggle code/markdown cell")
map("n", "<localleader>dd", delete_cell, "wls: delete cell")
map("n", "<localleader>J", function()
    move_cell(1)
end, "wls: move cell down")
map("n", "<localleader>K", function()
    move_cell(-1)
end, "wls: move cell up")

map({ "x", "o" }, "ic", function()
    select_cell_textobj(false)
end, "wls: inner cell")
map({ "x", "o" }, "ac", function()
    select_cell_textobj(true)
end, "wls: around cell")

-- Auto-render dividers ------------------------------------------------------------
local augroup = vim.api.nvim_create_augroup("WolframScriptCells_" .. bufnr, { clear = true })
vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = augroup,
    buffer = bufnr,
    callback = function()
        schedule_render(bufnr, 80)
    end,
})
vim.api.nvim_create_autocmd("BufEnter", {
    group = augroup,
    buffer = bufnr,
    callback = function()
        render_cells(bufnr)
    end,
})
vim.api.nvim_create_autocmd("WinResized", {
    group = augroup,
    callback = function()
        if vim.api.nvim_buf_is_valid(bufnr) then
            render_cells(bufnr)
        end
    end,
})
vim.api.nvim_create_autocmd("BufWipeout", {
    group = augroup,
    buffer = bufnr,
    callback = function()
        if render_timer then
            pcall(function()
                render_timer:stop()
                render_timer:close()
            end)
            render_timer = nil
        end
    end,
})

render_cells(bufnr)

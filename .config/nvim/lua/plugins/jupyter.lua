-- Jupyter & interactive REPL: jet.nvim + jet.ipy, jupytext (ipynb <-> py:percent), otter (LSP in docs).
-- Python side lives in ~/.config/nvim/.venv (python3_host_prog in init.lua):
-- ipykernel (the `nvim` kernel), jupytext (conversion).

local group = vim.api.nvim_create_augroup("Jupyter", { clear = true })
local ns_cells = vim.api.nvim_create_namespace("jupyter_cells")

-- Highlights for `# %%` cell dividers & badges ------------------------------------
local function setup_highlights()
    local links = {
        JupyterCellBorder = "Comment",
        JupyterCellIndex = "Title",
        JupyterCellCode = "Type",
        JupyterCellMarkdown = "String",
    }
    for hl, target in pairs(links) do
        vim.api.nvim_set_hl(0, hl, { default = true, link = target })
    end
end

setup_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = setup_highlights,
})

-- `# %%` cell helpers (jupytext py:percent buffers) -------------------------------
-- Markers are real `comment` nodes in the Python tree, so a `# %%` inside a
-- string/docstring is correctly ignored. Falls back to a plain line scan when
-- the parser is unavailable (same semantics, minus the string awareness).
local marker_query = nil
local function ts_marker_rows(bufnr)
    bufnr = bufnr or 0
    if vim.bo[bufnr].filetype ~= "python" then
        return nil
    end
    local ok, parser = pcall(vim.treesitter.get_parser, bufnr, "python")
    if not ok or parser == nil then
        return nil
    end
    if marker_query == nil then
        local qok, q = pcall(vim.treesitter.query.parse, "python", "(comment) @marker")
        if not qok then
            return nil
        end
        marker_query = q
    end
    local pok, trees = pcall(function()
        return parser:parse(true)
    end)
    if not pok or trees == nil or trees[1] == nil then
        return nil
    end
    local rows = {}
    for _, node in marker_query:iter_captures(trees[1]:root(), bufnr) do
        if vim.treesitter.get_node_text(node, bufnr):match("^# %%") then
            local row = node:range()
            rows[#rows + 1] = row + 1
        end
    end
    table.sort(rows)
    return rows
end

local function scan_marker_rows(bufnr)
    bufnr = bufnr or 0
    local rows = {}
    for i, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
        if line:match("^# %%") then
            rows[#rows + 1] = i
        end
    end
    return rows
end

local function marker_rows(bufnr)
    bufnr = bufnr or 0
    return ts_marker_rows(bufnr) or scan_marker_rows(bufnr)
end

local function is_ipynb_buffer(bufnr)
    bufnr = bufnr or 0
    local name = vim.api.nvim_buf_get_name(bufnr)
    return name:match("%.ipynb$") ~= nil
end

--- Return structured list of `# %%` cells (1-indexed inclusive line numbers).
--- Header lines before the first `# %%` (e.g. jupytext YAML header) are excluded.
local function get_cells(bufnr)
    bufnr = bufnr or 0
    local markers = marker_rows(bufnr)
    if #markers == 0 then
        return {}
    end
    local last = vim.api.nvim_buf_line_count(bufnr)
    local cells = {}
    for i, m in ipairs(markers) do
        local next_m = markers[i + 1]
        local end_line = next_m and (next_m - 1) or last
        local header = vim.api.nvim_buf_get_lines(bufnr, m - 1, m, false)[1] or ""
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

local function has_cells(bufnr)
    bufnr = bufnr or 0
    return is_ipynb_buffer(bufnr) or #marker_rows(bufnr) > 0
end

--- Return `(cell, idx, cells)` for the cell containing cursor line `cur` (1-indexed).
--- Returns `(nil, nil, cells)` if there are no cells or cursor is in header before cell 1.
local function current_cell_info(bufnr)
    bufnr = bufnr or 0
    local cells = get_cells(bufnr)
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

--- Return `(top, bottom)` 1-indexed body line range for the current cell.
--- Falls back to the full buffer (or header region) when no `# %%` cell contains cursor.
local function current_cell()
    local cell, _, cells = current_cell_info(0)
    local last = vim.api.nvim_buf_line_count(0)
    if cell then
        if not cell.has_body then
            return nil, nil
        end
        return cell.body_start, cell.body_end
    end
    if #cells > 0 then
        -- Cursor is in header lines before first `# %%`
        local top = 1
        local bottom = math.max(1, cells[1].start_line - 1)
        return top, bottom
    end
    return 1, last
end

local function first_content_line(cell)
    if not cell then
        return 1
    end
    return cell.has_body and cell.body_start or cell.start_line
end

local function jump_to_cell(cell)
    if not cell then
        return
    end
    local last = vim.api.nvim_buf_line_count(0)
    local target = math.min(first_content_line(cell), last)
    vim.api.nvim_win_set_cursor(0, { target, 0 })
    vim.cmd("normal! zz")
end

-- Clean `# %%` cell rendering (extmarks) ------------------------------------------
local function get_text_width(bufnr)
    local win = vim.api.nvim_get_current_win()
    if not (vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == bufnr) then
        local wins = vim.fn.win_findbuf(bufnr)
        win = wins[1]
    end
    if not win or not vim.api.nvim_win_is_valid(win) then
        return 80
    end
    local win_w = vim.api.nvim_win_get_width(win)
    local info = vim.fn.getwininfo(win)[1]
    local textoff = (info and info.textoff) or 0
    return math.max(20, win_w - textoff)
end

local function render_cells(bufnr)
    bufnr = bufnr or 0
    if not vim.api.nvim_buf_is_valid(bufnr) or not vim.api.nvim_buf_is_loaded(bufnr) then
        return
    end
    vim.api.nvim_buf_clear_namespace(bufnr, ns_cells, 0, -1)

    local cells = get_cells(bufnr)
    if #cells == 0 then
        return
    end

    local width = get_text_width(bufnr)
    local divider = string.rep("─", width)

    for _, cell in ipairs(cells) do
        local row0 = cell.start_line - 1
        local badge_hl = cell.kind == "markdown" and "JupyterCellMarkdown" or "JupyterCellCode"
        pcall(vim.api.nvim_buf_set_extmark, bufnr, ns_cells, row0, 0, {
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

local render_timers = {}
local function schedule_render(bufnr, delay_ms)
    bufnr = bufnr or vim.api.nvim_get_current_buf()
    if render_timers[bufnr] then
        pcall(function()
            render_timers[bufnr]:stop()
            render_timers[bufnr]:close()
        end)
        render_timers[bufnr] = nil
    end
    local timer = vim.uv.new_timer()
    if not timer then
        render_cells(bufnr)
        return
    end
    render_timers[bufnr] = timer
    timer:start(
        delay_ms or 80,
        0,
        vim.schedule_wrap(function()
            if render_timers[bufnr] == timer then
                render_timers[bufnr] = nil
            end
            pcall(function()
                timer:stop()
                timer:close()
            end)
            render_cells(bufnr)
        end)
    )
end

-- Cell creation, deletion, toggling, and reordering -------------------------------
local function insert_cell_below(marker_text, enter_insert)
    marker_text = marker_text or "# %%"
    local cell, _, cells = current_cell_info(0)
    local insert_at
    if cell then
        insert_at = cell.end_line
    elseif #cells > 0 then
        insert_at = cells[1].start_line - 1
    else
        insert_at = vim.api.nvim_buf_line_count(0)
    end

    local prev_line = insert_at > 0 and (vim.api.nvim_buf_get_lines(0, insert_at - 1, insert_at, false)[1] or "") or ""
    local lines
    local body_offset
    if insert_at > 0 and prev_line ~= "" then
        lines = { "", marker_text, "" }
        body_offset = 3
    else
        lines = { marker_text, "" }
        body_offset = 2
    end

    vim.api.nvim_buf_set_lines(0, insert_at, insert_at, false, lines)
    vim.api.nvim_win_set_cursor(0, { insert_at + body_offset, 0 })
    render_cells(0)
    vim.cmd("normal! zz")
    if enter_insert then
        vim.cmd("startinsert")
    end
end

local function insert_cell_above(marker_text)
    marker_text = marker_text or "# %%"
    local cell, _, cells = current_cell_info(0)
    local insert_at
    if cell then
        insert_at = cell.start_line - 1
    elseif #cells > 0 then
        insert_at = cells[1].start_line - 1
    else
        insert_at = 0
    end

    vim.api.nvim_buf_set_lines(0, insert_at, insert_at, false, { marker_text, "", "" })
    vim.api.nvim_win_set_cursor(0, { insert_at + 2, 0 })
    render_cells(0)
    vim.cmd("normal! zz")
end

local function toggle_cell_type()
    local cell = current_cell_info(0)
    if not cell then
        return
    end
    local line = vim.api.nvim_buf_get_lines(0, cell.start_line - 1, cell.start_line, false)[1] or "# %%"
    local updated
    if line:match("^# %%+%s*%[markdown%]") then
        updated = line:gsub("^(# %%+)%s*%[markdown%]%s*", "%1 "):gsub("%s+$", "")
    else
        local rest = line:match("^# %%+%s*(.*)$") or ""
        if rest ~= "" then
            updated = "# %% [markdown] " .. rest
        else
            updated = "# %% [markdown]"
        end
    end
    vim.api.nvim_buf_set_lines(0, cell.start_line - 1, cell.start_line, false, { updated })
    render_cells(0)
end

local function delete_cell()
    local cell, idx, cells = current_cell_info(0)
    if not cell then
        return
    end
    vim.api.nvim_buf_set_lines(0, cell.start_line - 1, cell.end_line, false, {})
    local remaining = get_cells(0)
    render_cells(0)
    if #remaining == 0 then
        local last = vim.api.nvim_buf_line_count(0)
        vim.api.nvim_win_set_cursor(0, { math.min(cell.start_line, last), 0 })
        return
    end
    local next_idx = math.min(idx, #remaining)
    jump_to_cell(remaining[next_idx])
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
    local c1 = cells[first_i]
    local c2 = cells[second_i]

    local lines1 = vim.api.nvim_buf_get_lines(0, c1.start_line - 1, c1.end_line, false)
    local lines2 = vim.api.nvim_buf_get_lines(0, c2.start_line - 1, c2.end_line, false)

    -- Keep a clean blank separator when swapping the last cell (which may lack one) above another
    local l1_has_blank = lines1[#lines1] == ""
    local l2_has_blank = lines2[#lines2] == ""
    if second_i == #cells and l1_has_blank and not l2_has_blank then
        lines2[#lines2 + 1] = ""
        if #lines1 > 1 then
            table.remove(lines1)
        end
    end

    local combined = {}
    for _, l in ipairs(lines2) do
        combined[#combined + 1] = l
    end
    for _, l in ipairs(lines1) do
        combined[#combined + 1] = l
    end

    vim.api.nvim_buf_set_lines(0, c1.start_line - 1, c2.end_line, false, combined)
    local new_start = dir > 0 and (c1.start_line + #lines2) or c1.start_line
    local moved_len = dir > 0 and #lines1 or #lines2
    local new_row = new_start + math.min(rel_row, math.max(0, moved_len - 1))
    vim.api.nvim_win_set_cursor(0, { new_row, cur_col })
    render_cells(0)
    vim.cmd("normal! zz")
end

-- Cell navigation -----------------------------------------------------------------
local function goto_prev_cell()
    local cells = get_cells(0)
    if #cells == 0 then
        return
    end
    local _, idx = current_cell_info(0)
    if idx and idx > 1 then
        jump_to_cell(cells[idx - 1])
    else
        jump_to_cell(cells[1])
    end
end

local function goto_next_cell()
    local cells = get_cells(0)
    if #cells == 0 then
        return
    end
    local _, idx = current_cell_info(0)
    if not idx then
        jump_to_cell(cells[1])
    elseif idx < #cells then
        jump_to_cell(cells[idx + 1])
    else
        jump_to_cell(cells[#cells])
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

-- Cell text objects (`ic` / `ac`) -------------------------------------------------
local function select_cell_textobj(around)
    local cell, _, cells = current_cell_info(0)
    local last = vim.api.nvim_buf_line_count(0)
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
        s, e = 1, last
    else
        s, e = 1, math.max(1, cells[1].start_line - 1)
    end

    local mode = vim.api.nvim_get_mode().mode
    if mode:match("[vV\22]") then
        vim.cmd("normal! \27")
    end
    vim.api.nvim_win_set_cursor(0, { s, 0 })
    vim.cmd("normal! V")
    vim.api.nvim_win_set_cursor(0, { e, 0 })
end

-- Cell runners (Jet) --------------------------------------------------------------
local function trim_cell_range(top, bottom)
    local lines = vim.api.nvim_buf_get_lines(0, top - 1, bottom, false)
    local s, e = 1, #lines
    while s <= e and lines[s]:match("^%s*$") do
        s = s + 1
    end
    while e >= s and lines[e]:match("^%s*$") do
        e = e - 1
    end
    if s > e then
        return nil, nil
    end
    return top + s - 1, top + e - 1
end

local function send_lines_to_jet(bufnr, t, b)
    local ft = vim.bo[bufnr].filetype
    local lines = vim.api.nvim_buf_get_lines(bufnr, t - 1, b, false)
    local code = table.concat(lines, "\n")
    if code:match("^%s*$") then
        return
    end
    require("jet.api").get_kernel({ filetype = ft }, function(k)
        k:send_repl(code)
    end)
end

local function run_cell()
    local bufnr = vim.api.nvim_get_current_buf()
    local top, bottom = current_cell()
    if not top or not bottom then
        return
    end
    local t, b = trim_cell_range(top, bottom)
    if not t or not b then
        return
    end
    send_lines_to_jet(bufnr, t, b)
end

local function run_visual()
    local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc, "nx", false)
    local bufnr = vim.api.nvim_get_current_buf()
    local s = vim.fn.line("'<")
    local e = vim.fn.line("'>")
    send_lines_to_jet(bufnr, s, e)
    vim.cmd("normal! gv")
end

local function run_cell_next(from_insert)
    run_cell()
    local cell, idx, cells = current_cell_info(0)
    if cell then
        if idx < #cells then
            if from_insert then
                vim.cmd("stopinsert")
            end
            jump_to_cell(cells[idx + 1])
        else
            -- OG Jupyter: Shift+Enter on last cell inserts a new cell below and jumps in
            insert_cell_below("# %%", from_insert)
        end
    elseif #cells > 0 then
        if from_insert then
            vim.cmd("stopinsert")
        end
        jump_to_cell(cells[1])
    else
        insert_cell_below("# %%", from_insert)
    end
end

-- Cell keymaps & rendering autocmds in *.ipynb buffers ----------------------------
vim.api.nvim_create_autocmd({ "BufReadPost", "BufEnter" }, {
    group = group,
    pattern = "*.ipynb",
    callback = function(args)
        local buf = args.buf
        local map = function(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = desc })
        end

        -- Run cell / selection (Ctrl+Enter, Shift+Enter)
        map("n", "<C-CR>", run_cell, "jupyter: run cell (jet)")
        map("i", "<C-CR>", run_cell, "jupyter: run cell (jet)")
        map("v", "<C-CR>", run_visual, "jupyter: run selection (jet)")
        map("n", "<S-CR>", function()
            run_cell_next(false)
        end, "jupyter: run cell and go to next (or insert below)")
        map("i", "<S-CR>", function()
            run_cell_next(true)
        end, "jupyter: run cell and go to next (or insert below)")

        -- Cell navigation
        map("n", "[1", goto_prev_cell, "jupyter: previous cell")
        map("n", "]1", goto_next_cell, "jupyter: next cell")
        map("n", "<PageUp>", page_prev, "jupyter: previous cell (or half-page up)")
        map("n", "<PageDown>", page_next, "jupyter: next cell (or half-page down)")

        -- Cell creation, type toggle, deletion, and reordering
        map("n", "<localleader>a", function()
            insert_cell_above("# %%")
        end, "jupyter: insert code cell above")
        map("n", "<localleader>b", function()
            insert_cell_below("# %%", false)
        end, "jupyter: insert code cell below")
        map("n", "<localleader>m", function()
            insert_cell_below("# %% [markdown]", false)
        end, "jupyter: insert markdown cell below")
        map("n", "<localleader>M", toggle_cell_type, "jupyter: toggle code/markdown cell")
        map("n", "<localleader>dd", delete_cell, "jupyter: delete cell")
        map("n", "<localleader>J", function()
            move_cell(1)
        end, "jupyter: move cell down")
        map("n", "<localleader>K", function()
            move_cell(-1)
        end, "jupyter: move cell up")

        -- Cell text objects
        map({ "x", "o" }, "ic", function()
            select_cell_textobj(false)
        end, "jupyter: inner cell")
        map({ "x", "o" }, "ac", function()
            select_cell_textobj(true)
        end, "jupyter: around cell")

        -- Render `# %%` cell dividers if buffer has cells
        render_cells(buf)
    end,
})

vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = group,
    pattern = "*.ipynb",
    callback = function(args)
        schedule_render(args.buf, 80)
    end,
})

vim.api.nvim_create_autocmd("WinResized", {
    group = group,
    callback = function()
        for _, win in ipairs(vim.api.nvim_list_wins()) do
            if vim.api.nvim_win_is_valid(win) then
                local buf = vim.api.nvim_win_get_buf(win)
                local name = vim.api.nvim_buf_get_name(buf)
                if name:match("%.ipynb$") then
                    render_cells(buf)
                end
            end
        end
    end,
})

vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    callback = function(args)
        local timer = render_timers[args.buf]
        if timer then
            pcall(function()
                timer:stop()
                timer:close()
            end)
            render_timers[args.buf] = nil
        end
    end,
})

-- otter: LSP inside code blocks of markdown/quarto docs ---------------------------
vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = { "markdown", "quarto" },
    callback = function()
        local ok, otter = pcall(require, "otter")
        if ok then
            pcall(otter.activate)
        end
    end,
})

return {
    {
        "goerz/jupytext.nvim",
        lazy = false,
        version = "0.2.0",
        opts = {
            format = "py:percent",
            jupytext = vim.fn.expand("~/.config/nvim/.venv/bin/jupytext"),
        },
    },
    {
        "jmbuhr/otter.nvim",
        ft = { "quarto", "markdown" },
        dependencies = { "nvim-treesitter/nvim-treesitter" },
        opts = {},
    },
    {
        "folke/snacks.nvim",
        priority = 1000,
        lazy = false,
        init = function()
            -- tmux `extended-keys always` bypasses snacks' `on$` check, so hint Ghostty explicitly
            -- (enables both Kitty graphics support AND Unicode placeholders for tmux splits)
            vim.env.SNACKS_GHOSTTY = "1"
        end,
        opts = {
            image = {
                enabled = true,
                math = { enabled = false },
            },
        },
    },
    {
        "wurli/jet.nvim",
        lazy = false,
        config = function()
            require("jet").setup({})
            require("jet.woxi").setup()

            local api = require("jet.api")

            vim.keymap.set("n", "<leader>jj", "<cmd>Jet<CR>", { desc = "jet: kernel manager UI" })
            vim.keymap.set("n", "<leader>jp", function()
                api.get_kernel({ filetype = "python" }, function(k)
                    k:term_toggle()
                end)
            end, { desc = "jet: toggle Python REPL" })

            vim.api.nvim_create_autocmd("BufWinEnter", {
                group = group,
                callback = function()
                    local session_id = vim.b.jet and vim.b.jet.session_id
                    local k = session_id and api.get_kernel_by_id(session_id)
                    if k then
                        vim.keymap.set({ "n", "t" }, "<C-o>", function()
                            k:img_toggle()
                        end, { buffer = 0, desc = "jet: toggle image window" })

                        if vim.bo.filetype == "jetimg" then
                            vim.keymap.set("n", "s", function()
                                local filename = assert(k.bufs.img.img_file, "No plot currently displayed")
                                local src = vim.fs.joinpath(k:img_dir(), filename)
                                local dir = vim.fs.joinpath(vim.fn.getcwd(), "plots")
                                vim.fn.mkdir(dir, "p")
                                local dst = vim.fs.joinpath(dir, filename)
                                assert(vim.uv.fs_copyfile(src, dst))
                                vim.notify("Saved plot to " .. dst)
                            end, { buffer = 0, desc = "jet: save current plot" })

                            vim.keymap.set("n", "S", function()
                                local img_dir = k:img_dir()
                                local dir = vim.fs.joinpath(vim.fn.getcwd(), "plots", session_id)
                                vim.fn.mkdir(dir, "p")
                                local count = 0
                                for name, ftype in vim.fs.dir(img_dir) do
                                    if ftype == "file" then
                                        assert(
                                            vim.uv.fs_copyfile(
                                                vim.fs.joinpath(img_dir, name),
                                                vim.fs.joinpath(dir, name)
                                            )
                                        )
                                        count = count + 1
                                    end
                                end
                                vim.notify(string.format("Saved %d plot(s) to %s", count, dir))
                            end, { buffer = 0, desc = "jet: save all plots" })

                            vim.keymap.set("n", "y", function()
                                local filename = assert(k.bufs.img.img_file, "No plot currently displayed")
                                local src = vim.fs.joinpath(k:img_dir(), filename)
                                vim.system(
                                    { "sh", "-c", 'wl-copy --type image/png < "$1"', "_", src },
                                    {},
                                    function(res)
                                        vim.schedule(function()
                                            assert(res.code == 0, res.stderr)
                                            vim.notify("Copied plot to clipboard: " .. filename)
                                        end)
                                    end
                                )
                            end, { buffer = 0, desc = "jet: yank plot to clipboard" })
                        end
                    end
                end,
            })

            vim.keymap.set(
                { "n", "x" },
                "go",
                api.handle_motion(function(range, filetype)
                    api.get_kernel({
                        filetype = filetype,
                        current = true,
                        status = { "connected", "connecting" },
                    }, function(k)
                        local code = range:code({ comments = false })
                        if code then
                            k:send_repl(code)
                        end
                    end)
                end),
                { desc = "jet: send motion/selection to REPL", expr = true }
            )

            vim.keymap.set({ "x", "o" }, "ie", function()
                local expr = api.get_expr()
                if not expr then
                    local pos = api.next_expr_boundary({
                        current_ok = false,
                        boundary = "start",
                    })
                    expr = pos and api.get_expr(pos)
                end
                if expr then
                    expr:textobject()
                end
            end, { desc = "jet: inner expression textobject" })

            vim.keymap.set("n", "]e", function()
                local pos = api.next_expr_boundary({ direction = 1, boundary = "start" })
                if pos then
                    vim.fn.cursor(pos:to_cursor())
                end
            end, { desc = "jet: next expression" })

            vim.keymap.set("n", "[e", function()
                local pos = api.next_expr_boundary({ direction = -1, boundary = "start" })
                if pos then
                    vim.fn.cursor(pos:to_cursor())
                end
            end, { desc = "jet: previous expression" })
        end,
    },
    {
        "wurli/jet.ipy",
        lazy = false,
        dependencies = { "wurli/jet.nvim" },
        config = function()
            require("jet.ipy").setup()
        end,
    },
}

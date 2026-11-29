vim.b.slime_cell_delimiter = "#%%"
vim.keymap.set("n", "<c-c><c-c>", "<Plug>SlimeCellsSendAndGoToNext")
vim.keymap.set("n", "<c-c><c-Down>", "<Plug>SlimeCellsNext")
vim.keymap.set("n", "<c-c><c-Up>", "<Plug>SlimeCellsPrev")
vim.opt_local.makeprg = "ruff check --output-format github %"
vim.opt_local.errorformat = "%*[^:]::%f:%l:%c: %m"

-- gK: run 'keywordprg' (pydoc) on the full dotted name (e.g. torch.linalg.svd) in a vertical split
vim.keymap.set("n", "gK", function()
  local old = vim.bo.iskeyword
  vim.opt_local.iskeyword:append(".")
  local name = vim.fn.expand("<cword>")
  vim.bo.iskeyword = old
  if name == "" then return end

  local res = vim.system({ "sh", "-c", vim.bo.keywordprg .. " " .. vim.fn.shellescape(name) }, { text = true, env = { PAGER = "cat" } }):wait()
  local out = vim.split(vim.trim((res.stdout or "") .. (res.stderr or "")), "\n")

  vim.cmd("vertical new")
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, out)
  vim.bo[buf].buftype, vim.bo[buf].bufhidden, vim.bo[buf].swapfile = "nofile", "wipe", false
  vim.bo[buf].modifiable = false
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf })
end, { buffer = true, desc = "keywordprg on dotted name in vsplit" })

-- gC: inspect LSP definition of Python callable under cursor, extract params
-- (stripping :type and =default, skipping self/cls/*/**), and insert `name = name` kwargs
local function parse_python_params(param_str)
  -- Strip inline # comments (outside quotes)
  local cleaned = {}
  for _, line in ipairs(vim.split(param_str, "\n", { plain = true })) do
    local out = {}
    local quote = nil
    local i = 1
    while i <= #line do
      local ch = line:sub(i, i)
      if quote then
        table.insert(out, ch)
        if ch == "\\" and i < #line then
          i = i + 1
          table.insert(out, line:sub(i, i))
        elseif ch == quote then
          quote = nil
        end
      else
        if ch == "'" or ch == '"' then
          quote = ch
          table.insert(out, ch)
        elseif ch == "#" then
          break
        else
          table.insert(out, ch)
        end
      end
      i = i + 1
    end
    table.insert(cleaned, table.concat(out))
  end
  local s = table.concat(cleaned, " ")

  -- Split top-level commas respecting (), [], {}, and quotes
  local parts, cur = {}, {}
  local depth, quote = 0, nil
  local i = 1
  while i <= #s do
    local ch = s:sub(i, i)
    if quote then
      table.insert(cur, ch)
      if ch == "\\" and i < #s then
        i = i + 1
        table.insert(cur, s:sub(i, i))
      elseif ch == quote then
        quote = nil
      end
    else
      if ch == "'" or ch == '"' then
        quote = ch
        table.insert(cur, ch)
      elseif ch == "(" or ch == "[" or ch == "{" then
        depth = depth + 1
        table.insert(cur, ch)
      elseif ch == ")" or ch == "]" or ch == "}" then
        depth = math.max(0, depth - 1)
        table.insert(cur, ch)
      elseif ch == "," and depth == 0 then
        table.insert(parts, vim.trim(table.concat(cur)))
        cur = {}
      else
        table.insert(cur, ch)
      end
    end
    i = i + 1
  end
  local last = vim.trim(table.concat(cur))
  if last ~= "" then
    table.insert(parts, last)
  end

  -- Check if `/` (positional-only separator) is present
  local slash_idx = nil
  for idx, p in ipairs(parts) do
    if p == "/" then
      slash_idx = idx
      break
    end
  end

  local params = {}
  for idx, p in ipairs(parts) do
    if p ~= "" and p ~= "/" and p ~= "*" and not vim.startswith(p, "*") then
      -- Strip `: type` and `= default`, keep identifier name
      local name = p:match("^([%a_][%w_]*)")
      if name and name ~= "self" and name ~= "cls" then
        table.insert(params, {
          name = name,
          pos_only = slash_idx ~= nil and idx < slash_idx,
        })
      end
    end
  end
  return params
end

local function extract_signature_parens(lines, start_row)
  -- If definition is a class, search downward for `def __init__(`
  local def_line = lines[start_row] or ""
  if def_line:match("^%s*class%s+") then
    for r = start_row + 1, math.min(#lines, start_row + 80) do
      if lines[r]:match("^%s*def%s+__init__%s*%(") then
        start_row = r
        break
      end
    end
  end

  local collected = {}
  local started = false
  local depth = 0
  local quote = nil
  for r = start_row, math.min(#lines, start_row + 120) do
    local line = lines[r]
    local i = 1
    while i <= #line do
      local ch = line:sub(i, i)
      if not started then
        if ch == "(" then
          started = true
          depth = 1
        end
      else
        if quote then
          table.insert(collected, ch)
          if ch == "\\" and i < #line then
            i = i + 1
            table.insert(collected, line:sub(i, i))
          elseif ch == quote then
            quote = nil
          end
        else
          if ch == "'" or ch == '"' then
            quote = ch
            table.insert(collected, ch)
          elseif ch == "#" then
            break
          elseif ch == "(" then
            depth = depth + 1
            table.insert(collected, ch)
          elseif ch == ")" then
            depth = depth - 1
            if depth == 0 then
              return table.concat(collected)
            end
            table.insert(collected, ch)
          else
            table.insert(collected, ch)
          end
        end
      end
      i = i + 1
    end
    if started then
      table.insert(collected, "\n")
    end
  end
  return nil
end

vim.keymap.set("n", "gC", function()
  local orig_buf = vim.api.nvim_get_current_buf()
  local orig_win = vim.api.nvim_get_current_win()
  local clients = vim.lsp.get_clients({ bufnr = orig_buf, method = "textDocument/definition" })
  if #clients == 0 then
    vim.notify("No LSP client with definition support attached", vim.log.levels.WARN)
    return
  end

  local params = vim.lsp.util.make_position_params(orig_win, clients[1].offset_encoding)
  vim.lsp.buf_request_all(orig_buf, "textDocument/definition", params, function(results)
    local target_loc = nil
    for _, res in pairs(results) do
      if res.result then
        local r = res.result
        target_loc = vim.islist(r) and r[1] or r
        if target_loc then break end
      end
    end
    if not target_loc then
      vim.notify("No definition found", vim.log.levels.INFO)
      return
    end

    local uri = target_loc.targetUri or target_loc.uri
    local range = target_loc.targetSelectionRange or target_loc.targetRange or target_loc.range
    if not uri or not range then return end

    local filepath = vim.uri_to_fname(uri)
    local start_row = range.start.line + 1
    local def_buf = vim.fn.bufnr(filepath)
    local lines
    if def_buf ~= -1 and vim.api.nvim_buf_is_loaded(def_buf) then
      lines = vim.api.nvim_buf_get_lines(def_buf, 0, -1, false)
    else
      local ok, file_lines = pcall(vim.fn.readfile, filepath)
      if not ok then
        vim.notify("Could not read " .. filepath, vim.log.levels.ERROR)
        return
      end
      lines = file_lines
    end

    local raw_params = extract_signature_parens(lines, start_row)
    if not raw_params then
      vim.notify("No parameter list found at definition", vim.log.levels.INFO)
      return
    end

    local parsed = parse_python_params(raw_params)
    if #parsed == 0 then
      vim.notify("Definition has no parameters", vim.log.levels.INFO)
      return
    end

    local max_kw_len = 0
    for _, item in ipairs(parsed) do
      if not item.pos_only and #item.name > max_kw_len then
        max_kw_len = #item.name
      end
    end

    local single_args, multi_args = {}, {}
    for _, item in ipairs(parsed) do
      if item.pos_only then
        table.insert(single_args, item.name)
        table.insert(multi_args, item.name)
      else
        table.insert(single_args, item.name .. " = " .. item.name)
        local pad = string.rep(" ", max_kw_len - #item.name)
        table.insert(multi_args, item.name .. pad .. " = " .. item.name)
      end
    end

    local cur_pos = vim.api.nvim_win_get_cursor(orig_win)
    local row = cur_pos[1]
    local col = cur_pos[2]
    local cur_line = vim.api.nvim_buf_get_lines(orig_buf, row - 1, row, false)[1] or ""
    local base_indent = cur_line:match("^(%s*)") or ""
    local inner_indent = base_indent .. string.rep(" ", vim.bo[orig_buf].shiftwidth)

    -- Find `(` after cursor on the current line, or end of identifier under cursor
    local after_ident = cur_line:find("[^%w_]", col + 1) or (#cur_line + 1)
    local open_paren = cur_line:find("%(", after_ident)
    local close_paren = open_paren and cur_line:find("%)", open_paren + 1) or nil

    if open_paren and close_paren and vim.trim(cur_line:sub(open_paren + 1, close_paren - 1)) == "" then
      -- Replace inside empty `()`
      local before = cur_line:sub(1, open_paren)
      local after = cur_line:sub(close_paren)
      if #parsed <= 2 then
        vim.api.nvim_buf_set_lines(orig_buf, row - 1, row, false, { before .. table.concat(single_args, ", ") .. after })
      else
        local new_lines = { before }
        for _, arg in ipairs(multi_args) do
          table.insert(new_lines, inner_indent .. arg .. ",")
        end
        table.insert(new_lines, base_indent .. after)
        vim.api.nvim_buf_set_lines(orig_buf, row - 1, row, false, new_lines)
      end
    else
      -- Insert `(...)` right after identifier
      local before = cur_line:sub(1, after_ident - 1)
      local after = cur_line:sub(after_ident)
      if #parsed <= 2 then
        vim.api.nvim_buf_set_lines(orig_buf, row - 1, row, false, { before .. "(" .. table.concat(single_args, ", ") .. ")" .. after })
      else
        local new_lines = { before .. "(" }
        for _, arg in ipairs(multi_args) do
          table.insert(new_lines, inner_indent .. arg .. ",")
        end
        table.insert(new_lines, base_indent .. ")" .. after)
        vim.api.nvim_buf_set_lines(orig_buf, row - 1, row, false, new_lines)
      end
    end
  end)
end, { buffer = true, desc = "Insert kwargs (name = name) from LSP definition" })

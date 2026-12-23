local text_width = 80
local min_pad = 4
local reading_font = { normal = false, insert = false }

local pads = {}
local scheduled = false
local quitting = false
local group = vim.api.nvim_create_augroup("markdown_view", { clear = true })

local function valid(win)
  return win and vim.api.nvim_win_is_valid(win)
end

local function is_pad(win)
  return vim.w[win].markdown_pad == true
end

local function is_float(win)
  return vim.api.nvim_win_get_config(win).relative ~= ""
end

local function is_markdown(buf)
  return vim.bo[buf].filetype:match("^markdown") ~= nil
end

local function hide_separator(win)
  vim.api.nvim_set_option_value("fillchars", vim.go.fillchars .. ",vert: ", { win = win, scope = "local" })
end

local function close_pads(tab)
  local p = pads[tab]
  pads[tab] = nil
  if not p then
    return
  end
  for _, win in ipairs({ p.left, p.right }) do
    if valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  if valid(p.main) then
    vim.api.nvim_set_option_value("fillchars", "", { win = p.main, scope = "local" })
  end
end

local function open_pad(main, side)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  local win = vim.api.nvim_open_win(buf, false, { split = side, win = main, width = min_pad, style = "minimal" })
  vim.w[win].markdown_pad = true
  vim.wo[win].winfixwidth = true
  vim.wo[win].winfixbuf = true
  hide_separator(win)
  return win
end

local function find_main(tab)
  local main
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if not is_float(win) and not is_pad(win) and (vim.bo[buf].buftype == "" or is_markdown(buf)) then
      if main or vim.wo[win].diff then
        return nil
      end
      main = win
    end
  end
  return main and is_markdown(vim.api.nvim_win_get_buf(main)) and main or nil
end

local function restore_closed_main(tab)
  local p = pads[tab]
  if not p or valid(p.main) or not valid(p.right) then
    return
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
    if not is_float(win) and not is_pad(win) then
      return
    end
  end
  local buf = vim.fn.buflisted(p.buf) == 1 and p.buf
  if not buf then
    local listed = vim.fn.getbufinfo({ buflisted = 1 })
    table.sort(listed, function(a, b)
      return a.lastused > b.lastused
    end)
    buf = listed[1] and listed[1].bufnr or vim.api.nvim_create_buf(true, false)
  end
  local win = vim.api.nvim_open_win(buf, true, { split = "right", win = p.right })
  for _, name in ipairs({
    "number",
    "relativenumber",
    "signcolumn",
    "statuscolumn",
    "cursorline",
    "foldcolumn",
    "winhighlight",
    "winfixwidth",
    "winfixbuf",
  }) do
    vim.wo[win][name] = vim.go[name]
  end
end

local function update()
  if vim.fn.getcmdwintype() ~= "" then
    return
  end
  local tab = vim.api.nvim_get_current_tabpage()
  restore_closed_main(tab)
  local main = find_main(tab)
  local p = pads[tab]
  if p and not (p.main == main and valid(p.left) and valid(p.right)) then
    close_pads(tab)
    p = nil
  end
  if not main then
    return
  end
  local width = vim.api.nvim_win_get_width
  local total = width(main) - 2
  if p then
    total = width(p.left) + width(main) + width(p.right)
  end
  local wanted = text_width + vim.fn.getwininfo(main)[1].textoff
  local pad = math.floor((total - wanted) / 2)
  if pad < min_pad then
    close_pads(tab)
    return
  end
  if not p then
    p = { main = main, left = open_pad(main, "left"), right = open_pad(main, "right") }
    pads[tab] = p
    hide_separator(main)
  end
  p.buf = vim.api.nvim_win_get_buf(main)
  vim.api.nvim_win_set_width(p.left, pad)
  vim.api.nvim_win_set_width(p.right, total - wanted - pad)
end

local function schedule()
  if scheduled then
    return
  end
  scheduled = true
  vim.schedule(function()
    scheduled = false
    if not quitting then
      update()
    end
  end)
end

local function set_font_highlights()
  vim.api.nvim_set_hl(0, "MarkdownReadingFont", { bold = true, italic = true })
  for name, style in pairs({
    ["@markup.strong.markdown_inline"] = { bold = true, italic = false },
    ["@markup.italic.markdown_inline"] = { bold = false, italic = true },
    ["@markup.raw.markdown_inline"] = {},
    ["@markup.raw.block.markdown"] = {},
  }) do
    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
    vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", hl, { nocombine = true }, style))
  end
end

local function apply_font(mode)
  local win = vim.api.nvim_get_current_win()
  if is_float(win) or is_pad(win) then
    return
  end
  local enabled = reading_font[mode] and is_markdown(vim.api.nvim_win_get_buf(win))
  vim.wo[win][0].winhighlight = enabled and "Normal:MarkdownReadingFont,NormalNC:MarkdownReadingFont" or ""
end

vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter", "WinNew", "WinClosed", "WinResized", "TabEnter" }, {
  group = group,
  callback = schedule,
})

vim.api.nvim_create_autocmd("QuitPre", {
  group = group,
  callback = function()
    if quitting then
      return
    end
    quitting = true
    close_pads(vim.api.nvim_get_current_tabpage())
    vim.api.nvim_create_autocmd("SafeState", {
      group = group,
      callback = function()
        if vim.api.nvim_get_mode().mode:sub(1, 1) == "r" then
          return
        end
        quitting = false
        schedule()
        return true
      end,
    })
  end,
})

vim.api.nvim_create_autocmd("WinEnter", {
  group = group,
  callback = function()
    local win = vim.api.nvim_get_current_win()
    local p = pads[vim.api.nvim_get_current_tabpage()]
    if not p or not is_pad(win) or not valid(p.main) then
      return
    end
    local previous = vim.fn.win_getid(vim.fn.winnr("#"))
    local beyond = vim.fn.win_getid(vim.fn.winnr(win == p.left and "h" or "l"))
    local destination = previous == p.main and beyond ~= win and beyond or p.main
    vim.schedule(function()
      if valid(destination) then
        vim.api.nvim_set_current_win(destination)
      end
    end)
  end,
})

if reading_font.normal or reading_font.insert then
  set_font_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_font_highlights })
  vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter", "InsertLeave" }, {
    group = group,
    callback = function()
      apply_font("normal")
    end,
  })
  vim.api.nvim_create_autocmd("InsertEnter", {
    group = group,
    callback = function()
      apply_font("insert")
    end,
  })
  apply_font("normal")
end

schedule()

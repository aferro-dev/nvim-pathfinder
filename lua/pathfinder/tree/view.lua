local M = {}
local api = vim.api
local context = require('pathfinder.tree.context')
local ns = api.nvim_create_namespace('pathfinder')

local function fit(text, width)
  if vim.fn.strdisplaywidth(text) > width then
    while vim.fn.strdisplaywidth(text .. '…') > width do
      text = vim.fn.strcharpart(text, 0, vim.fn.strchars(text) - 1)
    end
    text = text .. '…'
  end
  return text .. string.rep(' ', width - vim.fn.strdisplaywidth(text))
end

local function connector(column, row)
  local edges = column.edges
  local low, high = 1, #edges
  while low <= high do
    local mid = math.floor((low + high) / 2)
    if edges[mid].last_row < row then low = mid + 1 else high = mid - 1 end
  end
  local parent = edges[low]
  if not parent or row < parent.first_row then return '   ' end
  local child = context.state.columns[parent.depth + 1].byrow[row]
  child = child and child.parent == parent
  if parent.first_row == parent.last_row then return '── ' end
  if row == parent.map_row then
    if row == parent.first_row then return '─┬─' end
    if row == parent.last_row then return '─┴─' end
    return child and '─┼─' or '─┤ '
  end
  if child then
    if row == parent.first_row then return ' ╭─' end
    if row == parent.last_row then return ' ╰─' end
    return ' ├─'
  end
  return ' │ '
end

function M.dimensions(origin)
  origin = origin or context.state.origin
  local height = api.nvim_win_get_height(origin)
  local config = { relative = 'win', win = origin, row = 0, col = 0,
    width = math.max(1, api.nvim_win_get_width(origin)),
    height = math.max(1, height), style = 'minimal', border = 'none', zindex = 50 }
  if height >= 3 then
    config.height = height - 1
    config.border = { '', '', '', '', '', { ' ', 'PathfinderNormal' }, '', '' }
    config.footer = {
      { ' D ', 'PathfinderKey' }, { 'database · ', 'PathfinderMuted' },
      { 'zR/zM ', 'PathfinderKey' }, { 'expand/collapse all · ', 'PathfinderMuted' },
      { 'q ', 'PathfinderKey' }, { 'close ', 'PathfinderMuted' },
    }
    config.footer_pos = 'center'
  end
  return config
end

function M.render(target, center)
  local s = context.state
  local selected = s.nodes[target] or (s.selected and s.nodes[s.selected.path]) or s.columns[1][1]
  s.selected = selected
  api.nvim_win_set_config(s.win, M.dimensions())
  local height = api.nvim_win_get_height(s.win)
  local width = api.nvim_win_get_width(s.win)
  local leftcol = api.nvim_win_call(s.win, function() return vim.fn.winsaveview().leftcol end)
  local map_width = 0
  for _, column in ipairs(s.columns) do map_width = map_width + column.width + 2 end
  map_width = map_width + (#s.columns - 1) * 3
  local pad_x = math.max(0, math.floor((width - map_width) / 2))
  s.pad_y = math.max(0, math.floor((height - s.total_rows) / 2))
  local top = s.top or 1
  if center or selected.map_row < top or selected.map_row >= top + height then
    top = selected.map_row - math.floor(height / 2)
  end
  s.top = math.max(1, math.min(top, math.max(1, s.total_rows - height + 1)))
  local lines, marks, separators = {}, {}, {}
  local ancestors, ancestor = {}, selected.parent
  while ancestor do ancestors[ancestor] = true; ancestor = ancestor.parent end
  for _ = 1, s.pad_y do lines[#lines + 1] = '' end
  for screen_row = s.pad_y + 1, math.min(height, s.pad_y + s.total_rows - s.top + 1) do
    local row = s.top + screen_row - 1 - s.pad_y
    local text = string.rep(' ', pad_x)
    for depth, column in ipairs(s.columns) do
      local node = column.byrow[row]
      local start = #text
      local content = node and node.text or ''
      local rounded = node and (node.dir or node == selected)
      local left, right = rounded and '' or ' ', rounded and '' or ' '
      local fitted = fit(content, column.width)
      local label = rounded and fitted or fitted:gsub(' +$', '')
      local tail = column.width - vim.fn.strdisplaywidth(label)
      text = text .. left .. label .. right
      local label_end = #text
      text = text .. string.rep(' ', tail)
      if node then
        node.row, node.col, node.end_col = screen_row, start, label_end
        node.cursor_col = start + #left
        local group = node == selected and 'PathfinderSelected'
          or ancestors[node] and 'PathfinderAncestor' or node.dir and 'PathfinderDirectory' or nil
        if group then
          marks[#marks + 1] = { screen_row - 1, start + #left, label_end - #right, group }
          local edge = node == selected and 'PathfinderSelectedEdge'
            or ancestors[node] and 'PathfinderAncestorEdge' or 'PathfinderDirectoryEdge'
          marks[#marks + 1] = { screen_row - 1, start, start + #left, edge }
          marks[#marks + 1] = { screen_row - 1, label_end - #right, label_end, edge }
        end
        local icon_start = node.cursor_col + #(node.dir and (node.open and '⌄ ' or '› ') or '  ')
        if node.glyph ~= '' and node.icon_hl then
          marks[#marks + 1] = { screen_row - 1, icon_start, icon_start + #node.glyph,
            node.icon_hl }
        end
        if s.search_query and s.search_query ~= '' then
          local first, last = node.name:lower():find(s.search_query, 1, true)
          if first then
            local name_start = icon_start + #node.glyph
            local match_start = name_start + first - 1
            local match_end = math.min(name_start + last, start + #left + #label)
            if match_start < match_end then
              marks[#marks + 1] = { screen_row - 1, match_start, match_end, 'PathfinderSearch' }
            end
          end
        end
        local previous = column.byrow[row - 1]
        if not node.dir and previous and not previous.dir and previous.parent ~= node.parent then
          separators[#separators + 1] = { screen_row - 1, node.cursor_col }
        end
      end
      if depth < #s.columns then
        local edge_start = #text
        text = text .. connector(column, row)
        marks[#marks + 1] = { screen_row - 1, edge_start, #text, 'PathfinderConnector' }
      end
    end
    lines[#lines + 1] = text
  end
  while #lines < height do lines[#lines + 1] = '' end
  vim.bo[s.buf].modifiable = true
  api.nvim_buf_set_lines(s.buf, 0, -1, false, lines)
  api.nvim_buf_clear_namespace(s.buf, ns, 0, -1)
  for _, mark in ipairs(marks) do
    api.nvim_buf_set_extmark(s.buf, ns, mark[1], mark[2], { end_col = mark[3], hl_group = mark[4], hl_mode = 'combine' })
  end
  for _, separator in ipairs(separators) do
    api.nvim_buf_set_extmark(s.buf, ns, separator[1], separator[2], {
      virt_text = { { '▔', 'PathfinderConnector' } },
      virt_text_pos = 'overlay',
      hl_mode = 'combine',
    })
  end
  vim.bo[s.buf].modifiable = false
  local selected_line = lines[selected.row]
  local left = vim.fn.strdisplaywidth(selected_line:sub(1, selected.col))
  local right = vim.fn.strdisplaywidth(selected_line:sub(1, selected.end_col))
  if center then
    local cursor = vim.fn.strdisplaywidth(selected_line:sub(1, selected.cursor_col))
    leftcol = math.max(0, cursor - math.floor(width / 2))
  elseif left < leftcol or right > leftcol + width then
    local cursor = vim.fn.strdisplaywidth(selected_line:sub(1, selected.cursor_col))
    leftcol = math.max(0, cursor - math.floor(width / 2), right - width)
    if right - left <= width then leftcol = math.min(leftcol, left) end
  end
  api.nvim_win_set_cursor(s.win, { selected.row, selected.cursor_col })
  api.nvim_win_call(s.win, function() vim.fn.winrestview({ topline = 1, leftcol = leftcol }) end)
end

return M

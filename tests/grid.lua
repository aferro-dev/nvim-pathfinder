vim.opt.runtimepath:prepend(vim.fn.getcwd())
local p = require('pathfinder')
local root = vim.fn.tempname()
vim.fn.mkdir(root .. '/apps/backend/scripts', 'p')
vim.fn.mkdir(root .. '/apps/backend/src/app', 'p')
vim.fn.mkdir(root .. '/apps/web', 'p')
for _, name in ipairs({ 'seed-entries.ts', 'seed-food.ts', 'seed-preparations.ts' }) do
  vim.fn.writefile({}, root .. '/apps/backend/scripts/' .. name)
end
vim.fn.writefile({}, root .. '/apps/backend/src/index.ts')
vim.cmd.edit(root .. '/apps/backend/scripts/seed-food.ts')
p.open({ root = root })
local function has(name)
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local line = vim.api.nvim_get_current_line():sub(col + 1)
  assert(line:find(name, 1, true), line .. ' expected ' .. name)
end
local function contents() return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n') end
has('seed-food.ts')
assert(not contents():find('index.ts', 1, true)) -- src starts collapsed
p.horizontal(1); has('apps/') -- deepest level wraps to the first
p.close()
vim.cmd.edit(root .. '/apps/backend/scripts/seed-food.ts')
p.open({ root = root })
local original_col = vim.api.nvim_win_get_cursor(0)[2]
p.parent(); has('scripts/')
assert(vim.api.nvim_win_get_cursor(0)[2] < original_col)
p.vertical(1); has('src/')
p.horizontal(1); has('app/') -- right expands a collapsed directory and enters it
p.parent(); has('src/')
local map = contents()
-- On a roomy terminal, both axes center the map rather than pinning it top-left.
vim.o.columns = 180
vim.o.lines = 60
vim.api.nvim_exec_autocmds('VimResized', {})
local centered = vim.api.nvim_buf_get_lines(0, 0, -1, false)
local first_content
for i, line in ipairs(centered) do
  if line:find('%S') then first_content = i; assert(line:match('^    ')); break end
end
assert(first_content and first_content > 1)
local config = vim.api.nvim_win_get_config(0)
assert(vim.api.nvim_eval_statusline(vim.wo.winbar, { winid = vim.api.nvim_get_current_win(), use_winbar = true })
  .str:match('^%s*(.-)%s*$') == vim.fs.basename(root))
assert(not vim.wo.winbar:find('expand/collapse all', 1, true))
assert(config.footer[4][1] == 'expand/collapse all · ')

assert(map:find('index.ts', 1, true))
for _, name in ipairs({ 'scripts/', 'src/', 'app/', 'seed-food.ts' }) do
  local _, count = map:gsub(vim.pesc(name), '')
  assert(count == 1, name .. ' duplicated')
end
p.activate(); has('src/') -- close through Enter
assert(not contents():find('index.ts', 1, true))
p.activate(); has('app/')
p.vertical(-1); has('seed-preparations.ts') -- same depth, different parent
p.vertical(-1); has('seed-food.ts')
p.vertical(-1); has('seed-entries.ts')
p.parent(); has('scripts/')
p.set_expanded(false)
assert(not contents():find('seed-', 1, true))
p.set_expanded(true); has('seed-entries.ts')
p.parent(); has('scripts/')
assert(contents():find('seed-food.ts', 1, true))
p.refresh(); has('scripts/')
assert(contents():find('seed-food.ts', 1, true))
p.set_expanded(false)
p.refresh()
assert(not contents():find('seed-food.ts', 1, true))
-- Refresh handles removed selection without leaving stale cursor geometry.
vim.fn.delete(root .. '/apps/backend/scripts', 'rf')
p.refresh()
p.close()
-- Down from nixvim.nix opens plugin and selects its child automatically.
local navigation = root .. '/navigation'
for _, name in ipairs({ 'nix', 'plugin', 'tests', 'z-empty' }) do vim.fn.mkdir(navigation .. '/' .. name, 'p') end
for _, name in ipairs({ 'nix/nixvim.nix', 'plugin/pathfinder.lua', 'tests/grid.lua', 'README.md' }) do
  vim.fn.writefile({}, navigation .. '/' .. name)
end
vim.cmd.edit(navigation .. '/nix/nixvim.nix')
p.open({ root = navigation })
local depth_col = vim.api.nvim_win_get_cursor(0)[2]
p.vertical(1); has('pathfinder.lua')
p.parent(); has('plugin/')
p.horizontal(1); has('pathfinder.lua')
p.vertical(1); has('grid.lua')
p.vertical(1); has('nixvim.nix') -- wrap without falling back to a shallower node
assert(require('pathfinder.tree.model').current().depth == 2)
p.vertical(-1); has('grid.lua')
p.close()
-- The same behavior applies upwards into an initially collapsed branch.
vim.cmd.edit(navigation .. '/plugin/pathfinder.lua')
p.open({ root = navigation })
assert(not contents():find('nixvim.nix', 1, true))
p.vertical(-1); has('nixvim.nix')
p.close()
-- Bulk actions traverse closed descendants, preserve selection, and honor filters.
vim.fn.mkdir(navigation .. '/plugin/nested/deeper', 'p')
vim.fn.writefile({}, navigation .. '/plugin/nested/deeper/leaf.lua')
vim.fn.mkdir(navigation .. '/.git/hidden', 'p')
vim.fn.writefile({}, navigation .. '/.git/hidden/secret.txt')
vim.uv.fs_symlink(navigation, navigation .. '/plugin/cycle', { dir = true })
vim.cmd.edit(navigation .. '/plugin/pathfinder.lua')
p.open({ root = navigation })
p.expand_all(); has('pathfinder.lua')
assert(contents():find('leaf.lua', 1, true))
assert(not contents():find('secret.txt', 1, true))
p.collapse_all(); has('plugin/')
assert(not contents():find('pathfinder.lua', 1, true))
p.set_expanded(true); has('nested/')
assert(not contents():find('leaf.lua', 1, true)) -- hidden descendants were collapsed too
p.expand_all(); has('nested/')
assert(contents():find('leaf.lua', 1, true))
assert(vim.fn.maparg('zR', 'n', false, true).desc == 'Expand all nodes')
assert(vim.fn.maparg('zM', 'n', false, true).desc == 'Collapse all nodes')
p.close()
-- Offscreen nodes must not retain clickable cursor positions after scrolling.
for i = 1, 80 do vim.fn.writefile({}, root .. '/' .. string.format('%03d.txt', i)) end
vim.cmd.edit(root .. '/080.txt')
p.open({ root = root })
has('080.txt')
p.vertical(-1); has('079.txt')
for _ = 1, 60 do p.vertical(-1) end
has('019.txt')
p.vertical(1); has('020.txt')
p.center(); has('020.txt') -- near the beginning, centering respects map boundaries
for _ = 1, 20 do p.vertical(1) end
has('040.txt')
local center_map = vim.fn.maparg('zz', 'n', false, true)
assert(center_map.desc == 'Center selected node')
center_map.callback()
has('040.txt')
assert(vim.api.nvim_win_get_cursor(0)[1] == math.floor(vim.api.nvim_win_get_height(0) / 2) + 1)
p.vertical(1); has('041.txt')
p.close()
vim.cmd.edit(navigation .. '/plugin/nested/deeper/leaf.lua')
p.open({ root = navigation })
vim.o.columns = 20
vim.api.nvim_exec_autocmds('VimResized', {})
p.center(); has('leaf.lua')
local view = vim.fn.winsaveview()
assert(view.leftcol > 0)
assert(vim.fn.virtcol('.') - 1 - view.leftcol == math.floor(vim.api.nvim_win_get_width(0) / 2))
p.close()
-- At the outer column, either horizontal direction can enter the nearest branch.
local boundary = root .. '/boundary'
vim.fn.mkdir(boundary .. '/scripts', 'p')
vim.fn.mkdir(boundary .. '/z-empty', 'p')
for _, name in ipairs({ 'scripts/first.lua', 'scripts/last.lua', 'AGENTS.md' }) do
  vim.fn.writefile({}, boundary .. '/' .. name)
end
vim.cmd.edit(boundary .. '/AGENTS.md')
p.open({ root = boundary })
has('AGENTS.md')
p.horizontal(-1); has('last.lua')
p.parent(); has('scripts/')
p.close()
vim.cmd.edit(boundary .. '/AGENTS.md')
p.open({ root = boundary })
p.horizontal(1); has('last.lua')
p.close()
-- The fallback follows nested branches through any number of closed levels.
local recursive = root .. '/recursive'
vim.fn.mkdir(recursive .. '/scripts/nested/deeper', 'p')
vim.fn.writefile({}, recursive .. '/scripts/nested/deeper/last.lua')
vim.fn.writefile({}, recursive .. '/nvim.log')
vim.cmd.edit(recursive .. '/nvim.log')
p.open({ root = recursive })
p.horizontal(-1); has('last.lua')
p.horizontal(-1); has('deeper/')
p.horizontal(-1); has('nested/')
p.horizontal(-1); has('scripts/')
p.close()
vim.cmd.edit(recursive .. '/nvim.log')
p.open({ root = recursive })
p.horizontal(1); has('nested/')
p.horizontal(1); has('deeper/')
p.horizontal(1); has('last.lua')
p.horizontal(1); has('scripts/') -- deepest wraps back to depth one
p.close()
-- Repeated Right crosses parent levels and keeps uncovering nested branches.
local repeated = root .. '/repeated'
vim.fn.mkdir(repeated .. '/lua/pathfinder/tree', 'p')
vim.fn.mkdir(repeated .. '/scripts', 'p')
vim.fn.mkdir(repeated .. '/tests', 'p')
for _, name in ipairs({ 'lua/pathfinder/tree/view.lua', 'lua/pathfinder/database.lua', 'lua/pathfinder/viewport.lua', 'scripts/seed.lua', 'tests/theme.lua', 'nvim.log' }) do
  vim.fn.writefile({}, repeated .. '/' .. name)
end
vim.cmd.edit(repeated .. '/nvim.log')
p.open({ root = repeated })
p.horizontal(1); has('theme.lua')
p.horizontal(1); has('viewport.lua') -- next depth, even in another branch
p.horizontal(1); has('view.lua')
p.horizontal(1); has('lua/') -- depth wraps rather than staying on a leaf
local selected = require('pathfinder.tree.model').current
for _ = 1, 6 do
  local depth = selected().depth
  for _ = 1, 20 do p.vertical(1); assert(selected().depth == depth) end
  for _ = 1, 20 do p.vertical(-1); assert(selected().depth == depth) end
  p.horizontal(1)
  assert(selected().depth == depth % 4 + 1)
end
p.close()
vim.fn.delete(root, 'rf')
print('Tree map navigation passed')
vim.cmd('qa!')

local marklive = require('marklive')

local function render_markdown(lines)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.bo.filetype = 'markdown'
  marklive.setup({ render_delay = 0 })
  vim.wait(50)
  return marklive.namespace
end

local function find_checkbox(namespace, row)
  local extmarks = vim.api.nvim_buf_get_extmarks(0, namespace, { row, 0 }, { row, -1 }, {
    details = true,
  })
  for _, extmark in ipairs(extmarks) do
    if extmark[4].conceal == '' then
      return extmark
    end
  end
end

local function screen_text(lnum, width)
  local pos = vim.fn.screenpos(0, lnum, 1)
  local cells = {}
  for col = pos.col, pos.col + width - 1 do
    table.insert(cells, vim.fn.screenstring(pos.row, col))
  end
  return table.concat(cells)
end

describe('empty task marker rendering', function()
  local highlighter
  local original_list
  local original_listchars

  local function enable_link_conceal()
    local parser = vim.treesitter.get_parser(0, 'markdown')
    parser:parse(true)
    highlighter = vim.treesitter.highlighter.new(parser, {
      queries = {
        markdown = '',
        markdown_inline = [[
          (shortcut_link
            [ "[" "]" ] @conceal
            (#set! conceal ""))
        ]],
      },
    })
    vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(0), 0 })
    vim.cmd('redraw!')
  end

  before_each(function()
    vim.cmd('enew!')
    vim.bo.swapfile = false
    original_list = vim.wo.list
    original_listchars = vim.wo.listchars
  end)

  after_each(function()
    if highlighter then
      highlighter:destroy()
      highlighter = nil
    end
    vim.wo.list = original_list
    vim.wo.listchars = original_listchars
  end)

  it('shows bullets and empty checkboxes over Tree-sitter link conceals', function()
    local namespace = render_markdown({
      '- [ ] ',
      '- [ ]',
      '- [x] ',
      '- [X]   ',
      '- [ ] Task',
      '',
      'cursor',
    })
    enable_link_conceal()

    assert.is_not_nil(find_checkbox(namespace, 0))
    for row, icon in ipairs({ '', '', '󰄲', '󰄲', '' }) do
      assert.are.equal(' ' .. icon, screen_text(row, 3))
    end
  end)

  it('keeps the checkbox visible when task content is deleted', function()
    render_markdown({ '- [ ] Task', '', 'cursor' })
    enable_link_conceal()
    assert.are.equal('  Task', screen_text(1, 8))

    vim.api.nvim_buf_set_lines(0, 0, 1, false, { '- [ ] ' })
    marklive.render()
    vim.wait(50)
    vim.cmd('redraw!')

    assert.are.equal(' ', screen_text(1, 3))
  end)

  it('keeps icon padding blank when trailing whitespace is visible', function()
    local lines = {
      '- [ ] Task',
      '- [ ] ',
      '- [ ]   ',
      '- [ ]\t',
      '- [x] Task',
      '- [x] ',
      '- [X]   ',
      '',
      'plain ',
      'cursor',
    }
    render_markdown(lines)
    enable_link_conceal()
    vim.wo.list = true
    vim.wo.listchars = 'tab:» ,trail:▫'
    vim.cmd('redraw!')

    for row, icon in ipairs({ '', '', '', '', '󰄲', '󰄲', '󰄲' }) do
      assert.are.equal(' ' .. icon .. ' ', screen_text(row, 4))
    end
    assert.are.equal('plain▫', screen_text(9, 6))
    assert.are.same(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    assert.is_true(vim.wo.list)
    assert.are.equal('tab:» ,trail:▫', vim.wo.listchars)
  end)

  it('shows trailing whitespace again when editing an empty task', function()
    render_markdown({ '- [ ] ', '', 'cursor' })
    enable_link_conceal()
    vim.wo.list = true
    vim.wo.listchars = 'trail:▫'
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    vim.cmd('redraw!')

    assert.are.equal('- [ ]▫', screen_text(1, 6))

    vim.api.nvim_win_set_cursor(0, { 3, 0 })
    vim.cmd('redraw!')

    assert.are.equal('  ', screen_text(1, 4))
  end)

  it('does not turn plain text or code blocks into empty tasks', function()
    local namespace = render_markdown({
      '- [ ] ',
      '',
      '[ ]',
      '',
      '```markdown',
      '- [ ] ',
      '```',
      '',
      '    - [ ] ',
    })

    assert.is_not_nil(find_checkbox(namespace, 0))
    for _, row in ipairs({ 2, 5, 8 }) do
      assert.is_nil(find_checkbox(namespace, row))
    end
  end)
end)

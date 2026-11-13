local marklive = require('marklive')

describe('table column insertion', function()
  local original_config
  local original_notify
  local notifications
  local lines = {
    '| 类型 | gitsigns | igit.nvim | 文件名 |',
    '| :--- | :---: | ---: | --- |',
    '| 新增 | 完成 | ✓ | #7BC491 |',
    '| 删除 | | | |',
  }

  local insertions = {
    {
      name = 'right',
      insert = marklive.table_insert_col_right,
      expected = {
        { '类型', 'gitsigns', '', 'igit.nvim', '文件名' },
        { ':-', ':-:', ':-:', '-:', '-' },
        { '新增', '完成', '', '✓', '#7BC491' },
        { '删除', '', '', '', '' },
      },
    },
    {
      name = 'left',
      insert = marklive.table_insert_col_left,
      expected = {
        { '类型', '', 'gitsigns', 'igit.nvim', '文件名' },
        { ':-', ':-:', ':-:', '-:', '-' },
        { '新增', '', '完成', '✓', '#7BC491' },
        { '删除', '', '', '', '' },
      },
    },
  }

  local function set_table(table_lines, row, needle)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, table_lines)
    local col = needle and assert(table_lines[row]:find(needle, 1, true)) - 1 or 0
    vim.api.nvim_win_set_cursor(0, { row, col })
  end

  local function assert_table(expected, start_row)
    assert.are.same({}, notifications)
    start_row = start_row or 1
    local actual_lines =
      vim.api.nvim_buf_get_lines(0, start_row - 1, start_row - 1 + #expected, false)
    assert.are.equal(#expected, #actual_lines)
    local actual = {}
    local width = vim.fn.strdisplaywidth(actual_lines[1])
    for row, line in ipairs(actual_lines) do
      assert.are.equal(width, vim.fn.strdisplaywidth(line))
      local parts = vim.split(line, '|', { plain = true })
      local cells = {}
      for col = 2, #parts - 1 do
        local text = vim.trim(parts[col])
        cells[#cells + 1] = row == 2 and text:gsub('%-+', '-') or text
      end
      actual[row] = cells
    end
    assert.are.same(expected, actual)
  end

  before_each(function()
    vim.cmd('enew!')
    vim.bo.swapfile = false
    vim.bo.filetype = 'markdown'
    original_config = marklive.config
    marklive.config = vim.deepcopy(require('marklive.config'))
    original_notify = vim.notify
    notifications = {}
    vim.notify = function(message)
      notifications[#notifications + 1] = message
    end
  end)

  after_each(function()
    marklive.config = original_config
    vim.notify = original_notify
  end)

  for _, insertion in ipairs(insertions) do
    for _, context in ipairs({
      { name = 'header', row = 1, needle = 'gitsigns' },
      { name = 'separator', row = 2, needle = ':---:' },
      { name = 'body', row = 3, needle = '完成' },
    }) do
      it('inserts a column ' .. insertion.name .. ' from the ' .. context.name, function()
        set_table(lines, context.row, context.needle)

        insertion.insert()

        assert_table(insertion.expected)
        assert.are.equal(#lines, vim.api.nvim_buf_line_count(0))
      end)
    end

    it('inserts a column ' .. insertion.name .. ' in a header-only table', function()
      set_table({ lines[1], lines[2] }, 1, 'gitsigns')

      insertion.insert()

      assert_table({ insertion.expected[1], insertion.expected[2] })
      assert.are.equal(2, vim.api.nvim_buf_line_count(0))
    end)

    it('rejects insertion ' .. insertion.name .. ' outside a table column', function()
      local indented = { '  ' .. lines[1], '  ' .. lines[2], '  ' .. lines[3] }
      set_table(indented, 1)

      insertion.insert()

      assert.are.same(indented, vim.api.nvim_buf_get_lines(0, 0, -1, false))
      assert.are.same({ 'Cannot locate current table column' }, notifications)
    end)

    it('rejects insertion ' .. insertion.name .. ' outside a table', function()
      set_table({ 'plain text' }, 1)

      insertion.insert()

      assert.are.same({ 'plain text' }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
      assert.are.same({ 'Current line is not a markdown table row' }, notifications)
    end)

    it('respects disabled table actions when inserting ' .. insertion.name, function()
      set_table(lines, 1, 'gitsigns')
      marklive.config.action.table.enable = false

      insertion.insert()

      assert.are.same(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false))
      assert.are.same({ 'Table action is disabled by config' }, notifications)
    end)
  end

  it('inserts before the first header column and preserves left alignment', function()
    set_table(lines, 1, '类型')

    marklive.table_insert_col_left()

    assert_table({
      { '', '类型', 'gitsigns', 'igit.nvim', '文件名' },
      { ':-', ':-', ':-:', '-:', '-' },
      { '', '新增', '完成', '✓', '#7BC491' },
      { '', '删除', '', '', '' },
    })
  end)

  it('appends after the last header column and preserves default alignment', function()
    set_table(lines, 1, '文件名')

    marklive.table_insert_col_right()

    assert_table({
      { '类型', 'gitsigns', 'igit.nvim', '文件名', '' },
      { ':-', ':-:', '-:', '-', '-' },
      { '新增', '完成', '✓', '#7BC491', '' },
      { '删除', '', '', '', '' },
    })
  end)

  it('copies right alignment when inserting from the header', function()
    set_table(lines, 1, 'igit.nvim')

    marklive.table_insert_col_right()

    assert_table({
      { '类型', 'gitsigns', 'igit.nvim', '', '文件名' },
      { ':-', ':-:', '-:', '-:', '-' },
      { '新增', '完成', '✓', '', '#7BC491' },
      { '删除', '', '', '', '' },
    })
  end)

  it('preserves indentation and surrounding text while filling short body rows', function()
    local surrounding = {
      'before',
      '',
      '  ' .. lines[1],
      '  ' .. lines[2],
      '  | 新增 |',
      '',
      'after',
    }
    set_table(surrounding, 3, 'gitsigns')

    marklive.table_insert_col_right()

    assert_table({
      { '类型', 'gitsigns', '', 'igit.nvim', '文件名' },
      { ':-', ':-:', ':-:', '-:', '-' },
      { '新增', '', '', '', '' },
    }, 3)
    local result = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    assert.are.equal(#surrounding, #result)
    assert.are.same({ 'before', '' }, { result[1], result[2] })
    assert.are.same({ '', 'after' }, { result[6], result[7] })
    for row = 3, 5 do
      assert.are.equal('  |', result[row]:sub(1, 3))
    end
  end)

  for _, action_name in ipairs({
    'table_insert_row_below',
    'table_insert_row_above',
    'table_move_row_down',
    'table_move_row_up',
    'table_delete_row',
  }) do
    it('keeps header and separator rows protected from ' .. action_name, function()
      for row = 1, 2 do
        set_table(lines, row)
        notifications = {}

        marklive[action_name]()

        assert.are.same(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false))
        assert.are.same({ 'Cursor must be on table body row' }, notifications)
      end
    end)
  end
end)

-- 三池任务法：按"当下精力"挑任务，保证任何状态下都有事可做。
--
--   attack   攻坚池  还没开始、难、模糊        → 精力充沛、有整块时间时做
--   explore  梳理池  做了一部分，思路还没理清  → 精力中等、适合思考时做
--   finish   收尾池  思路已清，只剩具体执行    → 累了、碎片时间也能做
--
-- 池 = 标签（与 TODO 状态正交，NEXT / HOLD / WAITING 照常用）。
-- 任务可以放在任何 .org 文件里，Agenda 的 p 视图会按池汇总。
--
-- 流转标准：
--   attack  → explore  已经动手，有了第一个具体产出
--   explore → finish   能把剩余工作写成一份"不用动脑"的清单
--   finish  → explore  收尾时冒出新问题，允许倒退
--
-- 本模块由 plugins/orgmode.lua 引用，不单独加载。

local M = {}

M.pools = {
  { tag = "attack", key = "a", name = "攻坚池", hint = "还没开始 / 难，精力充沛时做" },
  { tag = "explore", key = "b", name = "梳理池", hint = "做了一部分，思路未清（建议 ≤ 3 个）" },
  { tag = "finish", key = "c", name = "收尾池", hint = "写得出剩余清单了，累了也能做" },
}

M.tags = vim.tbl_map(function(p)
  return p.tag
end, M.pools)

-- 每个任务正文里的三行"停车笔记"，切走前更新，切回来不用重新进入状态
local NOTE_FIELDS = { "下一步", "停在哪", "卡点" }

-- ---------------------------------------------------------
-- Agenda：<leader>oa 然后按 p，一屏看到三个池
-- ---------------------------------------------------------
function M.agenda_command()
  local types = {}
  for _, p in ipairs(M.pools) do
    table.insert(types, {
      type = "tags_todo",
      match = p.tag,
      org_agenda_overriding_header = string.format("%s %s  —  %s", p.key:upper(), p.name, p.hint),
      org_agenda_remove_tags = true,
      org_agenda_sorting_strategy = { "todo-state-up", "priority-down" },
    })
  end
  return { description = "三池任务视图", types = types }
end

-- ---------------------------------------------------------
-- Capture：<leader>oc 然后 p + a/b/c，直接建到对应池里
-- ---------------------------------------------------------
function M.capture_template(target)
  local body = {}
  for _, field in ipairs(NOTE_FIELDS) do
    table.insert(body, string.format("  - %s：", field))
  end
  local subtemplates = {}
  for _, p in ipairs(M.pools) do
    subtemplates[p.key] = {
      description = p.name,
      template = string.format("* TODO %%? :%s:\n%s\n  %%u", p.tag, table.concat(body, "\n")),
      target = target,
    }
  end
  return { description = "三池任务", subtemplates = subtemplates }
end

-- ---------------------------------------------------------
-- 缓冲区工具函数
-- ---------------------------------------------------------
local function is_heading(line)
  return line:match("^%*+%s") ~= nil
end

-- 光标所在任务的标题行号（1 起），以及它正文的最后一行（不含子标题）
local function current_section()
  local buf_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local head
  for i = row, 1, -1 do
    if is_heading(buf_lines[i]) then
      head = i
      break
    end
  end
  if not head then
    return nil
  end
  local last = #buf_lines
  for i = head + 1, #buf_lines do
    if is_heading(buf_lines[i]) then
      last = i - 1
      break
    end
  end
  return head, last, buf_lines
end

-- ---------------------------------------------------------
-- <leader>om：把当前任务移到另一个池（只替换池标签，其他标签保留）
-- ---------------------------------------------------------
function M.move_to_pool()
  local headline = require("orgmode.api").current():get_closest_headline()
  if not headline then
    vim.notify("光标不在任何任务标题下", vim.log.levels.WARN)
    return
  end

  local current
  for _, t in ipairs(headline.tags) do
    if vim.tbl_contains(M.tags, t) then
      current = t
    end
  end

  vim.ui.select(M.pools, {
    prompt = "移到哪个池？",
    format_item = function(p)
      local mark = p.tag == current and "● " or "  "
      return string.format("%s%s %s  —  %s", mark, p.key:upper(), p.name, p.hint)
    end,
  }, function(choice)
    if not choice or choice.tag == current then
      return
    end
    local tags = vim.tbl_filter(function(t)
      return not vim.tbl_contains(M.tags, t)
    end, headline.tags)
    table.insert(tags, choice.tag)
    headline:set_tags(tags):next(function()
      vim.schedule(function()
        vim.notify("已移到 " .. choice.name)
      end)
    end)
  end)
end

-- ---------------------------------------------------------
-- <leader>oh：停车笔记。依次更新 下一步 / 停在哪 / 卡点，
-- 输入框里预填旧内容，直接回车 = 不改，<Esc> = 中止。缺的行会补上。
-- ---------------------------------------------------------
function M.park_note()
  local head, last, buf_lines = current_section()
  if not head then
    vim.notify("光标不在任何任务标题下", vim.log.levels.WARN)
    return
  end

  -- 找到已有的字段行
  local found = {}
  for i = head + 1, last do
    for _, field in ipairs(NOTE_FIELDS) do
      local value = buf_lines[i]:match("^%s*%- " .. field .. "：(.*)$")
      if value then
        found[field] = { lnum = i, value = value }
      end
    end
  end

  local results = {}

  local function write()
    -- 先改已有行，再把缺的行追加到正文最后一个非空行之后
    local missing = {}
    for _, field in ipairs(NOTE_FIELDS) do
      local text = string.format("  - %s：%s", field, results[field])
      if found[field] then
        vim.api.nvim_buf_set_lines(0, found[field].lnum - 1, found[field].lnum, false, { text })
      else
        table.insert(missing, text)
      end
    end
    if #missing > 0 then
      local insert_at = last
      while insert_at > head and vim.trim(buf_lines[insert_at]) == "" do
        insert_at = insert_at - 1
      end
      vim.api.nvim_buf_set_lines(0, insert_at, insert_at, false, missing)
    end
    vim.notify("停车笔记已更新")
  end

  local function ask(idx)
    local field = NOTE_FIELDS[idx]
    if not field then
      write()
      return
    end
    local old = found[field] and found[field].value or ""
    vim.ui.input({ prompt = field .. "：", default = old }, function(input)
      if input == nil then
        return -- <Esc>：整体放弃，不写入任何改动
      end
      results[field] = vim.trim(input)
      ask(idx + 1)
    end)
  end

  ask(1)
end

function M.setup_keymaps()
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("UserOrgPools", { clear = true }),
    pattern = "org",
    callback = function(ev)
      vim.keymap.set("n", "<leader>om", M.move_to_pool, { buffer = ev.buf, desc = "Move task to pool" })
      vim.keymap.set("n", "<leader>oh", M.park_note, { buffer = ev.buf, desc = "Update park note" })
    end,
  })
end

return M

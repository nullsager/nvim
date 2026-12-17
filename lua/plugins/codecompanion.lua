-- AI 助手：CodeCompanion（DeepSeek）
--
-- 需要环境变量 DEEPSEEK_API_KEY（写在 ~/.config/secrets.env 里，由 ~/.zshrc source，然后重开终端）。
-- 默认模型是官方稳定别名 `deepseek-flash`，会自动指向当前 Flash 版本；
-- 也可设置 DEEPSEEK_MODEL 固定到某个具体模型 ID。
-- 英文查词 / 翻译浮窗在 plugins/translate.lua。
--
-- 上下文怎么到 AI 手里（不用每次手动 #buffer / @tool）：
--   1. 规则文件：项目根目录的 AGENTS.md / CLAUDE.md 和 ~/.claude/CLAUDE.md 自动加载（插件默认行为）
--   2. 当前文件：新开 chat 时输入区预填 #{buffer}，之后它的改动以 diff 自动同步
--   3. 只读工具：每个 chat 默认挂上 @{explore}，AI 可自己读文件、搜代码、看 git 改动和诊断，无需确认
--   需要 AI 直接改文件 / 跑命令时，在消息里写 @{agent}（改动会先弹 diff 让你确认）。
--
-- 切换模型：chat 里按 `ga` 只影响当前对话；<leader>am 改默认模型（chat / inline / cmd 一起）。

local adapters = require("codecompanion.adapters")

local DEEPSEEK_MODEL = vim.env.DEEPSEEK_MODEL or "deepseek-flash"

-- 模型菜单，`ga` 和 <leader>am 共用。
-- 插件内置清单里的 deepseek-v4-flash / deepseek-chat / deepseek-reasoner
-- 现在都被 API 路由到 deepseek-flash，这里只列实际不同的模型。
local MODELS = {
  ["deepseek-flash"] = "DeepSeek Flash（自动跟随当前版本）",
  ["deepseek-v4-pro"] = "DeepSeek V4 Pro",
}
MODELS[DEEPSEEK_MODEL] = MODELS[DEEPSEEK_MODEL] or DEEPSEEK_MODEL

-- ---------------------------------------------------------
-- 系统提示词
-- ---------------------------------------------------------
-- 沿用插件默认的 system prompt（必须在 setup 之前取，setup 后读到的是这里的覆盖版），
-- 末尾追加回答风格。只约束风格不限字数：简单问题短答，复杂任务完整展开。
local default_system_prompt = require("codecompanion.config").interactions.chat.opts.system_prompt

local STYLE = [[

回答风格（优先于上面的规则）：
- 先给结论，不寒暄，不复述问题；篇幅与问题复杂度匹配，用户说"详细""展开"时再展开。
- 涉及项目代码时，先用可用的工具读相关文件再回答，不要凭文件名或猜测下结论。]]

-- ---------------------------------------------------------
-- 自定义提示词（也会出现在 <leader>aa 的菜单里）
-- ---------------------------------------------------------
local EXPLAIN_PROMPT = [[你在帮用户读代码。用户会给出选中的代码和它所在的文件。
- 结合所在文件和项目，说明这段代码做什么、为什么这样写、和周围代码怎么配合。
- 用到了项目里别处定义的函数或配置、只看当前文件理解不了时，才用工具去查，最多查 3 次。
- 不超过 200 字：先用一句话说清作用，再用最多 4 个要点讲关键细节或容易踩坑的地方。
- 不逐行翻译代码，不讲语言基础语法，不重复贴代码。]]

local COMMENT_PROMPT = [[给用户提供的代码添加简体中文注释，返回加好注释的完整代码。
- 代码本身不做任何改动：不改逻辑、命名、格式和缩进，也不删除已有注释。
- 函数、类、模块按该语言惯例写文档注释（Lua 用 LuaLS 的 ---@param / ---@return，Python 用 docstring，JS/TS 用 JSDoc，Rust 用 ///）。
- 只给不直观的逻辑加简短的行内注释，写"为什么"而不是复述代码；一眼能看懂的行不加注释。]]

-- 简要解释的用户消息：选中的代码 + 所在文件（太长时只取选区前后 150 行）
local function explain_message(context)
  local total = vim.api.nvim_buf_line_count(context.bufnr)
  local first, last = 1, total
  if total > 1500 then
    first, last = math.max(1, context.start_line - 150), math.min(total, context.end_line + 150)
  end
  local file = table.concat(vim.api.nvim_buf_get_lines(context.bufnr, first - 1, last, false), "\n")
  local path = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(context.bufnr), ":.")

  return ([[解释 %s 第 %d-%d 行的这段代码：

````%s
%s
````

所在文件（第 %d-%d 行，共 %d 行）：

````%s
%s
````]]):format(
    path,
    context.start_line,
    context.end_line,
    context.filetype,
    context.code,
    first,
    last,
    total,
    context.filetype,
    file
  )
end

-- 项目下一步：把 git 记录、未提交改动、文件列表直接附在消息里，AI 开口前就知道项目现状，
-- 不用先花几轮工具调用去摸索；AGENTS.md 由规则自动加载。
local NEXT_STEP_PROMPT = [[你在帮用户推进一个正在开发的项目。用户消息里附有 git 提交记录、未提交的改动和文件列表；项目根目录的 AGENTS.md（如果有）已作为规则提供给你。
- 先用一两句话说明项目目前做到哪一步。以代码为准，不只看提交信息，需要时用工具读相关文件。
- 发现上一步有遗漏或明显问题，先指出。
- 再给出下一步：一个能在一次专注工作内完成的小目标，拆成 3–5 个具体任务，写明每个任务改哪个文件、怎么验证做对了。
- AGENTS.md 里有路线图或进度记录时与之对照；没有的话，建议用户建一个。]]

-- 运行命令取输出；超过 max 行只保留前 max 行，失败返回 nil
local function run(cmd, max)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    return nil
  end
  local lines = vim.split(vim.trim(res.stdout), "\n")
  if max and #lines > max then
    local total = #lines
    lines = vim.list_slice(lines, 1, max)
    table.insert(lines, ("…（共 %d 行，只列前 %d 行）"):format(total, max))
  end
  return table.concat(lines, "\n")
end

local function next_step_message()
  local root = run({ "git", "rev-parse", "--show-toplevel" })
  if not root then
    return "当前目录不是 git 仓库，请先用工具了解项目结构，再建议下一步。"
  end
  local git = { "git", "-C", root }
  local function section(title, cmd, max)
    local out = run(vim.list_extend(vim.deepcopy(git), cmd), max)
    return ("%s：\n```\n%s\n```"):format(title, (out and out ~= "") and out or "（无）")
  end
  return table.concat({
    "下一步该做什么？项目根目录：" .. root,
    section("最近 20 次提交", { "log", "--oneline", "-20" }),
    section("未提交的改动", { "status", "--short" }, 50),
    section("改动统计", { "diff", "HEAD", "--stat" }, 50),
    section("项目文件", { "ls-files" }, 200),
  }, "\n\n")
end

require("codecompanion").setup({
  adapters = {
    http = {
      -- 用函数重新定义 deepseek，而不是 `adapters.http.extend`：
      -- extend 的补丁在 adapter 解析的最后一步才合并，会把
      -- `:CodeCompanionChat model=xxx` 显式指定的模型覆盖回 default。
      -- 其余参数沿用插件默认：思考模式开启，reasoning_effort = "max"。
      deepseek = function()
        local adapter = adapters.extend("deepseek", {
          schema = { model = { default = DEEPSEEK_MODEL } },
        })
        local choices = {}
        for model, name in pairs(MODELS) do
          choices[model] = {
            formatted_name = name,
            meta = { context_window = 1048576 },
            opts = { can_reason = true, can_use_tools = true },
          }
        end
        adapter.schema.model.choices = choices
        return adapter
      end,
    },
  },

  interactions = {
    chat = {
      adapter = "deepseek",
      tools = {
        groups = {
          -- 只读工具组：每个 chat 默认挂上（见下面 default_tools）
          explore = {
            description = "只读：读文件、按文件名 / 内容搜索、看 git 改动和 LSP 诊断",
            tools = { "read_file", "file_search", "grep_search", "get_changed_files", "get_diagnostics" },
            opts = { collapse_tools = true },
          },
        },
        -- 只读工具免确认（插件默认每次读文件 / 搜索都要手动批准）
        read_file = { opts = { require_approval_before = false } },
        grep_search = { opts = { require_approval_before = false } },
        opts = {
          default_tools = { "explore" },
        },
      },
      opts = {
        system_prompt = function(ctx)
          return default_system_prompt(ctx) .. STYLE
        end,
      },
    },
    inline = { adapter = "deepseek" },
    cmd = { adapter = "deepseek" },
  },

  prompt_library = {
    ["简要解释"] = {
      interaction = "chat",
      description = "结合所在文件和项目，用几句话解释选中的代码",
      opts = {
        alias = "brief",
        auto_submit = true,
        modes = { "v" },
        stop_context_insertion = true,
      },
      prompts = {
        { role = "system", content = EXPLAIN_PROMPT },
        { role = "user", content = explain_message, opts = { contains_code = true } },
      },
    },
    ["添加注释"] = {
      interaction = "inline",
      description = "给选中的代码补充注释，不改动代码本身",
      opts = {
        alias = "comment",
        auto_submit = true,
        modes = { "v" },
        placement = "replace",
        stop_context_insertion = true,
      },
      prompts = {
        { role = "system", content = COMMENT_PROMPT },
        {
          role = "user",
          content = function(context)
            return ("````%s\n%s\n````"):format(context.filetype, context.code)
          end,
          opts = { contains_code = true },
        },
      },
    },
    ["项目下一步"] = {
      interaction = "chat",
      description = "根据 git 记录、改动和文件列表，判断项目进度并给出下一步",
      opts = {
        alias = "next",
        auto_submit = true,
        modes = { "n" },
      },
      prompts = {
        { role = "system", content = NEXT_STEP_PROMPT },
        { role = "user", content = next_step_message },
      },
    },
  },

  display = {
    chat = {
      window = { width = 0.45 },
    },
  },

  opts = {
    language = "Simplified Chinese",
  },
})

-- ---------------------------------------------------------
-- 新开 chat 时预填 #{buffer}
-- ---------------------------------------------------------
-- 打开 chat 前所在的文件随第一条消息发给 AI，之后它的改动以 diff 形式自动同步。
-- 问题与当前文件无关时，发送前删掉这几个字即可。
-- 只对普通文件生效；超过 2000 行的大文件不预填，交给 AI 用工具按需读取。
-- 从 <leader>aa 菜单 / 快捷键触发的预设提示词自带上下文，不预填。
vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("UserCodeCompanionPrefill", { clear = true }),
  pattern = "CodeCompanionChatCreated",
  desc = "CodeCompanion: prefill #{buffer}",
  callback = function(ev)
    if ev.data.from_prompt_library then
      return
    end
    vim.schedule(function()
      local chat = require("codecompanion.interactions.chat").buf_get_chat(ev.data.bufnr)
      local src = chat and chat.buffer_context and chat.buffer_context.bufnr
      if not (src and vim.api.nvim_buf_is_valid(src)) then
        return
      end
      if vim.bo[src].buftype ~= "" or vim.api.nvim_buf_get_name(src) == "" then
        return
      end
      if vim.api.nvim_buf_line_count(src) > 2000 then
        return
      end
      -- 输入区是 chat buffer 的最后一行（空行），光标就停在那里
      local last = vim.api.nvim_buf_line_count(ev.data.bufnr)
      if vim.api.nvim_buf_get_lines(ev.data.bufnr, last - 1, last, false)[1] ~= "" then
        return
      end
      vim.api.nvim_buf_set_lines(ev.data.bufnr, last - 1, last, false, { "#{buffer} " })
      local win = vim.fn.bufwinid(ev.data.bufnr)
      if win ~= -1 then
        vim.api.nvim_win_set_cursor(win, { last, #"#{buffer} " })
      end
    end)
  end,
})

-- ---------------------------------------------------------
-- 模型切换
-- ---------------------------------------------------------

local function pick_model(on_choice)
  local models = vim.tbl_keys(MODELS)
  table.sort(models)
  vim.ui.select(models, {
    prompt = "DeepSeek 模型",
    format_item = function(model)
      return MODELS[model]
    end,
  }, function(model)
    if model then
      on_choice(model)
    end
  end)
end

-- 修改 chat / inline / cmd 的默认模型（当前会话内有效）
local function set_default_model(model)
  local cc_config = require("codecompanion.config")
  for _, interaction in ipairs({ "chat", "inline", "cmd" }) do
    cc_config.interactions[interaction].adapter = { name = "deepseek", model = model }
  end

  -- 如果当前缓冲区正好是一个 chat，顺手把它也切过去
  local chat = require("codecompanion.interactions.chat").buf_get_chat(0)
  if chat and chat:change_adapter("deepseek") then
    chat:change_model({ model = model })
  end

  vim.notify("CodeCompanion 默认模型：" .. MODELS[model])
end

-- ---------------------------------------------------------
-- 快捷键
-- ---------------------------------------------------------
-- 可视模式用 "x" 而不是 "v"：v 还包含 select 模式，补全片段占位符里
-- 敲空格（leader）会被当成映射前缀而卡住。

local function map(mode, lhs, rhs, desc)
  vim.keymap.set(mode, lhs, rhs, { silent = true, desc = desc })
end

map({ "n", "x" }, "<leader>aa", "<cmd>CodeCompanionActions<cr>", "CodeCompanion Actions")
map("n", "<leader>ac", "<cmd>CodeCompanionChat Toggle<cr>", "Toggle CodeCompanion Chat")
map("n", "<leader>an", "<cmd>CodeCompanionChat<cr>", "New CodeCompanion Chat")
map({ "n", "x" }, "<leader>ai", "<cmd>CodeCompanion<cr>", "CodeCompanion Inline")
map("x", "<leader>ad", "<cmd>CodeCompanionChat Add<cr>", "Add Selection to CodeCompanion Chat")
map("x", "<leader>ae", "<cmd>CodeCompanion /brief<cr>", "Explain Selected Code (Brief)")
map("x", "<leader>a/", "<cmd>CodeCompanion /comment<cr>", "Add Comments to Selection")
map("x", "<leader>af", "<cmd>CodeCompanion /fix<cr>", "Fix Selected Code")
map("x", "<leader>at", "<cmd>CodeCompanion /tests<cr>", "Generate Tests")
map("n", "<leader>ag", "<cmd>CodeCompanion /commit<cr>", "Generate Git Commit Message")
map("n", "<leader>ap", "<cmd>CodeCompanion /next<cr>", "Project Next Step")
map("n", "<leader>am", function()
  pick_model(set_default_model)
end, "Switch Default AI Model")

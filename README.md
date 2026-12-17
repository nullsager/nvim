# Neovim 个人配置手册

> 基于 **Neovim 0.12+** 的模块化配置，使用内置 `vim.pack` 管理插件。
> 面向 C/C++、Python 开发、Markdown 笔记（Obsidian）、Org mode 任务管理与 LaTeX 写作工作流，
> 集成 DeepSeek AI 助手（含英文查词 / 翻译）。

**Leader 键 = 空格（`<Space>`）**，按下后稍作停留会弹出 which-key 快捷键提示面板。

---

## 目录

- [一、配置结构](#一配置结构)
- [二、环境与依赖](#二环境与依赖)
- [三、插件清单与管理](#三插件清单与管理)
- [四、编辑器基础行为](#四编辑器基础行为)
- [五、快捷键速查表](#五快捷键速查表)
- [六、功能详解](#六功能详解)
- [七、自定义指南](#七自定义指南)
- [八、常见问题（FAQ）](#八常见问题faq)
- [九、备份与回滚](#九备份与回滚)

---

## 一、配置结构

```
~/.config/nvim/
├── init.lua                    入口：按顺序加载各模块，本身不含逻辑
├── README.md                   本文件
├── nvim-pack-lock.json         插件版本锁定文件（vim.pack 自动生成，勿手改）
├── nvim.log                    Neovim 运行日志（自动生成）
├── snippets/                   自定义代码片段（文件名 = filetype，如 org.json）
└── lua/
    ├── core/                   与插件无关的基础配置
    │   ├── options.lua         编辑器选项（含 Leader 键，必须最先加载）
    │   ├── keymaps.lua         通用快捷键、代码格式化（<leader>cf，走 LSP）
    │   ├── terminal.lua        底部终端切换（<C-\>）
    │   └── autocmds.lua        自动命令：fcitx5 输入法同步、恢复光标位置、复制高亮
    └── plugins/                每个插件一个文件，配置与其快捷键放在一起
        ├── init.lua            插件清单（vim.pack.add）+ 各插件模块的加载入口
        ├── which-key.lua       快捷键提示面板：modern 布局 / 图标规则 / 分组标签
        ├── mini.lua            mini.nvim 模块：配对 / 环绕 / 注释 / 对齐 / 关闭 buffer / 文件管理 / git / 状态栏 / 标签页
        ├── minuet.lua          AI 行内补全：minuet-ai（DeepSeek FIM，经 blink.cmp）
        ├── completion.lua      自动补全：blink.cmp
        ├── lsp.lua             LSP：clangd / pyright / ruff、诊断开关、导航键与项目 .venv
        ├── fzf.lua             模糊搜索：fzf-lua
        ├── treesitter.lua      语法高亮 / 折叠 / 缩进 / 语法对象
        ├── obsidian.lua        Obsidian 笔记 + 笔记元素快速插入
        ├── orgmode.lua         Org mode：任务 / 议程 / 速记
        ├── org-pools.lua       三池任务法：攻坚 / 梳理 / 收尾（由 orgmode.lua 引用）
        ├── codecompanion.lua   AI 助手（DeepSeek）：自动上下文、预设提示词、模型切换
        ├── translate.lua       英文查词 / 翻译浮窗（复用 CodeCompanion 的 deepseek adapter）
        ├── markdown.lua        Markdown 渲染：render-markdown
        └── latex.lua           LaTeX 写作：VimTeX + tectonic 编译 + zathura 预览
```

**加载顺序**（`init.lua`）：

```
core.options  →  core.keymaps  →  core.terminal  →  core.autocmds  →  plugins
```

`init.lua` 第一行先调用 `vim.loader.enable()`，缓存编译后的 Lua 模块以加快启动。
`core.options` 必须最先加载，因为 `vim.g.mapleader` 需要在所有快捷键映射之前设置；
插件配置放在最后，因为 `vim.pack.add` 会把插件目录加入 `runtimepath`。

---

## 二、环境与依赖

### 必需

| 依赖 | 用途 | 安装（Arch Linux） |
|------|------|---------------------|
| Neovim ≥ 0.12 | 本配置使用 `vim.pack`、`vim.lsp.enable` 等新 API | `sudo pacman -S neovim` |
| git | vim.pack 克隆插件 | `sudo pacman -S git` |
| fzf | fzf-lua 的后端 | `sudo pacman -S fzf` |
| Nerd Font | 显示补全图标、Markdown 标题图标 | 如 `ttf-jetbrainsmono-nerd`，并在终端中启用 |

### 语言服务器与格式化工具

| 工具 | 用途 | 当前状态 |
|------|------|----------|
| clangd | C/C++ LSP | 已安装 |
| pyright | Python LSP（`pyright-langserver`） | 已安装 |
| Python 3.12+ | Pyright 解析 Python 与项目依赖 | 已安装；项目建议提供 `.venv` |
| ruff | Python 格式化 / lint / 整理 import（以 LSP 方式运行 `ruff server`，需 ≥ 0.5） | 已安装 |

### 可选

| 依赖 | 用途 |
|------|------|
| fcitx5 + fcitx5-remote | 输入法状态自动切换（见 [fcitx5 输入法自动切换](#61-fcitx5-输入法自动切换)） |
| wl-clipboard / xclip | 系统剪贴板互通（`unnamedplus`） |
| `DEEPSEEK_API_KEY` 环境变量 | CodeCompanion 对话、英文查词 / 翻译与 minuet AI 补全共用（见 [CodeCompanion AI 助手](#68-codecompanion-ai-助手)） |
| tectonic | LaTeX 编译（VimTeX 的编译后端，基于 XeTeX；缺的宏包首次编译时自动下载，见 [6.13 节](#613-latex-写作vimtex)） |
| zathura + zathura-pdf-mupdf | LaTeX 的 PDF 预览与 SyncTeX 双向跳转 |
| biber | 只有 biblatex 用 biber 后端时才需要；传统的 `\bibliography{}` 由 tectonic 内置的 bibtex 处理 |
| C 编译器（cc / gcc / clang） | 首次启动时编译 Org 的 Treesitter parser（一次性，见 [Org mode 任务管理](#610-org-mode-任务管理)） |
| pandoc 或 emacs | Org 导出为 HTML / PDF 等格式（不用导出功能可忽略） |

---

## 三、插件清单与管理

### 插件清单（18 个）

| 插件 | 用途 |
|------|------|
| which-key.nvim | 快捷键提示面板：modern 布局 + 图标 + 分组标签（见 6.11 节） |
| mini.nvim | 模块集：图标、配对、环绕、注释、对齐、关闭 buffer、文件管理、git / diff、状态栏、标签页、动画（共 12 个模块），见 6.12 节 |
| blink.cmp（`1.*`） | 自动补全引擎 |
| blink-cmp-latex | LaTeX 命令补全源 |
| friendly-snippets | 代码片段集合 |
| minuet-ai.nvim | AI 行内补全（DeepSeek FIM），作为 blink.cmp 补全源，见 6.6 节 |
| nvim-lspconfig | LSP 官方配置集合 |
| fzf-lua | 模糊搜索 |
| obsidian.nvim | Obsidian 笔记库集成 |
| orgmode | Org mode：任务管理、议程（Agenda）、速记（Capture） |
| render-markdown.nvim | Markdown 实时渲染 |
| plenary.nvim | 通用 Lua 依赖库（codecompanion 需要） |
| treesitter-parser-registry | Treesitter parser 注册表 |
| nvim-treesitter | 语法分析：高亮 / 折叠 / 缩进 |
| nvim-treesitter-textobjects | 语法对象（函数、类、参数……） |
| nvim-treesitter-context | 窗口顶部固定显示光标所在的函数 / 类 / 标题（见 6.4 节） |
| codecompanion.nvim（`^19`） | AI 助手，接入 DeepSeek；另含英文查词 / 翻译浮窗 |
| vimtex | LaTeX 写作：tectonic 编译、zathura 预览与 SyncTeX 双向跳转、引用补全，见 6.13 节 |

### 使用 vim.pack 管理插件

插件声明集中在 `lua/plugins/init.lua`，版本锁定在 `nvim-pack-lock.json`。

```lua
-- 添加插件：在 lua/plugins/init.lua 的 vim.pack.add({...}) 中加一行
"https://github.com/owner/repo",

-- 指定版本（示例）
{ src = "https://github.com/owner/repo", version = vim.version.range("1.*") },
```

常用命令：

| 命令 | 作用 |
|------|------|
| `:lua vim.pack.update()` | 更新所有插件（会逐个列出变更并询问确认） |
| `:lua vim.pack.update({ "fzf-lua" })` | 只更新指定插件 |
| `:lua vim.pack.get()` | 查看已安装插件及状态 |
| `:lua vim.pack.del({ "插件名" })` | 从磁盘删除插件 |
| `:lua vim.pack.update(nil, { target = 'lockfile' })` | 把插件对齐到 `nvim-pack-lock.json` 记录的版本 |

**删除插件**的正确顺序：先从 `vim.pack.add({...})` 里删掉那一行（否则下次启动会重新安装），
`:restart` 后再 `vim.pack.del({ "插件名" })`。`vim.pack` 没有自动清理命令，
想一次找出所有已不在清单里的插件：

```lua
:lua print(vim.inspect(vim.iter(vim.pack.get()):filter(function(x) return not x.active end):map(function(x) return x.spec.name end):totable()))
```

> 提示：`nvim-pack-lock.json` 记录了每个插件的精确 commit，把它纳入版本管理（git）
> 即可在任意机器上复现完全一致的插件版本。

---

## 四、编辑器基础行为

| 选项 | 值 | 说明 |
|------|-----|------|
| `number` + `relativenumber` | 开 | 当前行显示绝对行号，其余行显示相对行号 |
| `cursorline` | 开 | 高亮光标所在行 |
| `wrap` + `breakindent` + `linebreak` | 开 | 超长行折行显示；续行保持原缩进，英文在单词边界处折行；`<leader>uw` 临时切换（org 文件默认关闭，见 6.10） |
| `signcolumn` | `yes` | 标志列常驻，诊断 / git 标记出现时文字不左右跳动 |
| 主题 | catppuccin | 来自系统运行时（Arch neovim 包附带） |
| `winborder` | `single` | 所有浮窗使用单线边框 |
| `clipboard` | `+unnamedplus` | 与系统剪贴板互通（需 wl-clipboard/xclip）。SSH 中改用 OSC 52：复制总会同步到本地剪贴板；粘贴只在 kitty 里读本地剪贴板（需 `kitty.conf` 的 `clipboard_control` 允许），其他终端读 Neovim 自己的寄存器，避免终端不支持 OSC 52 读取时 `p` 卡住（从本地粘贴用终端的 Ctrl+Shift+V） |
| `scrolloff` / `sidescrolloff` | 10 | 光标距窗口上下/左右边缘至少保留 10 行/列 |
| `tabstop` / `shiftwidth` / `softtabstop` | 2 | Tab 宽度与缩进宽度均为 2 |
| `expandtab` | 开 | 用空格代替 Tab |
| `undofile` | 开 | 持久化撤销历史，关闭文件后仍可撤销 |
| `splitbelow` / `splitright` | 开 | 新分屏默认在下方/右方 |
| `ignorecase` + `smartcase` | 开 | 搜索忽略大小写；但搜索词含大写字母时恢复区分 |
| `updatetime` | 250 | CursorHold 等事件的触发间隔（默认 4000ms 偏慢） |
| `timeoutlen` | 300 | 组合键等待时间（默认 1000ms）；插入模式的 `jk` 映射让每个 `j` 都要等这么久 |
| `virtualedit` | `block` | 可视块编辑时光标可越过行尾（改表格、对齐文本好用） |
| `foldlevelstart` | 99 | 打开文件时折叠全部展开（orgmode 自己设置的折叠层级不受影响） |

---

## 五、快捷键速查表

> 模式缩写：**n** 普通 / **i** 插入 / **v** 可视 / **x** 可视(不含选择) / **o** 操作符等待 / **t** 终端

### 5.1 基础编辑与窗口（core/keymaps.lua）

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `jk` | i | 退出插入模式（等同 `<Esc>`） |
| `jk` | t | 退出终端模式（等同 `<C-\><C-n>`） |
| `<C-q>` | i / n / t | 关闭当前 buffer 并保留窗口布局（mini.bufremove）；有未保存修改时先询问 |
| `<Esc>` | n | 清除搜索高亮 |
| `j` / `k`（无数字前缀） | n / x | 按屏幕行上下移动：折行文本中一次跨一个视觉行；带数字前缀（`5j`）仍按真实行号跳，配合相对行号使用 |
| `<Up>` / `<Down>` | n / x | 同上，方向键也改为按屏幕行移动 |
| `<C-h>` / `<C-j>` / `<C-k>` / `<C-l>` | n / t | 移动光标到 左 / 下 / 上 / 右 窗口（终端模式下同样可用，注意事项见 FAQ Q9） |
| `<C-Up>` / `<C-Down>` | i / n / t | 窗口高度 ±3 |
| `<C-Left>` / `<C-Right>` | i / n / t | 窗口宽度 ±3 |
| `]p` / `[p` | n | 把寄存器内容作为**新行**粘贴到当前行下方 / 上方（即使复制的是行内片段）；支持 count（`3]p`）和寄存器（`"a]p`）。覆盖了内置的 `]p` / `[p` |
| `<leader>uw` | n | 切换当前窗口的折行（wrap / nowrap） |
| `<leader>cf` | n | 格式化当前文件（见 [代码格式化](#65-代码格式化)） |

### 5.2 终端（core/terminal.lua）

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<C-\>` | n / t | 切换底部终端（占屏 30%，会话保留，详见 [底部终端](#63-底部终端)） |

### 5.3 文件管理 mini.files（plugins/mini.lua）

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>e` | n | 打开分栏文件管理器，并定位到当前文件 |

界面是从左到右的多栏：每一栏是一个目录，从左到右依次是上级目录到当前目录，
光标所在的那一栏较宽。用 `j` / `k` 上下选，`l` 往右进入、`h` 往左退出。
（右侧预览光标处的文件内容默认关闭，可在 `mini.lua` 里设 `windows = { preview = true }` 打开。）

**核心思路**：每一栏都是一个可以编辑的普通 buffer，一行就是一个文件或目录。
新建、删除、重命名、移动、复制都用平时编辑文本的按键完成，改完按 `=`，
它会列出将要执行的文件操作，确认后才真正写到磁盘；不按 `=` 直接 `q` 关闭则什么都不改。

**浏览**：

| 按键 | 作用 |
|------|------|
| `j` / `k` | 上 / 下移动 |
| `l` / `h` | 进入目录或打开文件 / 返回上级目录 |
| `L` | 打开文件并关闭管理器（最常用的"打开"）；对目录同 `l`，并收起左侧分栏 |
| `H` | 返回上级，并收起右侧分栏 |
| `<` / `>` | 收起左侧 / 右侧的分栏 |
| `@` | 跳到当前工作目录（cwd） |
| `<BS>` | 重置为刚打开时的样子 |
| `m` + 字母 / `'` + 字母 | 在当前目录设书签 / 跳到书签 |
| `q` | 关闭 |
| `g?` | 查看全部按键 |

**修改文件**（改完都要按 `=` 才生效）：

| 操作 | 做法 |
|------|------|
| 新建文件 | `o` 新开一行，输入文件名，`<Esc>` |
| 新建目录 | 同上，名字以 `/` 结尾，如 `utils/` |
| 一次建多层 | 名字里带路径，如 `a/b/c.py` 会顺带建出 `a/`、`b/` |
| 重命名 | 直接改那一行的文字（如 `cw`、`A`） |
| 删除 | `dd` 删掉那一行 |
| 移动 | `dd` 剪切，`h` / `l` 到目标目录，`p` 粘贴 |
| 复制 | `yy` 复制，到目标目录 `p` 粘贴 |
| 同步到磁盘 | `=`，确认弹出的操作列表 |

> ⚠️ **删除是永久删除**，不会进回收站（mini.files 默认 `permanent_delete = true`）。
> 按 `=` 确认前看清操作列表里的删除项；改错了在 `=` 之前按 `u` 撤销或 `<BS>` 重置即可。

**示例**：在当前项目里新建 `scripts/train.py`

1. `<leader>e` 打开，`h` 退到项目根目录
2. `o` 输入 `scripts/train.py`，`<Esc>`
3. `=` 确认，`scripts/` 目录和文件一起建好；光标移到 `train.py` 上按 `L` 打开

> `nvim 目录名`、`:e 目录/` 打开的也是 mini.files（它默认接管目录，netrw 不会出现）。

### 5.4 模糊搜索 fzf-lua

**文件与内容**（`<leader>f` 前缀）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>ff` | n | 模糊查找文件 |
| `<leader>fg` | n | 全项目实时搜索文本（live grep） |
| `<leader>fw` | n | 搜索光标下的单词 |
| `<leader>fw` | v | 搜索选中的文本 |
| `<leader>fb` | n | 在已打开的 buffer 间切换 |
| `<leader>fr` | n | 最近打开过的文件 |
| `<leader>fR` | n | 恢复上一次的搜索窗口 |

**Neovim 内置资源**：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>fh` | n | 搜索帮助文档（help tags） |
| `<leader>fk` | n | 搜索所有快捷键映射 |
| `<leader>fc` | n | 搜索所有可用命令 |

**LSP 与诊断**：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>fd` | n | 当前文件的诊断列表（显示开关见 `<leader>ul`） |
| `<leader>fs` | n | 当前文件的符号大纲（函数 / 类等） |

**Git**（`<leader>g` 前缀，依赖系统 git 命令，需在 Git 仓库内使用）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>gf` | n | 查找被 Git 跟踪的文件 |
| `<leader>gs` | n | 查看 Git 状态（改动文件） |
| `<leader>gc` | n | 浏览提交历史 |
| `<leader>gb` | n | 浏览 / 切换分支 |

> fzf-lua 还有大量内置命令可直接使用，如 `:FzfLua lsp_references`、
> `:FzfLua quickfix` 等，输入 `:FzfLua` 后按 Tab 可查看全部。

### 5.5 自动补全 blink.cmp（插入模式）

补全菜单自动弹出，也可用 `<C-Space>` 手动唤起：

| 快捷键 | 作用 |
|--------|------|
| `<C-n>` / `<C-p>`（或 `↓` / `↑`） | 选择下 / 上一个候选 |
| `<CR>` / `<C-y>` | 确认补全 |
| `<C-e>` | 取消并关闭菜单 |
| `<C-Space>` | 打开补全菜单 / 展开或收起文档浮窗 |
| `<C-b>` / `<C-f>` | 在文档浮窗中向上 / 向下滚动 |
| `<C-k>` | 显示 / 隐藏函数签名帮助 |
| `<Tab>` / `<S-Tab>` | snippet 占位符之间向前 / 向后跳转 |
| `<A-y>` | 手动唤起 AI 补全（只显示 minuet 候选，见 [AI 行内补全](#66-补全snippet-与-latex)） |
| `<leader>um`（普通模式） | AI 补全总开关（`:Minuet blink toggle`） |

补全行为特点：

- 候选**不预选、不自动插入**，必须手动确认（`preselect = false`）
- 文档浮窗延迟 300ms 自动弹出
- 补全菜单三列显示：补全项与描述 | 类型图标与类型 | 来源（lsp/path/snippets/buffer/minuet/LaTeX）
- AI 行内补全（minuet）是第 5 个补全源，**只在代码文件随打字自动触发**，
  文本文件需 `<A-y>` 手动唤起；关闭方法见 6.6 节

### 5.6 LSP 与诊断

诊断信息默认关闭，可在需要时打开：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>ul` | n | 全局开关诊断信息（**默认关闭**） |
| `gl` | n | 浮窗显示当前行诊断详情 |
| `<leader>fd` | n | 用 fzf-lua 查看当前文件的诊断列表 |

**代码导航（本配置提供）**：这些映射在 LSP 附加到当前 buffer 后按 buffer
生效，当前配置由 `clangd`、`pyright` 和 `ruff` 使用，也适用于以后启用的其他 LSP。

| 快捷键 | 作用 |
|--------|------|
| `gd` | 跳转到定义（`vim.lsp.buf.definition()`） |
| `gD` | 跳转到声明（`declaration`） |
| `<C-t>` | 从 LSP 跳转位置返回（Vim 内置 tag stack） |

`gd` 跳转后，Neovim 会把原位置写入 tag stack，因此可以用 `<C-t>` 返回；
也可以用 `<C-o>` 按 jumplist 返回。`gd`、`gD` 定义在
`lua/plugins/lsp.lua` 的 `LspAttach` 自动命令中。

> 不要再单独映射 `gr` / `gi`：`gr` 会和下面内置的 `grn` / `gra` / `grr` 等冲突，
> 每次按 `gr` 都要等 `timeoutlen` 才生效。

**Neovim 0.12 内置的其他 LSP 映射**（clangd/pyright attach 后可用）：

| 快捷键 | 作用 |
|--------|------|
| `K` | 显示悬浮文档（`hover`，Python 由 Pyright 提供） |
| `grn` | 重命名符号 |
| `gra` | Code Action（fzf 选择界面；Python 里含 ruff 的自动修复与整理 import） |
| `grr` | 跳转到引用列表 |
| `gri` | 跳转到实现 |
| `grt` | 跳转到类型定义 |
| `gO` | 文档符号大纲 |
| `<C-s>`（插入模式） | 函数签名帮助 |

**Pyright 补全设置**：已关闭 `autoImportCompletions`（补全还没 import 的名字时自动加 import）。
它会让每次补全都扫描整个环境的包，大环境里补全从约 1 秒降到 0.2–0.6 秒；
剩余延迟来自 `transformers` 这类超大库，还嫌慢可以换 ty（Astral 的 Rust 类型检查器）。

**Python 项目环境**：如果 LSP 根目录下存在 `.venv/bin/python`，配置会把
它同时传给 Pyright 的 `pythonPath`、`venvPath` 和 `venv`。这样 `torch`、
`transformers` 等安装在项目虚拟环境中的库可以被解析，`gd` 才能跳转到
对应的源码或类型文件。检查当前 LSP 状态：

```vim
:LspInfo
:checkhealth vim.lsp
```

### 5.7 Treesitter 语法对象（plugins/treesitter.lua）

**选择**（x / o 模式，可配合 `d`、`c`、`y` 等操作符）：

| 快捷键 | 选中目标 | 示例 |
|--------|----------|------|
| `af` / `if` | 整个函数 / 函数体 | `daf` 删除函数、`vif` 选中函数体 |
| `ac` / `ic` | 整个类 / 类内部 | `yac` 复制整个类 |
| `aa` / `ia` | 函数参数（含 / 不含逗号） | `daa` 删除当前参数 |
| `al` / `il` | 整个循环 / 循环体 | `cil` 改写循环体 |
| `ai` / `ii` | 整个条件分支 / 分支内部 | `vai` 选中 if 块 |

> 选中函数 / 类后自动进入行可视模式（`V`），参数为字符可视（`v`），便于整行操作；
> 光标不在目标内部时会自动向后寻找最近的目标（`lookahead`）。

**跳转**（n / x / o 模式，记入 jumplist，可用 `<C-o>` 跳回）：

| 快捷键 | 作用 |
|--------|------|
| `]f` / `[f` | 下一个 / 上一个函数开头 |
| `]F` / `[F` | 下一个 / 上一个函数结尾 |
| `]c` / `[c` | 下一个 / 上一个类开头 |
| `[x` | 跳到顶部上下文所在行（当前函数 / 类 / 标题的开头）；`2[x` 往外跳两层 |

**交换参数**（n 模式）：

| 快捷键 | 作用 |
|--------|------|
| `<leader>sn` | 当前参数与下一个参数交换 |
| `<leader>sp` | 当前参数与上一个参数交换 |

**上下文窗口**（nvim-treesitter-context，见 6.4 节）：

| 快捷键 | 作用 |
|--------|------|
| `<leader>uc` | 开关顶部上下文窗口（`:TSContext toggle`） |

### 5.8 Obsidian 笔记（plugins/obsidian.lua）

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>oo` | n | 用 mini.files 浏览整个笔记库 |
| `<leader>of` | n | 按文件名快速打开笔记（fzf） |
| `<leader>os` | n | 全文搜索笔记内容 |
| `<leader>ob` | n | 查看当前笔记的反向链接 |
| `<leader>ot` | n | 打开 / 创建本月的日记（按月一个文件，如 `2026-11.md`） |
| `<leader>on` | n | 输入标题创建新笔记（存入 `inbox/`） |
| `<leader>op` | n | 粘贴剪贴板图片到笔记（存入 `assets/images/`） |
| `<leader>ov` | n | 保存并在 Obsidian 中打开当前 Markdown 文件（支持笔记库外的路径） |
| `<leader>mc` | n | 插入 Callout（9 种类型菜单选择，见下文） |
| `<leader>mt` | n | 插入 Markdown 表格（输入 列x行，自动对齐） |
| `<leader>mb` | n / v | 切换复选框状态 |

### 5.9 CodeCompanion AI 助手（plugins/codecompanion.lua、translate.lua）

**全局快捷键**：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>aa` | n / x | 打开动作面板（所有预设动作的菜单） |
| `<leader>ac` | n | 打开 / 隐藏当前聊天窗口 |
| `<leader>an` | n | 新建聊天 |
| `<leader>ai` | n | Inline 模式：让 AI 生成 / 修改光标附近代码 |
| `<leader>ai` | x | 对选中代码执行 Inline 请求 |
| `<leader>ad` | x | 把选中代码追加到当前聊天 |
| `<leader>ae` | x | 结合所在文件简要解释选中代码（`/brief`） |
| `<leader>a/` | x | 给选中代码加中文注释，不改代码本身（`/comment`） |
| `<leader>af` | x | 修复选中代码（`/fix`） |
| `<leader>at` | x | 为选中代码生成测试（`/tests`） |
| `<leader>am` | n | 切换默认模型（菜单选择，chat / inline / cmd 一起生效，见 [CodeCompanion AI 助手](#68-codecompanion-ai-助手)） |
| `<leader>ag` | n | 根据暂存区生成 Git commit message（`/commit`） |
| `<leader>ap` | n | 项目下一步：附上 git 记录、改动和文件列表，判断进度并拆出下一步任务（`/next`） |

> 可视模式的映射用 `x` 而不是 `v`：`v` 还包含 select 模式，补全片段占位符里敲空格（leader）会被当成映射前缀卡住。

**英文查词 / 翻译**（结果流式显示在光标旁的浮窗，详见 [6.8 节](#68-codecompanion-ai-助手)）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>tw` | n | 查光标下的单词：音标、词性、在本句中的意思、其他常见义 |
| `<leader>tw` | x | 查选中的词组 |
| `<leader>ts` | n | 翻译光标所在的句子 |
| `<leader>tp` | n | 翻译光标所在的段落 |
| `<leader>tt` | x | 翻译选中的文本（原文是中文时译成英文） |

浮窗在光标移动、进入插入模式或切换 buffer 时自动关闭；普通模式下再按一次同一快捷键进入浮窗（可滚动、复制），`q` 关闭。

**聊天窗口内置按键**（codecompanion 默认）：

| 按键 | 模式 | 作用 |
|------|------|------|
| `?` | n | 显示全部聊天按键帮助 |
| `<CR>` 或 `<C-s>` | n（`<C-s>` 也可用于 i） | 发送消息 |
| `q` | n | 停止当前请求 |
| `gr` | n | 重新生成上一条回复 |
| `gx` | n | 清空聊天记录 |
| `<C-c>` | n / i | 关闭聊天窗口 |
| `ga` | n | 切换 adapter / 模型 |
| `gc` | n | 插入空代码块 |
| `gy` | n | 复制最后一个代码块 |
| `gf` | n | 折叠所有代码块 |
| `}` / `{` | n | 下一个 / 上一个聊天 |
| `]]` / `[[` | n | 跳到下 / 上一个消息标题 |

### 5.10 Org mode（plugins/orgmode.lua）

**全局快捷键**（任意 buffer 可用）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `<leader>oa` | n | 打开 Agenda 菜单（`a` 周议程 / `t` 待办列表 / `m` 标签过滤 / `s` 搜索） |
| `<leader>oc` | n | 打开 Capture 速记菜单（`t` = 普通任务，`p` + `a`/`b`/`c` = 三池任务） |
| `<leader>oa` `p` | n | 三池视图：攻坚 / 梳理 / 收尾 分段列出未完成任务（见 orgmode.md 场景 12） |

**.org 文件内**（buffer 局部映射，完整帮助随时按 `g?`）：

| 快捷键 | 作用 |
|--------|------|
| `<Tab>` / `<S-Tab>` | 折叠 / 展开当前标题；循环全文折叠级别 |
| `cit` / `ciT` | 切换 TODO 状态：`cit` 弹快速选择菜单（`t`/`n`/`h`/`w`/`d`/`c`），`ciT` 逐个后退 |
| `<leader>ot` | 修改标题标签（tags） |
| `<leader>o,` | 设置优先级（A / B / C） |
| `<leader>mb` | 切换复选框 `- [ ]` / `- [X]`（默认 `<C-Space>`，因与输入法切换冲突改键） |
| `<<` / `>>` | 提升 / 降低当前标题层级 |
| `<s` / `>s` | 提升 / 降低整个子树层级 |
| `<leader>o*` | 当前行在标题与正文间互转 |
| `<leader><CR>` | 智能新建同级标题 / 列表项 / 表格行（依上下文） |
| `<leader>oih` / `<leader>oiT` / `<leader>oit` | 内容后插入标题 / 紧随其后插入 TODO / 内容后插入 TODO |
| `<leader>oK` / `<leader>oJ` | 子树上移 / 下移 |
| `}` / `{` | 下一个 / 上一个可见标题 |
| `]]` / `[[` | 下一个 / 上一个同级标题 |
| `<leader>oid` / `<leader>ois` | 设置 DEADLINE / SCHEDULED 日期 |
| `<leader>oi.` / `<leader>oi!` | 插入主动 / 非主动时间戳 |
| `<C-a>` / `<C-x>` | 增减光标处的日期或时间 |
| `<S-Up>` / `<S-Down>` | 按天增减光标处日期 |
| `cid` | 弹出日历修改光标处日期 |
| `<leader>oo` | 打开光标处的链接 / 日期 |
| `<leader>oli` / `<leader>ols` | 插入链接 / 存储当前位置的链接 |
| `<leader>or` | Refile：把当前标题移动到其他文件 / 标题下 |
| `<leader>o$` / `<leader>oA` | 归档子树到 `*_archive` 文件 / 切换 ARCHIVE 标签 |
| `<leader>ona` | 为当前标题添加备注 |
| `<leader>oxi` / `<leader>oxo` | 开始 / 结束计时（clocking）；在别的任务上再按 `oxi` 会自动停掉上一个 |
| `<leader>oxq` / `<leader>oxj` | 取消当前这段计时（不记账） / 跳回正在计时的任务 |
| `<leader>oxe` | 设置预估工时（`Effort` 属性，会显示在状态栏计时段里） |
| `<leader>oe` | 导出（HTML / PDF 等，需 pandoc 或 emacs） |
| `<leader>om` | 三池：把当前任务移到另一个池（只替换池标签） |
| `<leader>oh` | 三池：停车笔记，依次更新 下一步 / 停在哪 / 卡点 |
| `<leader>o'` | 在独立窗口编辑光标所在的 `#+begin_src` 代码块（仅限代码块，不支持表格） |

**Agenda 视图内**：

| 快捷键 | 作用 |
|--------|------|
| `f` / `b` | 下一个 / 上一个时间段 |
| `.` | 回到今天 |
| `vd` / `vw` / `vm` / `vy` | 切换 日 / 周 / 月 / 年 视图 |
| `J` | 跳转到指定日期 |
| `<CR>` / `<Tab>` | 在当前窗口 / 其他窗口打开任务 |
| `r` | 刷新视图 |
| `t` | 切换任务的 TODO 状态 |
| `/` | 按标签 / 关键字过滤 |
| `K` | 预览任务在文件中的位置 |
| `q` | 退出 Agenda |

**Capture 窗口内**：`<C-c>` 保存并关闭，`<leader>or` refile 到指定位置，`<leader>ok` 放弃。

> 冲突说明：org buffer 内 `<leader>oo` / `<leader>ot` / `<leader>mb` 是插件的局部映射，
> 会覆盖 Obsidian 的同名全局映射，离开 org 文件即恢复（见 [Q8](#八常见问题faq)）。

### 5.11 mini 编辑增强与界面（plugins/mini.lua）

**注释**（mini.comment）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `gcc` | n | 注释 / 取消注释当前行 |
| `gc` + 动作 | n | 注释目标区域，如 `gcap` 整段、`gcG` 到文件末尾 |
| `gc` | x | 注释选中的行 |

> Markdown 代码块内用 `gc` 会自动使用块内语言的注释符（Treesitter 注入检测）。

**环绕编辑**（mini.surround，`s` 前缀）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `sa` + 对象 + 符号 | n | 添加环绕，如 `saiw)` 给光标所在词加上 `(...)` |
| `sa` + 符号 | x | 给选区添加环绕 |
| `sd` + 符号 | n | 删除环绕，如 `sd(` |
| `sr` + 旧符号 + 新符号 | n | 替换环绕，如 `sr(` 后输入 `[`，把 `(...)` 换成 `[...]` |
| `sf` / `sF` + 符号 | n | 光标跳到环绕的右 / 左侧 |
| `sh` + 符号 | n | 高亮环绕区域 |

**对齐**（mini.align）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `ga` | x | 交互式对齐选区：按提示输入分隔符（如 `\|`）后回车 |
| `gA` | x | 同 `ga`，但带实时预览 |

**关闭 buffer**（mini.bufremove）：`<C-q>` 关闭当前 buffer，窗口保留并显示另一个 buffer；
有未保存的修改时先询问。

**Git**（mini.git / mini.diff）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `gh` + 动作 / `ghgh` | n | 暂存目标区域 / 当前 hunk 的改动（`gh` 在可视模式作用于选区） |
| `gH` + 动作 / `gHgh` | n | 撤销目标区域 / 当前 hunk 的改动，恢复成 git 中的版本 |
| `[h` / `]h` | n | 上 / 下一处改动（`[H` / `]H` 第一处 / 最后一处） |
| `<leader>ud` | n | 切换叠加显示：在 buffer 内直接显示删除和修改前的内容 |
| `:Git …` | 命令 | 在 Neovim 里执行任意 git 子命令（如 `:Git log --oneline`），输出在分屏中显示 |

改动标记显示在行号上（开了行号时用行号着色，否则显示在标志列）。

**状态栏与标签页**（mini.statusline / mini.tabline）：
状态栏显示模式（Catppuccin 彩色底）、git 分支与改动统计、诊断计数、文件名、
Org 计时任务（计时中才出现）、filetype 与行列位置（详见 6.12 节）；打开两个以上 buffer 时顶部显示 buffer 标签，
切换方式：`[b` / `]b`（Vim 内置的上 / 下一个 buffer）、鼠标点击标签、`<leader>fb`。

### 5.12 LaTeX 写作 VimTeX（plugins/latex.lua）

**tex 文件内**（`<localleader>` = `\`，buffer 局部映射；完整列表见 `:h vimtex-default-mappings`）：

| 快捷键 | 模式 | 作用 |
|--------|------|------|
| `\ll` | n | 编译（保存时也会自动编译） |
| `\lv` | n | 正向跳转：zathura 定位到光标所在位置（还没打开时会先打开） |
| `\le` | n | 打开 / 关闭错误和警告列表（quickfix） |
| `\lo` | n | 查看 tectonic 的编译输出 |
| `\lt` | n | 目录：章节、标签导航 |
| `\lk` | n | 停止编译 |
| `\lc` | n | 清理中间文件（log、synctex） |
| `\li` | n | VimTeX 状态信息（主文件、编译器、查看器） |
| `K` | n | 打开光标处宏包的文档（texdoc） |
| `dse` / `cse` | n | 删除 / 修改外层环境（`\begin{...}` … `\end{...}`） |
| `dsc` | n | 删除外层命令，保留参数（`\textbf{abc}` → `abc`） |
| `ds$` / `cs$` | n | 删除 / 修改外层数学环境 |
| `tse` / `ts$` | n | 切换带星号环境（`equation` ↔ `equation*`）/ 行内与行间公式 |
| `ie` / `ae` | x / o | 环境内部 / 整个环境（如 `vie`、`dae`） |
| `i$` / `a$` | x / o | 数学环境内部 / 整个（如 `ci$` 改写公式） |
| `ic` / `ac` | x / o | 命令名 / 整个命令含参数（如 `dac` 删除 `\textbf{...}`） |
| `id` / `ad` | x / o | 括号等分隔符内部 / 整个 |
| `]]` / `[[` | n | 下一个 / 上一个章节 |
| `%` | n | 在配对的 `\begin` / `\end` 或括号之间跳转 |
| `<F7>` | n / i | 把光标前的词变成命令（输入 `textbf` 后按 `<F7>` 得到 `\textbf{}`） |

**zathura 内**：`Ctrl` + 左键点击 PDF，Neovim 跳到对应的源码行（反向跳转）。

---

## 六、功能详解

### 6.1 fcitx5 输入法自动切换

位置：`lua/core/autocmds.lua`（系统安装 fcitx5-remote 时自动启用）

解决"插入模式用中文输入，退回普通模式后快捷键被输入法拦截"的经典痛点：

| 时机 | 行为 |
|------|------|
| `InsertLeave` / `TermLeave` | 记录当前输入法状态；若处于中文状态则切换为英文 |
| `InsertEnter` / `TermEnter` | 恢复之前记录的中文状态 |
| `VimEnter` | 启动时确保普通模式为英文 |
| `VimLeavePre` | 退出 Neovim 时恢复系统输入法状态 |

效果：普通模式下 `hjkl` 等快捷键永远可用，回到插入模式中文输入无缝恢复。

### 6.2 恢复上次光标位置

位置：`lua/core/autocmds.lua`

重新打开文件时自动跳回上次退出时的光标位置（`BufReadPost` 事件，读取 `"` 标记）。
diff 模式和 git 提交信息（`gitcommit` / `gitrebase`）中自动跳过；标记位置超出文件行数时安全忽略。

**复制高亮**（同一文件）：`y` 复制后短暂高亮被复制的文本（`TextYankPost` + `vim.hl.on_yank()`）。

### 6.3 底部终端

位置：`lua/core/terminal.lua`，快捷键 `<C-\>`

- 在窗口底部打开占屏 **30%** 的终端，再按一次隐藏
- 终端 **buffer 常驻**：隐藏后再打开会回到同一会话（命令历史、运行状态都在）
- 终端窗口自动关闭行号与标志列，打开即进入输入模式
- 在终端里按 `jk` 退回普通模式，可像普通 buffer 一样滚动复制
- 终端内同样可用 `<C-h/j/k/l>` 直接跳转窗口（见 5.1；代价与恢复方法见 FAQ Q9）
- 边界保护：终端是唯一窗口时按 `<C-\>` 不会报 E444 错误

### 6.4 Treesitter：高亮 / 折叠 / 缩进

位置：`lua/plugins/treesitter.lua`

**parser 管理**：文件开头 `install({...})` 列表中的 23 个 parser 在启动时异步安装缺失项，
已安装的不会重复安装。想支持新语言，往列表里加一项即可。

**按 filetype 启用**（`FileType` 自动命令）：不维护 filetype 白名单，
只要该 filetype 对应的 parser 已安装就启用，新增语言只需改安装列表。

1. **高亮**：`vim.treesitter.start()`（含语言注入，如 Markdown 代码块内按各自语言高亮）
2. **折叠**：`foldmethod = expr`，只作用于当前窗口里的这个 buffer，切到别的 buffer 不会带过去；
   打开文件时默认全部展开，由 `options.lua` 的 `foldlevelstart = 99` 控制
   （orgmode 自己设置的折叠层级不受影响）
3. **智能缩进**：对 `ts_indent` 列表中的语言启用实验性 Treesitter 缩进；
   若某语言缩进异常，从列表中删掉即可回退到 Vim 自带的缩进规则

折叠相关按键（Vim 内置）：`zc` 折叠 / `zo` 展开 / `za` 切换当前折叠，
`zM` / `zR` 全局折叠与展开。

**上下文窗口**（nvim-treesitter-context）：滚动到长函数 / 类中间时，窗口顶部
固定显示光标所在的函数、类、`if` / `for` 等的开头一行；Markdown 里显示所在的各级标题。

- 最多占 3 行（`max_lines`），嵌套更深时舍弃最外层，保留离光标最近的几层
- 签名跨多行的函数只显示第一行（`multiline_threshold = 1`），参数很多的 Python 函数不会占满窗口
- `[x` 跳到上下文所在行，`<leader>uc` 开关

> 例外：LaTeX（filetype `tex`）不启用 Treesitter 高亮，交给 VimTeX 自己的语法高亮——
> 它的数学环境文本对象（`i$` / `a$`）、`ds$` 等功能依赖这套高亮，
> Treesitter 高亮会把它关掉（见 `:h vimtex-faq-treesitter`）。latex parser 仍可供其他插件查询。

> 注：CodeCompanion 聊天 buffer 被注册为 markdown 文件类型，
> 因此聊天内容同样享受 Markdown 高亮与渲染。

### 6.5 代码格式化

位置：`lua/core/keymaps.lua`（快捷键 `<leader>cf`），ruff 设置在 `lua/plugins/lsp.lua`

格式化交给当前 buffer 上支持格式化的 LSP（`vim.lsp.buf.format()`）：

| 文件类型 | LSP | 说明 |
|----------|-----|------|
| c / cpp | clangd | 内置 clang-format，项目根目录的 `.clang-format` 自动生效 |
| python | ruff（`ruff server`） | 项目 `pyproject.toml` / `ruff.toml` 优先；没有配置时行宽 120 |

LSP 只修改有变化的部分，不会像 `%!` 过滤器那样整体替换 buffer，mark、折叠和光标位置都保留。
当前 buffer 没有支持格式化的 LSP 时只提示，不动 buffer。

ruff 和 Pyright 分工：类型检查、跳转、补全、悬浮文档交给 Pyright；ruff 负责格式化、lint
与整理 import（`gra` 里选 *Organize imports*）。ruff 的悬浮文档已关闭，避免 `K` 弹出两份。

**添加新语言**：在 `lsp.lua` 中启用该语言支持格式化的 LSP 即可。

### 6.6 补全、Snippet 与 LaTeX

位置：`lua/plugins/completion.lua`

**补全源**（默认）：`lsp` → `path` → `snippets` → `buffer` → `minuet`（AI 行内补全）

**按文件类型扩展**（`per_filetype`）：`markdown`、`codecompanion`、`tex`、`plaintex`
额外启用 `latex` 源；`tex` 另加 `omni` 源接入 VimTeX 的补全——`\ref{` / `\eqref{` 补标签、
`\cite{` 补 `.bib` 里的文献、`\usepackage{` 补宏包、`\begin{` 补环境名（见 [6.13 节](#613-latex-写作vimtex)）。

**LaTeX 补全**（blink-cmp-latex）：

- 在 Markdown 中输入 `\alpha`、`\sum` 等会出现补全候选
- `insert_command = true`：确认后插入的是 **LaTeX 命令本身**（`\alpha`），
  而不是 Unicode 字符（α），符合 Markdown 公式编写习惯
- `score_offset = 100`：LaTeX 候选排在最前

**AI 行内补全**（minuet-ai.nvim，`lua/plugins/minuet.lua`）：

- 随打字出现的 AI 补全候选（菜单中来源名 `minuet`），走 DeepSeek 的
  FIM 补全接口——`openai_fim_compatible` 的内置默认 provider
  （端点 `api.deepseek.com/beta/completions`，默认模型 `deepseek-flash`），
  复用 `DEEPSEEK_API_KEY`，与 CodeCompanion 共用同一个 key。模型取值顺序：
  `DEEPSEEK_FIM_MODEL` → `DEEPSEEK_MODEL` → `deepseek-flash`，
  所以设了 `DEEPSEEK_MODEL` 也会影响这里，想单独指定就设 `DEEPSEEK_FIM_MODEL`
- **只在代码文件自动触发**（c / cpp / python / lua / shell / 前端 / 配置文件，
  名单在 `minuet.lua` 顶部的 `auto_trigger_filetypes`）；org / markdown 等
  文本文件不自动请求，`<A-y>` 手动唤起不受此限制
- 请求频率限制：停顿 400ms（debounce）后才触发、1 秒内最多一次（throttle）、
  单次最多生成 256 token、上下文最多约 16000 字符（约 4000 token）
- `<leader>um` 或 `:Minuet blink toggle` 总开关；`:Minuet change_provider`
  可现场切换 provider / 模型
- 与 CodeCompanion 的分工：minuet 是**被动补全**（边打字边出候选），
  CodeCompanion 是**主动交互**（对话 / Inline 改写），两者互补不冲突

**Snippet**（friendly-snippets 自动加载）：

- `markdown` 文件额外加载 `tex` 的 snippets
- `codecompanion` 额外加载 `markdown` + `tex` 的 snippets
- 用 `<Tab>` / `<S-Tab>` 在占位符间跳转

**自定义 Snippet**：`~/.config/nvim/snippets/` 下的 JSON 文件会被自动扫描，
文件名去 `.json` 后缀即 filetype。当前内置 `org.json`（Org 表格 `<t`、
TODO 标题 `tdo`、代码块 `src`），详见 [orgmode.md](orgmode.md) 5.5 节。

**自动配对 / 环绕 / 注释**：由 mini.pairs、mini.surround、mini.comment 提供，
配置与按键说明见 6.12 节与 5.11 节。

### 6.7 Obsidian 笔记工作流

位置：`lua/plugins/obsidian.lua`

与 Obsidian 应用**共用同一个笔记库** `~/Documents/notes`，目录约定与 Obsidian 的设置保持一致：

| 项目 | 值 |
|------|-----|
| 新笔记 | `inbox/`，以笔记标题为文件名（非法字符替换为 `-`），无标题时用时间戳 |
| 日记 | `dailynote/`，按月一个文件，文件名格式 `YYYY-MM`（如 `2026-11.md`） |
| 附件 / 图片 | `assets/images/` |
| 链接风格 | 标准 Markdown 链接 `[text](path)` |
| frontmatter | 不自动生成，保留笔记原样 |
| 搜索面板 | fzf-lua |
| UI 渲染 | 关闭（交给 render-markdown） |

**快速插入笔记元素**（纯 Lua 实现，替代手工排版）：

- `<leader>mc` **Callout**：菜单选择 9 种类型
  （note / tip / important / warning / caution / question / example / bug / quote），
  再输入可选标题，自动插入 `> [!TYPE] 标题` 块并进入编辑位置
- `<leader>mt` **表格**：输入 `列x行`（如 `3x2`，支持 `x`、`X`、`×`、`*`），
  生成按中文显示宽度对齐的管道表格，占位文字可直接覆盖输入
- `<leader>mb` **复选框**：在 `- [ ]` / `- [x]` 间切换

`<leader>ov` 会先保存当前 buffer，再把当前 Markdown 文件的绝对路径编码为
`obsidian://open?path=...`，直接交给系统中的 `obsidian` 程序。因此它既支持
`~/Documents/notes` 中的笔记，也支持项目目录等其他位置的 Markdown 文件。
中文、空格、`&`、`#` 等路径字符会自动进行 URI 编码。

这和 `:Obsidian open` 不同：后者是笔记库命令，会按当前 workspace 和光标下链接
解析笔记，适合在 vault 内跳转。大多数其他 `:Obsidian` 子命令仍需要在笔记库内使用。

### 6.8 CodeCompanion AI 助手

位置：`lua/plugins/codecompanion.lua`（查词 / 翻译在 `lua/plugins/translate.lua`）

**准备工作**：设置环境变量（写入 `~/.config/secrets.env`，权限 600，在 `~/.zshrc` 里 source；重开终端生效）：

```bash
export DEEPSEEK_API_KEY="sk-xxxxxxxx"
# 可选：覆盖默认模型；不设置时使用官方稳定别名 deepseek-flash
export DEEPSEEK_MODEL="deepseek-flash"
```

**adapter 参数**：chat / inline / cmd 三种交互都用 deepseek，默认模型 `deepseek-flash`
（官方稳定别名，自动跟随当前 Flash 版本，可由 `DEEPSEEK_MODEL` 覆盖）。
其余参数沿用插件默认：思考模式开启（聊天中显示、默认折叠），`reasoning_effort = max`。
复杂问题可能要等几秒；想更快可在 adapter 的 schema 里把 `reasoning_effort` 改成 `high`。

**模型切换的三种方式**：

| 方式 | 生效范围 |
|------|----------|
| 聊天窗口内按 `ga` | 只影响当前对话 |
| `<leader>am` | 改默认模型，chat / inline / cmd 一起生效（当前会话内） |
| `:CodeCompanionChat adapter=deepseek model=deepseek-v4-pro` | 命令行方式，参数有补全 |

模型菜单（`ga` 与 `<leader>am` 共用，定义在 `codecompanion.lua` 顶部的 `MODELS`）：
DeepSeek Flash（自动跟随当前版本）/ DeepSeek V4 Pro。插件内置清单里的
`deepseek-v4-flash` / `deepseek-chat` / `deepseek-reasoner` 现在都被 API 路由到
`deepseek-flash`，所以没有列出。

**上下文自动送达**（不用每次手动 `#{buffer}` / `@{tool}`）：

1. **规则文件**：项目根目录的 `AGENTS.md` / `CLAUDE.md` 以及 `~/.claude/CLAUDE.md`
   自动加载进每个聊天（插件默认行为，聊天顶部 `> Context:` 里能看到）。
   想让 AI 了解项目背景、路线图、进度，写进项目的 `AGENTS.md` 即可
2. **当前文件**：新开聊天时输入区预填 `#{buffer}`，把打开聊天前所在的文件发给 AI，
   之后该文件的改动以 diff 自动同步；问题与当前文件无关时删掉这几个字再发。
   超过 2000 行的文件、非普通文件不预填；从预设提示词打开的聊天也不预填
3. **只读工具 `@{explore}`**：每个聊天默认挂上，包括读文件、按文件名 / 内容搜索、
   看 git 未提交改动、看 LSP 诊断，全部免确认，AI 可以自己去项目里找需要的信息
4. **需要 AI 动手**：消息里写 `@{agent}`，额外获得新建 / 修改 / 删除文件和运行命令的能力；
   修改会先弹 diff 让你确认，删除和运行命令每次都要批准

**回答风格**：沿用插件默认的 system prompt，末尾追加两条：先给结论、不寒暄，
篇幅与问题复杂度匹配（不设字数上限）；涉及项目代码时先用工具读文件再回答。
改风格见 `codecompanion.lua` 的 `STYLE`。

**自定义提示词**（`<leader>aa` 菜单里也有）：

| 名称 | 快捷键 | 作用 |
|------|--------|------|
| 简要解释（`/brief`） | `<leader>ae`（x） | 选中代码 + 所在文件发给 AI，200 字内说清作用和要点 |
| 添加注释（`/comment`） | `<leader>a/`（x） | 按语言惯例补中文文档注释和必要的行内注释，代码本身不动 |
| 项目下一步（`/next`） | `<leader>ap`（n） | 本地先跑 `git log` / `git status` / `git diff --stat` / `git ls-files`，结果直接附在消息里；AI 对照代码和 `AGENTS.md` 判断进度，把下一步拆成 3–5 个可验证的小任务 |

**界面**：聊天窗口为右侧垂直分栏，宽 45%、全高；显示 token 用量与思考内容（默认折叠）；
AI 修改代码时提供 diff 视图供确认；回复语言为简体中文。

**三种交互方式**：

1. **Chat**（`<leader>an` / `<leader>ac`）：多轮对话，支持 `/explain`、
   `/fix`、`/tests`、`/commit` 等 slash 命令；聊天 buffer 本质是 Markdown，
   可补全 LaTeX 公式
2. **Inline**（`<leader>ai`）：对当前位置或选区直接生成 / 改写代码，
   以 diff 形式确认后应用
3. **动作面板**（`<leader>aa`）：浏览全部预设动作的菜单

**英文查词 / 翻译**（`<leader>t` 前缀，按键见 5.9 节）：

- 不经过 chat / inline，直接复用 deepseek adapter 发一次性请求，结果流式显示在光标旁的浮窗里
  （光标在窗口上半部分往下弹，否则往上弹）
- 固定用 `deepseek-flash` 并关闭思考模式：查词约 0.5 秒出第一个字，一句或一段 1~2 秒翻完
- **查词结合语境**：把单词所在的整句一起发给模型，给出它在这句话里的意思，
  而不只是罗列词典义项（句子太长时退回当前行）
- 翻译时把排版折行当作同一句处理；保留列表、代码、命令和专有名词；原文是中文则译成英文
- 提示词在 `translate.lua` 的 `PROMPTS` 表里，想改输出格式直接改那里
- 用到了 CodeCompanion 的内部接口（`codecompanion.http` 等），升级 CodeCompanion 后翻译失效时先查这里

### 6.9 Markdown 渲染

位置：`lua/plugins/markdown.lua`（render-markdown，图标来自 mini.icons）

- 作用文件类型：`markdown` 与 `codecompanion`
- **普通 / 命令 / 终端模式渲染，插入模式显示原文**，编辑所见即所得不打架；
  CodeCompanion 聊天窗口是例外——**所有模式（含插入模式）保持渲染**，
  只有正在编辑的行恢复为原文
- 普通模式下光标所在行也保持渲染（关闭 anti-conceal），阅读不被源码打断；
  进入插入模式即显示原始 Markdown
- 渲染项：标题图标（󰲡~󰲫，需 Nerd Font）、代码块（块宽 + 右边距）、
  圆角管道表格；LaTeX 公式不渲染，直接显示源码
- sign column 图标全局关闭，保持界面干净
- `conceallevel` 由 render-markdown 自己管理（渲染时设为 3，不渲染时恢复），
  不需要另外设置；org 文件的 conceal 在 `orgmode.lua` 里单独设置

### 6.10 Org mode 任务管理

位置：`lua/plugins/orgmode.lua`

与 Obsidian 的**分工**：Obsidian 管 Markdown 知识笔记（`~/Documents/notes`），
Org mode 管任务与日程（`~/Documents/org`），两套文件互不干扰。

**目录约定**：

| 项目 | 值 |
|------|-----|
| Org 文件目录 | `~/Documents/org`（启动时自动创建） |
| Agenda 扫描范围 | 该目录下所有 `.org` 文件 |
| Capture 默认文件 | `~/Documents/org/refile.org`（`t` 模板，收集箱） |
| 三池任务文件 | `~/Documents/org/pools.org`（`p` 模板） |

**首次启动**：插件自动克隆并用系统 C 编译器（cc / gcc）编译 Org 专用的
Treesitter parser（终端显示 "Tree-sitter grammar installed!"，仅需一次）。
Org 文件的高亮与折叠由插件自身的 ftplugin 管理，不占用
`treesitter.lua` 的 parser 列表，两者互不影响。

**本配置在插件默认之上的改动**：

- **TODO 状态**：`TODO` / `NEXT` / `HOLD` / `WAITING` | `DONE` / `CANCELLED`，
  每个状态带快速选择键，所以 `cit` 会**弹出菜单**按 `t` / `n` / `h` / `w` / `d` / `c` 直达
  （不再逐个循环；`ciT` 仍逐个后退）。`NEXT` / `HOLD` / `WAITING` / `CANCELLED`
  配了 Catppuccin 颜色。各状态的用法见 [orgmode.md](orgmode.md) 2.2 节
- **三池任务法**（`lua/plugins/org-pools.lua`）：按"理解到哪一步"把任务分进
  攻坚 `:attack:` / 梳理 `:explore:` / 收尾 `:finish:` 三个池；
  `<leader>oc` `p` 新建、`<leader>oa` `p` 三池视图、`<leader>om` 换池、
  `<leader>oh` 停车笔记。池标签不向子标题继承。完整用法见 [orgmode.md](orgmode.md) 场景 12
- **显示**：关闭自动折行（`wrap = false`，长行靠水平滚动查看，避免长标题和
  中英文混排被拆成多行）；链接隐藏语法、只显示带下划线的描述，插入模式恢复原文
- **复选框键**：插件默认的 `<C-Space>` 与 fcitx5 输入法切换冲突，改为 `<leader>mb`，
  与 Markdown 的复选框键一致
- **计时状态栏**：clock in 后状态栏右侧显示 `󰅐 已用时长 任务名`（见 6.12 节），
  clock in / out 时立即刷新
- **内置 LSP**（实验性）：插件自带的纯 Lua server，为 org buffer 提供链接、
  标签、TODO 关键字等补全，经 blink.cmp 的 `lsp` 源生效；
  不需要时删除 `orgmode.lua` 里的 `vim.lsp.enable("org")`

折叠（默认只显示顶层标题）、日期与重复任务、Refile、归档、计时、导出等
都是插件的标准功能，用法见 [orgmode.md](orgmode.md)。

> 日常使用教程（工作流 + 12 个使用场景）见 [orgmode.md](orgmode.md)；
> 忘了按键在 org buffer 内按 `g?`；官方文档执行 `:Org help`
> 或访问 <https://nvim-orgmode.github.io>。

### 6.11 which-key 快捷键提示

位置：`lua/plugins/which-key.lua`

按下 `<leader>`（空格）或其他前缀键后稍作停留，自动弹出可选快捷键面板。
所有自定义快捷键都写有 `desc` 描述，面板中显示可读说明而非原始命令。

**布局**：`preset = "modern"`——带边框与居中标题的浮窗（边框为 single，
与全局 `winborder` 一致），底部显示翻页与滚动按键提示；
面板内可用 `<C-d>` / `<C-u>` 滚动。

**分组标签**：`<leader>` 的子前缀都有名字与图标，按一下空格即可纵览全部功能：

| 前缀 | 分组 |
|------|------|
| `<leader>f` | 查找 Find |
| `<leader>g` | Git |
| `<leader>a` | AI 助手 |
| `<leader>t` | 翻译 Translate |
| `<leader>o` | 笔记与 Org |
| `<leader>m` | Markdown 元素 |
| `<leader>c` | 代码 Code |
| `<leader>s` | 参数交换 Swap |
| `<leader>u` | 开关 Toggle |

普通模式的 `s` 前缀（mini.surround）同样标注为"环绕 Surround"；
tex 文件里的 `\l` 前缀（VimTeX）标注为"VimTeX"。
分组项只给面板节点命名，不创建任何映射；想调整分组名或图标，
改 `which-key.lua` 的 `spec` 表即可。

**图标**：条目图标按 `desc` 关键词自动匹配（不区分大小写），内置规则已覆盖
find / search / git / code / toggle / buffer / window / diagnostic / format 等，
另有 grep / obsidian / org 三条补充规则；分组图标取自 mini.icons 的
filetype 图标（Git 󰊢、Markdown 󰍔、Org ），需 Nerd Font。

**内置前缀提示**：插件同时为 Neovim 默认按键生成说明——`g`、`z`、`]` / `[`、
`<C-w>` 窗口操作、操作符后的文本对象等；按 `'` 列出标记、`"` 列出寄存器、
`z=` 列出拼写建议。

**其他**：面板在按键停顿 200ms 后出现；手动调出用 `:WhichKey`（列全部）
或 `:WhichKey <leader>o`（指定前缀）；怀疑映射配置有误时执行
`:checkhealth which-key`。

### 6.12 mini 编辑增强与界面

位置：`lua/plugins/mini.lua`。
mini.nvim 是一个包含数十个独立模块的插件，这里按需 setup 启用其中的 12 个：

| 模块 | 功能 |
|------|------|
| mini.icons | 图标：状态栏、标签页、fzf-lua、which-key、render-markdown 共用；还模拟了 nvim-web-devicons，所以不用再装它 |
| mini.pairs | 括号、引号自动配对闭合（按 VSCode 规则判断何时补全，见下文） |
| mini.surround | 环绕符号的添加 / 删除 / 替换 / 跳转（按键见 5.11 节） |
| mini.comment | 注释（`gcc` / `gc`，Markdown 代码块内自动识别块内语言注释符） |
| mini.align | 可视模式交互对齐（`ga`），维护 Markdown 管道表格 |
| mini.bufremove | `<C-q>` 关闭 buffer 并保留窗口布局 |
| mini.files | `<leader>e` 分栏文件管理器 |
| mini.git / mini.diff | `:Git` 命令、状态栏分支信息；行号处的改动标记与 hunk 暂存 / 撤销（按键见 5.11 节） |
| mini.statusline | 状态栏（自定义布局与配色，见下文） |
| mini.tabline | buffer 标签页：两个以上 buffer 时显示，`[b` / `]b` 或鼠标点击切换 |
| mini.animate | 滚动、窗口大小变化、窗口打开 / 关闭的过渡动画；光标动画关闭，交给 kitty 的 `cursor_trail` |

**自动配对规则**（mini.pairs，改成与 VSCode 一致）：

- 光标右边是空白、行尾、闭合符号（`) ] } > ; : . , =`）或中文标点时才补全；右边紧挨着文字只插入单个字符，
  所以在一段话中间敲 `"` 或 `(` 不会多出一个闭合符
- 引号左边是字母、数字、汉字时不补全（`don't`、`他说"`）；Python 的 `f"` `r'` `rb"` 等字符串前缀照常补全
- 左边是反斜杠时不补全；右边正好是同一个引号 / 右括号时直接跳过；`<BS>` 成对删除、`<CR>` 展开不变
- Python 中连敲三个引号补成 `"""|"""`，中间回车展开成三行

**状态栏定制**（mini.statusline）：布局为
`模式 → git 分支 + 改动统计 + 诊断计数 → 文件名 → Org 计时 → filetype → 行列位置`，
模式段用 Catppuccin Mocha 彩色底（NORMAL 蓝 / INSERT 绿 / VISUAL 紫 /
REPLACE 红 / COMMAND 黄），内容段深灰底，非当前窗口整体灰化。
git 分支来自 mini.git，改动统计（`+新增 ~修改 -删除`）来自 mini.diff；配色定义在
`mini.lua` 的 `statusline_hl()`，换主题时自动重新应用。

Org 计时段（黄色高亮）只在 org clock 运行时出现，形如 `󰅐 0:23/1:00 写周报`
（`已用时长 / 预估工时 任务名`，没设 Effort 时只显示已用时长，
窗口窄于 100 列时只留时长）。取值来自 orgmode 官方的
`_G.orgmode.statusline()`，其内部有 300ms 防抖，因此可以在每次重画时调用；
clock in / out 后由 `orgmode.lua` 里的事件监听触发一次延迟重画，
静置时则由 `mini.lua` 中的 30 秒定时器推动计时数字继续跳动。

**启用更多模块**：在 `lua/plugins/mini.lua` 中加一行
`require("mini.xxx").setup({})` 即可（如
mini.operators 文本运算符、mini.sessions 会话管理等），
全部模块列表见 `:help mini.nvim`。

### 6.13 LaTeX 写作（VimTeX）

位置：`lua/plugins/latex.lua`（按键见 5.12 节）

**流程**：Neovim 写 `.tex` → tectonic 编译出 PDF → zathura 显示，SyncTeX 双向跳转：

- **保存即编译**：tectonic 不支持持续编译，改为每次 `:w` 编译一次；上一次还没编完就先停掉，
  保证 PDF 对应最新内容。第一次编译要下载宏包，约 10 秒，之后每次 1~2 秒
- **自动预览**：第一次编译成功后自动打开 zathura，之后每次编译完 zathura 自动刷新
- **正向跳转**（`\lv`）：zathura 翻到光标所在位置；**反向跳转**：zathura 里 `Ctrl` + 左键，
  Neovim 跳到对应源码行（Wayland 下终端窗口不会自动获得焦点，需要手动切回）
- **多文件项目**：在 `\input` 的子文件里保存也会编译主文件，VimTeX 自动找到主文件

**中文**：tectonic 基于 XeTeX，文档类用 `ctexart` / `ctexrep` / `ctexbook`
（或 `\usepackage{ctex}`）即可，不需要额外配置字体。

**错误与警告**：

- 只在出错时自动弹出 quickfix（光标留在原处），`\le` 随时打开 / 关闭列表。
  ctex 的五号字每次都会产生无害的 `Font shape ... substituted` 警告，所以有警告时不自动弹出
- VimTeX 原本只认 `-file-line-error` 格式的日志，并且靠"日志里有没有错误"判断编译成败；
  tectonic 的日志是传统格式，"未定义命令""缺少 `$`" 这类错误会被漏掉，编译失败也被当成成功。
  `latex.lua` 包装了 VimTeX 的日志解析，从 tectonic 的输出（`error: 文件:行号: 信息`）里补上
  这些错误，子文件里的错误也能定位到正确的文件和行

**补全**：`\ref{` / `\cite{` / `\usepackage{` / `\begin{` 由 VimTeX 提供（经 blink.cmp 的 `omni` 源），
`\alpha` 等数学符号由 blink-cmp-latex 提供。`.bib` 用 VimTeX 自带的 Lua 解析器读取，
不需要安装 bibtex 程序（`:checkhealth vimtex` 里关于 bibtex 的警告可以忽略）。

**与其他配置的配合**：

- tex 不启用 Treesitter 高亮（见 6.4 节）
- treesitter.lua 全局占用了 `ic` / `ac`（类），tex 文件里换回 VimTeX 的命令文本对象
- 输入法自动切换（6.1 节）照常工作，写中文正文、进普通模式编辑命令时自动切换

**排查**：`:checkhealth vimtex` 检查依赖；`\li` 查看当前主文件、编译器与查看器；
`\lo` 查看 tectonic 的完整输出。

---

## 七、自定义指南

| 需求 | 修改位置 |
|------|----------|
| 改编辑器选项 | `lua/core/options.lua` |
| 加 / 改通用快捷键 | `lua/core/keymaps.lua` |
| 加 / 改某插件的快捷键 | `lua/plugins/` 下对应文件（就近原则） |
| 加插件 | `lua/plugins/init.lua` 清单 + 新建 `lua/plugins/xxx.lua` 配置 |
| 加语言服务器 | `lua/plugins/lsp.lua` 中 `vim.lsp.enable("xxx")` |
| 加格式化工具 | `lua/plugins/lsp.lua` 中启用支持格式化的 LSP |
| 启用更多 mini 模块 | `lua/plugins/mini.lua` 加一行 `require("mini.xxx").setup({})` |
| 加 Treesitter 语言 | `lua/plugins/treesitter.lua` 开头的 `install({...})` 列表（需要 Treesitter 缩进时再加进 `ts_indent`） |
| 换 AI 模型 / 参数 | `lua/plugins/codecompanion.lua` 顶部的 `MODELS` 与 `adapters` 段 |
| 改查词 / 翻译的输出格式 | `lua/plugins/translate.lua` 的 `PROMPTS` |
| 换 LaTeX 编译器 / PDF 查看器 | `lua/plugins/latex.lua` 的 `vimtex_compiler_method` / `vimtex_view_method`（如装了 TeX Live 可改用 `latexmk` 持续编译） |
| 换笔记库路径 | `lua/plugins/obsidian.lua` 顶部的 `notes_path` |
| 换 Org 文件目录 | `lua/plugins/orgmode.lua` 顶部的 `org_path` |

**示例：添加一个插件**

```lua
-- 1. lua/plugins/init.lua 的 vim.pack.add({...}) 中加入：
"https://github.com/lewis6991/gitsigns.nvim",

-- 2. 新建 lua/plugins/gitsigns.lua：
require("gitsigns").setup({})

-- 3. 在 lua/plugins/init.lua 底部加入：
require("plugins.gitsigns")
```

重启 Neovim 即自动安装。

---

## 八、常见问题（FAQ）

**Q1：Python 文件按 `<leader>cf` 提示 "No LSP formatter for python"？**
ruff 语言服务器没有启动，通常是系统未安装 ruff：执行 `sudo pacman -S ruff`，
重新打开文件后用 `:checkhealth vim.lsp` 确认 ruff 已附加。

**Q2：诊断信息（错误波浪线）怎么不见了？**
本配置**默认全局关闭诊断**（`vim.diagnostic.enable(false)`）。
按 `<leader>ul` 切换显示，`gl` 随时查看当前行详情。
打开诊断后，光标所在行的诊断内容会直接展开显示在该行下方（`virtual_lines = { current_line = true }`），
其他行只显示波浪线和标志列，不会满屏都是诊断文字。

**Q3：which-key 不需要 setup 吗？**
只声明、不配置也能工作——which-key v3 的 plugin 文件会在启动 500ms 后
自动执行默认 setup。本配置在 `lua/plugins/which-key.lua` 中显式 setup，
是为了定制 modern 布局、图标规则与分组标签（见 6.11 节）；
显式 setup 抢先完成初始化后，默认的自动 setup 会直接跳过。

**Q4：catppuccin 主题在插件清单里找不到？**
它不是 vim.pack 管理的插件，而是 Arch 的 neovim 包自带的
`/usr/share/nvim/runtime/colors/catppuccin.vim`。换系统或发行版时，
若提示主题不存在，需改用插件方式安装（如 `catppuccin/nvim`）。

**Q5：`<leader>ff` 搜索结果里找不到某些文件？**
fzf-lua 遵循 `.gitignore` 并受 `fd`/`rg` 规则影响（本机设置了
`FZF_DEFAULT_COMMAND=fd --type f --hidden --exclude .git`）。
被 git 忽略的文件默认不会出现，这是预期行为。

**Q6：终端里怎么滚动查看历史输出？**
按 `jk` 退出终端模式进入普通模式，即可用 `hjkl`/`gg`/`G` 滚动翻页，
按 `i` 回到输入。

**Q7：启动时看到 fcitx5 相关报错或没有输入法切换？**
确认 `fcitx5-remote` 在 PATH 中（`which fcitx5-remote`）。
未安装时该功能整体静默跳过，不影响其他功能。

**Q8：在 Org 文件里按 `<leader>oo` / `<leader>ot`，为什么不是 Obsidian 的功能？**
orgmode 的快捷键是 org buffer 的**局部映射**，会覆盖同名全局映射：
org 文件内 `<leader>oo` 是"打开链接 / 日期"，`<leader>ot` 是"修改标签"；
离开 org buffer 后即恢复为 Obsidian 的全局映射。这是预期行为，
两者按文件类型各司其职（`.md` 用 Obsidian，`.org` 用 orgmode）。

**Q9：终端模式下 `<C-l>`（清屏）、`<C-k>`（删行）等按键不生效？**
`<C-h/j/k/l>` 已映射为窗口跳转且在终端模式下生效，因此不再发送给
终端里运行的程序。需要清屏时可直接输入 `clear` 命令；若希望某个键
传回终端程序，把 `lua/core/keymaps.lua` 中对应映射的模式从
`{ "n", "t" }` 改回 `"n"` 即可（终端里先按 `jk` 再跳窗）。

**Q10：搜索时不想忽略大小写怎么办？**
当前是 `ignorecase + smartcase` 组合：小写搜索词忽略大小写，
含大写字母则精确匹配。想临时精确搜索小写词，可在词尾加 `\C`
（如 `/foo\C`）；想全局改行为，见 `lua/core/options.lua` 搜索段。

**Q11：AI 补全（minuet）什么时候会发请求、怎么关？**
只在代码文件自动请求（停顿 400ms 后、每秒最多一次），org / markdown
等文本文件不会自动请求。DeepSeek FIM 计费很低，但介意的话随时按
`<leader>um` 关闭（等同 `:Minuet blink toggle`）；`<A-y>` 手动唤起
始终可用。

**Q12：为什么在 `import torch` 上按 `<C-]>` 会显示 `E433: No tags file`？**
LSP 附加到 buffer 后，Neovim 会把 `tagfunc` 设为 `vim.lsp.tagfunc`，
所以 `<C-]>` 会**先向 LSP 请求定义**（效果同 `gd`）；只有 LSP 没找到定义时，
才退回去查 ctags 的 `tags` 文件，而项目里没有这个文件，就报 `E433`。

所以看到 E433，说明 **Pyright 没解析到 `torch`**，按 Q13 排查即可，
不需要生成 tags。用 `:set tagfunc?` 可以确认：显示 `v:lua.vim.lsp.tagfunc`
说明 LSP 已附加。

**Q13：按 `gd` 没有跳转，或者 Pyright 提示找不到 `torch`？**
先在 Python 文件中执行 `:LspInfo`，确认有 `pyright` 客户端；再检查
`pyright-langserver` 是否在 PATH 中：

```bash
command -v pyright-langserver
```

打开的文件需要位于项目根目录下，并且项目根目录中要有 `.venv/bin/python`。
如果虚拟环境使用了其他目录名，请在 `lua/plugins/lsp.lua` 的 Pyright 配置中
调整 `python`、`venvPath` 和 `venv` 的设置。

**Q14：`<leader>ov` 只打开了 Obsidian，没有打开当前文件？**
当前文件不是 Markdown、还没保存过，或者找不到 `obsidian` 程序时，映射会给出提示，
先看 `:messages`。再确认路径和映射来源：

```vim
:echo expand('%:p')
:verbose nmap <leader>ov
```

也可以在终端里直接测试 Obsidian 能否处理 URI（路径要 URI 编码）：

```bash
obsidian 'obsidian://open?path=%2Fhome%2Flc%2FProjects%2Fminimind%2FREADME.md'
```

---

## 九、备份与回滚

`~/.config/nvim` 本身是 git 仓库，回滚用 git 即可：

```bash
cd ~/.config/nvim
git log --oneline              # 找到想回到的版本
git diff <commit> -- lua/      # 先看看差别
git checkout <commit> -- lua/plugins/xxx.lua   # 只回滚某个文件
git revert <commit>            # 撤销某次提交（保留历史）
```

插件版本由 `nvim-pack-lock.json` 锁定，回滚配置时连它一起回滚，
重启后执行 `:lua vim.pack.update(nil, { target = 'lockfile' })`，确认后插件回到锁定的版本
（不带 `target` 的 `vim.pack.update()` 是升级到最新，不是对齐锁定文件）。

> 早期重构前的单文件配置还备份在 `~/.config/nvim-backup-20260811-193741/`，
> 现在已经有 git 历史，确认用不到后可以删除。

---

> 配置即文档：每个 Lua 文件顶部都有职责说明，关键分支均有中文注释，
> 配合本手册的"修改位置"表格即可快速定位任何功能。

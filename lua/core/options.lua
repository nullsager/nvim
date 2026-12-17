-- 编辑器基础选项
-- 本模块必须最先加载：leader 键需要在所有快捷键映射之前设置。

vim.g.mapleader = " "

-- ---------------------------------------------------------
-- 外观
-- ---------------------------------------------------------
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.cursorline = true
-- 超长行折行完整显示（默认 nowrap 会把超出屏幕的部分藏在右侧）
-- 可用 <leader>uw 随时切换（见 keymaps.lua）
vim.opt.wrap = true
-- 折行后的续行保持原缩进；英文在单词边界处折行，而不是从单词中间断开
vim.opt.breakindent = true
vim.opt.linebreak = true
-- 标志列常驻：诊断 / git 标记出现时文字不会左右跳动
vim.opt.signcolumn = "yes"
vim.cmd.colorscheme("catppuccin")

-- 透明背景：清掉正文区域的背景色，露出 kitty 的 background_opacity（0.8），
-- 与 shell 的透明程度一致。浮窗、补全菜单、状态栏保留底色：它们叠在文字上方，
-- 透明了反而看不清。:colorscheme 会重设高亮，所以换主题后再清一次。
local function clear_normal_bg()
  for _, group in ipairs({ "Normal", "NormalNC" }) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.bg, hl.ctermbg = nil, nil
    vim.api.nvim_set_hl(0, group, hl)
  end
end
clear_normal_bg()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("UserTransparentBg", { clear = true }),
  callback = clear_normal_bg,
  desc = "Clear Normal background to show kitty transparency",
})
vim.o.winborder = "single"

-- ---------------------------------------------------------
-- 剪贴板与滚动
-- ---------------------------------------------------------
-- 本地使用 wl-copy/xclip；SSH 里的 Neovim 没有远程桌面剪贴板，改用
-- OSC 52 让终端转发，和本地系统剪贴板保持统一。
-- 读取只在 kitty 里启用（需要 kitty.conf 的 clipboard_control 允许）。其他终端
-- 可能不支持 / 禁止 OSC 52 读取，配合 unnamedplus 时每次 p 都会卡住等终端响应，
-- 所以仍只用 OSC 52 复制，粘贴读 Neovim 自己的寄存器；从本地粘贴进来用终端
-- 自带的粘贴（Ctrl+Shift+V）。
if vim.env.SSH_TTY or vim.env.SSH_CONNECTION then
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste_from_register()
    return { vim.fn.split(vim.fn.getreg('"'), "\n"), vim.fn.getregtype('"') }
  end
  local can_read = vim.env.TERM == "xterm-kitty"
  vim.g.clipboard = {
    name = can_read and "OSC 52" or "OSC 52 (copy only)",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = {
      ["+"] = can_read and osc52.paste("+") or paste_from_register,
      ["*"] = can_read and osc52.paste("*") or paste_from_register,
    },
  }
end
vim.opt.clipboard:append("unnamedplus")
vim.opt.scrolloff = 10
vim.opt.sidescrolloff = 10

-- ---------------------------------------------------------
-- 缩进
-- ---------------------------------------------------------
vim.opt.tabstop = 2 -- tabwidth
vim.opt.shiftwidth = 2 -- indent width
vim.opt.softtabstop = 2 -- soft tab stop not tabs on tab/backspace
vim.opt.expandtab = true -- use spaces instead of tabs

-- ---------------------------------------------------------
-- 搜索
-- ---------------------------------------------------------
-- 搜索时忽略大小写；但搜索词里含大写字母时恢复区分（smartcase）
vim.opt.ignorecase = true
vim.opt.smartcase = true

-- ---------------------------------------------------------
-- 其他
-- ---------------------------------------------------------
vim.opt.undofile = true
vim.opt.splitbelow = true
vim.opt.splitright = true
-- CursorHold 事件与 swap 文件写入的触发间隔（默认 4000ms 偏慢）
vim.opt.updatetime = 250
-- 组合键等待时间（默认 1000ms）：插入模式的 jk 映射让每个 j 都要等这么久
-- 才确认不是 jk；leader 组合键有 which-key 面板提示，300ms 足够
vim.opt.timeoutlen = 300
-- 可视块编辑时允许光标越过行尾（改表格、对齐文本很好用）
vim.opt.virtualedit = "block"
-- 打开文件时折叠全部展开（Treesitter 折叠见 plugins/treesitter.lua）；
-- 只影响初始状态，orgmode 等自己设置折叠层级的插件不受影响
vim.opt.foldlevelstart = 99
vim.opt.swapfile = false

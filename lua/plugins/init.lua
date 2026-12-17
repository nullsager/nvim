-- 插件清单与加载入口
-- 使用 Neovim 内置的 vim.pack 管理插件，版本锁定见 nvim-pack-lock.json。

vim.pack.add({
  -- 快捷键提示
  "https://github.com/folke/which-key.nvim",

  -- 编辑增强
  "https://www.github.com/echasnovski/mini.nvim",

  -- 补全
  { src = "https://github.com/saghen/blink.cmp", version = vim.version.range("1.*") },
  "https://github.com/erooke/blink-cmp-latex",
  "https://github.com/rafamadriz/friendly-snippets",
  "https://github.com/milanglacier/minuet-ai.nvim",

  -- LSP 与模糊搜索（图标由 mini.nvim 的 mini.icons 提供）
  "https://github.com/neovim/nvim-lspconfig",
  "https://github.com/ibhagwan/fzf-lua",

  -- 笔记
  "https://github.com/obsidian-nvim/obsidian.nvim",

  -- Org mode
  "https://github.com/nvim-orgmode/orgmode",

  -- Markdown 渲染
  "https://github.com/MeanderingProgrammer/render-markdown.nvim",

  -- LaTeX 写作（编译 + zathura 预览）
  "https://github.com/lervag/vimtex",

  -- 通用依赖库（codecompanion 需要）
  "https://www.github.com/nvim-lua/plenary.nvim",

  -- Treesitter
  "https://github.com/neovim-treesitter/treesitter-parser-registry",
  "https://github.com/neovim-treesitter/nvim-treesitter",
  "https://github.com/nvim-treesitter/nvim-treesitter-textobjects",
  "https://github.com/nvim-treesitter/nvim-treesitter-context",

  -- AI 助手
  { src = "https://www.github.com/olimorris/codecompanion.nvim", version = vim.version.range("^19.0.0") },
})

-- 各插件的详细配置
require("plugins.which-key")
require("plugins.mini")
require("plugins.minuet")
require("plugins.completion")
require("plugins.lsp")
require("plugins.fzf")
require("plugins.treesitter")
require("plugins.obsidian")
require("plugins.orgmode")
require("plugins.codecompanion")
require("plugins.translate")
require("plugins.markdown")
require("plugins.latex")

-- The Neovim the demo is recorded in: the plugin, and gitsigns to mark the changed lines.
local demo = vim.fs.dirname(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p"))
local gitsigns = vim.env.GITSIGNS or vim.fn.expand("~/.local/share/nvim/lazy/gitsigns.nvim")
vim.opt.rtp:prepend(vim.fs.dirname(demo))
vim.opt.rtp:prepend(gitsigns)

vim.o.termguicolors = true
vim.o.background = "dark"
vim.o.number = true
vim.o.signcolumn = "yes"
vim.o.swapfile = false
vim.o.tabstop = 4
require("gitsigns").setup({ linehl = true })

-- Backgrounds only, so syntax colours survive on changed lines.
-- The demo's changes are staged, which gitsigns highlights with groups of their own.
for _, stage in ipairs({ "", "Staged" }) do
	for kind, colour in pairs({ Add = "#12351f", Change = "#14304a", Changedelete = "#14304a" }) do
		vim.api.nvim_set_hl(0, "GitSigns" .. stage .. kind .. "Ln", { bg = colour })
	end
end
vim.api.nvim_set_hl(0, "QuickFixLine", { bg = "#4a4368", bold = true })
vim.o.cmdheight = 0

-- :SS (by default) toggles the mouse wheel between scrolling and reviewing the quickfix
-- list. The wheel's side of it, in lua/scroll-to-review/, is loaded on first use.

if vim.g.loaded_scroll_to_review then
	return
end
vim.g.loaded_scroll_to_review = true

require("scroll-to-review").setup()

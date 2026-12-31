-- :SS toggles the mouse wheel between scrolling and reviewing the quickfix list.
-- The work is in lua/scroll-to-review/, loaded on first use.

if vim.g.loaded_scroll_to_review then
	return
end
vim.g.loaded_scroll_to_review = true

vim.api.nvim_create_user_command("SS", function()
	local on = require("scroll-to-review.wheel").toggle()
	vim.notify("Mouse wheel: " .. (on and "review the quickfix list" or "scroll"))
end, { desc = "Toggle the mouse wheel between scrolling and reviewing the quickfix list" })

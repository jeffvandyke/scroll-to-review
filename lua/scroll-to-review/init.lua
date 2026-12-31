-- setup() is only for options: :SS works without it.
local M = {}

---@param opts { key: string? }? `key` toggles the review, like :SS. None by default.
function M.setup(opts)
	if opts and opts.key then
		vim.keymap.set("n", opts.key, "<Cmd>SS<CR>", { desc = "Toggle reviewing the quickfix list with the wheel" })
	end
end

return M

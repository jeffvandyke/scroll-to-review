-- The command, the optional key, and what both of them do.
local M = {}

local command ---@type string? the command's name, once it exists

---Take over the mouse wheel, or give it back.
function M.toggle()
	local on = require("scroll-to-review.wheel").toggle()
	vim.notify("Mouse wheel: " .. (on and "review the quickfix list" or "scroll"))
end

---Optional: the plugin sets itself up as :SS, with no key.
---@param opts { command: string?, key: string? }?
function M.setup(opts)
	opts = opts or {}
	-- This runs before or after plugin/, depending on the plugin manager: without a
	-- `command` here, keep the name it already has.
	local name = opts.command or command or "SS"
	if command and command ~= name then
		vim.api.nvim_del_user_command(command)
	end
	command = name
	local desc = "Toggle the mouse wheel between scrolling and reviewing the quickfix list"
	vim.api.nvim_create_user_command(name, M.toggle, { desc = desc })
	if opts.key then
		vim.keymap.set("n", opts.key, M.toggle, { desc = desc })
	end
end

return M

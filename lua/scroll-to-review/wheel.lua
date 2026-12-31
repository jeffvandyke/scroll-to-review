-- What a turn of the wheel does: step to another quickfix entry, or scroll the current hunk.
--
-- A hunk taller than its window can be read with the wheel. After a pause on it the wheel
-- scrolls, until the hunk has been read through (see hunk.lua). The next notch then steps on.

local hunk_at = require("scroll-to-review.hunk")

local M = {}

-- Some terminals send several events per wheel notch: events this close together are one notch.
local BURST_MS = 10
-- How long the wheel rests on a tall hunk before it scrolls instead of stepping.
local PAUSE_MS = 400

local wheel = { ["<ScrollWheelDown>"] = true, ["<ScrollWheelUp>"] = false } -- key = downwards
local on = false
local burst ---@type integer? events so far in the notch being collected
local last_notch = 0 ---@type integer hrtime when the last notch was done
local reading ---@type integer? quickfix index of the hunk the wheel is scrolling
local replaced = {} ---@type table[] the wheel mappings ours took the place of

local function step(down)
	-- At either end of the list the command fails: stay where we are.
	if not pcall(vim.cmd, down and "cnext" or "cprevious") then
		return
	end
	reading = nil
	vim.cmd("normal! zv") -- open folds over the target
	hunk_at.show(down)
end

local function notch(down, events, paused)
	local hunk = hunk_at.current()
	local scrolls = hunk and (reading == hunk.idx or (hunk.tall and paused))
	if scrolls and not hunk_at.read_through(hunk, down, paused) then
		reading = hunk.idx
		-- As far as the wheel would have scrolled by itself.
		hunk_at.scroll(hunk, down, events * (tonumber(vim.o.mousescroll:match("ver:(%d+)")) or 3))
	else
		step(down)
	end
end

local function on_wheel(down)
	if burst then
		burst = burst + 1
		return
	end
	burst = 1
	local paused = vim.uv.hrtime() - last_notch >= PAUSE_MS * 1e6
	-- Act after the wait, not before: a slow step (opening a file) would push the rest
	-- of the burst past the window, and they would count again.
	vim.defer_fn(function()
		local events = burst
		burst = nil
		notch(down, events, paused)
		last_notch = vim.uv.hrtime()
	end, BURST_MS)
end

local function global_map(mode, key)
	for _, map in ipairs(vim.api.nvim_get_keymap(mode)) do
		if map.lhs == key then
			return map
		end
	end
end

---Take over the mouse wheel, or give it back.
---@return boolean on whether the wheel now reviews the quickfix list
function M.toggle()
	on = not on
	reading = nil
	if on then
		-- Look before mapping anything: one mapping can cover both modes.
		replaced = {}
		for key in pairs(wheel) do
			for _, mode in ipairs({ "n", "x" }) do
				replaced[#replaced + 1] = global_map(mode, key)
			end
		end
		for key, down in pairs(wheel) do
			vim.keymap.set({ "n", "x" }, key, function()
				on_wheel(down)
			end, { desc = "Wheel: review, " .. (down and "forwards" or "backwards") })
		end
	else
		for key in pairs(wheel) do
			vim.keymap.del({ "n", "x" }, key)
		end
		for _, map in ipairs(replaced) do
			vim.fn.mapset(map)
		end
	end
	return on
end

return M

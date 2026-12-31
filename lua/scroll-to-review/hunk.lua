-- The hunk behind the current quickfix entry: how tall it is and where it is on screen.

local M = {}

-- Lines an entry covers. `end_lnum` wins; otherwise the entry's text says, either as
-- "hunk +<added> -<deleted>" (the script in the README) or as `:Gitsigns setqflist` writes
-- it, "Added (-10,0 +11,5): ...". Anything else is a single line.
local function length(item)
	if item.end_lnum > item.lnum then
		return item.end_lnum - item.lnum + 1
	end
	local added = item.text:match("^%s*hunk %+(%d+)")
	if not added then
		local start, count = item.text:match("^%a+%s+%(%-[%d,]+ %+(%d+),?(%d*)%)")
		added = start and (count ~= "" and count or 1)
	end
	return math.max(tonumber(added) or 1, 1)
end

---The current quickfix entry, if its file is on screen.
function M.current()
	local idx = vim.fn.getqflist({ idx = 0 }).idx
	local item = vim.fn.getqflist({ idx = idx, items = 0 }).items[1]
	local win = item and item.bufnr > 0 and vim.fn.bufwinid(item.bufnr) or -1
	if win == -1 then
		return
	end
	local count = vim.api.nvim_buf_line_count(item.bufnr)
	local first = math.min(math.max(item.lnum, 1), count)
	local last = math.min(first + length(item) - 1, count)
	local scrolloff = vim.wo[win].scrolloff
	scrolloff = scrolloff >= 0 and scrolloff or vim.o.scrolloff
	local height = vim.fn.winheight(win)
	-- Screen rows the hunk takes, wrapped lines included.
	local rows = vim.api.nvim_win_text_height(win, { start_row = first - 1, end_row = last - 1 }).all
	return {
		idx = idx,
		win = win,
		first = first,
		last = last,
		height = height,
		rows = rows,
		-- Can't all be on screen with a row to spare below it.
		tall = rows > height - math.max(scrolloff, 1),
	}
end

-- Screen row of a line (1 = top): 0 if above the window, math.huge if below it.
local function screen_row(win, lnum)
	local top = vim.fn.line("w0", win)
	if lnum < top then
		return 0
	elseif lnum > vim.fn.line("w$", win) then
		return math.huge
	end
	return vim.api.nvim_win_text_height(win, { start_row = top - 1, end_row = lnum - 1 }).all
end

---Has the reader got through the hunk in this direction? Downwards: its end is above
---mid-screen, or they paused with it on screen. An end on the bottom row doesn't count:
---a row below it shows there is no more. Upwards the same goes for its start.
function M.read_through(hunk, down, paused)
	local row = screen_row(hunk.win, down and hunk.last or hunk.first)
	if down then
		return row <= hunk.height / 2 or (paused and row < hunk.height)
	end
	-- A hunk near the top of its file can't be pushed down to mid-screen.
	return row > hunk.height / 2 or (row > 0 and (paused or vim.fn.line("w0", hunk.win) == 1))
end

---Scroll the hunk's window by screen lines.
function M.scroll(hunk, down, lines)
	vim.api.nvim_win_call(hunk.win, function()
		vim.cmd("normal! " .. lines .. vim.keycode(down and "<C-e>" or "<C-y>"))
	end)
end

---Place the view after stepping onto an entry. Runs in the window the step left us in.
function M.show(down)
	local hunk = M.current()
	if hunk and hunk.tall and not down then
		-- Arriving backwards: show its end, so it reads upwards as one long document.
		vim.api.nvim_win_set_cursor(0, { hunk.last, 0 })
		vim.cmd("normal! zb")
	else
		-- A big hunk starts at the top to show as much of it as possible, a small one mid-screen.
		vim.cmd("normal! " .. (hunk and hunk.rows > hunk.height / 2 and "zt" or "zz"))
	end
	-- Leave a row below the hunk, so it's plain where it ends. A tall hunk seen from its
	-- start is left alone: its end belongs further down.
	if hunk and (not hunk.tall or not down) and screen_row(hunk.win, hunk.last) == hunk.height then
		vim.cmd("normal! " .. vim.keycode("<C-e>"))
	end
end

return M

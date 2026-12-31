local H = require("helpers")

-- Entry 2 is a tall hunk (lines 100 to 219) in the middle of a file; entry 3 is a whole
-- new file, ending at its end; the window is 37 rows.
local FILES = { ["a.txt"] = 400, ["new.txt"] = 64, ["c.txt"] = 50 }
local QF = {
	"a.txt:10:hunk +3 -0",
	"a.txt:100:hunk +120 -0",
	"new.txt:1:hunk +64 -0",
	"c.txt:5:hunk +2 -0",
}

local function review(fn, opts)
	return function()
		local s = H.open(vim.tbl_extend("force", { files = FILES, qf = QF }, opts or {}))
		local ok, err = pcall(fn, s)
		s.close()
		assert(ok, err)
	end
end

local function rest_down(s)
	s.rest()
	return s.down()
end

return {
	{ "a tall hunk opens with its start at the top", review(function(s)
		local v = s.down()
		H.eq({ 2, 100 }, { v.idx, v.top })
	end) },
	{ "spinning passes a tall hunk without scrolling it", review(function(s)
		s.down()
		H.eq(3, s.down().idx)
	end) },
	{ "after a rest the wheel scrolls a tall hunk", review(function(s)
		s.down()
		local v = rest_down(s)
		H.eq({ 2, 103 }, { v.idx, v.top })
		H.eq(106, s.down().top, "and keeps scrolling without another rest")
	end) },
	{ "it steps on once the hunk's end is above mid-screen", review(function(s)
		s.down()
		local v, last = rest_down(s), nil
		while v.idx == 2 do
			last, v = v, s.down()
		end
		H.eq(3, v.idx)
		H.ok(219 - last.top + 1 <= last.height / 2, "left too early, top line " .. last.top)
		H.ok(219 - (last.top - 3) + 1 > last.height / 2, "left too late, top line " .. last.top)
	end) },
	{ "after a rest with the end on screen, the next notch steps on", review(function(s)
		s.down()
		local v = rest_down(s)
		while v.bot < 222 do
			v = s.down()
		end
		H.eq(3, rest_down(s).idx)
	end) },
	{ "an end on the bottom row scrolls further instead", review(function(s)
		s.down()
		s.down()
		local v = rest_down(s)
		while v.bot < 64 do
			v = s.down()
		end
		H.eq(v.height, v.bot - v.top + 1, "the last line should be on the bottom row")
		v = rest_down(s)
		H.eq(3, v.idx)
		H.ok(v.bot - v.top + 1 < v.height, "no blank row under the end")
		H.eq(4, rest_down(s).idx)
	end) },
	{ "stepping back onto a tall hunk shows its end", review(function(s)
		s.down()
		s.down()
		local v = s.up()
		H.eq(2, v.idx)
		H.ok(v.top > 100 and v.bot >= 219, "shows " .. v.top .. " to " .. v.bot)
		s.rest()
		H.eq(v.top - 3, s.up().top, "and then reads upwards")
	end) },
	{ "scrolling up steps back once the view cannot go higher", review(function(s)
		s.down()
		s.down()
		local v = rest_down(s)
		while v.bot < 60 do
			v = s.down()
		end
		for _ = 1, 30 do
			v = s.up()
			if v.idx ~= 3 then
				break
			end
		end
		H.eq(2, v.idx)
	end) },
	{ "a hunk that only just fits opens with a row below its end", review(function(s)
		local v = s.down()
		H.eq(2, v.idx)
		H.ok(v.bot > 134, "last line of the hunk is on the bottom row")
		H.ok(v.top <= 100, "start of the hunk is off screen")
	end, {
		scrolloff = 2,
		qf = { "a.txt:10:hunk +1 -0", "a.txt:100:hunk +35 -0" },
	}) },
	{ "a gitsigns entry's text gives the hunk's height", review(function(s)
		s.down()
		H.eq(103, rest_down(s).top)
	end, { qf = { "a.txt:10:x", "a.txt:100:Added   (-99,0 +100,120): x" } }) },
}

local H = require("helpers")

-- Several hunks in one file, small and tall, touching and far apart, and a new file.
local HUNKS = {
	{ "a.txt", 10, 3 }, { "a.txt", 14, 2 }, { "a.txt", 30, 60 }, { "a.txt", 95, 4 },
	{ "a.txt", 200, 100 }, { "a.txt", 305, 80 }, { "a.txt", 390, 11 }, { "b.txt", 1, 150 },
}

-- Wheel to the other end of the list, resting on a hunk until all of it has been seen.
local function walk(s, down)
	local goal = down and #HUNKS or 1
	local v = s.state()
	local seen, rested, order = {}, false, { v.idx }
	local function look()
		for line = v.top, v.bot do
			seen[line] = true
		end
	end
	local function unseen()
		local _, first, count = unpack(HUNKS[v.idx])
		for line = first, first + count - 1 do
			if not seen[line] then
				return line
			end
		end
	end
	look()
	for _ = 1, 500 do
		if v.idx == goal and not unseen() then
			return order
		end
		if not rested and unseen() then
			s.rest()
			rested = true
		end
		local new = down and s.down(3) or s.up(3)
		if new.idx ~= v.idx then
			H.eq(nil, unseen(), "unseen line in entry " .. v.idx)
			seen, rested = {}, false
			order[#order + 1] = new.idx
		end
		v = new
		look()
	end
	error("stuck on entry " .. v.idx)
end

local function both_ways(scrolloff)
	return function()
		local qf = {}
		for i, h in ipairs(HUNKS) do
			qf[i] = ("%s:%d:hunk +%d -0"):format(unpack(h))
		end
		local s = H.open({ files = { ["a.txt"] = 400, ["b.txt"] = 150 }, qf = qf, scrolloff = scrolloff })
		local ok, err = pcall(function()
			H.eq({ 1, 2, 3, 4, 5, 6, 7, 8 }, walk(s, true))
			H.eq({ 8, 7, 6, 5, 4, 3, 2, 1 }, walk(s, false))
		end)
		s.close()
		assert(ok, err)
	end
end

return {
	{ "every line of every hunk can be reached, forwards and back", both_ways(0) },
	{ "the same with scrolloff 8", both_ways(8) },
}

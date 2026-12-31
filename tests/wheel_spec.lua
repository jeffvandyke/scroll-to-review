local H = require("helpers")

local function short_hunks(fn)
	return function()
		local qf = {}
		for i = 1, 8 do
			qf[i] = ("a.txt:%d:hunk +1 -0"):format(i * 10)
		end
		local s = H.open({ files = { ["a.txt"] = 100 }, qf = qf })
		local ok, err = pcall(fn, s)
		s.close()
		assert(ok, err)
	end
end

return {
	{ "one notch moves one entry", short_hunks(function(s)
		H.eq(2, s.down().idx)
		H.eq(1, s.up().idx)
	end) },
	{ "a notch sent as three events moves one entry", short_hunks(function(s)
		H.eq(2, s.down(3).idx)
	end) },
	{ "notches that follow each other fast each count", short_hunks(function(s)
		for _ = 1, 5 do
			s.down(3)
		end
		H.eq(6, s.state().idx)
	end) },
	{ "the wheel stops at both ends", short_hunks(function(s)
		H.eq(1, s.up().idx)
		for _ = 1, 10 do
			s.down()
		end
		H.eq(8, s.state().idx)
		H.eq("", s.eval("v:errmsg"))
	end) },
	{ ":SS again gives the wheel back", short_hunks(function(s)
		s.command("silent SS")
		H.eq("", s.eval("maparg('<ScrollWheelDown>', 'n')"))
		H.eq(1, s.down().idx)
	end) },
}

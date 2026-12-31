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
	{ "turning it off restores your own wheel mappings", short_hunks(function(s)
		s.command("silent SS")
		s.command("nnoremap <ScrollWheelDown> <Cmd>let g:mine = 1<CR>")
		s.command([[lua vim.keymap.set({ "n", "x" }, "<ScrollWheelUp>", function() end, { desc = "mine" })]])
		s.command("noremap <S-ScrollWheelUp> k")
		local maps = "map(['n','x'], {_, m -> map(['<ScrollWheelDown>','<ScrollWheelUp>'], "
			.. "{_, k -> [maparg(k, m, 0, 1)->get('rhs'), maparg(k, m, 0, 1)->get('desc')]})})"
		local before = s.eval(maps)
		s.command("silent SS")
		s.command("silent SS")
		H.eq(before, s.eval(maps))
		s.down()
		H.eq(1, s.eval("g:mine"))
	end) },
	{ "a mapping for every mode comes back too", short_hunks(function(s)
		s.command("silent SS")
		s.command("noremap <ScrollWheelDown> j")
		s.command("silent SS")
		s.command("silent SS")
		H.eq({ "j", "j", "j" }, s.eval("map(['n','x','o'], {_, m -> maparg('<ScrollWheelDown>', m)})"))
	end) },
	{ "setup's key toggles like :SS", short_hunks(function(s)
		s.command([[lua require("scroll-to-review").setup({ key = "gs" })]])
		local function press()
			s.command([[silent execute "normal gs"]])
			return s.eval("maparg('<ScrollWheelDown>', 'n')") ~= ""
		end
		H.eq(false, press(), "wheel taken")
		H.eq(true, press(), "wheel taken")
	end) },
	{ "setup without a key maps nothing", short_hunks(function(s)
		local count = "len(nvim_get_keymap('n'))"
		local before = s.eval(count)
		s.command([[lua require("scroll-to-review").setup({})]])
		H.eq(before, s.eval(count))
	end) },
}

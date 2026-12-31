-- A child Neovim with the plugin, a quickfix list and the wheel on, driven over RPC.
local H = {}

H.root = vim.fs.dirname(vim.fs.dirname(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p")))

-- Longer than the plugin's pause, and well inside it.
local REST_MS, SPIN_MS = 500, 60

function H.tmpdir()
	local dir = vim.fn.tempname()
	vim.fn.mkdir(dir, "p")
	return dir
end

function H.write(path, lines)
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile(lines, path)
end

---@param spec { files: table<string, integer>, qf: string[], scrolloff: integer? }
---`files` maps a name to its number of lines. The window showing them is 37 rows tall.
function H.open(spec)
	local dir = H.tmpdir()
	for name, count in pairs(spec.files) do
		local lines = {}
		for i = 1, count do
			lines[i] = tostring(i)
		end
		H.write(dir .. "/" .. name, lines)
	end
	H.write(dir .. "/qf", spec.qf)
	local chan = vim.fn.jobstart({
		vim.v.progpath, "--clean", "--embed", "--headless", "-n",
		"--cmd", "set rtp^=" .. vim.fn.fnameescape(H.root),
		"-q", "qf",
		"-c", "set lines=50 columns=120 scrolloff=" .. (spec.scrolloff or 0),
		"-c", "copen | wincmd p",
		"-c", "silent SS",
	}, { cwd = dir, rpc = true })

	local s = {}
	function s.eval(expr)
		return vim.rpcrequest(chan, "nvim_eval", expr)
	end
	function s.command(cmd)
		vim.rpcrequest(chan, "nvim_command", cmd)
	end
	function s.state()
		local v = s.eval("[getqflist({'idx':0}).idx, line('w0'), line('w$'), winheight(0)]")
		return { idx = v[1], top = v[2], bot = v[3], height = v[4] }
	end
	-- One notch of the wheel, sent as `events` events at once.
	function s.send(down, events)
		for _ = 1, events or 1 do
			vim.rpcnotify(chan, "nvim_input_mouse", "wheel", down and "down" or "up", "", 0, 5, 5)
		end
	end
	local function notch(down, events)
		s.send(down, events)
		vim.wait(SPIN_MS)
		return s.state()
	end
	function s.down(events)
		return notch(true, events)
	end
	function s.up(events)
		return notch(false, events)
	end
	function s.rest()
		vim.wait(REST_MS)
	end
	function s.close()
		vim.fn.jobstop(chan)
		vim.fn.delete(dir, "rf")
	end
	vim.wait(2000, function()
		local ok, ready = pcall(s.eval, "v:vim_did_enter && !empty(maparg('<ScrollWheelDown>', 'n'))")
		return ok and ready == 1
	end)
	return s
end

function H.eq(want, got, what)
	if not vim.deep_equal(want, got) then
		error(("%s: wanted %s, got %s"):format(what or "value", vim.inspect(want), vim.inspect(got)), 2)
	end
end

function H.ok(cond, what)
	if not cond then
		error(what or "condition is false", 2)
	end
end

return H

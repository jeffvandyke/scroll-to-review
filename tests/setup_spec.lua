local H = require("helpers")

-- Which of :SS and :Review exist after starting with the plugin and these arguments.
local function commands(...)
	local out = vim.system({
		vim.v.progpath, "--clean", "--headless",
		"--cmd", "set rtp^=" .. vim.fn.fnameescape(H.root),
		...,
	}):wait()
	return out.stderr
end

local report = "lua io.stderr:write(vim.fn.exists(':SS'), ' ', vim.fn.exists(':Review'))"
local rename = "lua require('scroll-to-review').setup({ command = 'Review' })"

return {
	{ "the command is :SS by default", function()
		H.eq("2 0", commands("-c", report, "-c", "qa!"))
	end },
	{ "it can be renamed before the plugin loads", function()
		H.eq("0 2", commands("--cmd", rename, "-c", report, "-c", "qa!"))
	end },
	{ "it can be renamed after the plugin loads", function()
		H.eq("0 2", commands("-c", rename, "-c", report, "-c", "qa!"))
	end },
}

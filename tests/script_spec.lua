-- The review script in the README, run on a throwaway repository.
local H = require("helpers")

local function script()
	local readme = table.concat(vim.fn.readfile(H.root .. "/README.md"), "\n")
	return assert(readme:match("<!%-%- review%-script %-%->\n```sh\n(.-)\n```"), "no script in README")
end

local function run(dir, ...)
	local out = vim.system({ ... }, { cwd = dir, text = true }):wait()
	assert(out.code == 0, table.concat({ ... }, " ") .. ": " .. out.stderr)
	return out.stdout
end

-- Runs the script with a stand-in `nvim` that keeps the quickfix file it was given.
local function review(setup)
	local dir, tools = H.tmpdir(), H.tmpdir()
	local function git(...)
		run(dir, "git", "-c", "user.name=t", "-c", "user.email=t@example.com", ...)
	end
	git("init", "-q")
	setup(dir, git)
	H.write(tools .. "/review", vim.split(script(), "\n"))
	H.write(tools .. "/nvim", { "#!/bin/sh", 'cp "$2" "$QF_COPY"' })
	vim.fn.setfperm(tools .. "/nvim", "rwxr-xr-x")
	local out = vim.system({ "sh", tools .. "/review" }, {
		cwd = dir,
		text = true,
		env = { PATH = tools .. ":" .. vim.env.PATH, QF_COPY = tools .. "/qf" },
	}):wait()
	local qf = vim.fn.filereadable(tools .. "/qf") == 1 and vim.fn.readfile(tools .. "/qf") or {}
	return qf, out, dir
end

local function commit_all(git)
	git("add", "-A")
	git("commit", "-qm", "base")
end

local ten = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" }
local changed = { "1", "two", "3", "4", "5", "6", "7", "8", "9", "10", "11" }

local function mixed(dir, git)
	H.write(dir .. "/edit.txt", ten)
	H.write(dir .. "/gone.txt", ten)
	H.write(dir .. "/yarn.lock", ten)
	commit_all(git)
	H.write(dir .. "/edit.txt", changed)
	H.write(dir .. "/yarn.lock", changed)
	vim.fn.delete(dir .. "/gone.txt")
	H.write(dir .. "/new file.txt", { "a", "b", "c" })
end

return {
	{ "one entry per hunk, one per lockfile, untracked files included", function()
		local qf = review(mixed)
		H.eq({
			"edit.txt:2:hunk +1 -1 ",
			"edit.txt:11:hunk +1 -0 ",
			"deleted: gone.txt",
			"yarn.lock:2:hunk +1 -1 ",
			"new file.txt:1:hunk +3 -0 ",
		}, qf)
	end },
	{ "Neovim reads the list, and the wheel skips deleted files", function()
		local qf, _, dir = review(mixed)
		H.write(dir .. "/qf", qf)
		local got = run(dir, vim.v.progpath, "--clean", "--headless", "-n", "-q", "qf", "-c",
			"lua io.write(vim.json.encode(vim.tbl_map(function(i) return i.valid == 1 and vim.fn.bufname(i.bufnr) or '-' end, vim.fn.getqflist())))",
			"-c", "qa!")
		H.eq({ "edit.txt", "edit.txt", "-", "yarn.lock", "new file.txt" }, vim.json.decode(got:match("%[.*%]")))
	end },
	{ "changes with no line to jump to are still listed", function()
		local qf, out = review(function(dir, git)
			H.write(dir .. "/run me.sh", ten)
			vim.fn.writefile({ "x\ny" }, dir .. "/data.bin", "b") -- "\n" in an item is a NUL byte
			commit_all(git)
			vim.fn.setfperm(dir .. "/run me.sh", "rwxr-xr-x")
			vim.fn.writefile({ "x\nz" }, dir .. "/data.bin", "b")
			vim.fn.writefile({}, dir .. "/empty")
			git("init", "-q", "inner")
			H.write(dir .. "/inner/f", ten)
		end)
		H.eq({
			"no lines to show: data.bin",
			"no lines to show: run me.sh",
			"no lines to show: empty",
			"no lines to show: inner/",
		}, qf)
		H.eq("", out.stderr)
	end },
	{ "a textconv filter doesn't move the line numbers", function()
		local qf = review(function(dir, git)
			H.write(dir .. "/.gitattributes", { "*.up diff=up" })
			H.write(dir .. "/a.up", ten)
			git("config", "diff.up.textconv", "sed p")
			commit_all(git)
			H.write(dir .. "/a.up", changed)
		end)
		H.eq({ "a.up:2:hunk +1 -1 ", "a.up:11:hunk +1 -0 " }, qf)
	end },
	{ "says so when nothing changed", function()
		local qf, out = review(function(dir, git)
			H.write(dir .. "/a.txt", ten)
			commit_all(git)
		end)
		H.eq({}, qf)
		H.ok(out.stdout:find("nothing changed since HEAD", 1, true), out.stdout)
	end },
}

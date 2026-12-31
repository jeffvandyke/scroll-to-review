-- nvim -l tests/run.lua [name]   runs tests/*_spec.lua, or the one named.
local dir = vim.fs.dirname(vim.fn.fnamemodify(arg[0], ":p"))
package.path = dir .. "/?.lua;" .. package.path

local failed, total = 0, 0
for _, file in ipairs(vim.fn.glob(dir .. "/" .. (arg[1] or "*") .. "_spec.lua", false, true)) do
	print(vim.fs.basename(file))
	for _, test in ipairs(dofile(file)) do
		total = total + 1
		local ok, err = pcall(test[2])
		failed = failed + (ok and 0 or 1)
		print((ok and "  ok   " or "  FAIL ") .. test[1] .. (ok and "" or "\n       " .. tostring(err)))
	end
end
print(("%d tests, %d failed"):format(total, failed))
os.exit((failed == 0 and total > 0) and 0 or 1)

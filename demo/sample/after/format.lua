local M = {}

function M.line(book)
	local stars = book.rating and (" " .. string.rep("*", book.rating)) or ""
	return book.title .. " by " .. book.author .. stars
end

return M

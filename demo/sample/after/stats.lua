local shelf = require("bookshelf")

local M = {}

function M.summary()
	local rated, total = 0, 0
	for _, book in ipairs(shelf.all()) do
		if book.rating then
			rated, total = rated + 1, total + book.rating
		end
	end
	local average = rated > 0 and total / rated or 0
	return ("%d books, %.1f stars on average"):format(shelf.count(), average)
end

return M

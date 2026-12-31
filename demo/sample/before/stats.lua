local shelf = require("bookshelf")

local M = {}

function M.summary()
	return shelf.count() .. " books"
end

return M

-- A small shelf of books, kept in memory.
local M = {}

local books = {}

function M.add(title, author, rating)
	assert(title and title ~= "", "a book needs a title")
	books[#books + 1] = { title = title, author = author or "unknown", rating = rating }
	return #books
end

function M.remove(index)
	return table.remove(books, index)
end

function M.count()
	return #books
end

function M.get(index)
	return books[index]
end

function M.all()
	local copy = {}
	for i, book in ipairs(books) do
		copy[i] = book
	end
	table.sort(copy, function(a, b)
		return a.title < b.title
	end)
	return copy
end

return M

-- Find books by title or author, best matches first.
local shelf = require("bookshelf")

local M = {}

-- How much each kind of match counts.
local SCORES = {
	exact = 100,
	prefix = 60,
	word = 40,
	anywhere = 10,
}

local function normalise(text)
	text = text:lower()
	text = text:gsub("^the%s+", "")
	text = text:gsub("[%p]", "")
	return (text:gsub("%s+", " "))
end

local function words(text)
	local list = {}
	for word in text:gmatch("%S+") do
		list[#list + 1] = word
	end
	return list
end

local function score(field, query)
	if field == query then
		return SCORES.exact
	end
	if field:sub(1, #query) == query then
		return SCORES.prefix
	end
	for _, word in ipairs(words(field)) do
		if word == query then
			return SCORES.word
		end
	end
	if field:find(query, 1, true) then
		return SCORES.anywhere
	end
	return 0
end

function M.find(text)
	local query = normalise(text or "")
	if query == "" then
		return {}
	end

	local hits = {}
	for _, book in ipairs(shelf.all()) do
		local title = score(normalise(book.title), query)
		local author = score(normalise(book.author), query)
		local best = math.max(title, author)
		if best > 0 then
			hits[#hits + 1] = { book = book, score = best }
		end
	end

	table.sort(hits, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.book.title < b.book.title
	end)

	return hits
end

return M

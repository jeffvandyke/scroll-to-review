local shelf = require("bookshelf")
local format = require("format")
local search = require("search")

local commands = {}

function commands.add(args)
	shelf.add(args[1], args[2], tonumber(args[3]))
	print("Added " .. args[1])
end

function commands.list()
	for i, book in ipairs(shelf.all()) do
		print(i .. ". " .. format.line(book))
	end
end

function commands.find(args)
	for _, hit in ipairs(search.find(table.concat(args, " "))) do
		print(format.line(hit.book))
	end
end

function commands.remove(args)
	local book = shelf.remove(tonumber(args[1]))
	print("Removed " .. book.title)
end

local name = table.remove(arg, 1) or "list"
commands[name](arg)

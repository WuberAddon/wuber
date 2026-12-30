-- 3.0.0, Core.Log: every reason word the code can write into the bug report's log is reached by a test. log_words.txt names the test file for
-- each (made by tests/v3_shell/log_words.lua, whose head says how); here the list is held to the source both ways, so that a new line of the log
-- can't come without somebody having seen it, and one that is gone leaves the list. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local M = dofile(T.dir .. "/v3_shell/log_words.lua")

local function files()
	local root, out = T.dir .. "/../Wuber", {}
	for line in io.lines(root .. "/Wuber.toc") do
		local rel = line:gsub("\r", ""):match("^%s*([^#%s].-%.lua)%s*$")
		if rel then rel = rel:gsub("\\", "/") out[#out + 1] = { rel, root .. "/" .. rel } end
	end
	return out
end

test("log words: each event and reason of the source is in the list with the test that reaches it, and the list has no other", function()
	local all, list, gone = M.source(files()), M.list(T.dir .. "/v3_shell/log_words.txt"), {}
	ok(#all > 350, "the source was read: " .. #all)
	local missing = {}
	for k in pairs(list) do gone[k] = true end
	for _, p in ipairs(all) do
		local pair = p[1] .. " " .. p[2]
		if not list[pair] then missing[#missing + 1] = pair .. " (" .. p[3] .. ")" end
		gone[pair] = nil
	end
	eq(table.concat(missing, "\n"), "", "reached by no test (reach it in one, then: lua5.1 tests/v3_shell/log_words.lua take <file>)")
	local old = {}
	for k in pairs(gone) do old[#old + 1] = k end
	table.sort(old)
	eq(table.concat(old, "\n"), "", "in the list, no longer in the source")
	local seen = {}
	for pair, file in pairs(list) do
		if not seen[file] then
			seen[file] = true
			local f = io.open(T.dir .. "/" .. file .. ".lua", "rb") or io.open(T.dir .. "/" .. file, "rb")
			ok(f ~= nil, pair .. ": " .. file .. " is there")
			if f then f:close() end
		end
	end
end)

test("log words: short fixed words: small letters, figures, points and dashes, so that no text of a player can stand there", function()
	for _, p in ipairs(M.source(files())) do
		ok(p[1]:find("^[%l%d%.%-%*%?]+$") ~= nil and #p[1] <= 32, "event " .. p[1] .. " (" .. p[3] .. ")")
		ok(p[2]:find("^[%l%d%-%*%?_]+$") ~= nil and #p[2] <= 60, "reason " .. p[2] .. " (" .. p[3] .. ")")
	end
end)

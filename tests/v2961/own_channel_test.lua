-- 2.9.9, words typed on Wuber's own channel: every chat window hides them (Net.Base), so nobody is read as asking for a summon
-- there; the same words on a channel people can read list the player as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "297 own channel"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ASK = "WTB summon to Undercity"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function says(w, a, from, channel, index, base)
	a:fire("CHAT_MSG_CHANNEL", ASK, from, "", channel, "", "", 0, index, base, 0, 1, "Player-1-" .. key(from):gsub(" ", ""))
	w:advance(1)
	return a.W.Drive.customers[key(from)]
end

test("297 own channel: words on Wuber's channel list nobody, the same words in Trade do", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANA, { spot = "Undercity", class = "WARLOCK" })
	T.settle(w)
	T.goOnline(a)
	local name, index = a.W.CHANNEL, a.W.ChannelIndex()
	ok(index, "setup: Ana is on the channel")
	eq(says(w, a, "Dan Miller", index .. ". " .. name, index, name), nil, "on Wuber's channel")
	eq(says(w, a, "Eve Moss", "", index, ""), nil, "known by its number alone")
	for i = 1, 6 do says(w, a, "Sam " .. string.char(64 + i), index .. ". " .. name, index, name) end
	eq(next(a.W.Drive.customers), nil, "nobody is listed")
	local c = says(w, a, "Cal Brown", "2. Trade - City", 2, "Trade - City")
	ok(c, "in Trade: listed as before")
	for i = 1, 6 do says(w, a, "Sam " .. string.char(64 + i), index .. ". " .. name, index, name) end
	ok(a.W.Drive.customers[key("Cal Brown")], "and stays listed")
	T.clean(w)
end)

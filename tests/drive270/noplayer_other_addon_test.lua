-- "No player named" lines after a whisper to someone offline: Wuber hides the game's answer to its own hidden whisper, and
-- leaves every other line alone. The scene (17 December 2026): at each login and /reload the player saw "No player named"
-- lines about two of their own characters who were offline. Those names were also on Wuber's lists (drivers heard before,
-- the Wuber Helper's list), and Wuber's own question to them bounced too, but those lines were hidden; the lines that showed
-- followed another addon's hidden whisper to the same characters, a few seconds after login.
-- What this pins: Wuber's whisper to an offline name prints nothing; another addon's whisper to that name later, and the
-- player's own /w, still print the game's line (Wuber only hides what its own whisper caused).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ME, OFF = "Rider Bounce", "Gone Window"

local function line(name) return ("No player named '%s' is currently playing."):format(name) end

local function shownNotFound(c)
	local n = 0
	for _, l in ipairs(c.chatShown) do
		if tostring(l.text):find("No player named", 1, true) then n = n + 1 end
	end
	return n
end

local function scene()
	local w = T.newWorld()
	local c = w:addClient(ME, { spot = "Orgrimmar", class = "MAGE", faction = "Horde" })
	T.settle(w)
	return w, c
end

test("no player named: Wuber's own whisper to an offline name prints no line", function()
	local w, c = scene()
	local before = w.failedAddonWhispers or 0
	ok(c.W.SendTo(OFF, "Q", "1", "0"), "Wuber asks the offline name")
	w:advance(3)
	eq((w.failedAddonWhispers or 0) - before, 1, "the game answered that whisper with its line")
	eq(shownNotFound(c), 0, "the line about Wuber's own whisper is hidden")
	T.clean(w)
end)

test("no player named: another addon's whisper to the same name later still prints the game's line", function()
	local w, c = scene()
	ok(c.W.SendTo(OFF, "Q", "1", "0"), "Wuber asks the offline name")
	w:advance(30) -- (well past Wuber's window for its own line)
	eq(shownNotFound(c), 0, "Wuber's line was hidden")
	c.env.C_ChatInfo.RegisterAddonMessagePrefix("OtherAddon")
	c.env.C_ChatInfo.SendAddonMessage("OtherAddon", "hello", "WHISPER", OFF)
	w:advance(3)
	eq(shownNotFound(c), 1, "the other addon's bounce is not Wuber's to hide")
	c:chatEvent("CHAT_MSG_SYSTEM", line(OFF))
	eq(shownNotFound(c), 2, "the player's own /w bounce shows too")
	T.clean(w)
end)

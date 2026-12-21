-- 20261219-063756-H-Wuber-Net-Outreach-lua
local T = ...
local test, eq = T.test, T.eq

local function qTo(w, c, to)
	local n, want = 0, c.W.Key(to)
	for _, e in ipairs(w:messages("Q", nil, "WHISPER")) do
		if e.target and c.W.Key(e.target) == want then n = n + 1 end
	end
	return n
end

test("pitrickle mention blocked at send time does not suppress sender for an hour", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:addBot("Test Char", { spot = "Orgrimmar", acceptsInvites = false, faction = "Horde" })
	w:advance(90)

	local origInCombat = c.W.InCombat
	w:chatFrom("Test Char", "does anyone use wuber?", "CHANNEL", "Trade", "Horde")
	c.W.InCombat = function() return true end
	w:advance(25)
	eq(qTo(w, c, "Test Char"), 0, "no Q sent while in combat")

	c.W.InCombat = origInCombat
	w:advance(20)
	w:chatFrom("Test Char", "does anyone use wuber?", "CHANNEL", "Trade", "Horde")
	w:advance(40)
	eq(qTo(w, c, "Test Char"), 1, "second mention sends Q since the first was never sent")

	T.clean(w)
end)

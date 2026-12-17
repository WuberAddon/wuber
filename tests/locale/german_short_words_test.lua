-- German words that were cut on screen: the driver row's "gelandet" (" · gelandet" lost its end in the narrow rows of a
-- 1366x768 window) and the bounty note on the rider's Home, whose second line hung 5 below the list's view. Both are short
-- now. The bounds: the row word is no wider than the English one (which fits every row), and the note stays on one line
-- of the page (324 wide) with the 8% margin the layout check gives German.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function german()
	local w = T.newWorld()
	w:setLocale("deDE")
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, locale = "deDE",
		allowMissing = not T.HAVE_UI, saved = { Wuber = { coach = true, languageTest = true } },
		prepare = function(env) env.GetLocale = function() return "deDE" end end })
	T.settle(w)
	return c.W
end

test("locale german: the driver row's 'landed' is no wider than in English", function()
	local W = german()
	local de = W.L["landed"]
	ok(de ~= "landed", "control: the client reads German")
	local wide, room = W.Theme.MeasureText(" · " .. de, "sub", "regular"), W.Theme.MeasureText(" · landed", "sub", "regular")
	ok(wide <= room, ("'%s' is %.1f wide, the English word %.1f"):format(de, wide, room))
	eq(W.Lf("landed · pays %s", "Dan"):sub(1, #de), de, "the row says the same word when the rider pays a crew member")
end)

test("locale german: the bounty note stays on one line of the rider's Home", function()
	local W = german()
	local note = W.UI.BOUNTY_NOTE
	ok(note ~= "A bounty is a wish, not a payment. You still pay the driver's fare.", "control: the note is German")
	local wide = W.Theme.MeasureText(note, "caption", "regular") * 1.08
	ok(wide <= 324, ("the note is %.1f wide with its margin, the page has 324"):format(wide))
end)

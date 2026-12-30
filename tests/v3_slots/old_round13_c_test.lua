-- Cases taken out of tests/round13_c.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean

---------------------------------------------------------------------------
-- Review of round 13: the driver's screens (I8) and the pay card (I14)
---------------------------------------------------------------------------

local function tipOf(c, f)
	local gt = c.env.GameTooltip
	H.state[gt].tipLines = {}
	local fn = H.state[f] and H.state[f].scripts and H.state[f].scripts.OnEnter
	ok(fn, "the control has a tooltip")
	if fn then fn(f) end
	local out = {}
	for _, l in ipairs(H.state[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

test("r13 c: I8 - the driver never reads ritual: plan.say, the big button's tooltips (card, slot, floating), /wuber drive spell; /cast still names the spell", function()
	local w = newWorld()
	local a = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	ok(DR.SetOpen(true), "open")
	w:addBot("Dan Miller")
	w:botWhisper("Dan Miller", a, "summon pls")
	w:advance(4)
	local p = DR.Plan()
	ok(type(p) == "table" and p.macrotext and p.macrotext:find("/cast Ritual of Summoning", 1, true),
		"the macro casts the spell by its name: " .. tostring(p and p.macrotext))
	ok(p.say and p.say:find("casts the summon", 1, true), "plan.say: " .. tostring(p.say))
	ok(not tostring(p.say):lower():find("ritual", 1, true), "plan.say: " .. tostring(p.say))
	-- the floating button's tooltip (the macro shown with the spell said plainly)
	local b = a.env.WuberDriveButton
	ok(b, "the big button")
	local ft = tipOf(a, b)
	ok(ft:find("casts the summon", 1, true), "floating: " .. ft)
	ok(not ft:lower():find("ritual", 1, true), "floating: " .. ft)
	-- (re-review) the macro built with one name, the spell found by another now: still no name
	local ritual = DR.Ritual
	DR.Ritual = function() return "Summon Circle", true end
	local ft2 = tipOf(a, b)
	ok(ft2:find("/cast the summoning spell", 1, true) and not ft2:lower():find("ritual", 1, true), "another name since: " .. ft2)
	DR.Ritual = ritual
	-- the console's card and slot
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	local v = W.Driver.ui.console
	for _, f in ipairs({ v.hero, v.slot }) do
		local t = tipOf(a, f)
		ok(t:find("casts the summon", 1, true), "card/slot: " .. t)
		ok(not t:lower():find("ritual", 1, true), "card/slot: " .. t)
	end
	for _, t in ipairs(a:visibleTexts()) do ok(not t:lower():find("ritual", 1, true), "on screen: " .. t) end
	-- the commands
	local n0 = #a.chatLines
	a:slash("/wuber drive spell")
	a:slash("/wuber drive ritual")
	a:slash("/wuber drive")
	ok(#a.chatLines > n0, "the commands answered")
	for i = n0 + 1, #a.chatLines do ok(not a.chatLines[i]:lower():find("ritual", 1, true), "said: " .. a.chatLines[i]) end
	local said = table.concat(a.chatLines, "\n", n0 + 1)
	ok(said:find("The button casts the summoning spell", 1, true), "said: " .. said)
	-- a name of the player's own is theirs to see
	local n1 = #a.chatLines
	a:slash("/wuber drive spell Beschwörungsritual")
	local own = table.concat(a.chatLines, "\n", n1 + 1)
	ok(own:find("Beschwörungsritual", 1, true), "own name: " .. own)
	clean(w)
end)

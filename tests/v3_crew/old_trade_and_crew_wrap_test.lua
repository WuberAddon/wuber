-- Cases taken out of tests/guards2/trade_and_crew_wrap_test.lua when version 3 was split up: they look at the screens of the part "crew" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA, CAL, BOB = T.ANITA, T.ANA, T.BEA, T.CAL, T.BOB

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

-- guards Wuber/UI/Driver/Crew.lua:102, Wuber/UI/Driver/Crew.lua:106, Wuber/UI/Driver/Crew.lua:107,
-- Wuber/UI/Driver/Crew.lua:296, Wuber/UI/Driver/Crew.lua:298, Wuber/UI/Driver/Crew.lua:304,
-- Wuber/UI/Driver/Crew.lua:309, Wuber/UI/Driver/Crew.lua:320, Wuber/UI/Driver/Crew.lua:324, Wuber/UI/Driver/Crew.lua:325
test("guards2 b20 wrap 1: Crew page wraps member news with shareNotes off, colours offline red, and grows Just you card cleanly", function()
	-- 1. Member news line with Share notes off at 3840x2160 @ 2.2 wraps (card height > 60) and is never cut
	local w = T.newWorld()
	local pw, ph, ui, sc = 3840, 2160, 1.0, 2.2
	local unitH = 768 / ui
	local unitW = pw / ph * unitH
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = { { name = BEA, role = "lock", app = true } } } }
	local a = w:addClient(ANA, {
		spot = "Undercity", class = "WARLOCK", screenW = unitW, screenH = unitH, physW = pw, physH = ph,
		saved = { Wuber = { chars = chars, scale = sc, scaleV = 2 } },
	})
	T.settle(w)
	local DR = a.W.Drive
	DR.SetOpt("shareNotes", false)
	DR.Crew = function()
		return { { name = BEA, key = key(BEA), role = "lock", app = true, silent = true, here = false } }
	end
	a.W.UI.Toggle(true)
	w:advance(2)
	a.W.UI.ShowDrive("crew")
	w:advance(1)
	local scr = a.W.UI.drive.screens.crew
	local r1 = scr.members.list[1]
	ok(r1.sub:IsTruncated() ~= true, "member news line with shareNotes=off is not truncated")
	eq(r1.sub:CanWordWrap(), true, "member news line wraps onto a second line")
	ok(r1:GetHeight() >= (r1.name:GetStringHeight() or 0) + (r1.sub:GetStringHeight() or 0), "member card grew to fit wrapped news line (" .. tostring(r1:GetHeight()) .. ")")

	-- (2.6.0, text fit group 6: no typed 1.06 spare any more; the one fit rule: the line wraps when the wider of the kit's
	-- measure and the game's own answer is more than the room, and it is never cut)
	-- (the room is read again after the page is drawn: the line's width is the one the update gives it)
	local function room() return r1.sub:GetWidth() end
	local origSW = r1.sub.GetStringWidth
	local origMT = a.W.Theme.MeasureText
	-- the measure is wider than the room (game says 0): the words wrap onto a second line, are not cut, the card holds them
	r1.sub.GetStringWidth = function() return 0 end
	a.W.Theme.MeasureText = function() return room() * 1.2 end
	scr.update()
	eq(r1.sub:CanWordWrap(), true, "a measure wider than the room wraps the news line even when GetStringWidth is 0")
	ok(r1:GetHeight() >= (r1.name:GetStringHeight() or 0) + (r1.sub:GetStringHeight() or 0), "the card grew to hold the second line (" .. tostring(r1:GetHeight()) .. ")")
	-- (the fake game counts what is drawn through the same measure, so the stub is taken off before asking whether it is cut)
	a.W.Theme.MeasureText = origMT
	ok(r1.sub:IsTruncated() ~= true, "the wrapped news line is not cut")

	-- the kit's measure says it fits (50% of room) but the game's own answer says a one-line label is cut (a client font that runs
	-- wider than measured; the game's own answer, IsTruncated, decides in the one fit rule): the label takes word wrap and is not cut
	local origIT = r1.sub.IsTruncated
	a.W.Theme.MeasureText = function() return room() * 0.5 end
	r1.sub.GetStringWidth = function() return room() + 6 end
	r1.sub.IsTruncated = function(self) return origIT(self) or self:CanWordWrap() ~= true end
	scr.update()
	r1.sub.IsTruncated = origIT
	eq(r1.sub:CanWordWrap(), true, "the game saying a one-line news line is cut makes it wrap, even when the measure is 50% of room")
	ok(r1.sub:IsTruncated() ~= true, "the news line is not cut once it wraps")
	ok(r1:GetHeight() >= (r1.name:GetStringHeight() or 0) + (r1.sub:GetStringHeight() or 0), "the card holds the line (" .. tostring(r1:GetHeight()) .. ")")
	r1.sub.GetStringWidth = origSW
	a.W.Theme.MeasureText = origMT
	T.clean(w)

	-- 2. Disconnected in-group member heard recently (silent=false) says "offline" in red; online peer uses muted colour
	local w2 = T.newWorld()
	local chars2 = { [key(ANA)] = { captain = "", wizard = true, crew = { { name = BEA, role = "helper", app = true }, { name = CAL, role = "helper", app = true } } } }
	local a2 = w2:addClient(ANA, { spot = "Undercity", class = "WARLOCK", saved = { Wuber = { chars = chars2 } } })
	a2.crewRule = true
	w2:addBot(BEA, { spot = "Undercity", class = "MAGE" })
	w2:addBot(CAL, { spot = "Undercity", class = "MAGE" })
	T.settle(w2)
	local g2 = w2:group({ ANA, BEA, CAL })
	w2:advance(1.5)
	local tNow = a2.env.GetTime()
	a2.W.Drive.peers[key(BEA)] = { name = BEA, at = tNow, role = "H" }
	a2.W.Drive.peers[key(CAL)] = { name = CAL, at = tNow, role = "H" }
	w2:player(BEA).online = false
	w2:rosterChanged(g2)
	w2:advance(1.5)
	T.openDrive(a2)
	a2.W.UI.ShowDrive("crew")
	w2:advance(1)
	local scr2 = a2.W.UI.drive.screens.crew
	local mBea, mCal = scr2.members.list[1], scr2.members.list[2]
	if mBea.name:GetText():find("Cal", 1, true) then mBea, mCal = mCal, mBea end
	eq(mBea.sub:GetText(), "offline", "disconnected in-group Wuber helper sub says offline")
	eq(mCal.sub:GetText(), "Clicks the portal", "online Wuber helper sub says role without offline")
	local rr, rg, rb = a2.W.Theme.RGB("bad") -- (version 3: the red that can be read on every look)
	local mr, mg, mb = a2.W.Theme.RGB("muted")
	local br, bg, bb = mBea.sub:GetTextColor()
	local cr, cg, cb = mCal.sub:GetTextColor()
	ok(math.abs(br - rr) < 0.02 and math.abs(bg - rg) < 0.02 and math.abs(bb - rb) < 0.02, "offline crew member sub is red")
	ok(math.abs(cr - mr) < 0.02 and math.abs(cg - mg) < 0.02 and math.abs(cb - mb) < 0.02, "online helper sub is muted")
	T.clean(w2)

	-- 3. Solo Warlock with a party stranger below "Just you": "Just you" wraps and pushes head2 below its grown bottom
	local w3 = T.newWorld()
	local chars3 = { [key(ANA)] = { captain = "", wizard = true, crew = {} } }
	local a3 = w3:addClient(ANA, {
		spot = "Undercity", class = "WARLOCK", screenW = unitW, screenH = unitH, physW = pw, physH = ph,
		saved = { Wuber = { chars = chars3, scale = sc, scaleV = 2 } },
	})
	w3:addBot(BOB, { spot = "Undercity", class = "MAGE" })
	T.settle(w3)
	w3:group({ ANA, BOB })
	w3:advance(1.5)
	a3.W.UI.Toggle(true)
	w3:advance(2)
	a3.W.UI.ShowDrive("crew")
	w3:advance(1)
	local scr3 = a3.W.UI.drive.screens.crew
	local justYou = scr3.members.list[1]
	eq(justYou.sub:GetText(), "You need two others in your group to click the portal before you can open.", "Warlock Just you text")
	ok(justYou.sub:IsTruncated() ~= true, "Just you sub is not truncated")
	local tallH = justYou:GetHeight()
	ok(tallH >= (justYou.name:GetStringHeight() or 0) + (justYou.sub:GetStringHeight() or 0), "Just you card grew to hold wrapped text")
	ok(justYou.sub:GetTop() - justYou.sub:GetStringHeight() >= justYou:GetBottom(), "the last line ends inside the card")
	ok(scr3.head2.title:IsShown(), "In your group heading shown below Just you")
	ok(scr3.head2.title:GetTop() <= justYou:GetBottom() - 6, "head2 placed below the grown Just you card with full gap")

	-- Non-Warlock Just you line shows helper role text
	a3.W.Drive.IsWarlock = function() return false end
	scr3.update()
	eq(justYou.sub:GetText(), "Clicks the portal", "non-Warlock Just you sub shows helper role")
	-- (version 3: every row has room for a second line, so it need not be taller)
	ok(tallH >= justYou:GetHeight(), "wrapped Just you card (" .. tallH .. ") was not lower than one-line helper card (" .. justYou:GetHeight() .. ")")
	T.clean(w3)
end)

-- (2.6.4) "You know the job. Start your own service?" was a nudge on the Drive tab's welcome page for Warlocks who had clicked 25
-- portals for others and never drove. (3.0.0) That page is gone, and with it the nudge: whoever never drove, of every class and
-- however often they clicked for others, has the crew setup on the Drive tab at once, with one button that starts their own service.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function open(w, name, opts)
	opts = opts or {}
	local c = w:addClient(name or T.BOB, { spot = "Orgrimmar", class = opts.class or "WARLOCK", simple = opts.simple ~= false })
	T.settle(w)
	if opts.advanced ~= nil then c.W.SetAdvanced(opts.advanced) end
	c.W.db.clicker = { n = opts.clicksBoard or 0, all = opts.clicksAll, via = {} }
	local ch = c.W.Char()
	ch.wizard, ch.welcomed = opts.wizard == true, opts.welcomed == true
	if opts.rankN ~= nil then ch.rank = { n = opts.rankN, seen = {} } end
	if opts.paidRides ~= nil then c.W.db.drive.stats.rides = opts.paidRides end
	c.W.UI.Toggle(true)
	w:advance(3)
	c:clickText(c.W.L["Drive"])
	w:advance(1)
	return c, c.W.Mod("UI.Driver.Wizard").view
end
local NUDGE = "You know the job. Start your own service?"

test("own_service_nudge: a Warlock who never drove has the start of their own service at once, after 0, 24 and 25 clicks for others, in both modes", function()
	for _, o in ipairs({ { clicksAll = 0 }, { clicksBoard = 10, clicksAll = 24 }, { clicksBoard = 2, clicksAll = 25 }, { clicksBoard = 2, clicksAll = 25, advanced = true } }) do
		local w = T.newWorld()
		local c, v = open(w, T.BOB, o)
		eq(c.W.ClickTotal(), o.clicksAll, "total clicks")
		eq(c.W.Driver.Mode(), "setup") ok(v.main:IsVisible(), "the button is there")
		eq(plain(v.main.label:GetText()), "Invite a friend", "and it is the first step")
		ok(not hasText(c, NUDGE), "no nudge beside it")
		T.clean(w)
	end
end)

test("own_service_nudge: no other class is sent away, and a Warlock who drove is not nudged", function()
	local w1 = T.newWorld()
	local c1, v1 = open(w1, T.ALICE, { class = "MAGE", advanced = true, clicksAll = 30 })
	ok(not hasText(c1, NUDGE), "no nudge for a Mage")
	eq(plain(v1.main.label:GetText()), "Invite a friend", "the same page, with what a Mage needs")
	T.clean(w1)
	for what, o in pairs({ ["setup done"] = { wizard = true }, ["confirmed summons"] = { rankN = 1 }, ["paid rides"] = { paidRides = 1 } }) do
		local w = T.newWorld()
		o.clicksAll = 30
		local c = open(w, T.BOB, o)
		ok(not hasText(c, NUDGE), "no nudge: " .. what)
		T.clean(w)
	end
end)

test("own_service_nudge: the page is there again after its button, a redraw and on a second character, until they drive", function()
	local w = T.newWorld()
	local c, v = open(w, T.BOB, { clicksAll = 25 })
	c:clickOn(v.main)
	w:advance(1)
	c:clickText(c.W.L["Drive"])
	w:advance(1)
	ok(v.main:IsVisible(), "back on the tab: the page is still there")
	c.W.Driver.RefreshNow()
	ok(v.main:IsVisible(), "also after a redraw")
	local _, v2 = open(w, T.CAL, { clicksAll = 25 })
	ok(v2.main:IsVisible(), "a second character has it too")
	T.clean(w)
end)

test("own_service_nudge: whoever goes on without the setup is not shown it again on this character, and a second one still sees it", function()
	local w = T.newWorld()
	local c, v = open(w, T.BOB, { advanced = true, clicksAll = 25 })
	c:clickOn(v.back)
	w:advance(1)
	eq(c.W.Char().welcomed, true, "saved for this character")
	ok(not v.main:IsVisible(), "gone")
	c.W.Driver.RefreshNow()
	c:clickText("Ride")
	w:advance(1)
	c:clickText("Drive")
	w:advance(1)
	ok(not v.main:IsVisible(), "and it stays gone")
	local other, v2 = open(w, T.CAL, { advanced = true, clicksAll = 25 })
	ok(not other.W.Char().welcomed, "not saved for the second one")
	ok(v2.main:IsVisible(), "who sees it")
	T.clean(w)
end)

test("own_service_nudge: a headline of two lines pushes what stands under it down", function()
	local old = T.H.textMetrics
	T.H.textMetrics = dofile("tools/preview/textlayout.lua") -- (the shipped fonts' widths: the words wrap as in the game)
	local w = T.newWorld()
	w:setLocale("deDE")
	local c = open(w, T.BOB, { clicksAll = 0 })
	local v = c.W.Mod("UI.Driver.Wizard").view
	ok(v.head:IsVisible() and v.text:IsVisible(), "headline and line are there")
	local one = v.head:GetStringHeight()
	c.W.L["You need %d clickers"] = "Du brauchst noch %d Klicker, die für dich auf das Portal klicken" -- (a longer translation)
	c.W.Driver.RefreshNow()
	w:advance(0.5)
	ok(v.head:GetStringHeight() > one * 1.5, "control: the headline has two lines: " .. tostring(v.head:GetText()))
	ok(v.head:GetTop() - v.head:GetStringHeight() >= v.text:GetTop() - 0.5, ("the line (%s) sits under the headline (%s, %s high)"):format(tostring(v.text:GetTop()), tostring(v.head:GetTop()), tostring(v.head:GetStringHeight())))
	T.clean(w)
	T.H.textMetrics = old
end)

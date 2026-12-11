-- Tests for 2.6.4 step 05e: "You know the job. Start your own service?" nudge for Warlocks with 25+ clicks who never drove.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if plain(t):find(needle, 1, true) then return true end
	end
	return false
end

local function setupWarlock(w, name, opts)
	opts = opts or {}
	local c = w:addClient(name or T.BOB, {
		spot = "Orgrimmar",
		class = opts.class or "WARLOCK",
		simple = opts.simple ~= false,
	})
	T.settle(w)
	if opts.advanced ~= nil then
		c.W.SetAdvanced(opts.advanced)
	end
	if opts.clicksAll ~= nil or opts.clicksBoard ~= nil then
		c.W.db.clicker = {
			n = opts.clicksBoard or 0,
			all = opts.clicksAll,
			via = {},
		}
	end
	local ch = c.W.Char()
	ch.wizard = opts.wizard == true
	ch.welcomed = opts.welcomed == true
	if opts.drive ~= nil then ch.drive = opts.drive end
	if opts.rankN ~= nil then ch.rank = { n = opts.rankN, seen = {} } end
	if opts.paidRides ~= nil then c.W.db.drive.stats.rides = opts.paidRides end
	c.W.UI.Toggle(true)
	w:advance(2.5)
	c:clickText(c.W.L["Drive"])
	w:advance(1)
	return c
end

test("own_service_nudge: shown at 25 total clicks (board and off-board) for Warlock who never drove, hidden at 24", function()
	-- 24 clicks -> hidden
	local w1 = T.newWorld()
	local c1 = setupWarlock(w1, T.BOB, { simple = true, clicksBoard = 10, clicksAll = 24 })
	eq(c1.W.Advanced(), false, "starts in Simple mode")
	eq(c1.W.ClickTotal(), 24, "total clicks is 24")
	ok(not hasText(c1, "You know the job. Start your own service?"), "no nudge at 24 clicks")
	T.clean(w1)

	-- 25 clicks (mostly off-board: n = 2, all = 25) in Simple mode -> shown on welcome card
	local w2 = T.newWorld()
	local c2 = setupWarlock(w2, T.BOB, { simple = true, clicksBoard = 2, clicksAll = 25 })
	eq(c2.W.ClickTotal(), 25, "total clicks is 25")
	local v2 = c2.W.Driver.ui.welcome
	ok(v2 ~= nil and v2:IsVisible(), "welcome card is visible in Simple mode")
	ok(v2.nudge ~= nil and v2.nudge:IsVisible(), "nudge is visible at 25 clicks in Simple mode")
	ok(hasText(c2, "You know the job. Start your own service?"), "nudge text visible in Simple mode")
	ok(v2.nudge.showMe ~= nil and v2.nudge.showMe:IsVisible(), "Show me button is visible")
	eq(plain(v2.nudge.showMe.label:GetText()), "Show me", "Show me button label")

	-- Advanced mode (not yet welcomed/wizard) -> shown
	c2.W.SetAdvanced(true)
	c2.W.Driver.RefreshNow()
	ok(v2.nudge:IsVisible(), "nudge also visible in Advanced mode before setup")
	T.clean(w2)
end)

test("own_service_nudge: hidden for non-Warlock and for Warlock who drove", function()
	-- Non-Warlock with 25 clicks -> hidden
	local w1 = T.newWorld()
	local c1 = setupWarlock(w1, T.ALICE, { class = "MAGE", advanced = true, clicksAll = 30 })
	ok(not hasText(c1, "You know the job. Start your own service?"), "no nudge for non-Warlock")
	T.clean(w1)

	-- Warlock who finished wizard -> hidden
	local w2 = T.newWorld()
	local c2 = setupWarlock(w2, T.BOB, { simple = true, clicksAll = 30, wizard = true })
	ok(not hasText(c2, "You know the job. Start your own service?"), "no nudge when wizard completed")
	T.clean(w2)

	-- Warlock with confirmed summons (rank.n > 0) -> hidden
	local w3 = T.newWorld()
	local c3 = setupWarlock(w3, T.BOB, { simple = true, clicksAll = 30, rankN = 1 })
	ok(not hasText(c3, "You know the job. Start your own service?"), "no nudge when rank.n > 0")
	T.clean(w3)

	-- Warlock with paid rides in drive stats -> hidden
	local w4 = T.newWorld()
	local c4 = setupWarlock(w4, T.BOB, { simple = true, clicksAll = 30, paidRides = 1 })
	ok(not hasText(c4, "You know the job. Start your own service?"), "no nudge when drive stats has paid rides")
	T.clean(w4)
end)

test("own_service_nudge: Show me and Close hide the nudge permanently per character", function()
	-- Clicking Show me
	local w1 = T.newWorld()
	local c1 = setupWarlock(w1, T.BOB, { simple = true, clicksAll = 25 })
	local v1 = c1.W.Driver.ui.welcome
	ok(v1.nudge ~= nil and v1.nudge:IsVisible(), "nudge visible before clicking Show me")
	c1:clickOn(v1.nudge.showMe)
	eq(c1.W.Char().ownServiceNudged, true, "ownServiceNudged saved after Show me")
	ok(not v1.nudge:IsVisible(), "nudge hidden after Show me")
	ok(v1:IsVisible(), "welcome card remains visible after Show me")
	c1.W.Driver.RefreshNow()
	ok(not v1.nudge:IsVisible(), "nudge stays hidden after RefreshNow")
	T.clean(w1)

	-- Clicking Close, and a second character still sees it once
	local w2 = T.newWorld()
	local c2 = setupWarlock(w2, T.BOB, { simple = true, clicksAll = 25 })
	local v2 = c2.W.Driver.ui.welcome
	ok(v2.nudge ~= nil and v2.nudge.close ~= nil and v2.nudge.close:IsVisible(), "close button visible")
	c2:clickOn(v2.nudge.close)
	eq(c2.W.Char().ownServiceNudged, true, "ownServiceNudged saved after Close")
	ok(not v2.nudge:IsVisible(), "nudge hidden after Close")
	c2.W.Driver.RefreshNow()
	ok(not v2.nudge:IsVisible(), "nudge stays hidden after RefreshNow")

	local c3 = setupWarlock(w2, T.CAL, { simple = true, clicksAll = 25 })
	eq(c3.W.Char().ownServiceNudged, false, "second character starts with ownServiceNudged = false")
	ok(hasText(c3, "You know the job. Start your own service?"), "second character sees nudge once")
	T.clean(w2)
end)

test("own_service_nudge: non-nudge welcome places points below wrapped deDE title and sub", function()
	local w = T.newWorld()
	w:setLocale("deDE")
	local c = setupWarlock(w, T.BOB, { simple = true, clicksAll = 0 })
	local v = c.W.Driver.ui.welcome
	ok(v ~= nil and v:IsVisible(), "welcome card visible")
	ok(not v.nudge:IsVisible(), "nudge hidden")
	-- Simulate a 2-line wrapped German title (th = 48 > 26)
	v.title:SetHeight(48)
	v.title.GetStringHeight = function() return 48 end
	v.paintedFor = nil
	c.W.Driver.RefreshNow()
	local th = v.title:GetStringHeight() or 0
	ok(th > 26, "wrapped deDE title height > 26, got " .. tostring(th))
	local subBottom = v.sub:GetBottom() or 0
	local p1Top = v.points[1].text:GetTop() or 0
	ok(subBottom > p1Top, ("points[1] (%s) must sit below sub (%s) when title wraps (th=%s)"):format(tostring(p1Top), tostring(subBottom), tostring(th)))
	T.clean(w)
end)

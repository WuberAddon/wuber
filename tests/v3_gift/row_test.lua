-- (3.0.0) The Gift button on a rider's row: who has one, one click, Undo in the toast, the fare struck out, the light behind it and what the
-- tip says. In the real window, with real clicks, Simple and Advanced, folded and wide.
-- lua5.1 tests/run.lua --files=v3_gift/row_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "joined", source = "whisper", at = 0, price = 30000, paid = 0, order = 1 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end
local function open(o)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W, DR = a.W, a.W.Drive
	W.SetAdvanced(not o.simple)
	DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop them)
	for i, c in ipairs(o.queue) do c.order, DR.customers[c.key] = i, c end
	W.UI.WindowWide(o.wide == true)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(0.2)
	local s = { w = w, a = a, W = W, DR = DR, D = W.Driver }
	function s.row(c)
		for _, r in ipairs(W.Driver.ui.console.rows) do if r.c == c and r:IsVisible() then return r end end
	end
	function s.toast() -- the button in the toast that is up
		for _, f in ipairs(a.frames) do
			if H.state[f] and H.state[f].otype == "Button" and H.visible(f) and f.label and f.label.GetText and f.label:GetText() == "Undo" then return f end
		end
	end
	function s.tip(f)
		H.state[a.env.GameTooltip].tipLines = {}
		H.state[f].scripts.OnEnter(f)
		local out = {}
		for _, l in ipairs(H.state[a.env.GameTooltip].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
		if H.state[f].scripts.OnLeave then H.state[f].scripts.OnLeave(f) end
		return table.concat(out, "\n")
	end
	return s
end

for _, how in ipairs({ { simple = true }, {}, { wide = true } }) do
	local what = how.simple and "Simple" or how.wide and "Advanced, wide" or "Advanced"
	test("v3 gift row: " .. what .. ": one click gives the ride away; the fare is struck out and nothing else on the row moves; Undo brings it back", function()
		local dan, eve = rider("Dan Rider"), rider("Eve Night", { state = "arrived", price = 25000, tries = 1 })
		how.queue = { dan, eve }
		local s = open(how)
		for _, c in ipairs({ dan, eve }) do
			local r = s.row(c)
			ok(r and r.give and r.give:IsVisible(), c.name .. " has the button")
			ok(r.give:GetRight() <= r.more:GetLeft(), "left of Options")
			local x, y = r.more:GetLeft(), r.give:GetLeft()
			local due = s.DR.Due(c)
			s.a:clickOn(r.give)
			s.w:advance(0.3)
			eq(c.gifted, true, "given with one click")
			eq(s.DR.Due(c), 0)
			r = s.row(c)
			ok(not r.give:IsVisible(), "no button for a second one")
			ok(r.given:IsVisible() and math.abs(r.given:GetLeft() - y) < 0.6, "the picture stays where the button was")
			ok(math.abs(r.more:GetLeft() - x) < 0.6, "Options has not moved")
			ok(r.strike:IsVisible(), "the fare is struck out")
			eq(r.right:GetText(), s.W.Money(due))
			local undo = s.toast()
			ok(undo, "Undo is on the toast")
			s.a:clickOn(undo)
			s.w:advance(0.5)
			eq(c.gifted, nil, "taken back")
			eq(s.DR.Due(c), due)
			r = s.row(c)
			ok(r.give:IsVisible() and not r.given:IsVisible() and not r.strike:IsVisible(), "the row is as it was")
			ok(not s.toast(), "the toast is gone")
		end
		s.w:advance(10)
		eq(s.DR.BookEntry("Dan Rider"), nil, "no gift was made")
		T.clean(s.w)
	end)
end

test("v3 gift row: who has no ride to give away has no button: a request, a paid ride, a crew ride", function()
	local s = open({ queue = { rider("Dan Rider", { state = "lead", msg = "summon pls" }), rider("Eve Night", { state = "paid", paid = 30000 }), rider("Gus Hill", { crewRide = true, gifted = true, price = 0 }) } })
	local n = 0
	for _, r in ipairs(s.D.ui.console.rows) do
		if r.c and r:IsVisible() then
			n = n + 1
			ok(not (r.give and r.give:IsVisible()), r.c.name)
			ok(not (r.given and r.given:IsVisible()), r.c.name .. ": no gift of the driver's")
		end
	end
	ok(n >= 2, "control: rows")
	T.clean(s.w)
end)

test("v3 gift row: Undo pressed after the rider heard it says so, and the gift stands", function()
	local dan = rider("Dan Rider")
	local s = open({ queue = { dan } })
	s.a:clickOn(s.row(dan).give)
	s.w:advance(0.5)
	local undo = s.toast()
	ok(undo, "Undo")
	s.DR.GiftSettle(dan) -- (as a landing does)
	local said = {}
	local real = s.W.UI.Toast
	s.W.UI.Toast = function(text, ...) said[#said + 1] = text return real(text, ...) end
	s.a:clickOn(undo)
	eq(table.concat(said, "|"), "Too late: Dan knows about the gift.")
	eq(dan.gifted, true)
	T.clean(s.w)
end)

test("v3 gift row: the light and the reason, from the tenth ride since the last gift; gone with the gift", function()
	local dan, eve = rider("Dan Rider"), rider("Eve Night")
	local s = open({ queue = { dan, eve } })
	local l, t = s.DR.Log(), s.a.env.time()
	for i = 12, 1, -1 do l.rides[#l.rides + 1] = table.concat({ t - i * 7200, 30000, "Dan Rider", "Undercity", "t", 30000 }, ",") end
	s.D.RefreshNow()
	s.w:advance(0.2)
	local r = s.row(dan)
	ok(r.give.light and r.give.light:IsShown(), "it glows")
	ok(s.tip(r.give):find("12 rides with you and no gift yet", 1, true), s.tip(r.give))
	local e = s.row(eve)
	ok(not (e.give.light and e.give.light:IsShown()), "not for somebody new")
	ok(not s.tip(e.give):find("rides with you", 1, true), "and no count")
	ok(s.tip(e.give):find("no fare, no reminder, nobody is blocked", 1, true), s.tip(e.give))
	s.a:clickOn(r.give)
	eq(dan.gifted, nil, "not within half a second of a new row under the mouse")
	s.w:advance(1)
	s.a:clickOn(r.give)
	eq(dan.gifted, true, "one click")
	s.w:advance(6)
	eq(dan.gifted, true, "the gift stands")
	eq(dan.giftHeld, nil, "told")
	dan.gifted = nil -- (their next ride)
	s.D.RefreshNow()
	s.w:advance(0.2)
	r = s.row(dan)
	ok(r and r.give:IsVisible(), "it can be given again")
	ok(not r.give.light:IsShown(), "from the start again: " .. s.tip(r.give))
	T.clean(s.w)
end)

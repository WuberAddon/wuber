-- Design round 2, group F (item 9): one main button in the same place. T.MainButton, then every screen's own.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")

test("d2 f: T.MainButton is a primary pill matching T.MAIN height and margins", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	w:advance(2)
	local Th, env = c.W.Theme, c.env
	ok(Th.MAIN and Th.MAIN.h > 0 and Th.MAIN.side > 0 and Th.MAIN.foot > 0, "T.MAIN holds positive h, side, foot")
	local page = env.CreateFrame("Frame", nil, env.UIParent)
	page:SetSize(320, 500)
	page:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	local b = Th.MainButton(page, "Go")
	eq(b.style, "primary", "primary")
	eq(b:GetHeight(), Th.MAIN.h, "T.MAIN.h high")
	eq(b:GetLeft() - page:GetLeft(), Th.MAIN.side, "T.MAIN.side from the left")
	eq(page:GetRight() - b:GetRight(), Th.MAIN.side, "T.MAIN.side from the right")
	eq(b:GetBottom() - page:GetBottom(), Th.MAIN.foot, "T.MAIN.foot above the bottom")
	ok(type(b.SetLabel) == "function" and type(b.SetStyle) == "function", "still a T.Pill")
	local b2 = Th.MainButton(page, "Go", { foot = 40 })
	eq(b2:GetBottom() - page:GetBottom(), 40, "opts.foot")
	T.clean(w)
end)

local H = T.H

-- every shown primary pill under root
local function primaries(root, out, seen)
	out, seen = out or {}, seen or {}
	if type(root) ~= "table" or seen[root] then return out end
	seen[root] = true
	if root.style == "primary" and root.label and H.visible(root) then out[#out + 1] = root end
	for _, c in ipairs({ root:GetChildren() }) do primaries(c, out, seen) end
	return out
end
local function near(a, b) return math.abs(a - b) <= Fit.SLOP end
-- the one main button: at most one shown, inside the page at the foot, not truncated
local function oneMain(what, root, page, want, Th)
	local ps = primaries(root)
	ok(#ps <= 1, what .. ": at most one primary pill is shown (" .. #ps .. ")")
	local b = want or ps[1]
	ok(b, what .. ": the main button is there")
	if not b then return end
	if Th and Th.MAIN then
		ok(near(b:GetHeight(), Th.MAIN.h), what .. ": T.MAIN.h high (" .. tostring(b:GetHeight()) .. ")")
	else
		ok(b:GetHeight() >= Fit.MIN_HIT, what .. ": readable main button height (" .. tostring(b:GetHeight()) .. ")")
	end
	ok(b:GetLeft() >= page:GetLeft() - Fit.SLOP and b:GetRight() <= page:GetRight() + Fit.SLOP
		and b:GetBottom() >= page:GetBottom() - Fit.SLOP and b:GetTop() <= page:GetTop() + Fit.SLOP,
		what .. ": inside the page")
	ok(b.label and b.label:IsTruncated() ~= true, what .. ": label not truncated")
end

local function riderWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	T.settle(w)
	T.goOnline(d) w:advance(5)
	r.W.UI.Toggle(true) w:advance(2.5)
	return w, d, r
end
local function withRide(r, w, state, extra)
	local ride = { id = "d2f", driver = "Mia", driverKey = "mia", dest = "Undercity", price = 5000, state = state,
		at = r.env.GetTime(), payee = "Mia", payto = "Mia", service = "Mia's Rides" }
	for k, v in pairs(extra or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.Fire("RIDE")
	w:advance(1)
end

test("d2 f: Summon me is the one main button, in the main button's place", function()
	local w, d, r = riderWorld()
	local UI = r.W.UI
	UI.SelectTab("Ride") UI.Show("confirm", d.W.myKey) w:advance(2)
	local scr = UI.state.screens.confirm
	oneMain("confirm", r.env.WuberFrame, scr.frame, scr.request)
end)

test("d2 f: the ride screen's action is the one main button, in the same place", function()
	local w, d, r = riderWorld()
	local UI = r.W.UI
	withRide(r, w, "invited")
	UI.Show("found") w:advance(2)
	local scr = UI.state.screens.found
	oneMain("ride (invite)", r.env.WuberFrame, scr.frame, scr.action)
	withRide(r, w, "arrived", { arrived = true })
	UI.Show("found") w:advance(2)
	-- (3.0.0) the pay look's sentence stands where the main button was: the page's foot
	ok(scr.action:IsVisible(), "ride (pay): the sentence is there")
	oneMain("ride (pay)", r.env.WuberFrame, scr.frame, scr.action, r.W.Theme)
end)

test("d2 f: Done and Try another driver are the one main button, in the same place", function()
	local w, d, r = riderWorld()
	local UI = r.W.UI
	withRide(r, w, "done", { paid = 5000, saved = 840, savedHow = "own" })
	UI.Show("done") w:advance(3)
	local scr = UI.state.screens.done
	oneMain("done (paid)", r.env.WuberFrame, scr.frame, scr.done)
	withRide(r, w, "done", { paid = 0, unpaid = true })
	UI.Show("done") w:advance(3)
	oneMain("done (unpaid)", r.env.WuberFrame, scr.frame)
end)

-- (3.0.0) a click there never paid and only seemed to: under the trade window stands a sentence that says what to type
test("d2 f: under the trade window is no button, only what to type, as wide as the trade window", function()
	local w, d, r = riderWorld()
	withRide(r, w, "arrived", { arrived = true })
	local tfw = r.env.TradeFrame
	tfw:SetWidth(384) -- (as wide as the game's own; the fake one is a dot)
	do local real, who = r.env.UnitName, r.W.ride.payee -- (the game knows who the trade is with)
		r.env.UnitName = function(u, ...) if tostring(u):lower() == "npc" then return who end return real(u, ...) end end
	tfw:Show()
	r:fire("TRADE_SHOW") w:advance(1)
	eq(#primaries(tfw), 0, "no button is shown")
	local b
	for _, f in ipairs({ tfw:GetChildren() }) do if f:IsVisible() and f.label and f.overpay then b = f end end
	ok(b, "the sentence is there")
	ok(not b:IsMouseEnabled(), "and takes no click")
	ok(b.label:GetText():find("50 in silver", 1, true), "it says what to type: " .. tostring(b.label:GetText()))
	ok(near(b:GetWidth(), tfw:GetWidth()), "as wide as the trade window (" .. tostring(b:GetWidth()) .. ")")
	local _, rel = b:GetPoint(1)
	ok(rel == tfw, "anchored to the trade window")
end)

test("d2 f: the messages editor's Save is the one main button, Reset to default a link", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("messages") w:advance(1)
	local s = d.W.Driver.ui.subs.messages
	s.edit("greet") w:advance(0.5)
	local e = s.editor
	oneMain("messages", s.frame, s.frame, e.save)
	eq(e.reset.style, "ghost", "Reset to default is a link")
	ok(H.visible(e.reset), "the link is shown")
	T.clean(w)
end)

test("d2 f: the notes sheet's Save is the one main button, Gifted a second button", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowSheet("note", { name = "Bob Rider" }) w:advance(1)
	local s = d.W.Driver.ui.sheets.note
	ok(s, "the note sheet is built")
	if not s then return end
	oneMain("note sheet", s.frame, s.frame.card, s.save)
	eq(s.gift.style, "dark", "Gifted is a second button")
	T.clean(w)
end)

test("d2 f: the setup has one main button at the bottom, on the page and on Who summons?, no Back button, any second one is a link", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local more = {}
	for i, n in ipairs({ "Mia Mage", "Wim Mage", "Zoe Mage", "Gus Mage", "Ida Mage" }) do w:addBot(n, { spot = "Ratchet", class = "MAGE" }) more[i] = n end
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard") w:advance(1)
	local s = d.W.Driver.ui.subs.wizard
	ok(s.backBtn == nil, "no Back button (the chevron at the top goes back)")
	ok(s.back and H.visible(s.back), "the chevron is there")
	oneMain("setup, nobody there", s.frame, s.frame, s.main)
	ok(not s.second:IsShown(), "and nothing else to press")
	w:group({ T.ANITA, more[1], more[2] }) w:advance(1)
	eq(s.main.label:GetText(), "Start", "control")
	oneMain("setup, two friends", s.frame, s.frame, s.main)
	w:player(T.ANITA).group.raid = true
	d:fire("GROUP_ROSTER_UPDATE") w:advance(1)
	d.W.Driver.Refresh(true) w:advance(1)
	oneMain("setup, in a raid", s.frame, s.frame, s.main)
	eq(s.second.style, "ghost", "a second button is a link")
	d.W.Drive.SetOpt("chooseCaster", true)
	d.W.Driver.ShowScreen("console") w:advance(1)
	d.W.Driver.ShowScreen("wizard", 3) w:advance(1)
	eq(s.step, 3, "control: Who summons?")
	oneMain("Who summons?", s.frame, s.frame, s.next)
	d:clickOn(s.back) w:advance(1)
	eq(d.W.Driver.CurrentScreen(), "console", "the chevron leaves")
	T.clean(w)
end)

test("d2 f: the big button on the driver's first page is the main button, in its place", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	d.W.UI.Toggle(true) w:advance(2.5)
	d:clickText("Drive") w:advance(1)
	local b = d:findText("^Invite a friend$", true)[1]
	ok(b, "the first page shows its button")
	if not b then return end
	local btn = b:GetParent()
	eq(btn.style, "primary", "it is the main button")
	ok(near(btn:GetHeight(), d.W.Theme.MAIN.h), "T.MAIN.h high")
	local page = btn:GetParent()
	ok(btn:GetLeft() >= page:GetLeft() - Fit.SLOP and btn:GetRight() <= page:GetRight() + Fit.SLOP, "inside the page horizontally")
	ok(#primaries(page) <= 1, "one primary pill")
end)

-- the main button's words are the bold weight, whatever the screen, and stay so through SetLabel and SetStyle
local function isBold(b, what)
	local path = b.label:GetFont()
	ok(b.label.wuberWeight == "bold" and tostring(path):find("Bold", 1, true), what .. ": bold words (" .. tostring(b.label.wuberWeight) .. ", " .. tostring(path) .. ")")
end

test("d2 f: the main button's words are bold on Confirm, the ride screen and the Messages editor", function()
	local w, d, r = riderWorld()
	local UI = r.W.UI
	UI.SelectTab("Ride") UI.Show("confirm", d.W.myKey) w:advance(2)
	local req = UI.state.screens.confirm.request
	isBold(req, "confirm")
	req:SetLabel("Summon me · 50s")
	isBold(req, "confirm after SetLabel")
	req:SetStyle("primary")
	isBold(req, "confirm after SetStyle")
	withRide(r, w, "invited")
	UI.Show("found") w:advance(2)
	isBold(UI.state.screens.found.action, "ride screen")
	local m = T.newWorld()
	local dr = T.driver(m, T.ANITA, { spot = "Ratchet" })
	T.settle(m)
	T.openDrive(dr)
	dr.W.Driver.ShowScreen("messages") m:advance(1)
	local s = dr.W.Driver.ui.subs.messages
	s.edit("greet") m:advance(0.5)
	isBold(s.editor.save, "messages editor")
	T.clean(m)
end)

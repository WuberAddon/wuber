-- The buttons under the hand: a click never makes a request that reaches nobody, never opens a driver whose button is gone, and a dearer
-- price is read before it counts. A guild ride on the house says so in the Stowaways too.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C

-- the rider on the driver's page; its hidden messages reach nobody (mute: how the addon knows)
local MUTE = {
	account = function(S) S.W.ListenOnly = function() return true end end,
	sends = function(S) S.W.net.cantSend = true end,
}
local function page(mute)
	local S = X.scene()
	X.PAGES[1].open(S)
	MUTE[mute](S)
	S.UI.RefreshNow()
	S.w:advance(0.6)
	return S
end

for _, mute in ipairs({ "account", "sends" }) do
	for _, way in ipairs({ "stuck", "drawn" }) do
		test(("v300 g2 whisper only (%s, %s): in a fight nothing is asked, and the button says so"):format(mute, way), function()
			local S = page(mute)
			local over = S.env.WuberRequestButton
			local x, y = X.middle(X.button(S))
			X.fight(S, way)
			local sent = X.press(S, x, y)
			X.nobody(sent, "the click")
			eq(S.W.ride, nil, "no ride waits for an answer")
			ok(#S.r:findText("Not in combat.") > 0, "the page says why")
			ok(over, "control")
			T.clean(S.w)
		end)
	end
	test(("v300 g2 whisper only (%s): something lies on the button's edge: nothing is asked, the rider is told, and then it whispers"):format(mute), function()
		local S = page(mute)
		local b = X.button(S)
		local r = H.rect(b)
		local f = S.env.CreateFrame("Frame", nil, S.env.UIParent)
		f:SetSize(20, 20)
		f:SetPoint("BOTTOMLEFT", S.env.UIParent, "BOTTOMLEFT", r.l - 10, r.b - 10)
		f:SetFrameStrata("TOOLTIP")
		f:EnableMouse(true)
		S.UI.Cover(f, true)
		S.w:advance(0.8)
		local sent, said = X.click(S, b)
		X.nobody(sent, "the click beside it")
		eq(S.W.ride, nil, "no ride")
		eq(said, "Something lies over this button. Close it, then click again.")
		f:Hide()
		S.w:advance(1.5)
		sent = X.click(S, X.button(S))
		eq(#sent.whispers, 1, "and the next click whispers")
		T.clean(S.w)
	end)
end

test("v300 g2 everybody else: a request in a fight goes out as before", function()
	local S = X.scene()
	X.PAGES[1].open(S)
	X.fight(S, "stuck")
	local sent = X.click(S, X.button(S))
	eq(#sent.asks, 1)
	T.clean(S.w)
end)

test("v300 g2 GO ONLINE: the button went off the page in the moment of the click: nobody goes online", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:advance(15)
	T.openDrive(d)
	d.W.UI.ShowDrive("console")
	w:advance(2)
	local b = d.env.WuberGoButton
	local function click()
		local r = H.rect(b)
		d:moveMouse(r.l + r.w / 2, r.b + r.h / 2)
		d:clickAt(r.l + r.w / 2, r.b + r.h / 2)
	end
	ok(b and H.visible(b), "control: the button is there")
	local pill = b.pill
	pill:Hide()
	ok(H.visible(b), "control: the invisible one has not followed yet")
	click()
	w:advance(1)
	ok(not d.W.Drive.IsOpen(), "still closed")
	pill:Show()
	d.W.UI.Refresh(true)
	w:advance(2)
	ok(H.visible(b), "control: back")
	click()
	w:advance(1)
	ok(d.W.Drive.IsOpen(), "and the next click opens")
	T.clean(w)
end)

test("v300 g2 price: a place seen dear before and picked at a lower price now: the dear one has to be read again", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local P = r.W.Mod("UI.Kit").ReadPrice()
	P.Say("Orgrimmar", 100000)
	w:advance(15)
	eq(P.Read("Orgrimmar"), 100000, "control")
	P.Pick(20000)
	P.Say("Orgrimmar", 100000)
	eq(P.Read("Orgrimmar"), 20000, "what the tile said")
	w:advance(1)
	P.Say("Orgrimmar", 100000)
	eq(P.Read("Orgrimmar"), 20000, "not read yet")
	w:advance(1.2)
	eq(P.Read("Orgrimmar"), 100000, "two seconds later it counts")
	P.Pick(120000)
	P.Say("Orgrimmar", 100000)
	eq(P.Read("Orgrimmar"), 100000, "a lower price counts at once")
	T.clean(w)
end)

test("v300 g2 stowaways: a guild ride on the house says so, in the line, its tooltip and on the way to the page", function()
	local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "Gadgetzan", kind = "town" } })
	local d = T.driver(w, T.ANA, { spot = "Gadgetzan" })
	T.goOnline(d, { price = 50000 })
	w:advance(10)
	local M = c.W.Mod("UI.Stow.Card")
	local it = M.Data().spots[1]
	eq(it.fare, 50000, "control: the usual fare")
	ok(it.tip:find(c.W.Money(50000), 1, true), "control: in the tooltip")
	c.W.GuildRideWith = function(x) return x ~= nil and c.W.Key(x.key or x.name) == c.W.Key(T.ANA) end
	it = M.Data().spots[1]
	eq(it.price, "On the house")
	eq(it.fare, 0)
	ok(it.tip:find("On the house", 1, true) and not it.tip:find(c.W.Money(50000), 1, true), "the tooltip: " .. it.tip)
	T.clean(w)
end)

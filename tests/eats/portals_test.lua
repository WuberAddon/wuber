-- Mage portals as a Wuber Eats delivery (Wuber/Eats/Portals.lua, Wuber/Eats/PortalRun.lua and their screens), two windows:
-- the beacon says which capitals a Mage opens a portal to and the fee; one order end to end (order, accept, group, the fee,
-- the cast on the secure button, the word that it is open, the arrival as the proof); the refusals on both sides; and that
-- food and water, and older versions, are as before. Loaded by tests/run.lua; lua5.1 tests/run.lua "eats portals"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local S = H.state
local RUNE = 17032
local HORDE = { [11417] = true, [11418] = true, [11420] = true }
local DUROTAR = { mapID = 1411, x = 0.5, y = 0.3, zone = "Durotar", sub = "" }
local UNDERCITY = { mapID = 1458, x = 0.6, y = 0.4, zone = "Undercity", sub = "" }

local function two(opts)
	opts = opts or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local m = E.mage(w, MAGE, { spot = DUROTAR, spells = opts.spells or HORDE })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = DUROTAR })
	T.settle(w)
	m:setBag(RUNE, opts.runes or 3)
	if opts.water ~= false then m:setBag(5350, 40) end
	local Em = m.W.Eats
	Em.SignUp()
	if opts.on ~= false then Em.SetPortalsOn(true) end
	Em.SetDelivering(true)
	w:advance(3)
	return w, m, b, Em, b.W.Eats
end

local function row(b) return b.W.Eats.Couriers()[1] or {} end
local function order(w, b, key)
	local id, why, x = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "p" .. key, stacks = 1 } })
	w:advance(1)
	return id, why, x
end
-- an accepted order for Undercity, both in one group
local function accepted(opts)
	local w, m, b, Em, Eb = two(opts)
	local id = order(w, b, "U")
	eq(Em.AcceptOrder(id), true, "the Mage accepts")
	w:advance(4)
	return w, m, b, Em, Eb, id
end
local function cast(w, m, spell)
	w:castTravel(m, spell, 10, "Portal")
	w:advance(11)
end
local function arrive(w, b, spot)
	w:placePlayer(b.player, spot)
	b:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(3)
end
local function placed(con)
	con:ClearAllPoints()
	con:SetPoint("TOPLEFT", con:GetParent(), "TOPLEFT", 0, 0)
	return con
end

test("eats portals: contract (registered, deps, header, public names)", function()
	local _, w = T.contract("Eats.Portals", "tests/eats/portals_test.lua", {
		["W.Eats.PortalOf"] = "function", ["W.Eats.KnownPortals"] = "function", ["W.Eats.SetPortalsOn"] = "function",
		["W.Eats.PortalsReady"] = "function", ["W.Eats.PortalFee"] = "function",
	})
	T.clean(w)
	_, w = T.contract("Eats.PortalRun", "tests/eats/portals_test.lua", {
		["W.Eats.PortalMacro"] = "function", ["W.Eats.PortalOpen"] = "function", ["W.Eats.PortalDone"] = "function",
	})
	T.clean(w)
end)

test("eats portals: six capitals, three a side, each with its own letter, spell and map", function()
	local w, m = two()
	local side, seen = { A = {}, H = {} }, {}
	for _, p in ipairs(m.W.Eats.PORTALS) do
		side[p.side][p.name] = p.spell
		for _, k in ipairs({ p.key, p.spell, p.map }) do ok(not seen[k], "once only: " .. k) seen[k] = true end
	end
	eq(side.A.Stormwind, 10059) eq(side.A.Ironforge, 11416) eq(side.A.Darnassus, 11419)
	eq(side.H.Orgrimmar, 11417) eq(side.H.Undercity, 11418) eq(side.H["Thunder Bluff"], 11420)
	T.clean(w)
end)

test("eats portals: the beacon: off until switched on, learned ones only, a rune in the bags, the fee", function()
	local w, m, b, Em = two({ on = false, spells = { [11417] = true, [11418] = true } })
	eq(row(b).portals, "", "off by default")
	eq(#T.fields(T.msgs(w, "E", MAGE)[1]) <= 14, true, "no portal fields while off")
	eq(Em.KnownPortals(), "OU", "what she has learned")
	Em.SetPortalsOn(true)
	eq(Em.SetPortalFee(25000), true)
	w:advance(4)
	eq(row(b).portals, "OU", "the buyer hears the two she knows")
	eq(row(b).portalFee, 25000, "and the fee")
	eq(row(b).fee, 5000, "food and water keep their own fee")
	m:setBag(RUNE, 0)
	eq(Em.PortalsReady(), "", "no rune: nothing offered")
	Em.SetPortalFee(30000)
	w:advance(4)
	eq(row(b).portals, "", "the buyer hears that too")
	T.clean(w)
end)

test("eats portals: the wire: under 80 bytes, the other side's capitals never, malformed rows dropped", function()
	local w, m, _, Em = two()
	local long = { on = true, faction = "A", water = 999, food = 999, fee = 99999999, map = 99999, rank = 6, maxWater = 7, maxFood = 7,
		readyWater = 127, readyFood = 127, claim = "P12345678", portals = "SIDOUT", portalFee = 99999999 }
	local text = Em.EncodeBeacon(long)
	ok(#text < 80, "the longest beacon: " .. #text)
	local f = { select(2, m.W.Decode(text)) }
	if type(f[1]) == "table" then f = f[1] end
	local t = { "e1", "1", "H", "0", "0", "5000", "1411", "0", "", "", "", "", "SOU", "10000" }
	eq(Em.DecodeBeacon(t).portals, "OU", "Stormwind from a Horde Mage is nothing")
	t[14] = "x"
	eq(Em.DecodeBeacon(t).portals, "", "no fee: no portals, the rest of the beacon stands")
	t[14] = nil t[13] = nil
	eq(Em.DecodeBeacon(t).portals, "", "an older Mage")
	local function rows(s) local d = Em.Decode({ "o", "e1", "abc123", "1411", s }) return d and d.rows end
	eq(rows("pUx1")[1].item, "pU")
	for _, bad in ipairs({ "pUx2", "pUx1,wx1", "wx1,pUx1", "pUx1,pOx1", "pXx1", "px1", "pUUx1" }) do eq(rows(bad), nil, bad) end
	T.clean(w)
end)

test("eats portals: end to end: order, accept, group, cast, the word, arrival is the delivery", function()
	local w, m, b, Em, Eb, id = accepted()
	eq(Eb.Order(id).fee, 10000, "the fee per portal, 1g") eq(Em.Order(id).fee, 10000, "the same on her side")
	ok(m.W.InGroupWith(b.W.Key(BUYER)), "in one group")
	eq(Em.PortalMacro(), "/cast Portal: Undercity")
	-- the cast of another portal is not this order's
	cast(w, m, 11417)
	eq(Eb.PortalOpened(id), false, "another city: nothing")
	arrive(w, b, UNDERCITY)
	eq(Eb.Order(id).state, "accepted", "in the city without the portal: not delivered")
	arrive(w, b, DUROTAR)
	cast(w, m, 11418)
	eq(#E.sent(w, MAGE, "p"), 1, "one word that it is open")
	ok(Eb.PortalOpen(id), "the buyer knows")
	eq(Eb.Order(id).state, "accepted", "open is not delivered")
	arrive(w, b, UNDERCITY)
	eq(Eb.Order(id).state, "delivered") eq(Eb.Seen(id), "portal") eq(Em.Order(id).state, "delivered", "the Mage hears it")
	eq(#E.sent(w, BUYER, "g"), 1)
	w:advance(5)
	ok(not b.W.InGroup(), "the buyer has left the group")
	eq(Eb.Rate(id, 5), true, "and may rate")
	T.clean(w)
end)

test("eats portals: a trade is the fee, never the delivery", function()
	local w, m, b, Em, Eb, id = accepted()
	w:openTrade(m, b)
	w:advance(0.2)
	w:tradeMoney(b, 10000)
	w:tradeAccept(b) w:tradeAccept(m)
	w:advance(8)
	eq(Em.Order(id).state, "accepted") eq(Eb.Order(id).state, "accepted")
	eq(Em.Traded(id), true, "noted on her side") eq(Eb.Traded(id), true, "and on the buyer's")
	T.clean(w)
end)

test("eats portals: refusals: the city you are in, not offered, a changed fee; the Mage without a rune answers no", function()
	local w, m, b, Em, Eb = two({ spells = { [11418] = true } })
	local _, why, x = order(w, b, "O")
	eq(why, "mage", "she does not know Orgrimmar")
	_, why, x = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "pU", stacks = 1 } }, 5000)
	eq(why, "fee") eq(x, 10000, "the fee asked now")
	w:placePlayer(b.player, UNDERCITY)
	_, why = order(w, b, "U")
	eq(why, "here")
	w:placePlayer(b.player, DUROTAR)
	m:setBag(RUNE, 0)
	local id = order(w, b, "U")
	eq(Eb.Order(id).state, "stock", "out of runes since the beacon")
	T.clean(w)
end)

test("eats portals: no macro in combat, out of the group or without a rune", function()
	local w, m, b, Em = accepted()
	m:setBag(RUNE, 0)
	eq(select(2, Em.PortalMacro()), "rune")
	m:setBag(RUNE, 1)
	w:enterCombat(m)
	eq(select(2, Em.PortalMacro()), "combat")
	w:leaveCombat(m)
	b.env.C_PartyInfo.LeaveParty()
	w:advance(1)
	eq(select(2, Em.PortalMacro()), "group")
	T.clean(w)
end)

test("eats portals: 'I got it' while the portal stands keeps the buyer in the group until it is gone", function()
	local w, m, b, Em, Eb, id = accepted()
	cast(w, m, 11418)
	eq(Eb.GotIt(id), true)
	w:advance(20)
	ok(b.W.InGroup(), "still in the group")
	w:advance(50)
	ok(not b.W.InGroup(), "and out of it afterwards")
	T.clean(w)
end)

test("eats portals: Done is the Mage's only after a cast, and counts for no title", function()
	local w, m, _, Em, _, id = accepted()
	eq(Em.PortalDone(id), false, "nothing opened yet")
	cast(w, m, 11418)
	local n = Em.TitleCount()
	eq(Em.PortalDone(id), true)
	eq(Em.Order(id).state, "delivered") eq(Em.TitleCount(), n)
	T.clean(w)
end)

test("eats portals: the secure button over the pill casts only on the Mage's click, never in combat", function()
	if not T.HAVE_UI then return end
	local w, m, _, Em = accepted()
	local con = placed(E.console(m))
	Em.RefreshConsole()
	local h, btn = con.handover.wuberHandover, m.env.WuberEatsPortalButton
	ok(btn ~= nil, "the secure button is there")
	m.W.UI.SyncSecure() w:advance(1) m.W.UI.SyncSecure()
	ok(H.visible(h.portal), "Portal to Undercity shows") ok(H.visible(btn), "with the button over it")
	eq(S[btn].attrs.macrotext, "", "empty before the click")
	local ran
	local set = btn.SetAttribute
	btn.SetAttribute = function(self, k, v) if k == "macrotext" and v ~= "" then ran = v end return set(self, k, v) end
	eq(m:clickOn(h.portal), btn, "the click lands on the secure button")
	eq(ran, "/cast Portal: Undercity") eq(S[btn].attrs.macrotext, "", "emptied after")
	btn.SetAttribute = nil
	w:enterCombat(m)
	ok(not H.visible(btn), "gone in combat") eq(#w.violations, 0)
	w:leaveCombat(m)
	T.clean(w)
end)

test("eats portals: the buyer's screens: Order a portal, a pill per city with the fee, one or the other", function()
	if not T.HAVE_UI then return end
	local w, _, b, _, Eb = two({ water = true })
	local card = E.card(b, 320)
	ok(H.visible(card.orderPortal), "Order a portal on the card")
	b:clickOn(card.orderPortal) w:advance(1)
	local sh = card.shop
	eq(#sh.shownPortals, 3, "three cities")
	ok(H.visible(sh.portals[1]) and not H.visible(sh.order), "nothing chosen: no Order")
	b:clickOn(sh.addWater) w:advance(1)
	eq(sh.st.water, 1)
	b:clickOn(sh.portals[2]) w:advance(1)
	eq(sh.st.portal, "U") eq(sh.st.water, 0, "a portal takes the stacks off")
	ok(E.text(sh.order.label):find("1g", 1, true) ~= nil, "Order says the portal's fee: " .. E.text(sh.order.label))
	b:clickOn(sh.addWater) w:advance(1)
	eq(sh.st.portal, nil, "and a stack takes the portal off")
	b:clickOn(sh.subWater) w:advance(1)
	b:clickOn(sh.portals[2]) w:advance(1)
	b:clickOn(sh.order) w:advance(1)
	local o = Eb.MyOrder() or {}
	eq(o.fee, 10000) eq(o.rows and o.rows[1].item, "pU")
	T.clean(w)
end)

test("eats portals: the console: no portal learned, no switch; else the switch, the cities and the fee box", function()
	if not T.HAVE_UI then return end
	local w, m = two({ on = false, spells = { [11418] = true } })
	local con = placed(E.console(m))
	ok(H.visible(con.portals) and not H.visible(con.portalFee), "off: only the switch")
	m:clickOn(con.portals) w:advance(1)
	eq(m.W.Eats.PortalsOn(), true) ok(H.visible(con.portalFee), "on: the fee box") ok(E.says(con, "Undercity"), "and the city")
	m:setBag(RUNE, 0) m.W.Eats.RefreshConsole()
	ok(E.says(con, m.W.L["You need a Rune of Portals."]), "no rune: said")
	T.clean(w)
	w, m = two({ on = false, spells = {} })
	con = placed(E.console(m))
	ok(not H.visible(con.portals), "nothing learned: nothing shown")
	T.clean(w)
end)

test("eats portals: a delivered portal is in the Eats tab's history and money on both sides (#1282)", function()
	local w, m, b, _, _, id = accepted()
	for _, c in ipairs({ m, b }) do
		c.W.db.coach = true
		c.W.UI.Show("Eats")
	end
	w:advance(2)
	ok(E.says(m.W.Eats.Tab().c, "Portal to Undercity"), "the Mage's order too")
	cast(w, m, 11418)
	arrive(w, b, UNDERCITY)
	eq((b.W.Eats.Order(id) or {}).state, "delivered", "arrived")
	for _, x in ipairs({ { m, "mage" }, { b, "buyer" } }) do
		local c, side = x[1], x[2]
		local Ea = c.W.Eats
		eq(Ea.BookSum(side).n, 1, side .. ": one delivery")
		eq(Ea.BookSum(side).fee, 10000, side .. ": the portal's fee")
		c.W.UI.Show("Eats")
		w:advance(2)
		local t = Ea.Tab()
		eq(E.text(t.money.big), c.W.Money(10000), side .. ": the money")
		ok(E.text(t.rows[1].sub):find("Portal to Undercity", 1, true) == 1, side .. ": the row says where to: " .. E.text(t.rows[1].sub))
		ok(tostring(t.rows[1].pic:GetTextureFilePath()):find("portal_still", 1, true), side .. ": with the portal's picture")
	end
	eq(#w.errors, 0, "no error (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

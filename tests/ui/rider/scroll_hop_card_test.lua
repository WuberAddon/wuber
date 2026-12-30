-- Tests for Mage Wuber-to-Wuber Scroll Hop booking card (UI.Rider.ScrollHop).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("ui.rider.scroll_hop_card: DecideCard gates on Wuber, Mage, opt-in, resting, and scroll ready", function()
	local w = T.newWorld()
	local m = T.rider(w, T.ALICE)
	T.settle(w)
	m.W.SCROLL_HOP_ON = true
	local chunk = assert(loadfile("Wuber/UI/Rider/ScrollHop.lua"))
	setfenv(chunk, m.env)
	chunk("Wuber", m.W)
	local sh = m.W.Mod("UI.Rider.ScrollHop")
	ok(sh and type(sh.DecideCard) == "function", "UI.Rider.ScrollHop.DecideCard loaded")

	eq(sh.DecideCard({ enabled = false, wuberOn = true, allowScrollHop = true, isMage = true }), nil, "hidden when disabled")
	eq(sh.DecideCard({ enabled = true, wuberOn = false, allowScrollHop = true, isMage = true }), nil, "hidden without Wuber")
	eq(sh.DecideCard({ enabled = true, wuberOn = true, allowScrollHop = false, isMage = true }), nil, "hidden without driver opt-in")
	eq(sh.DecideCard({ enabled = true, wuberOn = true, allowScrollHop = true, isMage = false }), nil, "hidden for non-Mages")

	local notRest = sh.DecideCard({
		enabled = true, wuberOn = true, allowScrollHop = true, isMage = true,
		driver = "Bob", fee = 5000, bothResting = false, hasScrollOffCooldown = true,
	})
	ok(notRest, "shown when eligible")
	eq(notRest.enabled, false, "disabled when not resting")
	ok(notRest.whyNot:find("resting", 1, true), "why-not resting hint")

	local onCd = sh.DecideCard({
		enabled = true, wuberOn = true, allowScrollHop = true, isMage = true,
		driver = "Bob", fee = 5000, bothResting = true, hasScrollOffCooldown = false,
	})
	eq(onCd.enabled, false, "disabled when scroll not ready")
	ok(onCd.whyNot:find("Scroll of Liminal Passage", 1, true), "why-not scroll hint")

	local ready = sh.DecideCard({
		enabled = true, wuberOn = true, allowScrollHop = true, isMage = true,
		driver = "Bob", fee = 5000, bothResting = true, hasScrollOffCooldown = true,
	})
	eq(ready.enabled, true, "enabled when resting and scroll ready")
	eq(ready.whyNot, nil, "no why-not hint when enabled")
	ok(ready.badge:find("Scroll Hop", 1, true), "distinct Scroll Hop badge")
	eq(m.W.drivers["bob"], nil, "Scroll Hop never added to W.drivers")
end)

test("ui.rider.scroll_hop_card: HomeSlot renders card and Target arms item 213548 when accepted", function()
	local w = T.newWorld()
	local m = T.rider(w, T.ALICE)
	T.settle(w)
	m.W.SCROLL_HOP_ON = true
	local chunk = assert(loadfile("Wuber/UI/Rider/ScrollHop.lua"))
	setfenv(chunk, m.env)
	chunk("Wuber", m.W)
	m.W.scrollHop = { driver = "Bob", driverKey = "bob", fee = 5000, state = "accepted", rideId = "hopAAA" }
	m.env.UnitClass = function() return "Mage", "MAGE" end
	m.env.IsResting = function() return true end
	m.env.GetItemCount = function(id) return id == 213548 and 1 or 0 end
	m.env.GetItemCooldown = function() return 0, 0 end

	local sh = m.W.Mod("UI.Rider.ScrollHop")
	local parent = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	parent:SetSize(360, 400)
	parent:Show()

	local h, card = sh.HomeSlot(parent, 324, 18, 0)
	ok(h > 0 and card and card:IsShown(), "HomeSlot renders visible card from currentOffer()")

	local pill, itemId = sh.Target()
	ok(pill, "Target returns Hop button when accepted")
	eq(itemId, 213548, "Target returns Scroll of Liminal Passage item ID 213548")
end)

test("ui.rider.scroll_hop_card: currentOffer discovers unbooked hop drivers and preserves resting on pending/declined", function()
	local w = T.newWorld()
	local m = T.rider(w, T.ALICE)
	T.settle(w)
	m.W.SCROLL_HOP_ON = true
	local chunk = assert(loadfile("Wuber/UI/Rider/ScrollHop.lua"))
	setfenv(chunk, m.env)
	chunk("Wuber", m.W)
	m.env.UnitClass = function() return "Mage", "MAGE" end
	m.env.IsResting = function() return true end
	m.env.GetItemCount = function(id) return id == 213548 and 1 or 0 end
	m.env.GetItemCooldown = function() return 0, 0 end

	local sh = m.W.Mod("UI.Rider.ScrollHop")
	local parent = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	parent:SetSize(360, 400)
	parent:Show()

	-- No drivers and no W.scrollHop -> hidden
	local h0 = sh.HomeSlot(parent, 324, 18, 0)
	eq(h0, 0, "hidden when no hop driver and no W.scrollHop")

	-- Eligible unbooked hop driver in W.drivers (resting = true) -> shown and enabled
	m.W.drivers["bob"] = { key = "bob", name = "Bob", state = "open", allowScrollHop = true, scrollHopFee = 7500, resting = true }
	local h1, card1 = sh.HomeSlot(parent, 324, 18, 0)
	ok(h1 > 0 and card1 and card1:IsShown(), "HomeSlot discovers eligible unbooked hop driver")
	eq(card1.spec.enabled, true, "discovered resting hop driver is enabled")
	eq(card1.spec.fee, 7500, "uses driver scrollHopFee")
	eq(sh.Target(), nil, "Target is nil before accepted")

	-- Unbooked hop driver with resting = false -> shown but disabled with resting hint
	m.W.drivers["bob"].resting = false
	local h2, card2 = sh.HomeSlot(parent, 324, 18, 0)
	ok(h2 > 0 and card2 and card2:IsShown(), "HomeSlot renders non-resting hop driver")
	eq(card2.spec.enabled, false, "disabled when discovered driver not resting")
	ok(card2.spec.whyNot and card2.spec.whyNot:find("resting", 1, true), "shows resting hint when driver not resting")

	-- pending / declined states without W.drivers entry must NOT fall into driverResting = false
	m.W.drivers["bob"] = nil
	m.W.scrollHop = { driver = "Bob", driverKey = "bob", fee = 5000, state = "pending", rideId = "hopAAA" }
	local hP, cardP = sh.HomeSlot(parent, 324, 18, 0)
	ok(hP > 0 and cardP and cardP:IsShown(), "HomeSlot renders in state pending")
	eq(cardP.spec.bothResting, true, "pending does not fall into driverResting = false")
	eq(cardP.spec.enabled, false, "pending disables button while waiting for driver")
	ok(cardP.spec.whyNot and cardP.spec.whyNot:find("Waiting for Bob", 1, true), "pending shows waiting hint")

	m.W.scrollHop = { driver = "Bob", driverKey = "bob", fee = 5000, state = "declined", rideId = "hopAAA" }
	local hD, cardD = sh.HomeSlot(parent, 324, 18, 0)
	ok(hD > 0 and cardD and cardD:IsShown(), "HomeSlot renders in state declined")
	eq(cardD.spec.bothResting, true, "declined does not fall into driverResting = false")
	eq(cardD.spec.enabled, false, "declined disables button")
	eq(cardD.spec.whyNot, m.W.L["Declined"], "declined shows Declined hint")

	-- checkMacro in UI.Secure only accepts /w whisper macros, never /uninvite or /use item:
	local secMod = m.W.Mod("UI.Secure")
	m.W.RequestMacro = function() return "/uninvite Bob" end
	eq(secMod.requestMacro("bob", { name = "Bob", dest = "Orgrimmar", price = 5000 }), nil, "requestMacro rejects /uninvite")
	m.W.RequestMacro = function() return "/use item:213548" end
	eq(secMod.requestMacro("bob", { name = "Bob", dest = "Orgrimmar", price = 5000 }), nil, "requestMacro rejects /use item:")
end)

test("ui.rider.scroll_hop_card: Home scroll re-syncs WuberScrollHopButton and hides when scrolled out of view", function()
	local w = T.newWorld()
	local m = T.rider(w, T.ALICE)
	m.W.SCROLL_HOP_ON = true
	local chunk = assert(loadfile("Wuber/UI/Rider/ScrollHop.lua"))
	setfenv(chunk, m.env)
	chunk("Wuber", m.W)
	T.settle(w)
	m.env.UnitClass = function() return "Mage", "MAGE" end
	m.env.IsResting = function() return true end
	m.env.GetItemCount = function(id) return id == 213548 and 1 or 0 end
	m.env.GetItemCooldown = function() return 0, 0 end

	for i = 1, 15 do
		m.W.drivers["drv" .. i] = { key = "drv" .. i, name = "Drv" .. i, dest = "Orgrimmar", price = 5000, state = "open", heard = w.now }
	end
	m.W.scrollHop = { driver = "Bob", driverKey = "bob", fee = 5000, state = "accepted", rideId = "hopAAA" }
	m.W.db.coach = true -- (the first-open guide was read: its card lies over this button, and since 3.0.0 no invisible one lies under it)
	m.W.UI.Show("home")
	if type(m.W.UI.EndSplash) == "function" then m.W.UI.EndSplash() end
	w:advance(1.5)
	m.W.UI.Refresh(true)
	m.W.UI.SyncSecure()
	eq(m.W.UI.state.tab, "Ride", "on Ride tab")
	eq(m.W.UI.state.screen, "home", "on home screen")
	local shMod = m.W.Mod("UI.Rider.ScrollHop")
	local tpill = shMod.Target()
	ok(tpill ~= nil, "ScrollHop.Target() returns pill")
	local sec = m.W.UI.secure and m.W.UI.secure.scrollHop
	ok(sec ~= nil, "WuberScrollHopButton exists")
	ok(sec:IsShown(), "WuberScrollHopButton shown when accepted on Home")

	-- Scroll Home past card height -> Home OnUpdate re-syncs and hides WuberScrollHopButton
	ok((m.W.UI.state.scrollMax or 0) > 200, "Home has scrollable height")
	m.W.UI.state.scrollTarget = m.W.UI.state.scrollMax
	w:advance(0.6)
	ok(m.W.UI.state.scroll > 200, "Home scrolled (scroll=" .. tostring(m.W.UI.state.scroll) .. ")")
	eq(sec:IsShown(), false, "WuberScrollHopButton hidden when scrolled out of clip view")

	-- Scroll back to top -> re-syncs and shows WuberScrollHopButton
	m.W.UI.state.scrollTarget = 0
	w:advance(0.6)
	ok(sec:IsShown(), "WuberScrollHopButton shown again when scrolled back into view")

	-- (3.0.0) the hop this player asked for stands over the drivers; one that was declined does not push them down
	local function place(id)
		local first
		for i, b in ipairs(m.W.UI.state.screens.home.data.order) do if b == id then first = first or i end end
		return first or 0
	end
	ok(place("hop") > 0 and place("hop") < place("rows"), "accepted: over the drivers")
	m.W.scrollHop.state = "declined"
	m.W.UI.Refresh(true) w:advance(0.6)
	ok(place("hop") > place("rows"), "declined: under them")
end)

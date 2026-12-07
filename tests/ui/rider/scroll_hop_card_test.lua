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

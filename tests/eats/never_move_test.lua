-- Wuber Eats E3, the hard rule "the Mage always travels to the customer": every Eats line a buyer can see on the Ride home
-- card, the Mage list, the order sheet and the order status (Eats.BUYER_WORDS, in English and the nine other languages'
-- English keys) says nothing that asks the buyer to move; the can't-reach sheet's only choices are Try again, Hand over
-- to another Mage and Cancel, and it is shown to the Mage only (never on the buyer's screens).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats never move"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

local BANNED = { "meet", "come to", "go to", "travel to", "pick up", "collect" }

test("eats never move: no buyer line asks the buyer to move", function()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	local Eats = b.W.Eats
	local words = type(Eats) == "table" and Eats.BUYER_WORDS
	ok(type(words) == "table", "Eats.BUYER_WORDS is there")
	if type(words) ~= "table" then T.clean(w) return end
	local n = 0
	for _, key in ipairs(words) do
		n = n + 1
		local low = tostring(key):lower()
		local checked = low:gsub("come to you", " ") -- the Mage coming to the buyer is allowed; "come to me" etc. remain banned
		for _, bad in ipairs(BANNED) do ok(not checked:find(bad, 1, true), "buyer line has '" .. bad .. "': " .. key) end
	end
	ok(n >= 15, "the buyer's lines are listed (" .. n .. ")")
	local promise = "Your Mage comes to you. Your spot is shared with them until the order ends."
	local found = false
	for _, key in ipairs(words) do if key == promise then found = true end end
	ok(found, "the promise line is a buyer line")
	local want = { "Water", "Food", "%s \194\183 level %d+", "Best for your level", "Made to order",
		"This Mage hasn't said what they can make.", "This Mage's best", "Stronger", "Weaker",
		"Check the trade: %s needs level %d.", "You ordered %s.",
		"Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready." }
	local set = {}
	for _, key in ipairs(words) do set[key] = true end
	for _, k in ipairs(want) do ok(set[k], "new buyer line is in BUYER_WORDS: " .. k) end
	T.clean(w)
end)

test("eats never move: the can't-reach sheet: Try again, Hand over, Cancel; the Mage's only", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	m:setBag(5350, 40)
	local Em, Eb = m.W.Eats, b.W.Eats
	if not (type(Em) == "table" and type(Em.CantReachChoices) == "function") then ok(false, "Eats.CantReachChoices is there") T.clean(w) return end
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local id = Eb.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	Em.AcceptOrder(id)
	w:advance(1)
	local L = m.W.L
	local got = Em.CantReachChoices()
	eq(#got, 3, "three choices")
	eq(got[1], L["Try again"], "Try again")
	eq(got[2], L["Hand over to another Mage"], "Hand over")
	eq(got[3], L["Cancel"], "Cancel")
	eq(Eb.CantReachChoices(), nil, "the buyer has no can't-reach sheet")
	-- the Mage's sheet on the console
	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(360, 900)
	holder:SetPoint("CENTER")
	local con = Em.Console(holder, 340)
	ok(con and con.offer and H.visible(con.offer), "the offer holder shows on the Mage's console")
	-- the buyer's card and shop never show the sheet's words
	local card = E.card(b, 320)
	if card and card.open then card.open(true) end
	w:advance(0.5)
	local function walk(f, out)
		if type(f) ~= "table" or type(f.GetRegions) ~= "function" then return end
		for _, r in ipairs({ f:GetRegions() }) do
			if type(r.GetText) == "function" and H.visible(r) then out[#out + 1] = E.text(r) end
		end
		for _, kid in ipairs({ f:GetChildren() }) do walk(kid, out) end
	end
	local seen = {}
	if card then walk(card, seen) end
	for _, s in ipairs(seen) do
		ok(s ~= L["Try again"] and s ~= L["Hand over to another Mage"], "the buyer never sees the Mage's sheet: " .. s)
	end
	T.clean(w)
end)

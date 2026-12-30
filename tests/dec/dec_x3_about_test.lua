-- Decisions round, group X3. Reading the round's behaviour transcript showed a line players see gone from Confirm:
-- the About this driver card's last line ("Bring clickers" / "No clickers needed").
-- The cause: "Favourite" under the heart made the driver card's grey line a few pixels narrower, a line such as
-- "Ratchet · Bring 2 clickers · Open · Founder" wrapped, the card grew 13, and the folded sheet (full already)
-- let About's crew line go. Now every line stays while the sheet can make the room (the tighter card, then the
-- short Fly or summon card); a line leaves only after that. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- (3.0.0) a side's time and its price are two labels now: read together, "9 min · costing 23s"
local function said(time, cost) return cost:IsShown() and time.wuberText .. " · " .. cost.wuberText or time.wuberText end

-- what "About this driver" says reaches the player: in its card, or, when the page has no room for that, in the tooltip of the driver's card
-- (3.0.0: it is there whole or not at all, never without its last line)
local function aboutReaches(r, s, key, how)
	local want = r.W.Mod("UI.Rider.Confirm").aboutLines(r.W.UI.Driver(key))
	eq(want[#want], "Bring clickers", how .. ": control: its last line")
	local said
	if H.visible(s.about) then said = s.about.sub:GetText() else said = s.card.wuberTip.text(s.card) end
	for _, line in ipairs(want) do ok(said:find(line, 1, true), how .. ": \"" .. line .. "\" is lost: " .. said) end
	-- and nothing of the page stands under what is pinned to its foot
	local foot = H.rect(s.request)
	for _, part in ipairs({ s.title, s.sub, s.card, s.signs, s.dial, s.gold, s.about }) do
		if H.visible(part) then ok(H.rect(part).b >= foot.b + foot.h - 0.5, how .. ": a part of the page lies under Request") end
	end
end

local function bothSides(s)
	local d = s.dial
	ok(H.visible(d), "the Fly or summon card shows")
	ok(said(d.flyText, d.flyCost):find("^%d+ min · costing "), "the fly side: " .. said(d.flyText, d.flyCost))
	ok(said(d.summonText, d.sumCost):find("^%d+ %a+ · costing "), "the summon side: " .. said(d.summonText, d.sumCost))
	ok(not H.truncation(d.summonText) and not H.truncation(d.flyText), "neither side is cut")
	ok(not H.truncation(d.sumCost) and not H.truncation(d.flyCost), "nor its price")
end

test("dec x3: folded Confirm never loses About this driver's last line", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w)
	local r = T.rider(w)
	T.settle(w)
	T.goOnline(d)
	T.needUI(r)
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	r.W.UI.Toggle(true)
	w:advance(3)
	local key
	for k in pairs(r.W.drivers) do key = k end
	ok(key, "the driver is listed")
	r.W.UI.Show("confirm", key)
	w:advance(1.5)
	local s = r.W.UI.state.screens.confirm
	ok(not s.wide, "folded")
	bothSides(s)
	ok(s.sub:GetText():find("Bring 2 clickers", 1, true), "the rider reads whom to bring: " .. s.sub:GetText())
	ok(not H.truncation(s.sub), "and the line is not cut")
	aboutReaches(r, s, key, "folded")
	ok(#r:findText("Favourite") > 0, "Favourite is still written with the heart")
	T.clean(w)
end)

test("dec x3: unfolded Confirm with time and price on both sides loses no line of About this driver", function()
	local w = T.newWorld()
	local d = T.driver(w)
	local r = T.rider(w)
	T.settle(w)
	T.goOnline(d)
	T.needUI(r)
	r.wide = true
	r.W.UI.Toggle(true)
	w:advance(3)
	local key
	for k in pairs(r.W.drivers) do key = k end
	r.W.UI.Show("confirm", key)
	w:advance(1.5)
	local s = r.W.UI.state.screens.confirm
	ok(s.wide, "unfolded")
	bothSides(s)
	aboutReaches(r, s, key, "unfolded")
	T.clean(w)
end)

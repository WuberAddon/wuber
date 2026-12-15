-- (2.7.0) The other side's towns are one rule, not a habit: a flight time between two of the other side's new towns is not
-- taken, the place page and a wish refuse the other side's town, and a typed other-side town name shows nothing (never a
-- zone that shares a word with it).
-- lua tests/run.lua "side guards"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function rider(faction)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = faction })
	T.settle(w)
	return w, r
end

test("side guards: a flight time between the other side's new towns is not taken", function()
	local w, r = rider("Horde")
	local FLY = r.W.FLY
	eq(FLY.places("H", "Sentinel Hill", "Darkshire"), nil, "Horde: two Alliance towns of 2.7.0")
	eq(FLY.places("A", "Camp Taurajo", "The Sepulcher"), nil, "Alliance: two Horde towns of 2.7.0")
	eq(FLY.places("H", "Camp Taurajo", "Sentinel Hill"), nil, "Horde: one of its own, one Alliance")
	eq(FLY.places("A", "Orgrimmar", "Darkshire"), nil, "Alliance: an old Horde town stays refused")
	eq(FLY.places("H", "Stormwind", "Crossroads"), nil, "Horde: an old Alliance town stays refused")
	local a, b = FLY.places("H", "Camp Taurajo", "The Sepulcher")
	ok(a and b and a ~= b, "Horde: two of its own new towns are taken")
	a, b = FLY.places("A", "Sentinel Hill", "Darkshire")
	ok(a and b and a ~= b, "Alliance: two of its own new towns are taken")
	a, b = FLY.places("H", "Orgrimmar", "Crossroads")
	ok(a and b, "Horde: two old towns of its own are taken")
	a, b = FLY.places("A", "Stormwind", "Ironforge")
	ok(a and b, "Alliance: two old towns of its own are taken")
	a, b = FLY.places("H", "Gadgetzan", "Booty Bay")
	ok(a and b, "Horde: two neutral towns are taken")
	a, b = FLY.places("A", "Gadgetzan", "Booty Bay")
	ok(a and b, "Alliance: two neutral towns are taken")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("side guards: the place page and a wish refuse the other side's town", function()
	for faction, enemy in pairs({ Horde = "Sentinel Hill", Alliance = "Camp Taurajo" }) do
		local w, r = rider(faction)
		local W = r.W
		W.UI.Toggle(false)
		eq(W.UI.Show("place", enemy), false, faction .. ": no page for " .. enemy)
		eq(W.UI.state.placeName, nil, faction .. ": no place named on the page")
		eq(W.Bounty.Place(enemy), nil, faction .. ": no wish place " .. enemy)
		local pinned, why = W.Bounty.Pin(enemy, 5000)
		eq(pinned, false, faction .. ": no wish for " .. enemy)
		eq(why, "place", faction .. ": refused as not a place")
		eq(W.db.bounty, nil, faction .. ": nothing kept")
		eq(W.Bounty.Place("Booty Bay"), "Booty Bay", faction .. ": a neutral town stays a wish place")
		ok(W.UI.Show("place", "Booty Bay"), faction .. ": a neutral town's page opens")
		eq(W.UI.state.placeName, "Booty Bay", faction .. ": and is named")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
	local w, r = rider("Alliance")
	ok(r.W.UI.Show("place", "Sentinel Hill"), "Alliance: its own town's page opens")
	eq(r.W.UI.state.placeName, "Sentinel Hill", "Alliance: and is named")
	ok(r.W.Bounty.Place("Sentinel Hill"), "Alliance: its own town is a wish place")
	T.clean(w)
end)

test("side guards: an other-side town typed whole shows nothing, never a zone that shares a word", function()
	for _, c in ipairs({
		{ "Horde", "sentinel hill" }, { "Horde", "take me to sentinel hill" },
		{ "Alliance", "camp taurajo" }, { "Alliance", "ride to the sepulcher" },
	}) do
		local w, r = rider(c[1])
		local W = r.W
		local place, choices = W.PlaceFromWords(c[2])
		eq(place, nil, c[1] .. ": " .. c[2] .. ": no place")
		eq(#choices, 0, c[1] .. ": " .. c[2] .. ": no choices")
		local pw = W.PlaceFromWords(c[2], true)
		eq(pw, nil, c[1] .. ": " .. c[2] .. ": no place in the search box either")
		T.clean(w)
	end
	-- the slash command: the words go into the box, nothing is picked, no zone is chosen
	local w, r = rider("Horde")
	local W = r.W
	local sent = W.net.sent
	r:slash("/wuber sentinel hill")
	if W.UI.state.splashing then W.UI.EndSplash() end
	w:advance(0.5)
	W.UI.RefreshNow()
	local ui = W.UI.state
	eq(ui.screen, "home", "Horde: no page opens")
	eq(ui.filter and ui.filter.place, nil, "Horde: no place (Hillsbrad Foothills) picked")
	eq(ui.screens.home.search.edit:GetText(), "sentinel hill", "Horde: the words stay in the box")
	ok(W.net.sent - sent <= 0, "nothing sent")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
	-- what still works: a place of the player's own side, a zone by a shared word, a neutral town
	for _, c in ipairs({
		{ "Alliance", "sentinel hill", "Sentinel Hill" }, { "Horde", "camp taurajo", "Camp Taurajo" },
		{ "Horde", "hillsbrad", "Hillsbrad Foothills" }, { "Horde", "booty bay", "Booty Bay" },
	}) do
		local w2, r2 = rider(c[1])
		local p = r2.W.PlaceFromWords(c[2])
		eq(p and p.name, c[3], c[1] .. ": " .. c[2])
		T.clean(w2)
	end
end)

-- A wish saved by 2.6.5 for the other side's town (any town was allowed then): at login it must cause no error and no stuck
-- row: it shows like any wish, comes down with "Take down" and ends by time; and the pin button's refusal is a toast, never silent.
test("side guards: a wish saved for the other side's town by an older version ends cleanly", function()
	local w, r = rider("Horde")
	local W, UI = r.W, r.W.UI
	W.db.bounty = { place = "Ironforge", copper = 5000, at = T.H.EPOCH + math.floor(w.time), sends = 0, lastAt = 0 }
	UI.Toggle(true)
	w:advance(5)
	UI.Show("home")
	w:advance(2)
	eq(#w.errors, 0, "login with the old wish: " .. table.concat(w.errors, "; "))
	local mine = UI.BountyMine()
	ok(mine and mine.place == "Ironforge", "the old wish shows as her wish")
	-- "Take down" works (no stuck row)
	eq(UI.CancelBounty(), true, "the old wish comes down")
	w:advance(1)
	eq(UI.BountyMine(), nil, "no wish left")
	eq(W.db.bounty, nil, "nothing kept")
	-- pinning it again is refused with a toast, not silently
	local toasts = {}
	local toast = UI.Toast
	UI.Toast = function(text, kind) toasts[#toasts + 1] = text return toast(text, kind) end
	eq(UI.PinBounty("Ironforge", 5000), false, "the other side's town is not pinned")
	ok(#toasts >= 1, "the refusal is told (a toast), not silent")
	UI.Toast = toast
	-- the old wish left alone ends by time
	W.db.bounty = { place = "Ironforge", copper = 5000, at = T.H.EPOCH + math.floor(w.time), sends = 0, lastAt = 0 }
	for _ = 1, 7 do w:advance(300) end
	eq(UI.BountyMine(), nil, "the old wish ended by time")
	eq(W.db.bounty, nil, "and is not kept")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

-- Version 3, "Where to?": one town is marked when the page opens, so one press on "Summon me" books (3.0.2; 3.0.0 asked for a choice first):
-- the place the player usually goes, else the first one with a driver, never the town they stand in. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- somebody drives to dest, heard over the wire (copper: 2g unless told; state: "open", "busy")
local function drives(w, r, name, dest, copper, state)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. dest .. "~1413~500~500~" .. (copper or 20000) .. "~~" .. (state or "open") .. "~1~0~~" .. r.W.VERSION .. "~~~~Stormrage", "WHISPER", r)
end
-- a Simple player in Orgrimmar. list = { { name, place, copper } }; o.rides: places they rode to before
local function scene(list, o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Horde", spot = "Orgrimmar" })
	local W, S = r.W, nil
	T.settle(w)
	W.db.coach, W.db.sizeAsked, W.db.bookMaxGold, W.Booking.ON = true, true, 10, true
	W.SetAdvanced(false)
	for i, place in ipairs(o.rides or {}) do W.db.rides[i] = { driver = "Old Friend", driverKey = "old friend", dest = place, price = 10000, at = r.env.time() - 86400 * i } end
	S = { w = w, r = r, W = W, UI = W.UI }
	function S.drives(...) drives(w, r, ...) w:advance(1) W.UI.RefreshNow() w:advance(1) end
	function S.open() W.UI.Toggle(true) if W.UI.state.splashing then W.UI.EndSplash() end w:advance(2) W.UI.RefreshNow() S.wh = W.UI.state.screens.home.where return S.wh end
	function S.tap(place)
		for _, t in ipairs(S.wh.tiles) do if t.place == place then r:clickOn(t) W.UI.RefreshNow() w:advance(1) return end end
		error("no tile " .. place)
	end
	function S.marked()
		local out = {}
		for _, t in ipairs(S.wh.tiles) do if t:IsShown() and t.surface.kind == "picked" then out[#out + 1] = t.place end end
		eq(out[1], S.wh.selectedPlace, "the tile that is lit is the one that is picked")
		ok(#out < 2, "one at most")
		return out[1]
	end
	function S.says() return S.wh.go.title:GetText() end
	function S.safe() W.UI.state.animUntil = 0 W.UI.SyncSecure() w:advance(0.5) local b = r.env.WuberRequestButton return b ~= nil and b:IsVisible() == true end
	function S.done() eq(#w.errors, 0, table.concat(w.errors, "\n")) T.clean(w) end
	for _, d in ipairs(list) do drives(w, r, d[1], d[2], d[3]) end
	w:advance(1)
	S.open()
	return S
end

test("v3 pick a place: with drivers to two towns the first is marked, one press books it, and a tap changes it", function()
	local S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } })
	eq(S.marked(), "Booty Bay")
	eq(S.says(), "Summon me")
	ok(S.wh.go.sub:GetText():find("Booty Bay", 1, true) and S.wh.go.sub:GetText():find("2g", 1, true), "the button says where to and the fare: " .. S.wh.go.sub:GetText())
	eq(S.safe(), true)
	local top, high = S.wh.go:GetTop(), S.wh.go:GetHeight()
	S.tap("Ratchet")
	eq(S.marked(), "Ratchet")
	eq(S.says(), "Summon me")
	ok(math.abs(S.wh.go:GetTop() - top) < 2 and math.abs(S.wh.go:GetHeight() - high) < 1, "the button stood still at the tap")
	S.done()
	S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } })
	S.w:advance(3) S.r:clickOn(S.wh.go) S.w:advance(1)
	eq(S.W.ride and S.W.ride.dest, "Booty Bay", "one press asked the driver there")
	S.done()
end)

test("v3 pick a place: the usual town takes the button when its driver is heard a moment later, and later on nothing moves", function()
	local S = scene({ { "Ann Bay", "Booty Bay" } }, { rides = { "Ratchet", "Ratchet" } })
	S.UI.Toggle(false) S.w:advance(1)
	S.UI.Toggle(true) S.w:advance(0.4) S.UI.RefreshNow()
	eq(S.marked(), "Booty Bay", "control: nobody goes to the usual town yet")
	drives(S.w, S.r, "Bea Rat", "Ratchet") S.w:advance(0.5) S.UI.RefreshNow()
	eq(S.marked(), "Ratchet", "their usual one")
	S.done()
	S = scene({ { "Ann Bay", "Booty Bay" } }, { rides = { "Ratchet", "Ratchet" } })
	S.w:advance(3) S.UI.RefreshNow() S.w:advance(1)
	S.drives("Bea Rat", "Ratchet")
	eq(S.marked(), "Booty Bay", "the player has read it: it stays while the window is open")
	S.done()
end)

test("v3 pick a place: the only place there is a driver to is marked; so is the place the player usually goes", function()
	local S = scene({ { "Bea Rat", "Ratchet" } })
	eq(S.marked(), "Ratchet", "the only one")
	eq(S.says(), "Summon me")
	S.drives("Ann Bay", "Booty Bay")
	eq(S.marked(), "Ratchet", "another driver opens: what the player has read stays, as long as the window is open")
	S.UI.Toggle(false) S.w:advance(1) S.open()
	eq(S.marked(), "Booty Bay", "opened again: the first of the two")
	S.done()
	S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } }, { rides = { "Ratchet", "Ratchet" } })
	eq(S.marked(), "Ratchet", "their own Ride again")
	S.done()
	S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } }, { rides = { "Thunder Bluff" } })
	eq(S.marked(), "Booty Bay", "nobody goes to their usual place: the first that somebody goes to")
	S.done()
end)

test("v3 pick a place: never the town the player stands in, and it is no second place to choose from", function()
	local S = scene({ { "Ann Org", "Orgrimmar" }, { "Bea Org", "Orgrimmar" } })
	eq(S.marked(), nil, "drivers to here only")
	eq(S.says(), "Tell me when a driver opens")
	S.drives("Cal Rat", "Ratchet")
	eq(S.marked(), "Ratchet", "the only place they can go")
	S.done()
	S = scene({ { "Ann Org", "Orgrimmar" }, { "Bea Org", "Orgrimmar" }, { "Cal Rat", "Ratchet" }, { "Dan Bay", "Booty Bay" } }, { rides = { "Orgrimmar" } })
	eq(S.marked(), "Booty Bay", "their usual place is here: the first of the others, though more drivers come here")
	eq(S.says(), "Summon me")
	S.done()
	-- three tiles are taken by places that are no way out: the only one that is has a tile all the same
	S = scene({}, { rides = { "Thunder Bluff" } })
	local real = S.W.AlreadyAt
	S.W.AlreadyAt = function(place) return (place == "Orgrimmar" or place == "Undercity") and place or real(place) end
	S.UI.Toggle(false)
	for i, name in ipairs({ "Ann Org", "Bea Org", "Cal Und", "Dan Und", "Eve Rat" }) do drives(S.w, S.r, name, i < 3 and "Orgrimmar" or i < 5 and "Undercity" or "Ratchet") end
	S.w:advance(1)
	S.open()
	eq(S.marked(), "Ratchet")
	S.done()
end)

test("v3 pick a place: the window was opened before anybody was heard", function()
	local S = scene({})
	eq(S.marked(), nil)
	eq(S.says(), "Tell me when a driver opens")
	S.drives("Cal Rat", "Ratchet")
	eq(S.marked(), "Ratchet", "one place: marked, and the button books")
	eq(S.says(), "Summon me")
	S.done()
	S = scene({})
	drives(S.w, S.r, "Ann Bay", "Booty Bay")
	S.drives("Cal Rat", "Ratchet")
	eq(S.marked(), "Booty Bay", "two at once: the first, and no town without a driver is held")
	eq(S.says(), "Summon me")
	S.done()
end)

test("v3 pick a place: a town the player tapped stays, also in the next opening and without a driver", function()
	local S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } })
	S.tap("Booty Bay")
	S.UI.Toggle(false) S.w:advance(1) S.open()
	eq(S.marked(), "Booty Bay")
	S.drives("Ann Bay", "Booty Bay", 20000, "busy")
	eq(S.marked(), "Booty Bay", "nobody goes there now: it is still their choice")
	eq(S.says(), "Tell me when a driver opens")
	S.r:clickOn(S.wh.go)
	eq(S.W.IsWatched("Booty Bay"), true, "the bell of that town")
	S.done()
end)

test("v3 pick a place: a dear driver is one like any other: the tile and the button say the fare, whatever an older Wuber saved", function()
	local S = scene({ { "Ann Bay", "Booty Bay", 120000 }, { "Bea Rat", "Ratchet", 150000 } })
	S.W.db.bookMaxGold = 1
	S.r.player.money = 5000000
	S.UI.RefreshNow()
	eq(S.wh.count:GetText(), "2 drivers open right now")
	eq(S.wh.tiles[1].sub:GetText() .. ", " .. S.wh.tiles[2].sub:GetText(), "from 12g, from 15g")
	eq(S.marked(), "Booty Bay")
	eq(S.says(), "Summon me")
	ok(S.wh.go.sub:GetText():find("12g", 1, true), "the button names the fare: " .. S.wh.go.sub:GetText())
	S.done()
	-- to the town the player stands in: no driver for them, at any price, and no fare on its tile
	for _, price in ipairs({ 120000, 10000 }) do
		S = scene({ { "Ann Org", "Orgrimmar", price } })
		eq(S.wh.count:GetText(), "No driver is open right now.")
		eq(S.says(), "Tell me when a driver opens")
		for i = 1, 3 do ok(not (S.wh.tiles[i].sub:GetText() or ""):find("from", 1, true), "tile " .. i .. ": " .. tostring(S.wh.tiles[i].sub:GetText())) end
		S.done()
	end
end)

test("v3 pick a place: the button does not go to another town when more drivers come right after", function()
	local S = scene({ { "Ann Bay", "Booty Bay" } })
	eq(S.says(), "Summon me", "control: the only town with a driver")
	S.UI.Toggle(false) S.w:advance(1)
	S.UI.Toggle(true) S.w:advance(0.4)
	S.UI.RefreshNow()
	S.drives("Bea Rat", "Ratchet", 10000)
	eq(S.marked(), "Booty Bay", "the town the button named stays under the mouse")
	eq(S.says(), "Summon me")
	S.done()
end)

-- (3.0.0) A tapped town stayed on the button after the player had been summoned there.
test("v3 pick a place: once the player is in the tapped town it is no choice any more", function()
	local S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } })
	S.tap("Ratchet")
	eq(S.marked(), "Ratchet", "control")
	S.W.AlreadyAt = function(place) return place == "Ratchet" and "Ratchet" or nil end
	S.UI.RefreshNow() S.w:advance(0.5)
	ok(S.marked() ~= "Ratchet", "still marked")
	ok(S.says() ~= "You're already in Ratchet.", S.says())
	S.done()
end)

test("v3 pick a place: while Wuber cannot send, no Summon me: the page says why, and the button opens the list", function()
	for _, tapped in ipairs({ false, true }) do
		local S = scene({ { "Ann Bay", "Booty Bay" }, { "Bea Rat", "Ratchet" } })
		if tapped then S.tap("Ratchet") end
		S.W.net.cantSend = true
		S.UI.RefreshNow()
		S.w:advance(0.5)
		eq(S.says(), "See all drivers")
		ok(S.wh.go.style ~= "primary", "and it is not gold")
		ok(S.wh.pay1:IsVisible() and S.wh.pay1:GetText():find("It keeps trying", 1, true), "why")
		eq(S.safe(), false)
		S.W.net.cantSend = false
		S.UI.RefreshNow()
		S.w:advance(0.5)
		eq(S.says(), "Summon me", "it can again")
		eq(S.wh.go.style, "primary")
		S.done()
	end
end)

-- (it was a dead "Summon me" with a small "Leave group" under it)
test("v3 pick a place: in a group the big button is Leave group, and a double-click on it asks nobody", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, "Dana Miller", { spot = "Orgrimmar" })
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	w:group({ "Dana Miller", "Sly Fox" })
	w:advance(1)
	local UI = r.W.UI
	r.W.SetAdvanced(false)
	UI.Toggle(true)
	w:advance(2)
	local wh = UI.state.screens.home.where
	eq(wh.selectedPlace, "Ratchet", "control: the only place there is")
	local at = r:findText("^Leave group$")
	eq(#at, 1, "one button: " .. T.list(r:visibleTexts()):sub(1, 400))
	eq(at[1]:GetParent(), wh.go, "the big one") eq(wh.go.style, "primary")
	ok(#r:findText("Leave it so the driver can invite you", nil, true) > 0, "and why stands under it")
	local box = H.rect(wh.go)
	local x, y = box.l + box.w / 2, box.b + box.h / 2
	local toasts, toast = {}, UI.Toast
	UI.Toast = function(words, ...) toasts[#toasts + 1] = words return toast(words, ...) end
	r:clickAt(x, y)
	w:advance(0.15)
	eq(r.player.group, nil, "one click leaves")
	eq(table.concat(toasts, " / "), "You left your group", "and nothing says that it did not count")
	UI.Toast = toast
	r:clickAt(x, y)
	w:advance(1)
	eq(r.W.ride, nil, "the second click of a double-click asks nobody")
	eq(wh.go.title:GetText(), "Summon me", "then it is the usual button")
	r:clickAt(x, y)
	w:advance(1)
	ok(r.W.ride, "and a new click asks")
	T.clean(w)
end)

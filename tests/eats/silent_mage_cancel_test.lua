-- Wuber Eats next (#1052 item 3): Waive the 30s cancel wait when a Mage stops responding mid-delivery
-- (courier beacon expired past COURIER_TTL or pin hit PIN_HIDE), and return the buyer to the Mage list.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats silent cancel"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE1, MAGE2, BUYER = T.ANA, T.CAL, T.BEA
local ROWS = { { item = "w", stacks = 1 } }

-- (2.8.2) the buyer stops whispering the Mage (no position of its own: Eats.Track sends no w), so her logout is seen only by
-- the silence these tests are about. A buyer who does whisper her hears the game's "No player named" at once and the
-- order ends there ("gone"; tests/eats/fixes_282_test.lua).
local function quietBuyer(b)
	local real = b.W.MyPosition
	-- stub: W.MyPosition returns the map id, x, y of the player; with no x, y Eats.Track sends the buyer's spot to nobody
	b.W.MyPosition = function() return 1454, nil, nil end
	return function() b.W.MyPosition = real end -- (puts the buyer's own position back, for a check that reads it)
end

local function setupTwoMages()
	local w = T.newWorld()
	local m1 = E.mage(w, MAGE1, { level = 60, spells = { 5504 } })
	local m2 = E.mage(w, MAGE2, { level = 60, spells = { 5504 } })
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	T.settle(w)
	for _, m in ipairs({ m1, m2 }) do
		m:setBag(5350, 40)
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
	end
	w:advance(3)
	return w, m1, m2, b
end

test("eats silent cancel: active accepted Mage still enforces 30s cancel wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(1)
	ok(Eb.CancelOrder(id), "buyer cancelled active order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "active Mage cancel still enforces wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

-- (3.0.0: it held up every Mage; the next one can be asked at once now, tests/v3_slots_eats/pick_test.lua)
test("eats silent cancel: waiting order (not accepted) still enforces 30s cancel wait for the same Mage, not for the next one", function()
	local w, _, _, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(Eb.CancelOrder(id), "buyer cancelled waiting order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	eq(no, nil, "waiting order cancel still enforces wait")
	eq(why, "wait", "why is wait")
	ok(type((Eb.PlaceOrder(b.W.Key(MAGE2), ROWS))) == "string", "the next Mage can be asked")
	T.clean(w)
end)

test("eats silent cancel: Mage switching Delivering off while still sending positions keeps 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(2)
	m1.W.Eats.SetDelivering(false)
	w:advance(1)
	ok(Eb.CancelOrder(id), "buyer cancelled order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Mage still sending positions keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage without position but fresh beacons for 200s keeps 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(200)
	ok(Eb.CancelOrder(id), "buyer cancelled order")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Mage with fresh beacons keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: real logout for 200s waives 30s wait and opens folded card to Mage list", function()
	if not T.HAVE_UI then return end
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local card = E.card(b, 320)
	card.open(true) -- (2.8.0, the V4 design: no hidden tap on the card; its open does what the tap did)
	w:advance(0.1)
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(1)
	card.open(false) -- fold card shut (2.8.0: no hidden tap)
	w:advance(0.1)
	quietBuyer(b)
	w:logout(m1)
	w:advance(200)
	b:clickOn(card.shop.cancel)
	w:advance(0.1)
	eq(card.isOpen, true, "folded card opens on silent cancel")
	eq(card.shop.st.mode, "list", "Shop returns to Mage list after silent-Mage cancel")
	eq(card.shop.st.dismissed, id, "cancelled silent order is dismissed")
	local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	ok(type(id2) == "string", "immediate order to MAGE2 succeeds after real logout cancel (got " .. tostring(why) .. ")")
	T.clean(w)
end)

test("eats silent cancel: Mage without position switching Delivering off keeps 30s wait (3s later)", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(2)
	m1.W.Eats.SetDelivering(false)
	w:advance(3)
	ok(Eb.CancelOrder(id), "buyer cancelled order 3s after Delivering off")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Mage without position switching Delivering off keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage without position switching Delivering off after 200s keeps 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(200)
	m1.W.Eats.SetDelivering(false)
	w:advance(3)
	ok(Eb.CancelOrder(id), "buyer cancelled order 3s after Delivering off at 200s")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "Delivering off message after 200s keeps 30s wait")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

test("eats silent cancel: Mage without position real logout for 200s waives 30s wait", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	m1.W.MyPosition = function() return 1454, nil, nil end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(2)
	quietBuyer(b)
	w:logout(m1)
	w:advance(200)
	ok(Eb.CancelOrder(id), "buyer cancelled order after 200s real logout")
	local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	ok(type(id2) == "string", "immediate order to MAGE2 succeeds after real logout without position (got " .. tostring(why) .. ")")
	T.clean(w)
end)

-- how many entries the tables held by the Order module's functions have (one level of tables, any depth of functions)
local function heldEntries(fns)
	local count, seen = 0, {}
	local function walk(f)
		if seen[f] then return end
		seen[f] = true
		local i = 1
		while true do
			local name, v = debug.getupvalue(f, i)
			if not name then break end
			if type(v) == "function" then walk(v)
			elseif type(v) == "table" and not seen[v] then
				seen[v] = true
				for _ in pairs(v) do count = count + 1 end
			end
			i = i + 1
		end
	end
	for _, f in ipairs(fns) do walk(f) end
	return count
end

test("eats silent cancel: nothing is kept for the Mages a buyer hears (300 Mages, an hour later)", function()
	local w, m1, m2, b = setupTwoMages()
	local Net, Ord = b.W.Mod("Eats.Net"), b.W.Mod("Eats.Order")
	local fac = b.W.Faction()
	local bt = m1.W.Eats.EncodeBeacon({ on = true, faction = fac ~= "" and fac or "H", water = 5, food = 5, fee = 100, map = 1454, rank = 1 })
	ok(type(bt) == "string", "a beacon")
	local kind, _, f = m1.W.Decode(bt or "")
	eq(kind, "E", "kind E")
	ok(b.W.Eats.DecodeBeacon(f or {}) ~= nil, "the buyer can read it")
	local roots = { Ord.heardA, Ord.heardO, Ord.heardX, Ord.mageWentSilent, b.W.Eats.CancelOrder, b.W.Eats.PlaceOrder }
	local before = heldEntries(roots)
	for i = 1, 300 do
		local name = "Mage" .. i .. "-Realm"
		Net.heardE("addr" .. i, name, b.W.Key(name), f, "CHANNEL")
	end
	w:advance(3600)
	local after = heldEntries(roots)
	ok(after - before <= 5, "300 Mages heard, an hour later: " .. (after - before) .. " entries left (0 wanted)")
	T.clean(w)
end)

test("eats silent cancel: only the order's own Mage counts, and the time goes with the order", function()
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(1)
	quietBuyer(b)
	w:logout(m1)
	w:advance(5)
	-- the other Mage keeps sending beacons: that does not make the missing Mage look present
	w:advance(200)
	ok(Eb.CancelOrder(id), "buyer cancelled")
	local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	ok(type(id2) == "string", "no wait: the Mage is gone, the other Mage's beacons do not count (got " .. tostring(why) .. ")")
	T.clean(w)
end)

-- a Mage who accepted, sends positions until the limit (the 40th says "last"), then logs out; the buyer cancels after
-- `gone` seconds without any message
local function capThenLogout(gone, mageNoPos)
	local w, m1, m2, b = setupTwoMages()
	local Eb = b.W.Eats
	local n = 0
	-- stub: W.MyPosition returns the map id, x, y of the player; the fake game has no walking player, so a new spot is made up at every call
	m1.W.MyPosition = function() n = n + 1 return 1454, 0.2 + (n % 500) / 1000, 0.3 + (n % 300) / 1000 end
	local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
	ok(type(id) == "string", "order placed")
	w:advance(1)
	ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
	w:advance(900)
	local tr = Eb.TrackOf and Eb.TrackOf(id)
	ok(type(tr) == "table" and tr.peer and tr.peer.cap == true, "the Mage's last allowed position (cap) arrived")
	local restore = quietBuyer(b)
	w:logout(m1)
	w:advance(gone)
	return w, b, id, Eb, restore
end

test("eats silent cancel: after the Mage's 40th position a real logout for 200s waives the wait", function()
	local w, b, id, Eb, restore = capThenLogout(200)
	restore() -- (the pin's view is read against the buyer's own spot)
	local pv = Eb.PinView(id)
	eq(pv.state, "faded", "the pin stays faded after the cap (as before)")
	ok(Eb.CancelOrder(id), "buyer cancelled")
	local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	ok(type(id2) == "string", "no wait after a logout past the last position (got " .. tostring(why) .. ")")
	T.clean(w)
end)

test("eats silent cancel: after the Mage's 40th position a logout for 20s keeps the wait", function()
	local w, b, id, Eb = capThenLogout(20)
	ok(Eb.CancelOrder(id), "buyer cancelled")
	local no, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
	eq(no, nil, "20 s of silence is not silent")
	eq(why, "wait", "why is wait")
	T.clean(w)
end)

-- nothing else changes: the same edges as before, with and without a position, either side of the window
for _, nopos in ipairs({ false, true }) do
	for _, case in ipairs({ { 120, true }, { 200, false } }) do
		test("eats silent cancel: logout " .. case[1] .. "s ago" .. (nopos and ", no position" or "") .. (case[2] and ": wait stays" or ": no wait"), function()
			local w, m1, m2, b = setupTwoMages()
			local Eb = b.W.Eats
			-- stub: W.MyPosition returns the map id, x, y of the player; in an instance or on a boat it gives no x, y, which the fake game cannot do
			if nopos then m1.W.MyPosition = function() return 1454, nil, nil end end
			local id = Eb.PlaceOrder(b.W.Key(MAGE1), ROWS)
			ok(type(id) == "string", "order placed")
			w:advance(1)
			ok(m1.W.Eats.AcceptOrder(id), "MAGE1 accepted")
			w:advance(30)
			quietBuyer(b)
			w:logout(m1)
			w:advance(case[1])
			ok(Eb.CancelOrder(id), "buyer cancelled")
			local id2, why = Eb.PlaceOrder(b.W.Key(MAGE2), ROWS)
			if case[2] then
				eq(id2, nil, "wait stays")
				eq(why, "wait", "why is wait")
			else
				ok(type(id2) == "string", "no wait (got " .. tostring(why) .. ")")
			end
			T.clean(w)
		end)
	end
end

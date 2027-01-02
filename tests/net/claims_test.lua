-- What a driver of another release says of themselves beside their offer takes nobody off a rider's lists and stops no ride. Releases 2.6.3 to
-- 4.2.0 may claim a gold mark (fields 25 and 34 of a D) and send a proof of it (a VG): such a driver is offered wherever they would be without
-- it, also under a name that can be read in more than one way, and a ride with them goes on. Whole releases beside this one, both ways.
-- Real network code on both sides (light clients). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local Old = dofile(T.dir .. "/lib/oldwuber.lua")(T.H)
local S = dofile(T.dir .. "/lib/strangers.lua")

local GOLD, RIDER = "Gold Lock", "Bea Looker"
local OLDER = "3.0.3"

local function client(w, name, o)
	o = o or {}
	o.light = true
	local c = Swarm.addClient(w, name, o)
	S.knows(c.W)
	return c
end
local function listed(r, key)
	for _, d in ipairs(r.W.DriversSorted()) do if d.key == key then return true end end
	return false
end
-- r hears that driver; claim: nil, "mark" (the mark alone) or "proof" (and that they hold a proof, which follows)
local function hear(w, r, name, claim, o)
	o = o or {}
	S.hear(w, r, name, { ver = OLDER, price = o.price or 10000, chat = o.chat, flag = claim and "1" or "", held = claim == "proof" and "1" or "" })
	if claim == "proof" then
		w:inject(name, r.W.Encode("VG", "2", "12345", S.PROOF:sub(1, 60), S.PROOF:sub(61, 120), S.PROOF:sub(121)), "WHISPER", r)
		w:advance(0.5)
	end
end

test("claims: a driver whose name can be read in more than one way is listed, whatever mark they claim", function()
	local w = T.newWorld()
	local r = client(w, RIDER)
	T.settle(w)
	Swarm.setWindow(r, true)
	w:advance(5)
	local W = r.W
	for _, name in ipairs({
		-- a hyphen after the space, without and with a realm: perhaps another person's surname
		"Ana Smith-Jones", "Ana Smith-Jones-Realm5", "Ana Smith-Jones-CAMWOW EU4 Realm 7", "Ana-Smith-Jones", "Ana-Smith-Jones-Realm5",
		-- a realm nobody told us of
		"Ana Smith-Faerlina", "Ana Smith-Azjol-Nerub", "Ana-Smith-Faerlina", "Dan-Faerlina", "Jean-Luc-Picard-Faerlina",
		-- the "-" for the space
		"Ana-Smith", "Ana-Smith-Realm5", "Jean-Luc Picard",
		-- letters whose small form is not the same everywhere
		"Élodie Müller", "Élodie Müller-Realm5", "Åsa Öberg", "Анна Лифт", "Zoë-Maël D’Arc",
		-- one spelling
		"Cy Plain", "Cy Plainer-CAMWOWEU4Realm7PvE", "Cy Plainest-CAMWOW EU4 Realm 7",
	}) do
		local key = W.Key(name)
		for _, claim in ipairs({ "none", "mark", "proof" }) do
			W.drivers[key] = nil
			hear(w, r, name, claim ~= "none" and claim or nil)
			w:advance(1)
			eq(W.IsHidden(key), false, name .. ", " .. claim)
			ok(listed(r, key), name .. ", " .. claim .. ": listed (" .. tostring(W.HeardDriver(key) and "aside or another ruleset" or "no row") .. ")")
			eq(W.drivers[key].price, 10000, name .. ", " .. claim .. ": at their fare")
		end
		W.drivers[key] = nil
	end
	-- a sender the game spells with a hyphen for the space is the same one: one row, at the last fare they said
	hear(w, r, "Tia Brook", "proof", { price = 11000 })
	hear(w, r, "Tia-Brook", "mark", { price = 12000 })
	eq(W.Key("Tia-Brook"), W.Key("Tia Brook"), "one key")
	eq(W.drivers[W.Key("Tia Brook")].price, 12000, "their word counts")
	T.clean(w)
end)

test("claims: list, map, suggestions, favourites, places, adverts and the big button's booking offer a driver who claims a mark; only the player's own block takes them out", function()
	local w = T.newWorld()
	local r = T.rider(w, RIDER)
	T.settle(w)
	local W = r.W
	S.knows(W)
	W.UI.Toggle(true)
	local key = W.Key(GOLD)
	hear(w, r, GOLD)
	hear(w, r, "Dear Lock", nil, { price = 19000 })
	W.ToggleFav(key)
	W.UI.Show("home")
	w:advance(2.5)
	local function pins()
		w:openMap(r, 1413)
		w:advance(1)
		local n = 0
		for _, f in ipairs(r.frames) do
			if T.S[f].parent == r.mapCanvas and rawget(f, "key") == key and T.H.visible(f) then n = n + 1 end
		end
		r.env.WorldMapFrame:Hide()
		w:advance(0.5)
		return n
	end
	local function offers()
		local out = {}
		local function has(name, list)
			for _, d in ipairs(list or {}) do if d.key == key then out[#out + 1] = name end end
		end
		has("sorted", W.DriversSorted())
		for _, o in ipairs({ "price", "ready", "best" }) do has(o, W.DriverList.Sorted(o)) end
		has("OpenFor", W.DriverList.OpenFor("Ratchet"))
		has("UI.Drivers", W.UI.Drivers())
		has("booking", W.Booking.Plan("Ratchet").drivers)
		if W.UI.Driver(key) then out[#out + 1] = "card" end
		for _, e in ipairs(W.DriverList.PlaceSummary() or {}) do if e.place == "Ratchet" and e.open > 1 then out[#out + 1] = "place count" end end
		for _, d in ipairs(r.env.WuberAPI.Drivers() or {}) do if W.Key(d.name) == key then out[#out + 1] = "api" end end
		w:advance(1)
		local card = W.UI.state.cards[key]
		if card and card:IsVisible() then out[#out + 1] = "on the screen" end
		local _, line = W.BookChatFilter(nil, "CHAT_MSG_SAY", "[Wuber] summons to Ratchet", GOLD)
		if tostring(line):find("wuber:book", 1, true) then out[#out + 1] = "chat link" end
		return table.concat(out, ",")
	end
	local before = offers()
	for _, name in ipairs({ "sorted", "price", "ready", "best", "OpenFor", "UI.Drivers", "booking", "card", "place count", "on the screen", "chat link" }) do
		ok(before:find(name, 1, true), "offered before: " .. name .. " in " .. before)
	end
	eq(pins(), 1, "a pin before")
	for _, claim in ipairs({ "mark", "proof" }) do
		hear(w, r, GOLD, claim)
		w:advance(3)
		eq(W.IsHidden(key), false)
		eq(offers(), before, claim .. ": offered wherever they were")
		eq(pins(), 1, claim .. ": the pin stays")
	end
	-- only the player's own choice leaves them out
	eq(W.ShowAllDrivers(), 0)
	W.HideDriver(key, true)
	w:advance(3)
	eq(offers(), "", "blocked by the player")
	eq(W.ShowAllDrivers(), 1)
	w:advance(3)
	eq(offers(), before, "and back")
	ok(W.HeardDriver(key), "known as a driver")
	eq(W.HiddenByMe(key), false)
	T.clean(w)
end)

-- One whole ride; at step "at" the driver starts to claim a mark and sends a proof (nil: never). Returns what the rider saw and sent, whether the
-- driver was ever hidden during it, and whether they are listed after it.
local STEPS = { "requesting", "accepted", "invited", "ingroup", "summoning", "portal", "arrived", "paid", "rated" }
local function ride(at)
	local w = T.newWorld()
	local d, r = client(w, GOLD, { driver = true }), client(w, RIDER)
	T.settle(w)
	ok(d.W.SetDriving(true) ~= false, "online")
	Swarm.setWindow(r, true)
	w:advance(5)
	local W, key, log, hidden, claims = r.W, r.W.Key(GOLD), {}, false, nil
	ok(listed(r, key), "setup: listed")
	local function step(name, fn)
		fn()
		w:advance(3)
		if name == at then claims = "proof" end
		d.W.SendBeacon()
		hear(w, r, GOLD, claims, { chat = "WHISPER" })
		w:advance(claims and 2.5 or 3)
		if W.IsHidden(key) then hidden = true end
		local rd = W.ride
		log[#log + 1] = name .. "=" .. tostring(rd and rd.state) .. "/" .. tostring(rd and rd.price) .. "/" .. tostring(rd and rd.paid == true)
			.. "/" .. tostring(rd and rd.stars) .. "/" .. tostring(W.drivers[key] ~= nil)
	end
	step("requesting", function() ok(W.RequestRide(key), "asked") end)
	local buyer = d.W.incoming[1]
	ok(buyer, "the driver has the request")
	step("accepted", function() ok(d.W.AcceptRequest(buyer.id, 5)) end)
	step("invited", function() d.W.SendStage(buyer.id, "invited") end)
	step("ingroup", function() d.env.C_PartyInfo.InviteUnit(RIDER) end)
	for _, stage in ipairs({ "summoning", "portal", "arrived", "paid" }) do
		step(stage, function()
			if stage == "arrived" then w:summon(d, RIDER) w:advance(1) end -- (4.2.1: the driver summons first)
			d.W.SendStage(buyer.id, stage)
		end)
	end
	step("rated", function() W.Rate(5) end)
	for _, m in ipairs(w:messages(nil, RIDER, "WHISPER")) do
		local kind = m.text:match("^([^~]*)")
		if m.target == GOLD and ("QKFD"):find(kind, 1, true) == nil then log[#log + 1] = kind end
	end
	W.ClearRide()
	w:advance(3)
	local after = listed(r, key)
	T.clean(w)
	return table.concat(log, " "), hidden, after
end

test("claims: a ride under way goes on as if nothing had been said, at every stage, and the driver is listed after it", function()
	local plain, _, still = ride(nil)
	eq(still, true, "a driver who claims nothing is listed after the ride")
	ok(plain:find("requesting=requesting", 1, true) and plain:find("ingroup=ingroup", 1, true) and plain:find("summoning=summoning", 1, true)
		and plain:find("rated=done", 1, true) and plain:find("/5/", 1, true), "the ride went through its stages: " .. plain)
	for _, at in ipairs(STEPS) do
		local log, hidden, after = ride(at)
		eq(log, plain, "the same ride with a claim from " .. at .. " on")
		eq(hidden, false, at .. ": never left out")
		eq(after, true, at .. ": listed after the ride as well")
	end
end)

test("claims: a driver of this version with an older rider, an older driver who claims a mark with a rider of this version: each lists and books the other", function()
	local RL = dofile(T.dir .. "/lib/real_load.lua")(T.H, Swarm)
	local played = 0
	for _, tag in ipairs({ OLDER, "2.9.33", "v2.9.5", "v2.8.2" }) do
		local dir, why
		if tag:sub(1, 1) == "v" then dir, why = RL.release(T.dir .. "/..", tag) else dir = Old.get(tag).dir end
		if not dir then
			print("SKIP claims, the released " .. tag .. ": " .. tostring(why))
		else
			played = played + 1
			-- the driver of this version, the older rider
			local w = T.newWorld()
			local d = client(w, GOLD, { driver = true })
			local r = Swarm.addClient(w, RIDER, { light = true, addonDirs = { Wuber = dir } })
			S.knows(r.W)
			T.settle(w)
			d.W.SetDriving(true)
			Swarm.setWindow(r, true)
			w:advance(400)
			local key = r.W.Key(GOLD)
			eq(listed(r, key), true, tag .. ": the older rider lists the new driver")
			eq(r.W.IsVig(key), false, tag .. ": with no mark")
			eq(r.W.drivers[key].price, d.W.Char().price or d.W.MIN_PRICE)
			ok(r.W.RequestRide(key))
			w:advance(5)
			eq(#d.W.incoming, 1, tag .. ": and books them")
			T.clean(w)
			-- the older driver with their mark, the rider of this version
			w = T.newWorld()
			local od = Swarm.addClient(w, GOLD, { light = true, driver = true, addonDirs = { Wuber = dir }, saved = { Wuber = { vig = true, vigSeen = true } } })
			local nr = client(w, RIDER)
			T.settle(w)
			S.knows(od.W)
			S.claim(od.W)
			eq(od.W.VigFlag(), "1", tag .. ": claims it as it always did")
			od.W.Char().price = 20000
			od.W.SetDriving(true)
			Swarm.setWindow(nr, true)
			w:advance(400)
			key = nr.W.Key(GOLD)
			eq(listed(nr, key), true, tag .. ": the new rider lists the older driver")
			ok(nr.W.RequestRide(key))
			w:advance(5)
			eq(#od.W.incoming, 1, tag .. ": and books them")
			T.clean(w)
		end
	end
	ok(played >= 2, "the packed releases were played: " .. played)
end)

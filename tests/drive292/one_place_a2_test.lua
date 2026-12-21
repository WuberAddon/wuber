-- A2 (Wuber 2.9.2): Crew stations require an online, alive, recently heard summoner (with loading-screen grace).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { Wuber = { chars = { [key(me)] = { wizard = true, captain = (me == captain) and "" or captain,
		runner = (me == captain), crew = crew } } } }
end

local function stationNamed(DR, place)
	for _, st in ipairs(DR.Stations()) do
		if st.place == place then return st end
	end
	return nil
end

local function twoStationCrew(beaSpot)
	local w = T.newWorld()
	local names = { ANA, BEA }
	local ana = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10, saved = crewSaved(ANA, names, ANA) })
	local bea = w:addClient(BEA, { spot = beaSpot or "Undercity", class = "WARLOCK", shards = 10, saved = crewSaved(BEA, names, ANA) })
	w:group(names)
	w:advance(10)
	local DR = ana.W.Drive
	ok(DR.SetOpen(true), "Ana open")
	w:advance(5)
	return w, ana, bea, DR
end

test("one_place_a2: crew member logging off closes station within 45s across all surfaces and reopens on return", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	w:addBot(DAN, { spot = "Ratchet" })
	local beaKey = key(BEA)

	-- Initially both stations are open
	eq(DR.MultiStation(), true, "control: two stations open")
	eq(DR.StationList(), "Orgrimmar, Undercity", "control: StationList names both")
	eq(DR.PlacesText(), "Orgrimmar and Undercity", "control: advert places names both")
	ok(DR.ReplyPlace("wtb summon to undercity") ~= nil, "control: auto-reply matches Undercity")
	local stInit = stationNamed(DR, "Undercity")
	ok(stInit and stInit.open == true and not stInit.away, "control: Undercity station open")

	-- Simulate Bea logging off (offline in group roster)
	local origOnline = ana.env.UnitIsConnected
	local beaOnline = false
	ana.env.UnitIsConnected = function(u)
		if u == DR.units[beaKey] then return beaOnline end
		return origOnline(u)
	end

	-- Advance in steps up to 45 s (so DR.Stations() is polled like DR.Tick() does)
	local closedAt
	for t = 1, 45 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		if st and not st.open then
			closedAt = t
			break
		end
	end
	ok(closedAt ~= nil and closedAt <= 45, "Undercity station must close within 45s of Bea logging off (got " .. tostring(closedAt) .. ")")
	local stClosed = stationNamed(DR, "Undercity")
	eq(stClosed and stClosed.open, false, "Undercity open == false")
	eq(stClosed and stClosed.away, true, "Undercity away == true")
	eq(DR.MultiStation(), false, "MultiStation false when only Ana is active")
	eq(DR.StationList(), "Orgrimmar", "StationList stops naming Undercity")
	eq(DR.PlacesText(), "Orgrimmar", "advert places stops naming Undercity")
	eq(DR.ReplyPlace("wtb summon to undercity"), nil, "auto-reply stops matching Undercity")
	ok(DR.StationsWire():find("Undercity:0", 1, true) == nil, "StationsWire must not mark away station as runner-switched-off: " .. DR.StationsWire())

	-- Ride request for Undercity is declined as closed
	local price = DR.Price and DR.Price() or 100000
	local declReason, accepted = nil, false
	local origDecl, origAcc = ana.W.DeclineRequest, ana.W.AcceptRequest
	ana.W.DeclineRequest = function(id, reason, buyer)
		declReason = tostring(id) .. ":" .. tostring(reason) .. ":" .. tostring(buyer)
		return origDecl(id, reason, buyer)
	end
	ana.W.AcceptRequest = function(...)
		accepted = true
		return origAcc(...)
	end
	ana.W.engine.onRequest({ id = "a2log1", buyer = DAN, dest = "Undercity", price = price })
	ana.W.DeclineRequest, ana.W.AcceptRequest = origDecl, origAcc
	w:advance(1)
	eq(declReason, "a2log1:closed:" .. DAN, "request for away Undercity declined closed")
	eq(accepted, false, "request for away Undercity not accepted")

	-- Bea comes back online -> station reopens automatically
	beaOnline = true
	w:advance(1)
	local stBack = stationNamed(DR, "Undercity")
	ok(stBack and stBack.open == true and not stBack.away, "Undercity reopens automatically when Bea returns online")
	eq(DR.MultiStation(), true, "MultiStation true again")
	eq(DR.StationList(), "Orgrimmar, Undercity", "StationList names both again")
	eq(DR.PlacesText(), "Orgrimmar and Undercity", "advert places names both again")
	ok(DR.ReplyPlace("wtb summon to undercity") ~= nil, "auto-reply matches Undercity again")

	ana.env.UnitIsConnected = origOnline
	T.clean(w)
end)

test("one_place_a2: short loading-screen offline blip (10s) does not close station", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	local beaKey = key(BEA)
	local origOnline = ana.env.UnitIsConnected
	local beaOnline = false
	ana.env.UnitIsConnected = function(u)
		if u == DR.units[beaKey] then return beaOnline end
		return origOnline(u)
	end

	-- 10 s offline blip: station must stay open throughout
	for t = 1, 10 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		ok(st and st.open == true and not st.away, "Undercity stays open during 10s offline blip at t=" .. t)
	end

	-- Back online: grace clears so a subsequent 10 s blip also stays open
	beaOnline = true
	w:advance(2)
	beaOnline = false
	for t = 1, 10 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		ok(st and st.open == true and not st.away, "Undercity stays open during second 10s blip after recovery at t=" .. t)
	end

	-- Now stay offline past grace -> must close within 45 s
	local closed = false
	for _ = 1, 35 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		if st and not st.open and st.away then closed = true break end
	end
	ok(closed, "Undercity closes after sustained offline past grace")

	ana.env.UnitIsConnected = origOnline
	T.clean(w)
end)

test("one_place_a2: crew member dying closes station within 45s and revives automatically", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	local beaKey = key(BEA)
	local origDead = ana.env.UnitIsDeadOrGhost
	local beaDead = true
	ana.env.UnitIsDeadOrGhost = function(u)
		if u == DR.units[beaKey] then return beaDead end
		return origDead and origDead(u) or false
	end

	-- Short dead blip stays open (grace)
	w:advance(5)
	local stBlip = stationNamed(DR, "Undercity")
	ok(stBlip and stBlip.open == true, "Undercity stays open briefly at t=5s")

	-- Sustained dead closes within 45 s
	local closedAt
	for t = 6, 45 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		if st and not st.open then
			closedAt = t
			break
		end
	end
	ok(closedAt ~= nil and closedAt <= 45, "Undercity closes within 45s of Bea dying (got " .. tostring(closedAt) .. ")")
	local stDead = stationNamed(DR, "Undercity")
	eq(stDead and stDead.away, true, "Undercity marked away when dead")
	eq(DR.MultiStation(), false, "MultiStation false when Bea is dead")
	eq(DR.StationList(), "Orgrimmar", "StationList excludes dead Bea's station")
	eq(DR.PlacesText(), "Orgrimmar", "advert excludes dead Bea's station")

	-- Resurrect -> reopens immediately
	beaDead = false
	w:advance(1)
	local stAlive = stationNamed(DR, "Undercity")
	ok(stAlive and stAlive.open == true and not stAlive.away, "Undercity reopens when Bea comes back alive")
	eq(DR.MultiStation(), true, "MultiStation true again when Bea revives")

	ana.env.UnitIsDeadOrGhost = origDead
	T.clean(w)
end)

test("one_place_a2: crew member going silent (>45s no HI) closes station and reopens when heard", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	local beaKey = key(BEA)
	local now = ana.env.GetTime()
	ok(DR.peers[beaKey], "control: Bea peer exists")

	-- Freeze Bea's HI sending (drain any already-queued HI first), then age peer.at to 40s ago
	local origSend = bea.W.Drive.Send
	bea.W.Drive.Send = function(tag, ...)
		if tag == "HI" then return end
		return origSend(tag, ...)
	end
	w:advance(1)
	DR.peers[beaKey].at = ana.env.GetTime() - 40
	w:advance(1)
	local st41 = stationNamed(DR, "Undercity")
	ok(st41 and st41.open == true and not st41.away, "still open at 41s silent")

	-- Advance 6 s -> 47 s silent (> 45 s): must close
	w:advance(6)
	local st47 = stationNamed(DR, "Undercity")
	ok(st47 and st47.open == false and st47.away == true,
		"closes after 45s silent (now=" .. tostring(ana.env.GetTime()) .. ", peer.at=" .. tostring(DR.peers[beaKey] and DR.peers[beaKey].at)
		.. ", open=" .. tostring(st47 and st47.open) .. ", away=" .. tostring(st47 and st47.away) .. ")")
	eq(DR.MultiStation(), false, "MultiStation false when Bea is silent")
	eq(DR.StationList(), "Orgrimmar", "StationList drops silent station")
	eq(DR.PlacesText(), "Orgrimmar", "advert drops silent station")
	eq(DR.ReplyPlace("wtb summon to undercity"), nil, "auto-reply drops silent station")

	-- Bea sends HI again -> reopens immediately
	bea.W.Drive.Send = origSend
	bea.W.Drive.Hello()
	w:advance(1)
	local stHeard = stationNamed(DR, "Undercity")
	ok(stHeard and stHeard.open == true and not stHeard.away, "reopens when Bea sends HI again")
	eq(DR.MultiStation(), true, "MultiStation true again when Bea heard")
	T.clean(w)
end)

test("one_place_a2: short missing-place blip (10s) does not close station", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	local beaKey = key(BEA)
	local origPlaceOf = DR.PlaceOf
	local hideBea = true
	DR.PlaceOf = function(who)
		if hideBea and who == beaKey then return nil end
		return origPlaceOf(who)
	end

	-- 10 s missing-place blip: Undercity stays open
	for t = 1, 10 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		ok(st and st.open == true and not st.away, "Undercity stays open during 10s missing-place blip at t=" .. t)
	end

	-- Sustained missing place past grace -> closes
	local closed = false
	for _ = 1, 35 do
		w:advance(1)
		local st = stationNamed(DR, "Undercity")
		if st and not st.open and st.away then closed = true break end
	end
	ok(closed, "Undercity closes after sustained missing-place past grace")

	-- Place returns -> reopens immediately
	hideBea = false
	w:advance(1)
	local stBack = stationNamed(DR, "Undercity")
	ok(stBack and stBack.open == true and not stBack.away, "Undercity reopens when place returns")

	DR.PlaceOf = origPlaceOf
	T.clean(w)
end)

test("one_place_a2: two Warlocks at one place stay open when one logs off; raid mode unchanged", function()
	local w = T.newWorld()
	local names = { ANA, BEA, CAL }
	local ana = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10, saved = crewSaved(ANA, names, ANA) })
	w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = crewSaved(BEA, names, ANA) })
	w:addClient(CAL, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = crewSaved(CAL, names, ANA) })
	w:group(names)
	w:advance(10)
	local DR = ana.W.Drive
	ok(DR.SetOpen(true), "Ana open")
	w:advance(5)
	eq(DR.MultiStation(), true, "control: Orgrimmar and Undercity open")
	local st0 = stationNamed(DR, "Undercity")
	eq(st0 and #st0.summoners, 2, "control: two summoners at Undercity")

	-- Bea logs off, Cal stays online/alive/heard at Undercity
	local origOnline = ana.env.UnitIsConnected
	local beaKey = key(BEA)
	ana.env.UnitIsConnected = function(u)
		if u == DR.units[beaKey] then return false end
		return origOnline(u)
	end
	for _ = 1, 45 do w:advance(1) local _ = DR.Stations() end
	local stAfter = stationNamed(DR, "Undercity")
	ok(stAfter and stAfter.open == true and not stAfter.away, "Undercity stays open while Cal is still active")
	eq(DR.MultiStation(), true, "MultiStation remains true")

	-- Raid mode unchanged: MultiStation returns false
	local origMode = DR.Mode
	DR.Mode = function() return "raid" end
	eq(DR.MultiStation(), false, "raid mode keeps MultiStation false")
	DR.Mode = origMode

	ana.env.UnitIsConnected = origOnline
	T.clean(w)
end)

test("one_place_a2: booked rider at an away station is not silently dropped", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	w:addBot(DAN, { spot = "Ratchet" })
	w:botWhisper(DAN, ana, "summon to undercity pls")
	w:advance(6)
	local c = DR.customers[key(DAN)]
	ok(c and c.state == "joined" and c.station == "Undercity", "control: Dan booked to Undercity")

	local origOnline = ana.env.UnitIsConnected
	local beaKey = key(BEA)
	ana.env.UnitIsConnected = function(u)
		if u == DR.units[beaKey] then return false end
		return origOnline(u)
	end
	for _ = 1, 45 do w:advance(1) local _ = DR.Stations() end
	local st = stationNamed(DR, "Undercity")
	ok(st and not st.open and st.away, "Undercity is away")
	ok(DR.customers[key(DAN)] ~= nil and DR.customers[key(DAN)].state == "joined", "booked rider Dan is not silently dropped")

	-- Also verify a booked rider whose only place field is c.station (c.forPlace == nil) stays kept even though MultiStation is now false
	DR.customers[key(DAN)].forPlace = nil
	DR.PlaceSweep(true)
	ok(DR.customers[key(DAN)] ~= nil, "booked rider with only c.station is not dropped when MultiStation flips false")

	ana.env.UnitIsConnected = origOnline
	T.clean(w)
end)

test("one_place_a2: crew Warlock without Wuber (app = false) relies on online and alive, not HI", function()
	local w = T.newWorld()
	local ana = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK", shards = 10, saved = {
		Wuber = { chars = { [key(ANA)] = { wizard = true, captain = "", runner = true,
			crew = { { name = BEA, role = "lock", app = false } } } } },
	} })
	w:addBot(BEA, { spot = "Undercity", class = "WARLOCK" })
	w:group({ ANA, BEA })
	w:advance(10)
	local DR = ana.W.Drive
	ok(DR.SetOpen(true), "Ana open")
	w:advance(60)
	local uc = stationNamed(DR, "Undercity")
	ok(uc and uc.open == true, "app=false Warlock stays open after 60s with no HI")
	eq(DR.MultiStation(), true, "MultiStation true for online app=false Warlock")

	local origOnline = ana.env.UnitIsConnected
	local beaOnline = false
	ana.env.UnitIsConnected = function(u)
		if u == DR.units[key(BEA)] then return beaOnline end
		return origOnline(u)
	end
	for _ = 1, 10 do w:advance(1) local _ = DR.Stations() end
	uc = stationNamed(DR, "Undercity")
	ok(uc and uc.open == true, "app=false Warlock stays open during 10s offline blip")

	for _ = 1, 35 do w:advance(1) local _ = DR.Stations() end
	uc = stationNamed(DR, "Undercity")
	ok(uc and uc.open == false and uc.away == true, "app=false Warlock closes past grace")

	beaOnline = true
	w:advance(2)
	uc = stationNamed(DR, "Undercity")
	ok(uc and uc.open == true and not uc.away, "app=false station reopens when back online")
	ana.env.UnitIsConnected = origOnline
	T.clean(w)
end)

test("one_place_a2: Crew card shows away separately from manual off and keeps toggle on while away", function()
	local w, ana, bea, DR = twoStationCrew("Undercity")
	local origSend = bea.W.Drive.Send
	bea.W.Drive.Send = function(tag, ...)
		if tag == "HI" then return end
		return origSend(tag, ...)
	end
	w:advance(1)
	DR.peers[key(BEA)].at = ana.env.GetTime() - 46
	w:advance(1)

	local uc = stationNamed(DR, "Undercity")
	ok(uc and uc.open == false and uc.away == true, "Undercity is away")
	ok(DR.StationsWire():find("Undercity:1", 1, true) ~= nil, "StationsWire keeps Undercity:1 when away: " .. DR.StationsWire())

	ana.W.UI.ShowDrive("crew")
	local card = ana.W.UI.drive and ana.W.UI.drive.screens and ana.W.UI.drive.screens.crew and ana.W.UI.drive.screens.crew.stCard
	ok(card ~= nil, "Crew card built")
	local row
	for _, r in ipairs(card.rows and card.rows.list or {}) do
		if r.placeName == "Undercity" then row = r break end
	end
	ok(row ~= nil, "Undercity row exists on Crew card")
	ok(row and row.who and row.who:GetText():find(" · away", 1, true) ~= nil, "Crew card shows away: " .. tostring(row and row.who and row.who:GetText()))
	eq(row and row.who and row.who:GetText():find(" · off", 1, true), nil, "Crew card does not show off when away")

	-- Reconnect, then manually switch off: StationsWire sends :0 and Crew card shows · off
	bea.W.Drive.Send = origSend
	bea.W.Drive.Hello()
	w:advance(1)
	ok(DR.SetStation("Undercity", false), "manually switch Undercity off")
	w:advance(1)
	uc = stationNamed(DR, "Undercity")
	ok(uc and uc.open == false and not uc.away, "manually closed station is off, not away")
	ok(DR.StationsWire():find("Undercity:0", 1, true) ~= nil, "StationsWire sends Undercity:0 when manually off")
	ana.W.UI.ShowDrive("crew")
	for _, r in ipairs(card.rows and card.rows.list or {}) do
		if r.placeName == "Undercity" then row = r break end
	end
	ok(row and row.who and row.who:GetText():find(" · off", 1, true) ~= nil, "Crew card shows off when manually closed")
	T.clean(w)
end)

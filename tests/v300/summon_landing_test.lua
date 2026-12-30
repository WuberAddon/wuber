-- Where a summoned rider lands: beside whoever summoned them. The ticked Warlock may stand in another town, or go to one while the
-- summon is still up; the captain may be on a flight. Every landing is counted once, and none before the rider is there.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local G = dofile(T.dir .. "/lib/place_grid.lua")(T)

local CAP, LOCK, OTHER, ONE, TWO = P.SECOND, P.DRIVER, P.THIRD, P.CLICK1, P.CLICK2
local CREW = "Ratchet"

-- o: spot (the captain's), class (theirs), lock (the ticked Warlock's town), plain (that Warlock has no Wuber), other (a Warlock beside
-- the captain who is not ticked), clicks (where the two clickers stand)
local function crew(w, o)
	local app = not o.plain
	local list = { { name = LOCK, role = "lock", app = app }, { name = ONE, role = "helper", app = false }, { name = TWO, role = "helper", app = false } }
	if o.other then list[3] = { name = OTHER, role = "lock", app = false } end
	local cap = w:addClient(CAP, { spot = o.spot, class = o.class or "MAGE", shards = o.class == "WARLOCK" and 20 or 0, saved = { Wuber = { chars = {
		[P.key(CAP)] = { captain = "", crew = list, summoners = { P.key(LOCK) }, wizard = true, price = 10000 } } } } })
	if app then
		w:addClient(LOCK, { spot = o.lock or CREW, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [P.key(LOCK)] = {
			captain = CAP, crew = { { name = CAP, role = o.class == "WARLOCK" and "lock" or "helper", app = true }, list[2], list[3] }, wizard = true, price = 10000 } } } } })
	else
		w:addBot(LOCK, { spot = o.lock or CREW, class = "WARLOCK", shards = 20 })
	end
	w:addBot(ONE, { spot = o.clicks or CREW, class = "WARRIOR" })
	if o.other then w:addBot(OTHER, { spot = o.spot, class = "WARLOCK", shards = 20 })
	else w:addBot(TWO, { spot = o.clicks or CREW, class = "WARRIOR" }) end
	w:group({ CAP, LOCK, ONE, o.other and OTHER or TWO })
	return cap
end

local function book(w, cap, spot)
	local r = P.rider(w, P.RIDER, { spot = spot })
	T.settle(w)
	ok(cap.W.Drive.SetOpen(true) ~= false, "the captain could not open")
	w:advance(10)
	P.knows(w, r, CAP)
	P.request(w, r, CAP)
	P.reach(w, r, "ingroup")
	w:advance(3)
	eq(P.rowState(cap, P.RIDER), "joined", "the captain's list before the summon")
	return r
end

-- this Warlock casts by their own hand; the box comes up
local function box(w, r, who, a, b)
	w:botCast(who, P.RIDER)
	w:advance(1.5)
	P.portal(w, a, b)
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	w:advance(2)
end

local function failed(w)
	local n = 0
	for _, e in ipairs(X.sent(w, CAP, "WUBER", "S")) do if e.text:find("~failed", 1, true) then n = n + 1 end end
	return n
end

local function land(w, cap, r)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(8)
	local c = P.row(cap, P.RIDER)
	eq(c and c.state, "arrived", "the captain's list after the landing")
	eq(c.walked, nil, "summoned, not walked")
	eq(cap.W.Drive.Due(c), 10000, "the fare is due")
	w:advance(140) -- (longer than an unanswered summon is kept)
	eq(P.rowState(cap, P.RIDER), "arrived", "and it stays so")
	eq(failed(w), 0, "called failed")
end

for _, plain in ipairs({ false, true }) do
	local who = plain and " (that one has no Wuber)" or ""
	test("v300 summon landing: a Warlock captain summons by their own hand while only a Warlock in another town is ticked" .. who, function()
		local w = T.newWorld()
		local cap = crew(w, { spot = "Orgrimmar", class = "WARLOCK", clicks = "Orgrimmar", plain = plain })
		local r = book(w, cap, "Undercity")
		box(w, r, CAP, ONE, TWO)
		land(w, cap, r)
		T.clean(w)
	end)

	test("v300 summon landing: the ticked Warlock leaves the group, the captain summons with the button" .. who, function()
		local w = T.newWorld()
		local cap = crew(w, { spot = "Orgrimmar", class = "WARLOCK", clicks = "Orgrimmar", plain = plain })
		local r = book(w, cap, "Undercity")
		w:leave(LOCK)
		w:advance(30)
		P.cast(w, cap, P.RIDER)
		P.portal(w, ONE, TWO)
		P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
		w:advance(2)
		land(w, cap, r)
		T.clean(w)
	end)

	test("v300 summon landing: a Warlock beside the captain summons, only the one in another town is ticked" .. who, function()
		local w = T.newWorld()
		local cap = crew(w, { spot = "Undercity", other = true, clicks = "Undercity", plain = plain })
		local r = book(w, cap)
		box(w, r, OTHER, ONE, CAP)
		land(w, cap, r)
		T.clean(w)
	end)
end

for _, spot in ipairs({ CREW, "Thunder Bluff" }) do
	test("v300 summon landing: the Warlock goes to a third town while the summon is up, the captain in " .. spot, function()
		local w = T.newWorld()
		local cap = crew(w, { spot = spot })
		local r = book(w, cap)
		box(w, r, LOCK, ONE, TWO)
		w:move(LOCK, "Undercity")
		w:advance(20)
		eq(P.rowState(cap, P.RIDER), "waiting", "not landed yet")
		land(w, cap, r)
		T.clean(w)
	end)

	test("v300 summon landing: the Warlock goes to the rider's own town while the summon is up, the captain in " .. spot, function()
		local w = T.newWorld()
		local cap = crew(w, { spot = spot })
		local r = book(w, cap)
		box(w, r, LOCK, ONE, TWO)
		w:move(LOCK, "Orgrimmar")
		w:advance(20)
		eq(cap.W.Drive.Stations()[1].place, "Orgrimmar", "the captain's window knows where the Warlock is")
		eq(P.rowState(cap, P.RIDER), "waiting", "the rider has not moved")
		eq(P.state(r), "portal", "the rider's page")
		land(w, cap, r)
		T.clean(w)
	end)
end

-- a flight: the captain's window says so to the game's question, and the places below go by
for _, unseen in ipairs({ false, true }) do
	test("v300 summon landing: the captain flies past while a Warlock without Wuber summons" .. (unseen and " (their cast is not seen from up there)" or ""), function()
		local w = T.newWorld()
		local cap = crew(w, { spot = "Orgrimmar", plain = true })
		if unseen then
			local event = w.unitEvent
			w.unitEvent = function(self, caster, name, ...)
				if name:find("^UNIT_SPELLCAST") and caster.name == LOCK then return end
				return event(self, caster, name, ...)
			end
		end
		local r = book(w, cap)
		P.press(cap) -- (asks the Warlock)
		w:advance(1)
		cap.env.UnitOnTaxi = function(u) return u == "player" end
		local route, at = { "Durotar", "Barrens", "Crossroads", "Barrens", "Thunder Bluff" }, 0
		local function fly()
			at = at + 1
			if route[at] then w:move(CAP, route[at]) end
			w:advance(2)
		end
		fly()
		w:botCast(LOCK, P.RIDER)
		fly()
		P.portal(w, ONE, TWO)
		P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
		fly()
		ok(P.rowState(cap, P.RIDER) ~= "arrived", "landed before the rider took the summon")
		r.env.C_SummonInfo.ConfirmSummon()
		fly()
		fly()
		cap.env.UnitOnTaxi = function() return false end
		w:advance(8)
		local c = P.row(cap, P.RIDER)
		eq(c and c.state, "arrived", "the captain's list after the landing")
		eq(c.walked, nil, "summoned, not walked")
		eq(cap.W.Drive.Due(c), 10000, "the fare is due")
		w:advance(140)
		eq(P.rowState(cap, P.RIDER), "arrived", "and it stays so")
		eq(failed(w), 0, "called failed")
		T.clean(w)
	end)
end

test("v300 summon landing: a captain beside a Warlock without Wuber names the town they stand in, in every town", function()
	G.with(function()
		local w = T.newWorld()
		local cap = crew(w, { spot = CREW, plain = true })
		T.settle(w)
		ok(cap.W.Drive.SetOpen(true) ~= false, "the captain could not open")
		w:advance(5)
		local wrong, n, seen = {}, 0, nil
		for _, s in ipairs(G.spots(cap.W)) do
			if s.how == "in the town" then
				w:placePlayer(w:player(LOCK), s)
				G.stand(cap, s)
				n = n + 1
				local says = cap.W.Drive.Dest()
				if says ~= s.want then wrong[#wrong + 1] = s.want .. ": " .. says end
				if s.want == "Astranaar" then seen = cap.W.Drive.AdvertText() end
			end
		end
		ok(n > 40, "towns: " .. n)
		eq(table.concat(wrong, "; "), "", "another name")
		ok(seen and seen:find("summons to Astranaar", 1, true), "the advert in Astranaar: " .. tostring(seen))
	end)
end)

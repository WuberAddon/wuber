-- 4.2.1, Core.Log: the reason words that came with it, each reached the way it happens in play. (Which word is reached where: log_words.txt; the
-- older ones: log_reasons_test.lua.) Loaded by tests/run.lua with its helper table T. lua5.1 tests/run.lua --files=v3_shell/log_reasons_421_test
local T = ...
local test, eq = T.test, T.eq

local ANA, DAN, EVE, BOB = "Ana Smith", "Dan Miller", "Eve Moss", "Bob Fox"
local HOME, FAR, PRICE = "Undercity", "Orgrimmar", 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
-- the log of this window has a row "event reason"
local function has(c, pair)
	local all = {}
	for _, r in ipairs(c.W.Mod("Core.Log").rows()) do
		if r.ev .. " " .. r.why == pair then return eq(pair, pair) end
		all[#all + 1] = r.ev .. " " .. r.why
	end
	eq(table.concat(all, "; "), pair, "the log says")
end

-- Ana drives, and is open
local function driver(rider)
	local w = T.newWorld()
	local d = T.driver(w, ANA, { spot = HOME, shards = 20 })
	local r = rider and T.rider(w, DAN, { spot = FAR, money = 1000000 })
	T.settle(w)
	d.W.Drive.SetOpen(true)
	w:advance(20)
	return w, d, r
end
-- Eve books, as her own Wuber asks; returns the ride's id
local function books(w, d)
	local id = d.W.NewRideId()
	w:inject(EVE, d.W.Encode("R", id, HOME, PRICE, 0, 0, "3.0.0"), "WHISPER", d)
	return id
end

test("log reason: a rider who has booked and called off again and again asks once more, and is told to wait", function()
	local w, d = driver()
	w:addBot(EVE, { spot = FAR, acceptsInvites = false })
	for _ = 1, 10 do
		local id = books(w, d)
		w:advance(2)
		w:inject(EVE, d.W.Encode("C", id), "WHISPER", d)
		w:advance(20)
	end
	has(d, "ask.refused asked-again-and-again-and-never-joined")
	T.clean(w)
end)

test("log reason: a rider waits for an invite, and the page offers another driver", function()
	local w, d, r = driver(true)
	d.W.db.drive.opts.autoInvite = false
	r.W.RequestRide(key(ANA))
	w:advance(400)
	eq(r.W.ride.state, "accepted", "the driver said yes, and no invite came")
	has(r, "myride.wait another-driver-offered")
	T.clean(w)
end)

test("log reason: the driver's Wuber says \"landed\" before the rider has seen a summon: the ride goes on", function()
	local w, d, r = driver(true)
	d.W.db.drive.opts.autoInvite = false
	r.W.RequestRide(key(ANA))
	w:advance(10)
	w:inject(ANA, r.W.Encode("S", r.W.ride.id, "arrived"), "WHISPER", r)
	eq(r.W.ride.state, "accepted", "still waiting")
	has(r, "myride.no-landing said-but-no-summon-seen")
	T.clean(w)
end)

test("log reason: the party fills up while a rider's invite is open: they are in line again, and their ride goes on", function()
	local w, d = driver()
	local party = { ANA, "Ria One", "Rib Two", "Ric Three" }
	for i = 2, #party do w:addBot(party[i], { spot = HOME }) end
	w:addBot(EVE, { spot = FAR, acceptsInvites = false })
	w:addBot(BOB, { spot = HOME })
	w:group(party)
	w:advance(5)
	local id = books(w, d)
	w:advance(5)
	eq(d.W.Drive.Find(EVE).state, "invited", "the last seat is hers")
	w:join(d.player, w:player(BOB)) -- (a friend, by hand)
	w:advance(95)
	eq(d.W.Drive.Find(EVE).state, "queued", "in line again")
	has(d, "invite.failed somebody-else-has-the-seat")
	w:inject(EVE, d.W.Encode("C", id, "t"), "WHISPER", d)
	eq(d.W.Drive.Find(EVE).state, "queued", "and still there when her own Wuber has given up waiting")
	has(d, "ride.back out-of-time-but-there-was-no-seat")
	T.clean(w)
end)

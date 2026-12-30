-- 3.0.3: a driver who pauses, or has no Soul Shard left, is shown as paused within seconds also to riders who know them by whisper
-- alone, and as open again when it is over; until then those riders kept an open row for minutes and whispered for a ride. Nobody new is
-- invited or taken after Close, Pause or the last shard, whichever way they ask; who has a ride keeps it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local SPOT = "Ratchet"

local STOP = {
	close = function(d) ok(d.W.Drive.SetOpen(false), "control: closed") end,
	pause = function(d) ok(d.W.Drive.SetPaused(true), "control: paused") end,
	shards = function(d) d.player.shards = 0 d:fire("BAG_UPDATE_DELAYED") end,
}
local AGAIN = {
	close = function(d) ok(d.W.Drive.SetOpen(true), "control: open") end,
	pause = function(d) ok(d.W.Drive.SetPaused(false), "control: goes on") end,
	shards = function(d) d.player.shards = 5 d:fire("BAG_UPDATE_DELAYED") end,
}
local function dir(version) return version and { Wuber = assert(release("v" .. version)) } or nil end

-- A driver, and a rider who has asked them by whisper and hears nothing of their channel from then on
local function pair(o)
	o = o or {}
	local w = T.newWorld({ seed = o.seed or 1 })
	local d = T.driver(w, T.ANITA, { spot = SPOT, shards = 5, addonDirs = dir(o.driver), version = o.driver })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", addonDirs = dir(o.rider) })
	T.settle(w)
	T.goOnline(d, { price = 16000 })
	r.W.UI.Show("home")
	w:advance(40)
	local key = r.W.Key(T.ANITA)
	eq(r.W.drivers[key] and r.W.drivers[key].state, "open", "control: listed as open")
	w:splitChannel(r, "lonely")
	return w, d, r, key
end
local function state(r, key) return r.W.drivers[key] and r.W.drivers[key].state or "gone" end
local function until_(w, secs, fn) for s = 0, secs do if fn() then return s end w:advance(1) end return nil end
local function whispered(w, kind, since)
	local n = 0
	for i = since + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == T.ANITA and e.chatType == "WHISPER" and e.text:match("^%w+") == kind then n = n + 1 end
	end
	return n
end

for _, x in ipairs({ { "both new" }, { "a rider on 2.9.31", "2.9.31" } }) do
	test("paused 303: riders by whisper alone see the end of an open driver, and the next beginning, within seconds: " .. x[1], function()
		for _, how in ipairs({ "close", "pause", "shards" }) do
			local w, d, r, key = pair({ rider = x[2] })
			local since = #w.addonLog
			STOP[how](d)
			ok(until_(w, 5, function() return state(r, key) ~= "open" end), how .. ": no longer open within 5 s")
			eq(state(r, key), how == "close" and "gone" or "paused", how .. ": as what")
			eq(r.W.RequestRide(key), nil, how .. ": and not asked for a ride")
			w:advance(60)
			eq(whispered(w, "D", since) + whispered(w, "X", since), 1, how .. ": one whisper")
			AGAIN[how](d)
			ok(until_(w, 5, function() return state(r, key) == "open" end), how .. ": open again within 5 s")
			T.clean(w)
		end
	end)
end

test("paused 303: a driver on 2.9.31 with a new rider is as before: the rider learns of the pause by asking", function()
	local w, d, r, key = pair({ driver = "2.9.31" })
	d.W.Drive.SetPaused(true)
	w:advance(5)
	eq(state(r, key), "open", "control: not told")
	ok(r.W.RequestRide(key), "control: asked")
	w:advance(10)
	eq(r.W.ride.state, "declined", "refused")
	eq(state(r, key), "paused", "and listed as they are")
	d.W.Drive.SetPaused(false)
	r.W.ClearRide()
	ok(until_(w, 700, function() return state(r, key) == "open" end), "open again by the rider's own next question")
	T.clean(w)
end)

test("paused 303: pause and resume pressed again and again whisper a rider at most once in 30 s, and the last word is right", function()
	for _, last in ipairs({ true, false }) do
		local w, d, r, key = pair()
		local since = #w.addonLog
		for i = 1, last and 21 or 20 do
			d.W.Drive.SetPaused(i % 2 == 1)
			w:advance(3)
		end
		w:advance(40)
		eq(state(r, key), last and "paused" or "open", "in the end")
		ok(whispered(w, "D", since) <= 5, "D by whisper in 100 s: " .. whispered(w, "D", since))
		T.clean(w)
	end
end)

test("paused 303: a short pause is over for a rider too whose question is older than the driver remembers", function()
	local w, d, r, key = pair()
	local fb = d.W.Mod("Net.Base").fb
	local k = d.W.Key(T.TESTCHAR)
	fb.riders[k].at = d.W.Now() - 320
	d.W.Drive.SetPaused(true)
	w:advance(35)
	eq(state(r, key), "paused", "control: told of the pause")
	eq(fb.riders[k], nil, "control: forgotten")
	d.W.Drive.SetPaused(false)
	ok(until_(w, 5, function() return state(r, key) == "open" end), "told of its end")
	T.clean(w)
end)

test("paused 303: a paused driver's refusal goes with their beacon: a rider on an older version sees the pause as well", function()
	for _, version in ipairs({ false, "2.9.31" }) do
		local w, d, r, key = pair({ rider = version or nil })
		w.drop = { D = 99 }
		d.W.Drive.SetPaused(true)
		w:advance(5)
		w.drop = nil
		eq(state(r, key), "open", "control: the word of it was lost")
		ok(r.W.RequestRide(key), "control: asked")
		w:advance(3)
		eq(r.W.ride.state, "declined", "refused")
		eq(state(r, key), "paused", "listed as they are")
		T.clean(w)
	end
end)

test("paused 303: a rider who has a ride hears nothing of a pause and is served as before", function()
	local w, d, r = pair()
	r.W.db.autoAccept = true
	ok(r.W.RequestRide(r.W.Key(T.ANITA)), "control: asked")
	w:advance(8)
	eq(r.W.ride.state, "ingroup", "control: in the group")
	local since = #w.addonLog
	d.W.Drive.SetPaused(true)
	w:advance(20)
	eq(whispered(w, "D", since) + whispered(w, "X", since) + whispered(w, "N", since), 0, "nothing by whisper")
	eq(r.W.ride.state, "ingroup", "the ride stands")
	local c = d.W.Drive.customers[d.W.Key(T.TESTCHAR)]
	eq(c and c.state, "joined", "and the driver has them to summon")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The driver's own side: nobody new
---------------------------------------------------------------------------
local ASK = {
	whisper = function(w) w:chatFrom(T.BOB, "WTB summon to " .. SPOT, "WHISPER") end,
	trade = function(w) w:chatFrom(T.BOB, "WTB summon to " .. SPOT, "CHANNEL", "Trade", w.clients[1].player.faction) end,
	booking = function(w, d) w:inject(T.BOB, d.W.Encode("R", "AbCdEf", SPOT, 16000, nil, nil, "3.0.0"), "WHISPER", d) end,
}
local function open()
	local w = T.newWorld({ seed = 1 })
	local d = T.driver(w, T.ANITA, { spot = SPOT, shards = 5 })
	T.settle(w)
	local o = d.W.Drive.opts()
	o.autoInvite, o.autoPublic, o.watchPublic = true, true, true
	T.goOnline(d, { price = 16000 })
	for _, n in ipairs({ T.BOB, T.ANA, T.BEA }) do w:addBot(n, { spot = "Orgrimmar", acceptsInvites = false, faction = d.player.faction }) end
	return w, d
end

test("paused 303: after Close, Pause or the last shard nobody who asks is invited, booked or answered by chat", function()
	for _, how in ipairs({ "none", "close", "pause", "shards" }) do
		for _, ask in ipairs({ "whisper", "trade", "booking" }) do
			local w, d = open()
			if STOP[how] then STOP[how](d) end
			w:advance(2)
			local invites, since, chat = #w.invites, #w.addonLog, #w.whispers
			ASK[ask](w, d)
			w:advance(60)
			local tag = how .. ", " .. ask
			eq(#w.invites > invites, how == "none", tag .. ": invited")
			if how ~= "none" then
				eq(whispered(w, "A", since), 0, tag .. ": no yes")
				eq(#w.whispers, chat, tag .. ": no chat line")
			end
			T.clean(w)
		end
	end
end)

test("paused 303: an invite the game turned away and the riders in the queue get no invite after Close or Pause", function()
	for _, how in ipairs({ "close", "pause" }) do
		local w, d = open()
		local DR = d.W.Drive
		ASK.booking(w, d)
		w:advance(0.3)
		w:chatFrom(T.ANA, "WTB summon to " .. SPOT, "WHISPER")
		w:advance(0.3)
		local bob, ana = DR.customers[d.W.Key(T.BOB)], DR.customers[d.W.Key(T.ANA)]
		eq(bob and bob.state, "invited", "control: invited")
		eq(ana and ana.state, "queued", "control: next in the queue")
		ok(DR.TurnedAway(bob), "control: to be invited again")
		STOP[how](d)
		local invites = #w.invites
		w:advance(80)
		eq(#w.invites, invites, how .. ": no invite goes out")
		T.clean(w)
	end
end)

test("paused 303: a crew that is grouped: Close, Pause or no Soul Shards in one Warlock's window, and nobody new is invited by any", function()
	local ANA, BEA = "Ana Smith", "Bea Jones"
	for _, how in ipairs({ "none", "close", "pause", "shards" }) do
		for _, lead in ipairs({ ANA, BEA }) do
			for _, who in ipairs(how == "none" and { ANA } or { ANA, BEA }) do
				local w, cl = T.H.NewWorld({}), {}
				for _, n in ipairs({ ANA, BEA }) do
					local mate = n == ANA and BEA or ANA
					cl[n] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [n:lower()] = {
						crew = { { name = mate, role = "lock", app = true } }, captain = n == ANA and "" or ANA, wizard = true, price = 50000 } } } } })
					cl[n].W.Drive.opts().autoInvite = true
				end
				w:addBot("Cal Brown", { spot = "Undercity" })
				w:addBot(T.BOB, { spot = "Orgrimmar", acceptsInvites = false })
				w:group({ lead, lead == ANA and BEA or ANA, "Cal Brown" })
				w:advance(20)
				ok(cl[ANA].W.Drive.SetOpen(true, true), "control: open")
				w:advance(6)
				if how == "shards" then for _, c in pairs(cl) do c.player.shards = 0 c:fire("BAG_UPDATE_DELAYED") end
				elseif STOP[how] then STOP[how](cl[who]) end
				w:advance(3)
				local before = #w.invites
				cl[lead]:fire("CHAT_MSG_WHISPER", "WTB summon to Undercity", T.BOB, "", "", "", "", 0, 0, "", 0, 0, "Player-1-0301")
				w:advance(20)
				eq(#w.invites > before, how == "none", how .. " by " .. who .. ", " .. lead .. " leads: invited")
				T.clean(w)
			end
		end
	end
end)

test("paused 303: a driver who pauses and goes on all evening tells it less and less often, and the last word is right", function()
	local w, d, r, key = pair()
	local function flap(secs)
		local since, on = #w.addonLog, true
		for _ = 1, secs / 31 do
			on = not on
			d.W.Drive.SetPaused(not on)
			w:advance(31)
		end
		if not on then d.W.Drive.SetPaused(false) end
		return whispered(w, "D", since)
	end
	local n = flap(620)
	ok(n <= 9, "twenty changes in ten minutes, one rider: " .. n .. " whispers (one for each before)")
	ok(until_(w, 121, function() return state(r, key) == "open" end), "the last word comes within two minutes")
	T.clean(w)
end)

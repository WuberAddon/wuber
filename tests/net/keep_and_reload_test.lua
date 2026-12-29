-- A driver's row that stays while the window is open (Net/Discovery.lua, 2.9.20), and a game that was started with an older
-- Wuber and updated with /reload alone (2.9.21). Real network code on both sides.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(T.H)
local V = dofile(T.dir .. "/lib/hear.lua")
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local ME, OTHER = "Gold Rider", "Pop Lock"

local function tableFrom(w, r, from, names)
	local rows = {}
	for _, n in ipairs(names) do rows[#rows + 1] = { name = n, state = "o", price = 6000, age = 3, mark = 1 } end
	local fields = r.W.Mod("Net.RingList").buildZ("f", rows, nil, "Ratchet")
	w:inject(from, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
end

test("keep: while the window is open a favourite is asked before their channel row lapses, and stays listed by their own answer", function()
	for seed = 1, 3 do
		local w = T.newWorld({ seed = seed })
		local r = Swarm.addClient(w, ME, { light = true })
		V.world(r.W)
		T.settle(w)
		Swarm.setWindow(r, true)
		w:advance(5)
		V.hear(w, r, OTHER, { ver = r.W.VERSION })
		w:advance(20) -- (the questions of the opening go to a driver heard before, so that none to the favourite is still open)
		local FAV, all = "Fay Lock", { OTHER, "Fay Lock" }
		for i = 1, 22 do all[#all + 1] = "Dr" .. string.char(96 + i) .. " Lock" end
		r.W.db.favs[r.W.Key(FAV)] = true
		local function say(name, chat) V.hear(w, r, name, { chat = chat, ver = r.W.VERSION }) end
		for _, n in ipairs(all) do say(n) end
		r.W.WhisperRound = function() end -- (the window's own rounds are off here: only the question before the end counts)
		local seen, n, off = #T.msgs(w, "Q", ME, "WHISPER"), {}, nil
		for t = 1, 400 do
			w:advance(1)
			local qs = T.msgs(w, "Q", ME, "WHISPER")
			for i = seen + 1, #qs do
				local to = qs[i].target
				n[to] = (n[to] or 0) + 1
				if to == FAV then say(to, "WHISPER") end
			end
			seen = #qs
			local row = r.W.drivers[r.W.Key(FAV)]
			if not row or row.told then off = off or t end
		end
		local tag = "seed " .. seed .. ": "
		eq(off, nil, tag .. "the favourite is gone after")
		ok((n[FAV] or 0) >= 1 and n[FAV] <= 5, tag .. "questions: " .. tostring(n[FAV]))
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- A game that was started with a Wuber older than 2.9.6
---------------------------------------------------------------------------
-- After an update and /reload alone it has not loaded the files that are new since: everything else goes on.

local LATER = { ["Net/Counts.lua"] = true, ["Net/ChannelSpread.lua"] = true } -- (2.9.6 to 2.9.9)
local function halfNew(addon, file, text)
	if addon == "Wuber" and LATER[(file:gsub("\\", "/"))] then return "" end
	return text
end
-- (the clock of the questions keeps its errors to itself: they are counted there, not shown)
local function noErrors(c, what)
	local list = c.W.Mod("Net.RingRider").listStats()
	eq(list.errors, 0, what .. ": errors in the table questions")
	eq(c.W.Mod("Net.RingList").stats().errors, 0, what .. ": errors in the lists")
	eq(c.W.Mod("Net.Rings").stats().errors, 0, what .. ": errors in the rings")
end

test("reload 2.9.6: a game started before 2.9.6, updated with /reload alone, goes on asking for tables with an unanswered name of a table in the list", function()
	for _, whole in ipairs({ true, false }) do
		local w, how = T.newWorld({ seed = 1 }), whole and "every file: " or "without the new files: "
		local r = R.rider(w, ME, { rewrite = whole and R.onLists or halfNew, packed = true, turn = true, reach = true })
		w:splitChannel(r, "lonely")
		r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
		T.settle(w)
		eq(next(r.W.Mod("Net.Counts")) ~= nil, whole, "setup: Net/Counts.lua")
		w:addBot(OTHER, { spot = "Ratchet" })
		w:addBot("Ann Told", { spot = "Ratchet" })
		V.hear(w, r, OTHER, { ver = r.W.VERSION, chat = "WHISPER" })
		r.W.UI.Toggle(true)
		w:advance(3)
		local stood, asked, before = 0, 0, nil
		for t = 1, 240 do
			if t % 30 == 1 then
				V.hear(w, r, OTHER, { ver = r.W.VERSION, chat = "WHISPER" })
				tableFrom(w, r, OTHER, { "Ann Told" })
			end
			w:advance(1)
			local d, n = r.W.drivers[r.W.Key("Ann Told")], #T.msgs(w, "Q", ME, "WHISPER")
			if d and d.told then stood = stood + 1 end
			if t > 60 then asked = asked + n - (before or n) end
			before = n
		end
		ok(stood >= 120, how .. "setup: the name stands in the list for " .. stood .. " s")
		noErrors(r, how)
		ok(asked >= 4, how .. asked .. " questions in the last three minutes")
		T.clean(w)
	end
end)

local function press(d) d.W.Drive.Button.Refresh() return d:clickOn(d.env.WuberDriveButton) end -- (the big button, where it is drawn)

test("reload 2.9.6: a ride asked for, summoned and paid by a rider, then with a driver, whose game was started before 2.9.6", function()
	for _, side in ipairs({ "rider", "driver" }) do
		local w = T.newWorld({ seed = 3 })
		local function files(who) return { rewrite = who == side and halfNew or R.onLists, packed = true, turn = true, reach = true } end
		local d, r = R.driver(w, T.ANITA, files("driver")), R.rider(w, T.TESTCHAR, files("rider"))
		for _, n in ipairs({ T.BEA, T.CAL, "Ann Told" }) do w:addBot(n, { spot = "Ratchet" }) end
		w:group({ T.ANITA, T.BEA, T.CAL })
		T.settle(w)
		eq(next((side == "rider" and r or d).W.Mod("Net.Counts")), nil, "setup: Net/Counts.lua is not loaded")
		r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
		T.goOnline(d)
		r.W.UI.Toggle(true)
		w:advance(3)
		for _ = 1, 3 do tableFrom(w, r, T.ANITA, { "Ann Told" }) w:advance(30) end
		ok(r.W.drivers[r.W.Key("Ann Told")], side .. ": the name of the table is listed")
		T.requestVia(r, T.ANITA:lower())
		for _ = 1, 15 do
			w:advance(2)
			if r.W.ride and r.W.ride.state == "portal" then break end
			local p = d.W.Drive.Plan()
			if p and p.title and p.title:find("^Summon") then press(d) end
			if w.ritual and w.ritual.stage == "channel" then w:clickPortal(T.BEA) w:clickPortal(T.CAL) end
		end
		eq(r.W.ride and r.W.ride.state, "portal", side .. ": the summon is up")
		r.W.UI.Toggle(true)
		w:advance(3)
		r:clickText("Accept summon")
		w:advance(8)
		eq(r.W.ride.state, "paying", side .. ": arrived")
		local fare = r.W.ride.price
		ok(fare > 0, "setup: a fare")
		if not r.player.trade then press(d) w:advance(1) end
		ok(r.player.trade, side .. ": the big button opens the trade")
		w:typeTradeMoney(r.player, 0, 0, fare)
		w:advance(0.5)
		w:tradeAccept(r.player)
		w:advance(0.5)
		press(d)
		w:advance(0.5)
		if d.player.trade then w:tradeAccept(d) end
		w:advance(5)
		eq(r.W.ride.state, "done", side .. ": paid")
		eq(d.W.Drive.session.rides, 1, side .. ": one ride")
		eq(d.W.Drive.session.copper, fare, side .. ": the fare once")
		w:advance(60)
		noErrors(r, side .. ", the rider")
		noErrors(d, side .. ", the driver")
		T.clean(w)
	end
end)

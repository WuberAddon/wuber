-- Fewer hidden whispers (2.9.18), each only where the channel says the same already: the names of drivers (K: Net.Discovery
-- maybeGossip, Net.Rings namesKnown).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function world(seed)
	local w = T.newWorld({ seed = seed or 3, frameStep = 0.1 })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
local function shift(w, n)
	local out = {}
	for i = 1, n do out[i] = T.driver(w, "Driv" .. string.char(96 + i) .. " Lift", { spot = i % 2 == 0 and "Orgrimmar" or "Ratchet" }) end
	w:advance(8)
	for _, d in ipairs(out) do T.goOnline(d) w:advance(2) end
	return out
end
-- Whispers of this kind since log line from, by names that start with who to names that start with to.
local function whispers(w, from, who, kind, to)
	local n = 0
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.chatType == "WHISPER" and e.from:find("^" .. who) and tostring(e.text):match("^(%w+)") == kind and tostring(e.target):find("^" .. (to or "")) then n = n + 1 end
	end
	return n
end
local function lists(c, d) return c.W.drivers[c.W.Key(d.player.name)] ~= nil end

test("whispers 2918: a rider sends no names to drivers who hear the channel", function()
	local w = world()
	local ds = shift(w, 4)
	local r = T.rider(w, "Ridea Lift")
	w:advance(60)
	local from = #w.addonLog
	r.W.UI.Toggle(true)
	w:advance(120)
	for _, d in ipairs(ds) do ok(lists(r, d), "setup: lists " .. d.player.name) end
	ok(whispers(w, from, "Ride", "Q", "Driv") > 0, "setup: the rider asked somebody")
	eq(whispers(w, from, "Ride", "K"), 0, "names from the rider")
	T.clean(w)
end)

test("whispers 2918: who says that they hear nobody on the channel, or runs a Wuber before 2.6.5, still gets the names", function()
	local w = world()
	local ds = shift(w, 4)
	w:advance(60)
	local ver = ds[1].W.VERSION
	for i, x in ipairs({ { "0", ver, 1 }, { "1", "2.6.4", 1 }, { "1", "", 1 }, { "1", ver, 0 } }) do
		local name = "Rideb" .. string.char(96 + i) .. " Lift"
		w:addBot(name, { spot = "Orgrimmar" })
		local from = #w.addonLog
		w:inject(name, "Q~1~" .. x[1] .. "~~~~~~" .. x[2], "WHISPER", ds[1])
		w:advance(5)
		eq(whispers(w, from, "Driva", "D", name), 1, "answered: " .. x[1] .. " " .. x[2])
		eq(whispers(w, from, "Driva", "K", name), x[3], "names: field 1 " .. x[1] .. ", version " .. x[2])
	end
	T.clean(w)
end)

test("whispers 2918: a driver nobody heard on the channel and nobody told of still gets the names a rider knows", function()
	local w = world()
	local ds = shift(w, 4)
	local r = T.rider(w, "Ridea Lift")
	r.W.UI.Toggle(true)
	w:advance(60)
	local f = {}
	for i = 1, 14 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[7], f[8], f[9], f[11] = "Ratchet", "1413", "500", "500", "9000", "open", "1", "4", r.W.VERSION
	w:addBot("Lone Lift", { spot = "Ratchet" })
	local from = #w.addonLog
	w:inject("Lone Lift", "D~1~" .. table.concat(f, "~"), "WHISPER", r)
	w:advance(5)
	eq(whispers(w, from, "Ride", "K", "Lone"), 1, "names to a driver known by whisper alone")
	T.clean(w)
end)

-- (4.2.1) A row that names an old version brings no more questions to the saved names.
test("whispers 421: one row that names an old version does not have a rider ask the saved names over and over", function()
	local S = dofile(T.dir .. "/lib/strangers.lua")
	local asked = {}
	for i, ver in ipairs({ "4.2.1", "0.0.0", "2.6.4" }) do
		local w = T.newWorld({ seed = 5 })
		local ds = { T.driver(w, "Driva Lift"), T.driver(w, "Drivb Lift") }
		local r = T.rider(w, "Ridea Lift")
		T.settle(w)
		for n = 1, 20 do
			local name = "Saved " .. string.char(64 + n) .. "x"
			S.online(w, name)
			r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = r.env.time() - 600 - n * 60, place = "Ratchet" }
		end
		for _, d in ipairs(ds) do T.goOnline(d) end
		w:advance(5)
		r.W.UI.Toggle(true)
		w:advance(120) -- (the round as the window opens asks them all once)
		local from = #w.addonLog
		S.hear(w, r, "Oldie Row", { ver = ver, price = 20000 })
		ok(r.W.drivers[r.W.Key("Oldie Row")], "setup: the row is there, " .. ver)
		w:advance(360)
		for _, d in ipairs(ds) do ok(lists(r, d), "lists " .. d.player.name .. ", beside " .. ver) end
		asked[i] = whispers(w, from, "Ride", "Q", "Saved")
		T.clean(w)
	end
	for i = 2, 3 do ok(asked[i] <= asked[1] + 3, "questions to saved names in six minutes: " .. asked[i] .. " beside the old version, " .. asked[1] .. " without it") end
end)

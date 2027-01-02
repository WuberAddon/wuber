-- (3.0.0) "Tell me when a driver opens" and a wish for a place ring with the Wuber window closed too: while a bell is on, the player keeps the
-- one channel name a rider holds, listens there, and lets it go when the bell is off. What that costs is counted here for a whole evening.
-- On the network as the game runs it (the channel walk and slots on). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local WISH = "Ratchet"

local function start(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	r.W.UI.Show("home")
	P.wait(w, 120, "the rider is on the channel", function() return r.W.OnNetwork() end)
	local rung = {}
	r.W.Listen("WATCH_HIT", function(hit) rung[#rung + 1] = hit.key end)
	return w, d, r, rung
end
local ON = {
	bell = function(r) eq(r.W.ToggleWatch(r.W.WATCH_ANY), true, "control: on") return r.W.WATCH_ANY end,
	wish = function(r) eq(r.W.Bounty.Pin(WISH, 12500), true, "control: on") return WISH end,
}
-- what the rider's Wuber sent since `from`: on the channel, and to one player
local function sent(w, from)
	local all, whispers, kinds = 0, 0, {}
	for _, e in ipairs(w.addonLog) do
		if e.from == P.RIDER and e.at > from then
			all = all + 1
			if e.chatType == "WHISPER" then whispers = whispers + 1 end
			kinds[#kinds + 1] = e.chatType .. ":" .. tostring(e.text:match("^[^~]*"))
		end
	end
	return all, whispers, table.concat(kinds, " ")
end
-- the names of ours the rider is in
local function names(r)
	local n, list = 0, { r.env.GetChannelList() }
	for i = 2, #list, 3 do if tostring(list[i]):lower():find("wuber", 1, true) then n = n + 1 end end
	return n
end

for how, on in pairs(ON) do
	test("a " .. how .. " with the window closed: it rings for a driver who opens long after, and the channel goes with the bell", function()
		local w, d, r, rung = start(31)
		local place = on(r)
		r.W.UI.Toggle(false)
		P.idle(w, 600)
		eq(r.W.OnNetwork(), true, "still listening after ten minutes")
		P.open(w, d)
		P.idle(w, 60)
		eq(#rung, 1, "told, once")
		eq(rung[1], P.key(P.DRIVER))
		ok(not r.W.UI.IsShown(), "and nothing opened by itself")
		r.W.ToggleWatch(place)
		eq(r.W.AnyWatch(), false, "control: off")
		P.idle(w, 60)
		eq(names(r), 0, "nothing of ours is held any more")
		T.clean(w)
	end)
end

test("a bell after a new login, the window never opened: it rings all the same", function()
	local w, d, r = start(35)
	ON.bell(r)
	local saved = w:logout(r)
	w:advance(30)
	r = w:addClient(P.RIDER, { saved = saved, spot = "Orgrimmar", class = "MAGE" })
	local rung = 0
	r.W.Listen("WATCH_HIT", function() rung = rung + 1 end)
	P.idle(w, 300)
	eq(rung, 0, "control: nobody is open")
	P.open(w, d)
	P.idle(w, 60)
	eq(rung, 1)
	ok(not r.W.UI.IsShown(), "and the window stayed shut")
	T.clean(w)
end)

test("no bell: the channel goes soon after the window is closed", function()
	local w, _, r = start(32)
	r.W.UI.Toggle(false)
	P.idle(w, 240)
	eq(names(r), 0)
	T.clean(w)
end)

-- Four hours with the window closed; a driver opens for ten minutes in each of them. What the rider's Wuber sent, and the most names it held
local function evening(seed, on)
	local w, d, r, rung = start(seed)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	d.W.Drive.SetOpen(false)
	w:advance(10)
	if on then on(r) end
	r.W.UI.Toggle(false)
	P.idle(w, 300) -- (what the open window had under way)
	local from, most = w.time, 0
	for _ = 1, 4 do
		for part = 1, 12 do
			if part == 6 then ok(d.W.Drive.SetOpen(true) ~= false, "control: open") end
			if part == 8 then d.W.Drive.SetOpen(false) end
			P.idle(w, 300)
			most = math.max(most, names(r))
		end
	end
	local all, whispers, kinds = sent(w, from)
	T.clean(w)
	return all, whispers, most, #rung, kinds
end

test("a whole evening with the window closed: a bell holds one channel and sends nothing", function()
	local _, _, none, quiet = evening(33)
	eq(quiet, 0, "control: no bell, not told")
	eq(none, 0, "control: no channel without a bell")
	local all, _, most, rung, kinds = evening(33, ON.bell)
	eq(all, 0, "sent: " .. kinds)
	eq(most, 1, "one name of ours")
	eq(rung, 4, "told each time")
end)

test("a whole evening with the window closed: a wish holds one channel, and says itself again a few times on it", function()
	local all, whispers, most, rung, kinds = evening(34, ON.wish)
	eq(whispers, 0, "sent: " .. kinds)
	ok(all <= 5, "the wish itself, every five minutes for half an hour: " .. kinds)
	eq(most, 1, "one name of ours")
	ok(rung >= 1, "told")
end)

-- A player whom the first three names do not let in, the Wuber window never opened this session. The game keeps a refused name in the list
-- until a full log out, so each one costs her a place of her channel list.
local function shutOut(seed, opts)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	w.numberEarly, w.refusedStays = true, true
	local d, r = P.driver(w), T.rider(w, P.RIDER, opts)
	T.settle(w)
	P.open(w, d)
	local C = r.W.Mod("Net.Channels")
	for i = 1, 3 do w:disableChannel(C.Name(i), function(c) return c.player.name == P.RIDER end) end
	return w, r, C
end
local function dead(r)
	local n = 0
	for _, e in ipairs(r.player.channels) do if e.deaf and e.name:lower():find("^wuber") then n = n + 1 end end
	return n
end
local LISTEN = {
	bell = { on = ON.bell, still = function(r) return r.W.AnyWatch() end },
	-- (low on health with nothing to eat: Eats.Mage listens for a Mage's beacon)
	["Wuber Eats listening"] = { opts = { class = "WARRIOR" }, on = function(r) r.player.health, r.player.healthMax = 30, 100 end,
		still = function(r) return r.W.Eats.Listening() end, none = true }, -- (3.0.4: nothing is joined for it)
}
for how, x in pairs(LISTEN) do
	test(how .. " with the window never opened, and the first names do not let her in: " .. (x.none and "no" or "one") .. " name is tried, none held, nothing sent; with the window open she goes on as a rider", function()
		local w, r, C = shutOut(36, x.opts)
		eq(names(r), 0, "control: in no name")
		local from = w.time
		x.on(r)
		if not x.none then P.wait(w, 60, "the first name is tried", function() return names(r) == 1 end) end
		local most = 0
		for _ = 1, 60 do
			P.idle(w, 10)
			most = math.max(most, names(r))
		end
		eq(x.still(r), true, "control: still listening")
		eq(most, x.none and 0 or 1, "the most names of ours in her list")
		eq(dead(r), x.none and 0 or 1, "and that is the one that refused her")
		eq(r.W.OnNetwork(), false, "none held")
		local all, _, kinds = sent(w, from)
		eq(all, 0, "sent: " .. kinds)
		r.W.UI.Show("home")
		P.wait(w, 60, "on the fourth name", function() return r.W.OnNetwork() and C.indexOf(r.W.CHANNEL) == 4 end)
		T.clean(w)
	end)
end

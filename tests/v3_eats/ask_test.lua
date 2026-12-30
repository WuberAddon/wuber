-- Version 3, the part "eats": when the Eats tab asks the channel "any Mages?" (24 Dec: only the tab does, never Ride home), and Eats.StillAsking, by which the page knows that an answer may
-- still come. The network the game runs on (channels walked, slots on). Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER, OTHER = T.ANA, T.BEA, T.CAL

-- a rider who has not opened Wuber yet; opts: driver, mage (they deliver, window shut), other (a second rider, window open and long quiet)
local function world(seed, opts)
	opts = opts or {}
	local w, c = T.newWorld({ seed = seed }), {}
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	if opts.driver then
		c.driver = T.driver(w, "Dov Mars", { spot = "Booty Bay", netOnly = true })
		T.goOnline(c.driver, { price = 10000 })
	end
	if opts.mage then c.mage = E.mage(w, MAGE) end
	if opts.other then c.other = T.rider(w, OTHER, { class = "WARRIOR" }) end
	T.settle(w, 30)
	for _, p in pairs(c) do p.W.db.helperNudgeOff = true end
	if c.mage then
		c.mage:setBag(5350, 60)
		c.mage.W.UI.Show("home")
		w:advance(20)
		c.mage.W.Eats.SignUp()
		c.mage.W.Eats.SetDelivering(true)
		c.mage.W.UI.Toggle(false)
	end
	if c.other then
		c.other.W.Eats.AskMages = function() return false end -- (this one asks when the test says so)
		c.other.W.UI.Show("home")
	end
	w:advance(90)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	b.W.db.helperNudgeOff = true
	-- (the player was on the Eats tab before, long ago: the window opens on it again. To come to the tab is a press, see the last tests)
	local real = b.W.Eats.AskMages
	b.W.Eats.AskMages = function() return false end
	b.W.UI.Show("Eats")
	w:advance(1)
	b.W.UI.Toggle(false)
	b.W.Eats.AskMages = real
	w:advance(20)
	return w, b, c
end
local function opened(b)
	b.W.UI.Toggle(true)
	eq(b.W.UI.state.tab, "Eats", "control: the window opens on the Eats tab")
end
local function asks(w, name)
	local out = {}
	for _, e in ipairs(w:messages("E", name, "CHANNEL")) do if e.text:match("^E~[^~]*~e1~a~") then out[#out + 1] = e.at end end
	return out
end
-- on for s seconds in quarters; fn(seconds) each time; -> the seconds fn first returned true at
local function watch(w, s, fn)
	local t0, at = w.time, nil
	while w.time - t0 < s do
		w:advance(0.25)
		if fn(w.time - t0) and not at then at = w.time - t0 end
	end
	return at
end
-- how often the page was drawn anew from now on
local function drawn(b)
	local n, real = { 0 }, b.W.UI.Refresh
	b.W.UI.Refresh = function(...) n[1] = n[1] + 1 return real(...) end
	return n
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 eats ask: the window opened on the Eats tab asks once, at a moment of its own within a second; the wait ends by itself when nobody answers, and the page is drawn again", function()
	local early, late = 99, 0
	for seed = 1, 8 do
		local w, b = world(seed)
		local t0 = w.time
		eq(b.W.Eats.StillAsking(), false, "window shut: nothing is looked for")
		opened(b)
		eq(b.W.Eats.StillAsking(), true, "just opened: an answer may come")
		local n, before
		local over = watch(w, 60, function()
			if b.W.Eats.StillAsking() then
				n = n or drawn(b)
				before = n[1]
				return false
			end
			return true
		end)
		local at = asks(w, BUYER)
		eq(#at, 1, "one ask in a minute")
		at = at[1] - t0
		early, late = math.min(early, at), math.max(late, at)
		ok(at <= 1.1, "seed " .. seed .. ": it asked after " .. at)
		ok(over and over >= at + 7 and over <= at + 11, ("seed %d: over at %s, asked at %.1f"):format(seed, tostring(over), at))
		ok(n[1] > before, "and the page was drawn again")
		done(w)
	end
	ok(late - early > 0.3, "not everybody at the same moment: " .. early .. " to " .. late)
end)

test("v3 eats ask: a Mage is listed: no ask, and nothing is waited for", function()
	local w, b, c = world(3, { mage = true })
	opened(b)
	watch(w, 90, function() return #b.W.Eats.Couriers() > 0 end)
	local n = #asks(w, BUYER)
	ok(#b.W.Eats.Couriers() == 1, "the Mage is known")
	eq(b.W.Eats.StillAsking(), false)
	b.W.UI.Toggle(false)
	w:advance(3)
	opened(b)
	eq(b.W.Eats.StillAsking(), false, "opened again")
	w:advance(40)
	eq(#asks(w, BUYER), n, "no ask with a Mage on the page")
	eq(c.mage.W.Eats.Delivering(), true)
	done(w)
end)

-- (a Mage who has just spoken on the channel answers whoever asks there by whisper, that player alone)
test("v3 eats ask: another player asked meanwhile: ours goes all the same, for the Mage may answer that one alone", function()
	local w, b, c = world(4, { other = true, mage = true })
	local function said() local e = w:messages("E", MAGE, "CHANNEL") return e[#e] and e[#e].at or 0 end
	local last = said()
	while said() == last do w:advance(0.25) end
	w:advance(3)
	-- (this player came after that word: only what is heard from now on counts)
	local since, real = w.time, b.W.Eats.OpenCouriers
	b.W.Eats.OpenCouriers = function()
		local out = {}
		for _, r in ipairs(real()) do if r.at >= since then out[#out + 1] = r end end
		return out
	end
	b.W.Eats.OpenCourierCount = function() return #b.W.Eats.OpenCouriers() end
	opened(b)
	eq(b.W.Eats.StillAsking(), true, "setup: no Mage known")
	eq(c.other.W.Eats.SendAsk("H"), true, "the other one asks")
	local at = watch(w, 8, function() return b.W.Eats.OpenCourierCount() == 1 end)
	ok(at and at <= 3, "the Mage is on this player's page after " .. tostring(at))
	ok(said() < since, "control: nothing more on the channel")
	eq(#w:messages("E", MAGE, "WHISPER"), 2, "each has an answer of their own")
	eq(#asks(w, BUYER), 1, "one ask of ours")
	eq(b.W.Eats.StillAsking(), false, "and the search is over")
	done(w)
end)

test("v3 eats ask: a ride or a booking before it is due: no ask, and the wait is over", function()
	for _, what in ipairs({ "ride", "booking" }) do
		local w, b = world(5)
		opened(b)
		eq(b.W.Eats.StillAsking(), true)
		if what == "ride" then
			b.W.ride = { state = "requested", id = "made-up" }
			b.W.Mod("UI.Eats.Card") -- (the part's own look at the ride)
		else
			b.W.Booking.State = function() return { active = true, status = "calling" } end
		end
		eq(b.W.Eats.StillAsking(), false, what .. ": over")
		w:advance(40)
		eq(#asks(w, BUYER), 0, what .. ": no ask")
		done(w)
	end
end)

test("v3 eats ask: the channel is never ready: no ask is left behind, and the wait is over within half a minute", function()
	local w, b = world(6)
	b.W.OnNetwork = function() return false end
	opened(b)
	local over = watch(w, 60, function() return not b.W.Eats.StillAsking() end)
	ok(over and over <= 36, "over after " .. tostring(over))
	eq(#asks(w, BUYER), 0)
	done(w)
end)

test("v3 eats ask: more than half of the channel's minute is used: it leaves the rest to a ride for 30 seconds, then goes out, once; a Mage listed until then, and it does not", function()
	for _, mage in ipairs({ false, true }) do
		local w, b = world(8, { driver = true })
		local t0, used, listed = w.time, 0, false
		local real = b.W.ChannelStatus
		b.W.ChannelStatus = function() local st = real() return setmetatable({ sent = st.sent + used }, { __index = st }) end
		opened(b)
		used = 4
		local over = watch(w, 75, function(s)
			if mage and s >= 20 and not listed then
				listed = true
				b.W.Eats.OpenCourierCount = function() return 1 end
			end
			return not b.W.Eats.StillAsking()
		end)
		local at = asks(w, BUYER)
		if mage then
			eq(#at, 0, "a Mage is listed: no ask")
		else
			eq(#at, 1, "one ask")
			ok(at[1] - t0 >= 30 and at[1] - t0 <= 36, "it asked after " .. at[1] - t0)
			ok(over and over >= at[1] - t0 + 7 and over <= at[1] - t0 + 11, "and the wait for answers ended after " .. tostring(over))
		end
		done(w)
	end
end)

test("v3 eats ask: a Mage whose answer leaves six seconds after the ask (it waited its turn): the page says it is searching until then, never that there is none", function()
	local w, b, c = world(9, { other = true })
	opened(b)
	local t0 = w.time
	while #asks(w, BUYER) == 0 and w.time - t0 < 40 do w:advance(0.25) end
	eq(#asks(w, BUYER), 1, "control: it asked")
	local function says(text) return #b:findText(text, false, true) end
	while w.time - asks(w, BUYER)[1] < 6 do
		eq(says("Searching..."), 1, "searching, " .. w.time - asks(w, BUYER)[1] .. " s after the ask")
		eq(says("No Mages are delivering right now"), 0, "too early to say there is none")
		w:advance(0.25)
	end
	-- (the answer: a Mage's own beacon, from a window that has long been on the channel)
	eq(c.other.W.Eats.SendBeacon({ on = true, faction = "H", level = 60, water = 40, food = 0, fee = 5000, map = 1454, rank = 0 }), true, "control: it left")
	local sent = w.time
	while #b.W.Eats.Couriers() == 0 and w.time - sent < 20 do
		eq(says("No Mages are delivering right now"), 0, ("nor on its way: %.2f s after it left"):format(w.time - sent))
		w:advance(0.25)
	end
	eq(#b.W.Eats.Couriers(), 1, "the answer came")
	w:advance(0.5)
	eq(says("Searching..."), 0, "and the search is over")
	eq(says("1 Mage delivering"), 1, "the Mage is on the page")
	done(w)
end)

test("v3 eats ask: the player presses something of Wuber Eats: it asks at once", function()
	local w, b = world(7)
	b.W.UI.Show("home")
	w:advance(2.5) -- (the channel is joined)
	eq(b.W.OnNetwork(), true)
	eq(#asks(w, BUYER), 0, "not yet")
	b.W.Eats.OpenOrder(nil)
	w:advance(0.5)
	eq(#asks(w, BUYER), 1, "at once")
	eq(b.W.Eats.StillAsking(), true, "and waits for the answers")
	local over = watch(w, 60, function() return not b.W.Eats.StillAsking() end)
	ok(over and over <= 11, "over after " .. tostring(over))
	eq(#asks(w, BUYER), 1, "that was the ask of this opening")
	done(w)
end)

test("v3 eats ask: it takes nobody's turn: the drivers are found as soon as without it, a ride's message goes at once, and the channel has room for a bounty", function()
	for seed = 1, 4 do
		local found = {}
		for _, with in ipairs({ false, true }) do
			local w, b = world(seed, { driver = true })
			if not with then b.W.Eats.AskMages = function() return false end end
			local t0 = w.time
			opened(b)
			found[with] = watch(w, 20, function()
				if with and #asks(w, BUYER) == 1 and not found.asked then
					found.asked = w.time - t0
					-- the very moment after the ask: a message to one player leaves in the same instant
					local sent = b.W.net.sent
					b.W.SendTo("Dov Mars", "S", "madeup", "canceled")
					found.free = b.W.QueueLength() == 0 and b.W.net.sent > sent
					found.room = b.W.Mod("Net.Channels").room()
				end
				return next(b.W.drivers) ~= nil
			end)
			done(w)
		end
		ok(found.asked, "seed " .. seed .. ": it asked")
		eq(found.free, true, "seed " .. seed .. ": a message right after it does not wait")
		eq(found.room, true, "seed " .. seed .. ": the channel takes another one")
		ok(found[true] and found[false] and found[true] <= found[false] + 0.5, ("seed %d: first driver after %s s, without the ask %s s"):format(seed, tostring(found[true]), tostring(found[false])))
	end
end)

test("v3 eats ask: Ride home, Trips and Drive ask nothing; the player who comes to the Eats tab asks at once, and not again within the minute", function()
	local w, b = world(9)
	b.W.UI.Show("home")
	for _, tab in ipairs({ "Trips", "Drive", "Ride" }) do
		w:advance(12)
		b.W.UI.SelectTab(tab)
	end
	w:advance(30)
	eq(#asks(w, BUYER), 0, "a minute on the other tabs: nothing")
	b:clickOn(E.tab(b))
	w:advance(0.5)
	eq(#asks(w, BUYER), 1, "the Eats tab: at once")
	for _ = 1, 4 do
		b.W.UI.SelectTab("Ride")
		w:advance(2)
		b:clickOn(E.tab(b))
		w:advance(2)
	end
	eq(#asks(w, BUYER), 1, "to and fro: one ask a minute")
	done(w)
end)

test("v3 eats ask: during a ride the Eats tab asks nothing", function()
	local w, b = world(10)
	b.W.UI.Show("home")
	b.W.Booking.State = function() return { active = true, status = "calling" } end
	b.W.UI.SelectTab("Eats")
	w:advance(40)
	eq(#asks(w, BUYER), 0)
	done(w)
end)

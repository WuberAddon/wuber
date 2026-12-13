-- Tests for 2.6.5: the first question leaves the moment the window opens.
-- Before: everything that asks ran on one-second clocks (the window's round in Net.Discovery, the list question in the
-- rider's ring code), and nothing started them when the window opened. So the first question waited for the next tick: up to
-- a second, half a second on average, of the one or two seconds a rider waits for the first driver.
-- Now the window says it has opened (WINDOW_OPEN) and those steps run within a third of a second (0.35 s) of it. Nothing more is
-- asked than the next tick would have asked: opening, closing and opening again costs no extra question. Each character has
-- its own place inside that third of a second, so riders who open in the same instant do not all ask in the same instant
-- (asking at the very instant of opening bunched them on the drivers: a driver with more than four askers waiting answers
-- with less, and those riders' lists were complete a turn later).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local BOB, TESTCHAR = T.BOB, T.TESTCHAR

-- the whispered questions a client sent since a place in the log
local function questions(w, from, since)
	local n = 0
	for i = (since or 0) + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == from and e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and (e.text == "Q" or e.text:find("^Q~")) then
			n = n + 1
		end
	end
	return n
end

-- A rider with no channel who knows one open driver from earlier; the login round is long over. offset: how far into a
-- second the window opens.
local function scene(offset, frameStep)
	local w = T.newWorld({ seed = 11, frameStep = frameStep })
	local d = T.driver(w, BOB)
	local r = T.rider(w, TESTCHAR)
	w:splitChannel(d, "layer2")
	w:splitChannel(r, "layer1")
	T.settle(w)
	T.goOnline(d)
	w:advance(40 + offset)
	local W = r.W
	local key = W.Key(BOB)
	W.db.seenDrivers[key] = { name = BOB, addr = BOB, at = r.env.time() - 600, ruleset = W.Ruleset() }
	W.drivers[key], W.fallback.answeredAt[key], W.fallback.qAt[key] = nil, nil, nil
	return w, d, r, key
end

test("open at once 2.6.5: the first question leaves within 0.4 s of the window opening, wherever in the second that is", function()
	for _, offset in ipairs({ 0.05, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9 }) do
		local w, _, r, key = scene(offset)
		local mark = #w.addonLog
		r.W.UI.Show("home")
		w:advance(0.4)
		ok(questions(w, TESTCHAR, mark) >= 1, "a question left within 0.4 s of opening (" .. offset .. " s into the second)")
		w:advance(3)
		ok(r.W.drivers[key] ~= nil, "and the driver is listed within three seconds (" .. offset .. ")")
		T.clean(w)
	end
end)

test("open at once 2.6.5: opening, closing and opening again asks nothing more than one opening", function()
	local function asked(reopen)
		local w, _, r = scene(0.3)
		local mark = #w.addonLog
		r.W.UI.Show("home")
		if reopen then
			w:advance(0.2)
			r.W.UI.Toggle(false)
			w:advance(0.4)
			r.W.UI.Show("home")
			w:advance(9.4)
		else
			w:advance(10)
		end
		local n = questions(w, TESTCHAR, mark)
		T.clean(w)
		return n
	end
	local once, twice = asked(false), asked(true)
	ok(once >= 1, "one opening asks (" .. once .. ")")
	ok(twice <= once, "opening twice asks no more (" .. twice .. " against " .. once .. ")")
end)

test("open at once 2.6.5: a closed window is told nothing and asks nothing", function()
	local w, _, r = scene(0.3)
	local mark = #w.addonLog
	r.W.Fire("WINDOW_OPEN") -- (a stray signal while the window is shut)
	w:advance(0.45)
	eq(questions(w, TESTCHAR, mark), 0, "no question without an open window")
	T.clean(w)
end)

-- Twelve riders open their windows in the same instant: their first questions do not all leave in that instant, and all
-- of them have left within that third of a second.
test("open at once 2.6.5: riders who open in the same instant ask at different instants, all within 0.4 s", function()
	local w = T.newWorld({ seed = 12 })
	local d = T.driver(w, BOB)
	w:splitChannel(d, "layer2")
	local riders, names = {}, {}
	for i = 1, 12 do
		names[i] = "Rider" .. string.char(64 + i) .. " Open"
		local r = T.rider(w, names[i])
		w:splitChannel(r, "layer1")
		riders[i] = r
	end
	T.settle(w)
	T.goOnline(d)
	w:advance(40.2)
	local key = riders[1].W.Key(BOB)
	for _, r in ipairs(riders) do
		local W = r.W
		W.db.seenDrivers[key] = { name = BOB, addr = BOB, at = r.env.time() - 600, ruleset = W.Ruleset() }
		W.drivers[key], W.fallback.answeredAt[key], W.fallback.qAt[key] = nil, nil, nil
	end
	local mark, t0 = #w.addonLog, w.time
	for _, r in ipairs(riders) do r.W.UI.Show("home") end
	w:advance(0.4)
	local first, instants, count = {}, {}, 0
	for i = mark + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.prefix == "WUBER" and e.chatType == "WHISPER" and e.result == 0 and (e.text == "Q" or e.text:find("^Q~")) and not first[e.from] then
			first[e.from] = e.at - t0
			local at = math.floor((e.at - t0) * 100 + 0.5)
			if not instants[at] then instants[at], count = true, count + 1 end
		end
	end
	local asked = 0
	for _, name in ipairs(names) do if first[name] then asked = asked + 1 end end
	eq(asked, 12, "every rider's first question left within 0.4 s of opening")
	ok(count >= 6, "the twelve first questions left at " .. count .. " different instants (at least 6)")
	T.clean(w)
end)

-- What the rider sees: the first driver of an empty list is told to the screens at once and drawn at the next frame. Before,
-- every change waited a tenth of a second to be gathered with others, and the window then redrew within a quarter second.
test("open at once 2.6.5: the first driver of an empty list is told at once and drawn at the next frame; later changes are gathered as before", function()
	local w, _, r, key = scene(0.3, 0.02) -- (fifty frames a second, so "the next frame" can be told from a tenth of a second)
	local W = r.W
	local fires, draws = {}, {}
	W.Listen("DRIVERS", function() fires[#fires + 1] = w.time end)
	local realDraw = W.UI.RefreshNow
	W.UI.RefreshNow = function(...) draws[#draws + 1] = w.time return realDraw(...) end
	W.UI.Show("home")
	local listedAt
	for _ = 1, 500 do
		w:advance(0.01)
		if W.drivers[key] then listedAt = w.time break end
	end
	ok(listedAt ~= nil, "the driver is listed within five seconds of opening")
	w:advance(0.06)
	local told, drawn
	for _, at in ipairs(fires) do if at >= listedAt - 0.011 then told = told or at end end
	for _, at in ipairs(draws) do if told and at >= told then drawn = drawn or at end end
	ok(told ~= nil and told - listedAt <= 0.03, "the screens are told within 0.03 s of her being listed (" .. tostring(told and told - listedAt) .. ")")
	ok(drawn ~= nil and drawn - listedAt <= 0.05, "the window is drawn again within 0.05 s of her being listed (" .. tostring(drawn and drawn - listedAt) .. ")")
	-- a list that is not empty: changes are gathered for a tenth of a second, as before
	w:advance(2)
	local n = #fires
	W.DriversChanged()
	W.DriversChanged()
	w:advance(0.05)
	eq(#fires, n, "a change to a list with a driver on it is not told within 0.05 s")
	w:advance(0.1)
	eq(#fires, n + 1, "and is told once, a tenth of a second later")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

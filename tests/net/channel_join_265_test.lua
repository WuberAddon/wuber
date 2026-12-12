-- The hidden channel at login (2.6.5): how soon a fresh login is on WuberNet and hearing drivers.
-- Real sessions 9-11 Dec 2026 (the maintainer's four accounts): the join itself went 9-10 s after login, at /6 after the
-- game's channels; but a join the game answered with NOT_ALLOWED_IN_CHANNEL (instead of YOU_CHANGED) was deaf until the
-- rider's silence check left and joined again, about 85 s after login. Net.Base joinRefused mends it at once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- Steps the world in short steps until fn() is true or limit seconds pass; returns the seconds it took (nil: never).
local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.25)
	end
	return nil
end

local function gameMax(c)
	local top = 0
	for _, ch in ipairs(c.player.channels) do
		if ch.name ~= c.W.CHANNEL and ch.index > top then top = ch.index end
	end
	return top
end

for _, after in ipairs({ 3, 8, 20 }) do
	test("channel join 265: fresh login, the game's channels come " .. after .. " s after login: WuberNet within a few seconds of them, after them", function()
		local w = T.newWorld({ loginDelay = after })
		local r = T.rider(w, TESTCHAR)
		local arrived = until_(w, after + 2, function() return gameMax(r) > 0 end)
		ok(arrived ~= nil, "the game's channels came")
		eq(r.W.OnNetwork(), false, "not on WuberNet before them")
		local joined = until_(w, 30, function() return r.W.OnNetwork() end)
		ok(joined ~= nil and joined <= 7, "on WuberNet within a few seconds of the game's channels (took " .. tostring(joined) .. " s)")
		ok(r.W.ChannelIndex() > gameMax(r), "WuberNet's number is after the game's (got /" .. tostring(r.W.ChannelIndex()) .. ")")
		T.clean(w)
	end)
end

test("channel join 265: no game channel at all: WuberNet joins after the fallback wait", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { channels = 0 })
	local joined = until_(w, 90, function() return r.W.OnNetwork() end)
	ok(joined ~= nil, "joined in the end")
	ok(joined >= 60 and joined <= 75, "after the minute's wait, not before (took " .. tostring(joined) .. " s)")
	eq(r.W.ChannelIndex(), 1, "the lowest free number")
	T.clean(w)
end)

-- (failing first: before the fix the rider heard the driver only after its silence check, ~85 s after login)
test("channel join 265: a join refused with NOT_ALLOWED_IN_CHANNEL is mended within seconds: the rider hears the driver, seeds 1-12", function()
	for seed = 1, 12 do
		local w = T.newWorld({ seed = seed })
		local d = T.driver(w, ANITA)
		local r = T.rider(w, TESTCHAR)
		r.refuseJoins = 1
		T.settle(w, 10)
		T.goOnline(d)
		local login = w.time - 13 -- (settle 10 + goOnline 3)
		local heard = until_(w, 60, function() return r.W.drivers["anita lift"] ~= nil end)
		eq(r.refusedJoins, 1, "seed " .. seed .. ": the game refused the first join")
		ok(heard ~= nil, "seed " .. seed .. ": the rider hears the driver")
		local since = heard and (w.time - login) or nil
		ok(since ~= nil and since <= 25, "seed " .. seed .. ": within 25 s of login, not ~85 s (took " .. tostring(since) .. " s)")
		eq(r.leftChannels, 1, "seed " .. seed .. ": left and joined again once")
		eq(r.W.net.rejoined, false, "seed " .. seed .. ": the silence check's own rejoin is still there")
		ok(r.W.ChannelIndex() > gameMax(r), "seed " .. seed .. ": still after the game's channels")
		eq(r.W.net.warned, nil, "seed " .. seed .. ": no failed-join line")
		T.clean(w)
	end
end)

test("channel join 265: a join refused every time: left and joined again twice at most, no failed-join line", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	r.refuseJoins = 99
	w:advance(45)
	eq(r.refusedJoins, 3, "the first join and the two mended ones were refused")
	eq(r.leftChannels, 2, "never more than two leaves for it")
	eq(r.W.net.warned, nil, "no failed-join line")
	ok(r.W.ChannelIndex() > gameMax(r), "still after the game's channels")
	T.clean(w)
end)

test("channel join 265: a join the game answers as usual never leaves", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	w:advance(60)
	eq(r.W.OnNetwork(), true, "on WuberNet")
	eq(r.leftChannels, nil, "never left")
	eq(r.refusedJoins, nil, "nothing refused")
	T.clean(w)
end)

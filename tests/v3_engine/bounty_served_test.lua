-- tests/v3_engine/bounty_served_test.lua: a driver opens for the place the rider pinned a bounty for. The place, and whether the
-- player was told already, are the engine's facts (Net/Bounty.lua); the screens used to keep both in their own state table.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local PLACE = "Gadgetzan"

-- every toast from now on, in order
local function toasts(W)
	local out, real = {}, W.UI.Toast
	W.UI.Toast = function(text, ...)
		out[#out + 1] = tostring(text)
		return real(text, ...)
	end
	return out
end

local function about(list, words)
	local out = {}
	for _, t in ipairs(list) do
		if t:find(words, 1, true) then out[#out + 1] = t end
	end
	return out
end

local function pinned(opts)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = PLACE })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	eq(r.W.Bounty.Pin(PLACE, 17500), true, "pinned")
	w:advance(2)
	if opts and opts.reload then
		r = w:reload(r)
		w:advance(3)
		ok(r.W.Bounty.Mine(), "control: the bounty survived the reload")
	end
	return w, r, d
end

test("v3 engine: a driver opens for the bounty's place: told once, with the place, and not a second time as a watched place", function()
	local w, r, d = pinned()
	local said, ended = toasts(r.W), {}
	r.W.Listen("BOUNTY", function(kind, b, why, who, place)
		if kind == "mine" and not b then ended[#ended + 1] = { why = why, who = who, place = place } end
	end)
	T.goOnline(d)
	w:advance(20)
	eq(r.W.Bounty.Mine(), nil, "the bounty is over")
	eq(#ended, 1, "one end")
	eq(ended[1].why, "served", "because a driver serves the place")
	eq(ended[1].place, PLACE, "the event names the place, so no screen has to remember it")
	eq(#about(said, "Your bounty ended"), 1, "told once: " .. table.concat(said, " / "))
	ok(about(said, "Your bounty ended")[1]:find("now summons to " .. PLACE, 1, true), "with the place")
	eq(#about(said, "A driver to " .. PLACE), 0, "and no second toast for the watched place")
	T.clean(w)
end)

test("v3 engine: the watched place's word comes first: that one is told, the end of the bounty then says nothing more", function()
	local w, r = pinned()
	local W, said = r.W, toasts(r.W)
	W.Fire("WATCH_HIT", { key = "mia runner", name = "Mia Runner", dest = PLACE, state = "open", price = 16000, team = 3 }, 1)
	eq(#about(said, "Your bounty ended"), 1, "told at the watched place's word: " .. table.concat(said, " / "))
	W.Fire("BOUNTY", "mine", nil, "served", "Mia Runner", PLACE)
	eq(#about(said, "Your bounty ended"), 1, "not again")
	w:advance(11)
	W.db.bounty = nil
	W.Fire("WATCH_HIT", { key = "mia runner", name = "Mia Runner", dest = PLACE, state = "open", price = 16000, team = 3 }, 1)
	eq(#about(said, "Your bounty ended"), 1, "ten seconds later her place is a watched place like any other")
	eq(#about(said, "A driver to " .. PLACE .. " is online"), 1, "and is told as one")
	T.clean(w)
end)

test("v3 engine: a bounty pinned before a /reload is told of too, Home never opened", function()
	local w, r, d = pinned({ reload = true })
	local said = toasts(r.W)
	T.goOnline(d)
	w:advance(20)
	eq(#about(said, "now summons to " .. PLACE), 1, "told once: " .. table.concat(said, " / "))
	T.clean(w)
end)

test("v3 engine: every end of a bounty names its place; one the player ended is no news", function()
	local w, r = pinned()
	local said, got = toasts(r.W), {}
	r.W.Listen("BOUNTY", function(kind, b, why, _, place)
		if kind == "mine" and not b then got[#got + 1] = tostring(why) .. " " .. tostring(place) end
	end)
	r.W.Bounty.Cancel()
	eq(r.W.Bounty.Pin("Everlook", 17500), true, "another")
	r.W.Bounty.Cancel("booked")
	eq(r.W.Bounty.Pin(PLACE, 17500), true, "and one that nobody answers")
	w:advance(1900)
	eq(table.concat(got, ", "), "cancel Gadgetzan, booked Everlook, expired Gadgetzan", "the ends")
	eq(#about(said, "Your bounty ended"), 0, "nothing said")
	T.clean(w)
end)

test("v3 engine: W.Bounty.IsFor and W.Bounty.TellServed: my bounty's place in any spelling, and ten seconds after it was told", function()
	local w, r = pinned()
	local B = r.W.Bounty
	eq(B.IsFor(PLACE), PLACE, "my bounty's place")
	eq(B.IsFor("gadget"), PLACE, "by its other name")
	eq(B.IsFor("Everlook"), nil, "another place")
	eq(B.IsFor(nil), nil, "no place")
	B.Cancel()
	eq(B.IsFor(PLACE), nil, "a bounty that ended for another reason is over at once")
	eq(B.TellServed(PLACE), true, "the first may tell")
	eq(B.IsFor(PLACE), PLACE, "told just now: it still counts as the bounty's place")
	eq(B.TellServed(PLACE), false, "nobody tells it again")
	w:advance(11)
	eq(B.IsFor(PLACE), nil, "ten seconds later it does not")
	eq(B.TellServed(PLACE), true, "and a new one may be told")
	T.clean(w)
end)

test("v3 engine: W.Bounty.TellServed without a place is no telling: it never keeps the real \"your bounty ended\" from the player", function()
	local w, r, d = pinned()
	local B, said = r.W.Bounty, toasts(r.W)
	eq(B.TellServed(nil), false, "no place")
	eq(B.TellServed(""), false, "an empty one")
	eq(B.TellServed({ place = PLACE }), false, "a table")
	T.goOnline(d)
	w:advance(20)
	eq(#about(said, "now summons to " .. PLACE), 1, "the real one is told: " .. table.concat(said, " / "))
	T.clean(w)
end)

-- Two bounties one right after the other: the second one's end is news of its own, however soon after the first.
for _, gap in ipairs({ 0, 2, 5, 14 }) do
	test("v3 engine: a second bounty, pinned as the first ends and served " .. gap .. " seconds later, is told as ended too, each once", function()
		local w = T.newWorld()
		local first, second = T.driver(w, T.ANITA, { spot = PLACE }), T.driver(w, T.CAL, { spot = "Everlook" })
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
		T.settle(w)
		local B, said = r.W.Bounty, toasts(r.W)
		eq(B.Pin(PLACE, 17500), true, "the first is pinned")
		w:advance(2)
		T.goOnline(first)
		for _ = 1, 40 do
			if not B.Mine() then break end
			w:advance(0.5)
		end
		eq(#about(said, "now summons to " .. PLACE), 1, "control: the first is told: " .. table.concat(said, " / "))
		eq(B.Pin("Everlook", 17500), true, "the second is pinned")
		w:advance(gap)
		T.goOnline(second)
		w:advance(20)
		eq(B.Mine(), nil, "control: the second is over")
		local all = table.concat(said, " / ")
		eq(#about(said, "now summons to Everlook"), 1, "the second is told: " .. all)
		eq(#about(said, "now summons to " .. PLACE), 1, "the first only once: " .. all)
		eq(#about(said, "A driver to "), 0, "and neither again as a watched place: " .. all)
		T.clean(w)
	end)
end

test("v3 engine: the first bounty's watched place reports late, after the second is pinned or even told: nothing is said twice", function()
	local w, r = pinned()
	local W, said = r.W, toasts(r.W)
	local function hit(place) W.Fire("WATCH_HIT", { key = "mia runner", name = "Mia Runner", dest = place, state = "open", price = 16000, team = 3 }, 1) end
	W.db.bounty = nil
	W.Fire("BOUNTY", "mine", nil, "served", "Mia Runner", PLACE)
	eq(#about(said, "now summons to " .. PLACE), 1, "control: the first is told")
	eq(W.Bounty.Pin("Everlook", 17500), true, "the second is pinned")
	hit(PLACE)
	eq(#said, 1, "the first place's own word is old news: " .. table.concat(said, " / "))
	hit("Everlook")
	eq(#about(said, "now summons to Everlook"), 1, "the second is told: " .. table.concat(said, " / "))
	hit(PLACE)
	W.Fire("BOUNTY", "mine", nil, "served", "Mia Runner", "Everlook")
	eq(#said, 2, "nothing is told twice: " .. table.concat(said, " / "))
	T.clean(w)
end)

test("v3 engine: no screen keeps the bounty's place or the time it was told", function()
	local files, root = T.H.tocFiles("Wuber")
	local n = 0
	for _, file in ipairs(files) do
		file = file:gsub("\\", "/")
		if file:find("^UI/") then
			local f = assert(io.open(root .. "/" .. file, "rb"))
			local text = f:read("*a")
			f:close()
			n = n + 1
			ok(not text:find("bountyPlace", 1, true) and not text:find("bountyServed", 1, true), file .. " keeps it")
		end
	end
	ok(n > 20, "control: the screens' files were read (" .. n .. ")")
end)

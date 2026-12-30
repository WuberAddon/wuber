-- 3.0.0: a rider without Wuber waits for the summon and writes the name of the town they stand in ("where are you?" - "org"). That is no
-- wish for another place: the crew still summons them. The name of a town they do not stand in is one, as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local CAP, LOCK, DAN = P.DRIVER, P.SECOND, P.RIDER2

local function crew(w, spot)
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	w:addBot(DAN, { spot = spot, class = "ROGUE", money = 500000 })
	w:botWhisper(DAN, cs[1], "summon to ratchet pls")
	P.wait(w, 30, "Dan joins", function() return P.rowState(cs[1], DAN) == "joined" and P.rowState(cs[2], DAN) == "joined" end)
	w:advance(12)
	return cs[1], cs[2]
end
local function offered(c) local n = c.W.Drive.NextSummon() return n ~= nil and n.key == P.key(DAN) end

for _, words in ipairs({ "org", "orgrimmar", "org please", "im in org", "og" }) do
	test("v300 where they stand: in Orgrimmar and says \"" .. words .. "\": still next in both windows, and summoned", function()
		local w = T.newWorld()
		local cap, lock = crew(w, "Orgrimmar")
		w:botWhisper(DAN, cap, words)
		w:advance(3)
		for _, c in ipairs({ cap, lock }) do
			eq(P.row(c, DAN).wants, nil, c.player.name .. ": no wish")
			ok(offered(c), c.player.name .. ": next")
		end
		P.cast(w, lock, DAN)
		P.portal(w, cap, P.CLICK1)
		P.wait(w, 40, "Dan lands", function() return w:player(DAN).zone ~= "Orgrimmar" end)
		T.clean(w)
	end)
end

test("v300 where they stand: a wish said before stays when they then say where they are", function()
	local w = T.newWorld()
	local cap, lock = crew(w, "Orgrimmar")
	w:botWhisper(DAN, cap, "wait, to undercity please")
	w:advance(3)
	w:botWhisper(DAN, cap, "org")
	w:advance(3)
	for _, c in ipairs({ cap, lock }) do
		eq(P.row(c, DAN).wants, "Undercity", c.player.name .. ": the wish")
		ok(not offered(c), c.player.name .. ": not summoned here")
	end
	T.clean(w)
end)

test("v300 where they stand: the same words from another town are a wish, in both windows", function()
	local w = T.newWorld()
	local cap, lock = crew(w, "Thunder Bluff")
	w:botWhisper(DAN, cap, "org please")
	w:advance(3)
	for _, c in ipairs({ cap, lock }) do
		eq(P.row(c, DAN).wants, "Orgrimmar", c.player.name .. ": the wish")
		ok(not offered(c), c.player.name .. ": not summoned here")
	end
	T.clean(w)
end)

-- The question comes after the invite: they answer, and then they join. known: s until the game tells where they are
local function answersThenJoins(w, spot, words, known)
	local cs = P.crew(w, { CAP, LOCK }, { P.CLICK1 }, {})
	local cap, lock = cs[1], cs[2]
	w:addBot(DAN, { spot = spot, class = "ROGUE", money = 500000, acceptsInvites = false })
	w:botWhisper(DAN, cap, "summon to ratchet pls")
	P.wait(w, 30, "Dan is invited", function() return P.rowState(cap, DAN) == "invited" end)
	w:advance(2)
	w:botWhisper(DAN, cap, words)
	w:advance(2)
	eq(P.rowState(cap, DAN), "invited", "control: still invited")
	local map, from = cap.env.C_Map.GetBestMapForUnit, w.time + (known or 0)
	cap.env.C_Map.GetBestMapForUnit = function(unit)
		local u = cap:unit(unit)
		if u and u.name == DAN and w.time < from then return nil end
		return map(unit)
	end
	w:join(cap.player, w:player(DAN))
	P.wait(w, 30, "Dan joins", function() return P.rowState(cap, DAN) == "joined" and P.rowState(lock, DAN) == "joined" end)
	w:advance(12)
	return cap, lock
end

for _, known in ipairs({ 0, 6 }) do
	local when = known == 0 and "known at once" or "known a moment after"
	test("v300 where they stand: \"org\" after the invite, before they join, their place " .. when .. ": next in both windows", function()
		local w = T.newWorld()
		local cap, lock = answersThenJoins(w, "Orgrimmar", "org", known)
		for _, c in ipairs({ cap, lock }) do
			eq(P.row(c, DAN).wants, nil, c.player.name .. ": no wish")
			ok(offered(c), c.player.name .. ": next")
		end
		P.cast(w, lock, DAN)
		T.clean(w)
	end)

	test("v300 where they stand: another town after the invite, before they join, their place " .. when .. ": a wish in both windows", function()
		local w = T.newWorld()
		local cap, lock = answersThenJoins(w, "Orgrimmar", "to undercity please", known)
		for _, c in ipairs({ cap, lock }) do
			eq(P.row(c, DAN).wants, "Undercity", c.player.name .. ": the wish")
			ok(not offered(c), c.player.name .. ": not summoned here")
		end
		T.clean(w)
	end)
end

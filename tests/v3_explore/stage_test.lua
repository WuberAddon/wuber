-- Version 3, UI.Stow.Stage: the new coat changes nothing about the way the game moves: where every part stands, how large it is and
-- how long the payoff takes are the numbers of 2.9.5 (only its card waits until the portal has shut). Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function open(creature)
	local w = T.newWorld({ frameStep = 0.02 })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet" })
	T.settle(w)
	local S = r.W.Stow
	local f = S.OpenStage({ id = "c1", creature = creature, rarity = "common", place = "The Barrens", kind = "zone" }, S.Day(S.Now()))
	w:advance(1)
	return w, r, r.W, f.wuberStage
end
local function near(a, b, what) ok(math.abs(a - b) < 0.01, what .. ": " .. a .. ", not " .. b) end
local function at(part, area) -- its middle, from the area's bottom left
	local _, rel, point, x, y = part:GetPoint(1)
	eq(rel, area) eq(point, "BOTTOMLEFT")
	return x, y
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 stage, lift: pad, ring and creature stand by 2.9.5's numbers all through the game", function()
	local w, _, _, s = open("s1")
	eq(s.creature.size, 96)
	eq(s.pad:GetWidth(), 112)
	eq(#s.ring, 24)
	s.game:press()
	for step = 1, 5 do
		w:advance(0.3)
		local g, wide, high = s.game, s.area:GetWidth(), s.area:GetHeight()
		local k = math.max(0.4, (high - 34 - 48 - 44) / 336)
		local x, y = at(s.creature, s.area)
		near(x, wide / 2, "creature x " .. step)
		near(y, 34 + g.creature * 388 * k, "creature y " .. step)
		local px, py = at(s.pad, s.area)
		near(px, wide / 2, "pad x " .. step)
		near(py, 34 + g.pad * 388 * k, "pad y " .. step)
		local rx, ry = at(s.ring[7], s.area)
		near(rx, x + 62, "ring x " .. step)
		near(ry, y, "ring y " .. step)
	end
	done(w)
end)

test("v3 stage, address: the four runes stand in the corners and only a lit one is large", function()
	local w, _, _, s = open("s4")
	eq(s.creature.size, 112)
	local wide, high = s.area:GetWidth(), s.area:GetHeight()
	local corners = { { 64, high - 92 }, { wide - 64, high - 92 }, { 64, 52 }, { wide - 64, 52 } }
	for i = 1, 4 do
		local x, y = at(s.runes[i], s.area)
		near(x, corners[s.game.place[i]][1], "rune x") near(y, corners[s.game.place[i]][2], "rune y")
		eq(s.runes[i]:GetWidth(), 76)
	end
	local lit = 0
	for _ = 1, 200 do
		w:advance(0.05)
		for i = 1, 4 do
			local on = s.game.lit == i
			lit = lit + (on and 1 or 0)
			eq(s.runes[i].art:GetWidth(), on and 72 or 58)
		end
		if s.game.phase == "listen" then break end
	end
	ok(lit > 0, "runes were lit")
	done(w)
end)

test("v3 stage: the payoff shows the card once the portal has shut and is over after two seconds; the card names what the data says", function()
	local w, r, W, s = open("s1")
	for _ = 1, 4000 do
		if s.pay or s.game.done then break end
		if s.game.h < s.game.y - 44 then s.game:press() else s.game:release() end
		w:advance(0.02)
	end
	ok(s.pay, "won")
	local t = 0
	while not s.card:IsShown() and t < 3 do w:advance(0.02) t = t + 0.02 end
	ok(t > 1.5 and t < 1.75, "the card after " .. t) -- (the portal has shut)
	w:advance(1.2)
	eq(s.pay, nil)
	ok(not s.portal:IsShown() and not s.creature:IsShown())
	local d = W.Mod("UI.Stow.Stage").Data({ spot = s.spot, day = s.day, clean = s.clean, best = s.best, entry = W.Stow.Entry("s1") })
	local seen = table.concat(r:visibleTexts(), "\n")
	for _, k in ipairs({ "head", "joined", "count", "best", "said" }) do ok(seen:find(d[k], 1, true), k .. ": " .. tostring(d[k])) end
	r:clickText("Passenger list")
	w:advance(1)
	eq(W.UI.state.screen, "stowList")
	done(w)
end)

-- wins the game at its next step, as a player who did it without a miss
local function won(w, W, spot)
	local S, make = W.Stow, W.Stow.NewGame
	S.NewGame = function(...)
		local g = make(...)
		g.tick = function(self) self.done, self.clean, self.seconds = true, true, 24 return { "done" } end
		return g
	end
	local s = S.OpenStage(spot, S.Day(S.Now())).wuberStage
	S.NewGame = make
	w:advance(0.05)
	ok(s.pay, "won")
	return s
end

-- the portal of a page, and what must be drawn over it
local function over(part, portal, what) ok(part:GetFrameLevel() > portal:GetFrameLevel(), what .. " over the portal: " .. part:GetFrameLevel() .. ", the portal " .. portal:GetFrameLevel()) end

test("v3 stage: the creature jumps in over the portal, and the words stand over all that moves", function()
	local w, _, W, s = open("s1")
	over(s.creature, s.portal, "the creature")
	local words = s.status:GetParent():GetFrameLevel()
	for _, part in ipairs({ s.creature, s.pad, s.ring[1] }) do ok(words > part:GetFrameLevel(), "what the game says") end
	won(w, W, s.spot)
	local both = 0
	while s.pay do
		if s.portal:IsShown() and s.creature:IsShown() then
			both = both + 1
			over(s.creature, s.portal, "the creature, " .. s.pay.t)
		end
		w:advance(0.02)
	end
	ok(both > 10, "it was seen to jump in: " .. both)
	for _, k in ipairs({ "sticker", "head", "joined", "said", "clean", "best", "another" }) do
		local part = s.card[k]
		over(part.GetFrameLevel and part or part:GetParent(), s.card.portal, k)
	end
	done(w)
end)

test("v3 stage: the closing portal is gone before the first word of the finished card shows", function()
	local w, _, W, s = open("s1")
	won(w, W, s.spot)
	local portal, card = 0, 0
	while s.pay do
		portal, card = portal + (s.portal:IsShown() and 1 or 0), card + (s.card:IsShown() and 1 or 0)
		ok(not (s.portal:IsShown() and s.card:IsShown() and s.card:GetAlpha() > 0), "both at " .. s.pay.t)
		w:advance(0.02)
	end
	ok(portal > 20 and card > 5, "both were seen: " .. portal .. ", " .. card)
	ok(s.card:IsShown() and s.card:GetAlpha() == 1)
	done(w)
end)

test("v3 stage: every word on the finished card reads on the light of every place, dark and light, over night and over snow", function()
	local M = assert(loadfile(T.dir .. "/v3_explore/made_up.lua"))()
	local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)
	local Wear = assert(loadfile(T.dir .. "/gallery/wear.lua"))()
	local w, r, W = open("s1")
	local S = W.Stow
	-- the places of the pool and every zone, by the colour of their light: one card for each colour
	local names, list, colours, places = {}, {}, {}, 0
	for _, p in ipairs(S.POOL) do names[p.name] = true end
	for zone in pairs(S.ZONE_COLOR) do names[zone] = true end
	for name in pairs(names) do list[#list + 1] = name end
	table.sort(list)
	for _, name in ipairs(list) do
		local place = W.ExactPlace(name)
		local key = table.concat({ S.ZoneColor(place and (place.zone or place.name) or name) }, " ")
		if not colours[key] then colours[key] = true colours[#colours + 1] = name end
		places = places + 1
	end
	ok(places >= 32 and #colours >= 6, places .. " places, " .. #colours .. " colours")
	local bad, n, least, looks = {}, 0, math.huge, Wear.looks(W)
	local function measure(s, name, look, theme)
		Wear.put(W, { look = look, theme = theme })
		w:advance(0.2)
		for behind = 0, 1 do
			Drawn.behind(behind)
			for _, t in ipairs(Drawn.wordsOn(r, s.card)) do
				n, least = n + 1, math.min(least, t[2])
				if t[2] < Drawn.MIN then bad[#bad + 1] = ("%.2f %s, %s, %s, over %s: %s"):format(t[2], name, look, theme, behind == 1 and "snow" or "night", t[1]) end
			end
		end
		Drawn.behind(0)
	end
	for i, name in ipairs(colours) do
		M.spots(W, { { creature = "s1", place = name, kind = "zone", here = M.HERE }, { creature = "s6", place = name, kind = "zone", here = M.HERE, surprise = true, after = "c1" } })
		local s = won(w, W, { id = "c1", creature = "s1", rarity = "common", place = name, kind = "zone" })
		w:advance(3)
		ok(s.card.pick:IsVisible() and s.card.clean:IsVisible() and s.card.said:IsVisible(), "the whole card")
		eq(#Drawn.wordsOn(r, s.card), 8, "its words")
		for _, look in ipairs(looks) do for _, theme in ipairs({ "classic", "daylight" }) do measure(s, name, look, theme) end end
		if i == 1 or os.getenv("EXPLORE_ALL") then for _, theme in ipairs(Wear.themes(W)) do measure(s, name, looks[1], theme) end end
	end
	ok(n >= #colours * #looks * 2 * 2 * 8, "measured: " .. n)
	if os.getenv("EXPLORE_ALL") then io.write("LEAST ", least, "\n") end
	table.sort(bad)
	if #bad > 0 then error(#bad .. " of " .. n .. " words do not read (4.5 to 1), the worst:\n" .. table.concat(bad, "\n", 1, math.min(#bad, tonumber(os.getenv("EXPLORE_ALL")) or 12)), 0) end
	done(w)
end)

-- Version 3, UI.Stow.Stage: the new coat changes nothing about the way the game moves: where every part stands, how large it is and
-- when the payoff does what are the numbers of 2.9.5. Loaded by tests/run.lua.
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

test("v3 stage: the payoff shows the card after 1.2 seconds and is over after two; the card names what the data says", function()
	local w, r, W, s = open("s1")
	for _ = 1, 4000 do
		if s.pay or s.game.done then break end
		if s.game.h < s.game.y - 44 then s.game:press() else s.game:release() end
		w:advance(0.02)
	end
	ok(s.pay, "won")
	local t = 0
	while not s.card:IsShown() and t < 3 do w:advance(0.02) t = t + 0.02 end
	ok(t > 1.1 and t < 1.35, "the card after " .. t)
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

-- The Stowaways game page (UI.Stow.Stage): both games through real clicks and a held mouse button on the frame on top,
-- three misses ease, a fight pauses and keeps the hits, the payoff ends and hides, no OnUpdate is left behind, Reduce
-- motion changes nothing, and the eyes follow the cursor no further than their radius.
-- lua tests/run.lua "stow stage"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

-- holds the button while the pad is under the creature's place, lets it go above it
local function playLift(w, c, s, seconds)
	local x, y = L.centre(s.area)
	local t = 0
	while not s.game.done and t < seconds do
		local g = s.game
		if g.h + g.speed * 0.15 < g.creature * 388 - 44 then
			c:hold(x, y, 0.06)
		else
			w:advance(0.06)
		end
		t = t + 0.06
	end
end

local function listen(w, s)
	for _ = 1, 400 do
		if s.game.phase == "listen" then return true end
		w:advance(0.05)
	end
	return false
end

test("stow stage: Give it a lift, played with a held mouse button: the payoff ends, hides and leaves no OnUpdate", function()
	local w, c, S = L.load()
	local s, frame = L.stage(w, c, S, "s1")
	ok(s, "the stage opened")
	ok(frame:IsVisible(), "on screen")
	ok(frame:GetScript("OnUpdate"), "a game runs")
	ok(L.sees(c, "Give it a lift"), "its title")
	ok(L.sees(c, "Hold the mouse button to raise the pad. Keep it under Fizzle."), "its hint")
	local x, y = L.centre(s.area)
	eq(c:topAt(s.area), s.area, "the play area is on top")
	local held
	c:hold(x, y, 0.3, "LeftButton", function() held = s.game.held end)
	eq(held, true, "held: the game knows")
	eq(s.game.held, false, "let go")
	playLift(w, c, s, 90)
	ok(s.game.done, "done: ring " .. s.game.progress)
	ok(S.Entry("s1"), "on the Passenger list")
	eq(S.Entry("s1").n, 1, "once")
	ok(S.Got(S.Day(S.Now()), "c1"), "picked up here today")
	w:advance(2.6)
	eq(frame:GetScript("OnUpdate"), nil, "no OnUpdate after the payoff")
	ok(not s.portal:IsShown(), "the portal is gone")
	ok(not s.creature:IsShown(), "the creature went in")
	for _, d in ipairs(s.dots) do ok(not d:IsShown(), "no burst left") end
	ok(L.sees(c, "Picked up!"), "picked up")
	ok(L.sees(c, "Fizzle joined your Passenger list"), "who")
	ok(L.sees(c, "1 of 8 picked up"), "the count")
	ok(L.sees(c, "Best time: "), "the time")
	ok(L.sees(c, "\"Zap! Going up!\""), "the first pickup line")
	eq(S.PickedLine("s1", 2), "\"Ooh, do that again!\"", "then the second")
	eq(S.PickedLine("s1", 3), "\"Zap! Going up!\"", "then the first again")
	T.clean(w)
end)

test("stow stage: Repeat the address, clicked on the runes: a fight pauses and keeps the hits", function()
	local w, c, S = L.load()
	local s, frame = L.stage(w, c, S, "s4")
	ok(listen(w, s), "it listens")
	local seq = s.game.sequence
	L.click(c, s.runes[seq[1]])
	eq(s.game.pos, 1, "a hit")
	ok(L.sees(c, "Hit!"), "said")
	w:player(T.TESTCHAR).combat = true
	c:fire("PLAYER_REGEN_DISABLED")
	eq(frame:GetScript("OnUpdate"), nil, "a fight stops everything")
	ok(L.sees(c, "Paused: you are in a fight"), "said")
	L.click(c, s.runes[seq[2]])
	w:advance(1)
	eq(s.game.pos, 1, "no click counts in a fight")
	w:player(T.TESTCHAR).combat = false
	c:fire("PLAYER_REGEN_ENABLED")
	ok(L.sees(c, "Click to carry on"), "waits for the player")
	eq(frame:GetScript("OnUpdate"), nil, "still stopped")
	L.click(c, s.runes[seq[2]])
	ok(frame:GetScript("OnUpdate"), "carries on")
	eq(s.game.pos, 1, "the hit is kept, the carrying-on click is not a rune")
	for i = 2, #seq do L.click(c, s.runes[seq[i]]) end
	ok(s.game.done, "done")
	ok(S.Entry("s4"), "on the list")
	eq(S.Entry("s4").clean, true, "clean")
	w:advance(2.6)
	eq(frame:GetScript("OnUpdate"), nil, "no OnUpdate after the payoff")
	ok(L.sees(c, "Clean pickup"), "the star")
	T.clean(w)
end)

test("stow stage: a later pickup says a pickup line, the two taking turns", function()
	local w, c, S = L.load()
	local day = S.Day(S.Now())
	S.PickUp({ id = "c9", creature = "s4", place = "Ratchet" }, day, { seconds = 9 })
	local s = L.stage(w, c, S, "s4")
	ok(listen(w, s), "it listens")
	for i = 1, #s.game.sequence do L.click(c, s.runes[s.game.sequence[i]]) end
	w:advance(2.6)
	ok(L.sees(c, S.PickedLine("s4", 2)), "the second pickup says the second line")
	T.clean(w)
end)

test("stow stage: three misses ease the game", function()
	local w, c, S = L.load()
	local s = L.stage(w, c, S, "s4")
	for n = 1, 3 do
		ok(listen(w, s), "listening " .. n)
		L.click(c, s.runes[s.game.sequence[1] % 4 + 1])
		ok(L.sees(c, n < 3 and "Missed" or "It giggles. Let's make it easier."), "said " .. n)
		if n < 3 then
			ok(L.sees(c, S.MissLine("s4", n)), "Backseat's own line, taking turns")
			ok(S.MissLine("s4", 1) ~= S.MissLine("s4", 2), "two lines")
		end
	end
	eq(s.game.eased, true, "eased")
	eq(s.game.clean, false, "no star")
	T.clean(w)
end)

test("stow stage: leaving the page stops it, and going back to the shelf drops the game", function()
	local w, c, S = L.load()
	local s, frame = L.stage(w, c, S, "s1")
	c.W.UI.Toggle(false)
	w:advance(1)
	eq(frame:GetScript("OnUpdate"), nil, "nothing runs while Wuber is shut")
	eq(s.game.paused, true, "paused")
	c.W.UI.Toggle(true)
	w:advance(1)
	ok(L.sees(c, "Click to carry on"), "it waits")
	L.click(c, s.frame.back)
	w:advance(1)
	eq(s.game, nil, "dropped")
	ok(L.sees(c, "STOWAWAYS"), "the shelf")
	eq(S.Entry("s1"), nil, "nothing picked up")
	T.clean(w)
end)

test("stow stage: Reduce motion changes nothing: the creature moves and the eyes follow", function()
	local w, c, S = L.load({ reduceMotion = true })
	local s, frame = L.stage(w, c, S, "s1")
	ok(frame:GetScript("OnUpdate"), "running")
	local y0 = s.game.creature
	local moved = false
	for _ = 1, 40 do
		w:advance(0.1)
		if s.game.creature ~= y0 then moved = true end
	end
	ok(moved, "it bobs")
	T.clean(w)
end)

test("stow stage: the eyes follow the cursor's side and never pass their radius; a blink comes by itself", function()
	local w, c, S = L.load()
	local s = L.stage(w, c, S, "s4")
	local x, y = L.centre(s.creature)
	local r = s.creature.size / 64
	local blinked = false
	for _, side in ipairs({ 120, -120 }) do
		c:moveMouse(x + side, y)
		w:advance(0.2)
		if s.creature.face == "calm" then
			ok(s.creature.ox * side > 0, "looks to the cursor's side: " .. s.creature.ox .. " for " .. side)
			ok(math.sqrt(s.creature.ox ^ 2 + s.creature.oy ^ 2) <= r + 0.001, "within " .. r)
		end
	end
	for _ = 1, 400 do
		w:advance(0.02)
		if s.creature.face == "blink" then blinked = true break end
	end
	ok(blinked, "a blink")
	c:moveMouse(5, 5)
	w:advance(0.3)
	eq(s.creature.ox, 0, "off the phone: ahead")
	eq(s.creature.oy, 0, "off the phone: ahead")
	T.clean(w)
end)

test("stow stage: a demo creature is never saved", function()
	local w, c, S = L.load()
	for _, kind in ipairs({ "lift", "address" }) do
		local frame = S.ShowDemo(kind)
		ok(frame, kind .. ": the demo stage")
		w:advance(1.5)
		local s = frame.wuberStage
		eq(s.game.kind, kind, "its game")
		if kind == "address" then
			ok(listen(w, s), "listens")
			for i = 1, #s.game.sequence do L.click(c, s.runes[s.game.sequence[i]]) end
			w:advance(2.6)
		end
		S.HideDemo()
		w:advance(1)
		eq(frame:GetScript("OnUpdate"), nil, kind .. ": nothing runs")
		ok(not frame:IsVisible(), kind .. ": gone")
	end
	local n = S.Count()
	eq(n, 0, "nothing on the list")
	eq(c.env.WuberDB.stow, nil, "nothing saved")
	T.clean(w)
end)

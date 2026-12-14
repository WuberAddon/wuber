-- Stowaways' two games as state machines (Stow.Games), driven by tick(dt), press(), release() and click(): no frames. The
-- hold helper of the fake game (Client:hold) is proven on a plain frame here too.
-- lua tests/run.lua "stow games"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function load()
	local w = T.newWorld()
	local c = T.rider(w)
	return w, c, c.W.Stow
end

local function has(list, name)
	for _, e in ipairs(list) do if e == name then return true end end
	return false
end

-- a player who keeps the pad under the creature
local function chase(g)
	if g.h + g.speed * 0.15 < g.creature * 388 - 44 then g:press() else g:release() end
end

local function playLift(g, seconds)
	local seen = {}
	for _ = 1, seconds / 0.02 do
		if g.done then break end
		chase(g)
		for _, e in ipairs(g:tick(0.02)) do seen[#seen + 1] = e end
	end
	return seen
end

-- ticks until the address game is listening
local function listen(g)
	for _ = 1, 2000 do
		if g.phase == "listen" then return true end
		g:tick(0.05)
	end
	return false
end

test("stow games: lift: following the creature fills the ring, in quarters, to done", function()
	local w, _, S = load()
	for _, rarity in ipairs({ "common", "uncommon", "rare" }) do
		local g = S.NewGame("lift", rarity, 11)
		local seen = playLift(g, 60)
		ok(g.done, rarity .. ": done (ring " .. g.progress .. ")")
		ok(has(seen, "done"), "done is said")
		ok(has(seen, "hit") or has(seen, "perfect"), "a quarter is said")
		ok(g.seconds > 1 and g.seconds < 60, "the time played: " .. g.seconds)
		eq(#g:tick(0.1), 0, "nothing after done")
	end
	T.clean(w)
end)

test("stow games: lift: held rises, let go sinks, and a drained ring is a miss; the third miss eases once", function()
	local w, _, S = load()
	local g = S.NewGame("lift", "common", 5)
	g:press()
	g:tick(0.2)
	local high = g.pad
	ok(high > 0, "held: the pad rises")
	g:release()
	g:tick(0.25) g:tick(0.25) g:tick(0.25)
	ok(g.pad < high, "let go: it sinks")
	local eased, misses = 0, 0
	for _ = 1, 6 do
		-- fill past a quarter, then give up
		local n = 0
		while g.progress < 0.3 and n < 2000 do chase(g) g:tick(0.02) n = n + 1 end
		ok(g.progress >= 0.3, "the ring filled past the arming mark")
		g:release()
		for _ = 1, 2000 do
			local list = g:tick(0.05)
			if has(list, "eased") then eased = eased + 1 end
			if has(list, "miss") then misses = misses + 1 break end
			g.h, g.speed = 0, 0
		end
	end
	eq(misses, 6, "each drained ring is one miss")
	eq(g.misses, 6, "counted")
	eq(eased, 1, "eased once")
	ok(g.eased, "stays eased")
	eq(g.clean, false, "no clean star")
	T.clean(w)
end)

test("stow games: lift: Easy pickups starts eased and the star can still be earned; a pause keeps the ring", function()
	local w, _, S = load()
	local g = S.NewGame("lift", "rare", 9, { easy = true })
	ok(g.eased, "eased from the start")
	for _ = 1, 200 do chase(g) g:tick(0.02) end
	local ring, y = g.progress, g.creature
	ok(ring > 0, "some ring")
	g:pause()
	g:press()
	for _ = 1, 100 do eq(#g:tick(0.05), 0, "paused: nothing happens") end
	eq(g.progress, ring, "the ring is kept")
	eq(g.creature, y, "the creature waits")
	eq(g.held, false, "nothing held")
	g:resume()
	playLift(g, 60)
	ok(g.done, "done after the fight")
	ok(g.clean, "no miss: the star is earned in easy mode too")
	T.clean(w)
end)

test("stow games: lift: Reduce motion moves the creature only in five steps, every 1.2 seconds", function()
	local w, _, S = load()
	local g = S.NewGame("lift", "common", 4, { reduce = true })
	local seen, changes, last = {}, 0, g.creature
	for _ = 1, 500 do
		g:tick(0.02)
		if g.creature ~= last then changes, last = changes + 1, g.creature end
		seen[g.creature] = true
	end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	ok(n <= 6, "five heights and the start: " .. n)
	ok(changes >= 6 and changes <= 9, "about one jump in 1.2 seconds over 10: " .. changes)
	T.clean(w)
end)

test("stow games: address: the runes are said, then given back; the last one is perfect when clean", function()
	local w, _, S = load()
	for _, case in ipairs({ { "common", 4 }, { "uncommon", 4 }, { "rare", 6 } }) do
		local g = S.NewGame("address", case[1], 21)
		eq(g.length, case[2], case[1] .. ": runes")
		eq(g:hint(), nil, "no hint before easing")
		local lit, said = 0, {}
		local prev
		for _ = 1, 400 do
			g:tick(0.05)
			if g.lit and g.lit ~= prev then lit = lit + 1 said[#said + 1] = g.lit end
			prev = g.lit
			if g.phase == "listen" then break end
		end
		eq(g.phase, "listen", "it listens")
		ok(lit >= 1 and lit <= case[2], "runes light one by one")
		for i = 1, g.length do
			local list = g:click(g.sequence[i]) -- direct-click: the game state machine's own click(rune), no frame
			ok(has(list, i < g.length and "hit" or "perfect"), "rune " .. i)
		end
		ok(g.done, "done")
		eq(g.pos, g.length, "all given back")
		if case[1] == "rare" then
			local moved = 0
			for i = 1, 4 do if g.place[i] ~= i then moved = moved + 1 end end
			eq(moved, 2, "rare: two runes swapped corners once")
		end
	end
	T.clean(w)
end)

test("stow games: address: a wrong rune is a miss and the same sequence comes again; the third miss eases", function()
	local w, _, S = load()
	local g = S.NewGame("address", "common", 3)
	local seq = table.concat(g.sequence, ",")
	eq(#g:click(1), 0, "a click before it listens does nothing") -- direct-click: the game state machine's own click(rune), no frame
	local eased = 0
	for n = 1, 4 do
		ok(listen(g), "listening " .. n)
		local list = g:click(g.sequence[1] % 4 + 1) -- direct-click: the game state machine's own click(rune), no frame
		ok(has(list, "miss"), "a miss")
		if has(list, "eased") then eased = eased + 1 eq(n, 3, "at the third") end
		eq(g.pos, 0, "from the first rune again")
		eq(table.concat(g.sequence, ","), seq, "the same sequence")
	end
	eq(eased, 1, "once")
	eq(g.clean, false, "no star")
	ok(listen(g))
	eq(g:hint(), g.sequence[1], "eased: the next rune is hinted")
	T.clean(w)
end)

test("stow games: address: a pause keeps the runes already given; Reduce motion keeps them lit longer", function()
	local w, _, S = load()
	local g = S.NewGame("address", "common", 8)
	ok(listen(g))
	g:click(g.sequence[1]) -- direct-click: the game state machine's own click(rune), no frame
	g:pause()
	eq(#g:click(g.sequence[2]), 0, "paused: no click counts") -- direct-click: the game state machine's own click(rune), no frame
	g:tick(1)
	g:resume()
	eq(g.pos, 1, "the hit is kept")
	g:click(g.sequence[2]) -- direct-click: the game state machine's own click(rune), no frame
	eq(g.pos, 2, "on we go")
	local slow = S.NewGame("address", "common", 8, { reduce = true })
	local t = 0
	while not slow.lit and t < 3 do slow:tick(0.05) t = t + 0.05 end
	local on = 0
	while slow.lit do slow:tick(0.05) on = on + 0.05 end
	ok(on >= 0.75 and on <= 0.9, "lit 0.8 seconds: " .. on)
	eq(S.NewGame("dial", "common", 1), nil, "no such game")
	T.clean(w)
end)

test("stow games: a held mouse button on the topmost frame raises the pad (Client:hold)", function()
	local w, c, S = load()
	local g = S.NewGame("lift", "common", 2)
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(100, 100)
	f:SetPoint("CENTER")
	f:SetFrameStrata("TOOLTIP")
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function() g:press() end)
	f:SetScript("OnMouseUp", function() g:release() end)
	f:SetScript("OnUpdate", function(_, dt) g:tick(dt) end)
	local x, y = f:GetCenter()
	local down
	eq(c:hold(x, y, 0.4, "LeftButton", function() down = g.held end), f, "the frame on top")
	eq(down, true, "held while the button is down")
	eq(g.held, false, "let go at the end")
	ok(g.pad > 0, "the pad rose: " .. g.pad)
	f:SetScript("OnUpdate", nil)
	f:Hide()
	T.clean(w)
end)

-- tests/v3_foundation/motion_test.lua: what moves gets to its end (Theme/Anim.lua, version 3).
-- A move, a tween, a glide or a page that is stopped, hidden half-way or caught by a fight is at its end at once: nothing stays
-- half faded, half slid or half shut, and a window that holds a secure button is gone before the fight locks it.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function stage()
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w, 3)
	local env, Th = c.env, c.W.Theme
	local box = env.CreateFrame("Frame", nil, env.UIParent)
	box:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	box:SetSize(300, 400)
	local function make()
		local f = env.CreateFrame("Frame", nil, box)
		f:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
		f:SetSize(300, 400)
		return f
	end
	return w, c, Th, box, make
end

-- the game drops the animations of a frame that goes out of sight, and never says they have finished
local function hideAsTheGame(box, ...)
	box:Hide()
	for _, f in ipairs({ ... }) do
		for _, g in pairs(f.wuberAnims or {}) do g:Stop() end
	end
end

local function scripts(c)
	local n = 0
	for _, f in ipairs(c.updaters or {}) do
		local fn = H.state[f].scripts.OnUpdate
		if fn and H.visible(f) and tostring(debug.getinfo(fn, "S").source):gsub("\\", "/"):find("Theme/Anim.lua", 1, true) then n = n + 1 end
	end
	return n
end

local LEAVE = {
	FadeOut = function(A, f, done) return A.FadeOut(f, 0.4, done) end,
	SlideOut = function(A, f, done) return A.SlideOut(f, -40, 0.4, done) end,
	ZoomOut = function(A, f, done) return A.ZoomOut(f, 0, 0, 0.4, 0.3, done) end,
}
local COME = {
	FadeIn = function(A, f) return A.FadeIn(f, 0.4, 0.1) end,
	SlideUp = function(A, f) return A.SlideUp(f, 24, 0.4) end,
	SlideIn = function(A, f) return A.SlideIn(f, 40, 0.4) end,
	Pop = function(A, f) return A.Pop(f, 0.4) end,
	ZoomIn = function(A, f) return A.ZoomIn(f, 10, 10, 0.4) end,
}

test("v3 motion: a leaving card whose window is hidden half-way is gone, whole again and its caller told, once", function()
	for name, go in pairs(LEAVE) do
		local w, c, Th, box, make = stage()
		local f, done = make(), 0
		ok(go(Th.Animate, f, function(x) if x == f then done = done + 1 end end), name .. " moves")
		w:advance(0.1)
		eq(done, 0, name .. ": on its way")
		hideAsTheGame(box, f)
		w:advance(0.1)
		eq(done, 1, name .. ": the caller is told when the window went")
		box:Show()
		ok(not f:IsShown(), name .. ": it does not come back with the window")
		eq(f:GetAlpha(), 1, name .. ": solid for the next time")
		w:advance(2)
		eq(done, 1, name .. ": told once")
		eq(scripts(c), 0, name .. ": nothing runs afterwards")
		T.clean(w)
	end
end)

test("v3 motion: a card that comes in is in its place when its window is hidden half-way", function()
	for name, go in pairs(COME) do
		local w, c, Th, box, make = stage()
		local f = make()
		f:Hide()
		local ag = go(Th.Animate, f)
		w:advance(0.15)
		ok(ag:IsPlaying(), name .. ": on its way")
		box:Hide()
		w:advance(0.1)
		ok(not ag:IsPlaying(), name .. ": not half-way when the window comes back")
		box:Show()
		ok(f:IsVisible() and f:GetAlpha() == 1, name .. ": shown, solid")
		eq(scripts(c), 0, name .. ": nothing runs afterwards")
		T.clean(w)
	end
end)

test("v3 motion: a row that is hidden while it leaves and used again in the same frame stays, and its old caller is told first", function()
	for name, go in pairs(LEAVE) do
		local w, c, Th, box, make = stage()
		local f, log = make(), {}
		go(Th.Animate, f, function() log[#log + 1] = "left" end)
		w:advance(0.1)
		-- a list drawn anew: every row away, then the ones that are wanted
		f:Hide()
		for _, g in pairs(f.wuberAnims) do g:Stop() end -- (the game drops them)
		log[#log + 1] = "used again"
		f:SetAlpha(1)
		f:Show()
		w:advance(0.05)
		ok(f:IsShown() and f:GetAlpha() == 1, name .. ": the row stays")
		eq(table.concat(log, ", "), "left, used again", name .. ": the old move ended before the row was used again")
		w:advance(2)
		ok(f:IsShown() and f:GetAlpha() == 1, name .. ": it still does")
		eq(#log, 2, name .. ": and nobody is told about the new row")
		eq(scripts(c), 0, name .. ": nothing runs afterwards")
		-- its window is hidden and shown in one frame: a row that was leaving is gone all the same
		go(Th.Animate, f, function() log[#log + 1] = "left again" end)
		w:advance(0.1)
		box:Hide()
		box:Show()
		ok(not f:IsShown() and f:GetAlpha() == 1, name .. ": the window blinked, the leaving row is gone")
		eq(log[3], "left again", name .. ": told")
		w:advance(1)
		eq(#log, 3, name .. ": once")
		T.clean(w)
	end
	for name, go in pairs(COME) do
		local w, c, Th, _, make = stage()
		local f = make()
		local ag = go(Th.Animate, f)
		w:advance(0.15)
		f:Hide()
		f:Show()
		ok(not ag:IsPlaying() and f:GetAlpha() == 1, name .. ": in its place")
		w:advance(0.1)
		ok(f:IsShown() and f:GetAlpha() == 1, name .. ": and it stays")
		eq(scripts(c), 0, name .. ": nothing runs afterwards")
		T.clean(w)
	end
end)

test("v3 motion: a frame that is shown only after its move began still moves", function()
	local w, _, Th, box, make = stage()
	local f = make()
	box:Hide()
	local ag = Th.Animate.FadeIn(f, 0.4)
	box:Show()
	w:advance(0.1)
	ok(ag:IsPlaying(), "it fades in")
	T.clean(w)
end)

test("v3 motion: a fight brings every move to its end before it locks the secure buttons", function()
	for name, go in pairs(LEAVE) do
		local w, c, Th, _, make = stage()
		local f, done = make(), 0
		c.env.CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
		go(Th.Animate, f, function() done = done + 1 end)
		w:advance(0.1)
		w:enterCombat(c)
		ok(not f:IsShown(), name .. ": gone as the fight starts")
		eq(done, 1, name .. ": its caller is told")
		w:advance(1)
		eq(done, 1, name .. ": once")
		eq(#w.violations, 0, name .. ": the game blocked nothing")
		w:leaveCombat(c)
		T.clean(w)
	end
	for name, go in pairs(COME) do
		local w, c, Th, _, make = stage()
		local f = make()
		local ag = go(Th.Animate, f)
		w:advance(0.15)
		w:enterCombat(c)
		ok(not ag:IsPlaying() and f:IsShown() and f:GetAlpha() == 1, name .. ": in its place")
		w:leaveCombat(c)
		T.clean(w)
	end
end)

test("v3 motion: A.Stop ends a move; a move that takes another's place drops it", function()
	local w, _, Th, _, make = stage()
	local A = Th.Animate
	local f, log = make(), {}
	A.FadeOut(f, 0.4, function() log[#log + 1] = "gone" end)
	w:advance(0.1)
	A.Stop(f)
	eq(table.concat(log, ","), "gone", "stopped: at its end, and told")
	ok(not f:IsShown() and f:GetAlpha() == 1, "hidden, solid")
	A.Stop(f)
	eq(#log, 1, "told once")
	-- the same card is wanted again while it leaves
	f:Show()
	A.FadeOut(f, 0.4, function() log[#log + 1] = "dropped" end)
	w:advance(0.1)
	A.FadeIn(f, 0.2)
	w:advance(1)
	eq(#log, 1, "the fade that was replaced never ends")
	ok(f:IsShown() and f:GetAlpha() == 1, "the card stays")
	-- the kind that may go on
	local moved = 0
	A.FadeOut(f, 0.4, function() moved = moved + 1 end)
	A.Stop(f, "fadeout")
	eq(moved, 0, "the excepted kind runs on")
	w:advance(1)
	eq(moved, 1, "to its own end")
	-- an end that starts the next move
	local g = make()
	A.FadeOut(g, 0.2, function(x) A.FadeIn(x, 0.2) end)
	w:advance(1)
	ok(g:IsShown() and g:GetAlpha() == 1, "the next move ran too")
	T.clean(w)
end)

test("v3 motion: a glide is at its end when it is stopped, when its frame is hidden and when a fight starts", function()
	local w, c, Th, box, make = stage()
	local f, k, done = make(), nil, 0
	local function go() Th.Glide(f, 1, function(_, v) k = v end, function() done = done + 1 end) end
	go()
	w:advance(0.3)
	ok(k > 0 and k < 1, "half-way")
	Th.GlideStop(f)
	eq(k, 1, "stopped: at its end")
	eq(done, 0, "dropped: its caller is not told, as before")
	go()
	w:advance(0.3)
	box:Hide()
	w:advance(0.1)
	eq(k, 1, "hidden: at its end")
	eq(done, 1, "and told")
	box:Show()
	go()
	w:advance(0.3)
	w:enterCombat(c)
	eq(k, 1, "a fight: at its end")
	eq(done, 2, "and told")
	w:leaveCombat(c)
	w:advance(2)
	eq(done, 2, "never again")
	eq(scripts(c), 0, "nothing runs afterwards")
	-- a plain table has no "hidden"
	local t = {}
	Th.Glide(t, 1, function(_, v) k = v end)
	w:advance(0.5)
	ok(k > 0 and k < 1, "it glides on")
	w:advance(1)
	eq(k, 1, "to its end")
	T.clean(w)
end)

test("v3 motion: a tween is where it was going when its frame is hidden and when a fight starts", function()
	local w, c, Th, box, make = stage()
	local f, at = make(), 0
	local function put(_, v) at = v end
	Th.Tween(f, 0, 100, put)
	w:advance(0.1)
	ok(at > 0 and at < 100, "half-way")
	box:Hide()
	w:advance(0.1)
	eq(at, 100, "hidden: there")
	box:Show()
	Th.Tween(f, 100, 0, put)
	w:advance(0.1)
	ok(at > 0 and at < 100, "half-way back")
	w:enterCombat(c)
	eq(at, 0, "a fight: there")
	w:leaveCombat(c)
	w:advance(1)
	eq(scripts(c), 0, "nothing runs afterwards")
	T.clean(w)
end)

test("v3 motion: a page is in its place when its window is hidden and when a fight starts", function()
	for _, still in ipairs({ false, true }) do -- (with Reduce motion it fades in where it stands)
		for _, how in ipairs({ "hidden", "fight" }) do
			local w, c, Th, box, make = stage()
			c.W.db.reduceMotion = still
			local new, old, done = make(), make(), 0
			new:Hide()
			Th.Animate.Push(new, old, { clip = box, onDone = function() done = done + 1 end })
			w:advance(0.05)
			eq(done, 0, how .. ": on its way")
			if how == "hidden" then box:Hide() w:advance(0.05) box:Show() else w:enterCombat(c) end
			eq(done, 1, how .. ": done")
			ok(new:IsShown() and new:GetAlpha() == 1 and not old:IsShown(), how .. ": the new page is there, whole")
			eq(select(4, new:GetPoint(1)), 0, how .. ": in its place")
			if how == "fight" then w:leaveCombat(c) end
			w:advance(1)
			eq(done, 1, how .. ": once")
			T.clean(w)
		end
	end
end)

test("v3 motion: a spinner that is stopped stands upright", function()
	local w, _, Th, _, make = stage()
	local tex = make():CreateTexture(nil, "ARTWORK")
	local s = Th.Animate.Spin(tex, 3)
	w:advance(0.4)
	ok(tex:GetRotation() ~= 0, "it turns")
	s:Stop()
	eq(tex:GetRotation(), 0, "upright")
	w:advance(1)
	eq(tex:GetRotation(), 0, "and it stays so")
	T.clean(w)
end)

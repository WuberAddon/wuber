-- The window's opening animation costs time for every text under it (in game 1.6 s once every page had been drawn, Auto
-- check, 17 Dec 2026). Once it is slow, or would be, the window just shows and hides; a quick one keeps its animation.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client where each animation on the window takes `cost()` ms (two looks at the clock around it)
local function slowClock(r, cost)
	local t, inside = 0, false
	r.env.debugprofilestop = function()
		if inside then t = t + cost() end
		inside = not inside
		return t
	end
end

local function plays(win)
	for _, kind in ipairs({ "zoomin", "zoomout" }) do
		local ag = win.wuberAnims and win.wuberAnims[kind]
		if ag and not ag.countedPlay then
			ag.countedPlay = true
			local play = ag.Play
			ag.Play = function(self, ...) win.testPlays = (win.testPlays or 0) + 1 return play(self, ...) end
		end
	end
	local n = win.testPlays or 0
	win.testPlays = 0
	return n
end

local function openClose(w, r, win)
	r.W.UI.Toggle(false)
	local shutAtOnce = not win:IsShown()
	w:advance(1)
	eq(win:IsShown(), false, "closed")
	eq(win:GetAlpha(), 1, "no alpha left behind by the close")
	r.W.UI.Toggle(true)
	eq(win:IsShown(), true, "open at once")
	w:advance(1)
	eq(win:IsShown(), true, "still open")
	eq(win:GetAlpha(), 1, "fully drawn")
	return shutAtOnce
end

local function world()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w, 5)
	local win = r.env.WuberFrame
	openClose(w, r, win)
	w:advance(6) -- (T.HasText looks again after 5 s: a group with zooms in it is made anew once text is there)
	openClose(w, r, win)
	plays(win)
	return w, r, win
end

test("speed: a quick window keeps its opening and closing animation", function()
	local w, r, win = world()
	slowClock(r, function() return 5 end)
	for _ = 1, 3 do openClose(w, r, win) end
	eq(plays(win), 6, "three closes and three opens, all animated")
	T.clean(w)
end)

test("speed: after one very slow opening the window just shows and hides", function()
	local w, r, win = world()
	slowClock(r, function() return 400 end)
	openClose(w, r, win)
	plays(win)
	eq(openClose(w, r, win), true, "it closed at once")
	eq(plays(win), 0, "no animation")
	-- the close and open buttons go on working, and a quick double toggle ends where it should
	r.W.UI.Toggle(false) r.W.UI.Toggle(true)
	w:advance(1)
	eq(win:IsShown(), true, "shut and opened in one moment: open")
	r.W.UI.Toggle(true) r.W.UI.Toggle(false)
	w:advance(1)
	eq(win:IsShown(), false, "shut")
	T.clean(w)
end)

test("speed: many more texts drawn since the last quick opening: the slow one never happens", function()
	local w, r, win = world()
	slowClock(r, function() return 40 end)
	openClose(w, r, win)
	eq(plays(win), 2, "40 ms: animated")
	local n = 0
	for _ in pairs(r.W.Theme.allText) do n = n + 1 end
	local keep = {}
	for i = 1, n * 4 do keep[i] = {} r.W.Theme.allText[keep[i]] = true end
	openClose(w, r, win)
	eq(plays(win), 0, "five times the texts: no animation")
	for i = 1, #keep do r.W.Theme.allText[keep[i]] = nil end
	T.clean(w)
end)

test("speed: a closing that runs when the window turns slow does not shut the next opening", function()
	local w, r, win = world()
	slowClock(r, function() return 400 end)
	r.W.UI.Toggle(false) -- animated, and slow
	w:advance(0.05)
	r.W.UI.Toggle(true)
	w:advance(2)
	eq(win:IsShown(), true, "open")
	eq(win:GetAlpha(), 1, "fully drawn")
	T.clean(w)
end)

test("speed: no clock in the game: the animation stays", function()
	local w, r, win = world()
	r.env.debugprofilestop = nil
	openClose(w, r, win)
	ok(plays(win) >= 1, "animated")
	T.clean(w)
end)

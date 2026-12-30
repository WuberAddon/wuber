-- Design round 2, group B: the black pill comes alive (a ride grows it, words in violet and gold, a click opens the ride).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local function toBox(r) return { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h } end

local function openWindow()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W.UI.state
end

local function ride(r, w, t)
	local base = { id = "r1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	for k, v in pairs(t or {}) do base[k] = v end
	r.W.ride = base
	r.W.UI.Refresh(true)
	w:advance(2)
end

-- (3.0.0) the state in the island's own words (T.Look "island.text"): violet does not read on black in every theme
local function isState(r, fs)
	local a, b, c = fs:GetTextColor()
	local x, y, z = r.W.Theme.RGB(r.W.Theme.Look("island.text"))
	return math.abs(a - x) + math.abs(b - y) + math.abs(c - z) < 0.03
end
local function isGold(fs)
	local a, b, c = fs:GetTextColor()
	return a > 0.9 and b > 0.7 and b < 0.85 and c < 0.35
end

test("d2 b: at rest the pill shows no words and takes no mouse", function()
	local w, r, ui = openWindow()
	local isl = ui.phone.island
	ok(isl:GetWidth() > 0, "positive rest width (" .. tostring(isl:GetWidth()) .. ")")
	ok(not isl.words:IsShown(), "no words")
	ok(not isl:IsMouseEnabled(), "no mouse at rest")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("d2 b: a ride grows the pill; each stage says its two parts in violet and gold", function()
	local w, r, ui = openWindow()
	local isl = ui.phone.island
	local restW = isl:GetWidth()
	local cases = {
		{ { state = "requesting" }, "Finding a driver", nil },
		{ { state = "accepted" }, "Accepted", nil },
		{ { state = "invited" }, "Invited", nil },
		{ { state = "ingroup" }, "Invited", nil },
		{ { state = "summoning" }, "Summoning", nil },
		{ { state = "portal", ritual = { phase = "h", tapped = 1, need = 2 } }, "Portal opening", "1 of 2" },
		{ { state = "summoning", ritual = { phase = "h", tapped = 1, need = 2 } }, "Portal opening", "1 of 2" },
		{ { state = "summoning", summonUp = true, ritual = { phase = "s", tapped = 2, need = 2 } }, "Portal open", "2 of 2" },
		{ { state = "arrived" }, "Arrived", "50s" },
		{ { state = "paying" }, "Arrived", "50s" },
	}
	for _, c in ipairs(cases) do
		ride(r, w, c[1])
		w:advance(2)
		local what = c[1].state .. ": "
		-- (3.0.0) a short word fits beside the little portal without growing
		ok(isl:GetWidth() > restW or c[1].state == "accepted" or #c[2] < 9, what .. "the pill grew (" .. isl:GetWidth() .. " > " .. restW .. ")")
		ok(isl.words:IsShown(), what .. "the words are up")
		eq(isl.state:GetText(), c[2], what .. "the state")
		ok(isState(r, isl.state), what .. "the state in the island's words")
		if c[3] then
			eq(isl.step:GetText(), c[3], what .. "the step or price")
			ok(isGold(isl.step), what .. "gold")
		else
			ok((isl.step:GetText() or "") == "", what .. "no step")
		end
		ok(not isl:IsMouseEnabled(), what .. "the ride is already on screen: no click to take (#24)")
		ok(isl.live:IsShown(), what .. "the little portal")
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("d2 b: an unknown clicker count is never shown as 0 of 0", function()
	local w, r, ui = openWindow()
	local isl = ui.phone.island
	ride(r, w, { state = "portal" })
	eq(isl.state:GetText(), "Portal open", "state only")
	ok((isl.step:GetText() or "") == "", "no step")
	ride(r, w, { state = "portal", ritual = { phase = "h", tapped = 0, need = 0 } })
	ok(not tostring(isl.step:GetText() or ""):find("0 of 0"), "never 0 of 0")
	ride(r, w, { state = "arrived", price = 0 })
	ok((isl.step:GetText() or "") == "", "no price, no gold part")
	T.clean(w)
end)

test("d2 b: the grown pill holds its words and stays clear of the clock and the signal bars, folded and unfolded", function()
	local w, r, ui = openWindow()
	local ph = ui.phone
	for _, wide in ipairs({ false, true }) do
		r.wide = wide
		r.W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
		r.W.UI.Fold.Apply()
		w:advance(1)
		for _, st in ipairs({ { state = "requesting" }, { state = "portal", ritual = { tapped = 1, need = 2 } }, { state = "arrived", price = 123456 } }) do
			ride(r, w, st)
			w:advance(2)
			local isl, clock, sig = H.rect(ph.island), H.rect(ph.clock), H.rect(ph.signal)
			local bar = H.rect(ph.status)
			local what = (wide and "unfolded " or "folded ") .. st.state .. ": "
			ok(E.inside(toBox(isl), toBox(bar), E.K.SLOP), what .. "pill inside status bar")
			local cw, ch = E.inter(toBox(clock), toBox(isl))
			ok(cw <= E.K.SLOP or ch <= E.K.SLOP, what .. "clear of the clock")
			local sw, sh = E.inter(toBox(sig), toBox(isl))
			ok(sw <= E.K.SLOP or sh <= E.K.SLOP, what .. "clear of the signal bars")
			ok(math.abs((isl.l + isl.w / 2) - (bar.l + bar.w / 2)) <= Fit.SLOP, what .. "centred")
			ok(ph.island.state:IsTruncated() ~= true, what .. "state words not truncated")
			if (ph.island.step:GetText() or "") ~= "" then
				ok(ph.island.step:IsTruncated() ~= true, what .. "step words not truncated")
			end
			if st.state == "portal" then eq(ph.island.step:GetText(), "1 of 2", what .. "both parts fit: the count is not dropped") end
		end
	end
	T.clean(w)
end)

test("d2 b: a click on the pill opens the ride from another tab and from Settings", function()
	local w, r, ui = openWindow()
	local UI = r.W.UI
	ride(r, w, { state = "invited" })
	ok(ui.tab == "Ride", "on the Ride tab")
	UI.SelectTab(ui.tabs[#ui.tabs].name)
	w:advance(1)
	ok(ui.tab ~= "Ride", "another tab is up")
	ui.phone.island:Click()
	w:advance(1)
	eq(ui.tab, "Ride", "the click opens the Ride tab")
	UI.OpenSettings()
	w:advance(1)
	ok(ui.settingsOpen, "Settings is open")
	ui.phone.island:Click()
	w:advance(1)
	ok(not ui.settingsOpen, "the click leaves Settings")
	eq(ui.tab, "Ride", "on the Ride tab")
	eq(ui.screen, "found", "on the ride's own screen")
	local tip = ui.phone.island.wuberTip
	eq(tip and tip.title, "Your ride", "tooltip title")
	eq(tip and tip.text, "Click to open your ride.", "tooltip body")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- Issue 24: the pill (Arrived + the fare) took clicks while the ride was already on screen, and the click did nothing visible.
-- The promise: the pill takes a click only where the click shows something new.
test("#24: the pill takes a click only when the click changes what is on screen", function()
	local w, r, ui = openWindow()
	local UI = r.W.UI
	local isl = ui.phone.island
	ride(r, w, { state = "arrived" })
	ok(ui.tab == "Ride" and not ui.settingsOpen, "the ride is on screen")
	ok(not isl:IsMouseEnabled(), "already on the ride: the pill takes no click")
	UI.SelectTab(ui.tabs[#ui.tabs].name)
	w:advance(1)
	ok(ui.tab ~= "Ride", "another tab is up")
	ok(isl:IsMouseEnabled(), "on another tab the pill takes the click")
	isl:Click()
	w:advance(1)
	eq(ui.tab, "Ride", "the click shows the ride")
	ok(not isl:IsMouseEnabled(), "back on the ride: no click again")
	UI.OpenSettings()
	w:advance(1)
	ok(isl:IsMouseEnabled(), "over Settings the pill takes the click")
	isl:Click()
	w:advance(1)
	ok(not ui.settingsOpen and not isl:IsMouseEnabled(), "Settings left, the ride shown, no click again")
	UI.Show("home")
	w:advance(1)
	ok(isl:IsMouseEnabled(), "a look at Home during the ride: the pill takes the click")
	isl:Click()
	w:advance(1)
	ok(not isl:IsMouseEnabled(), "the click went back to the ride")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

-- The rule itself, checked right after each change with no waiting: whenever the pill takes a click the click changes what is
-- on screen, and whenever it does not, a click would have changed nothing.
test("#24: the pill's click is on exactly when it would change the screen (no wait after the change)", function()
	local w, r, ui = openWindow()
	local UI = r.W.UI
	local PhoneMod = r.W.Mod("UI.Phone")
	local isl = ui.phone.island
	local function view() return table.concat({ tostring(ui.tab), tostring(ui.screen), tostring(ui.settingsOpen), tostring(ui.peek) }, "|") end
	local function judge(what)
		local before = view()
		local on = isl:IsMouseEnabled()
		PhoneMod.openRide()
		local changed = view() ~= before
		eq(on, changed, what .. ": the pill takes a click exactly when the click shows something new (" .. before .. " -> " .. view() .. ")")
	end
	for _, st in ipairs({ "accepted", "invited", "summoning", "arrived", "paying" }) do
		ride(r, w, { state = st })
		judge(st .. " on the ride")
		UI.SelectTab(ui.tabs[#ui.tabs].name)
		judge(st .. " on another tab")
		UI.OpenSettings()
		judge(st .. " over Settings")
		UI.Show("home")
		judge(st .. " a look at Home")
		judge(st .. " after the click")
	end
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("d2 b: the pill shrinks back when the ride ends", function()
	local w, r, ui = openWindow()
	local isl = ui.phone.island
	local restW = isl:GetWidth()
	ride(r, w, { state = "summoning" })
	w:advance(2)
	ok(isl:GetWidth() > restW, "grown")
	ride(r, w, { state = "done" })
	w:advance(2)
	eq(isl:GetWidth(), restW, "back to rest width")
	ok(not isl.words:IsShown(), "no words")
	ok(not isl:IsMouseEnabled(), "no mouse")
	T.clean(w)
end)

test("d2 b: reduce motion sets the width at once", function()
	local w, r, ui = openWindow()
	local isl = ui.phone.island
	local restW = isl:GetWidth()
	r.W.Theme.ReduceMotion = function() return true end
	ride(r, w, { state = "requesting" })
	local grown = isl:GetWidth()
	ok(grown > restW, "grown with no time passing")
	ride(r, w, { state = "done" })
	eq(isl:GetWidth(), restW, "and back at once")
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("d2 b: with motion the pill grows over several frames, not at once", function()
	local w, r, ui = openWindow()
	local isl = ui.phone.island
	local restW = isl:GetWidth()
	r.W.db.reduceMotion = false -- with motion (T.ReduceMotion is the theme's own function now: it reads this)
	r.W.ride = { id = "r1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "requesting", at = r.env.GetTime() }
	r.W.UI.UpdateStatusBar()
	local firstW = isl:GetWidth()
	w:advance(1)
	local finalW = isl:GetWidth()
	ok(firstW < finalW, "not full width on the first frame (" .. firstW .. " < " .. finalW .. ")")
	ok(finalW > restW, "grown after a moment")
	T.clean(w)
end)

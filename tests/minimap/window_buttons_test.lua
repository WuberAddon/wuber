-- The wide window reaches the minimap (it lies over the icon, above_window_test): the icon steps aside so that it does not
-- stand where the window's own buttons are (Narrow, Settings and the x).
-- Loaded by tests/run.lua.
local T = ...
local test, ok = T.test, T.ok

local function rect(f)
	local e = f:GetEffectiveScale()
	return { f:GetLeft() * e, f:GetRight() * e, f:GetBottom() * e, f:GetTop() * e }
end
local function meet(a, b) return a[1] < b[2] and a[2] > b[1] and a[3] < b[4] and a[4] > b[3] end
local function fmt(r) return ("%.0f..%.0f x %.0f..%.0f"):format(r[1], r[2], r[3], r[4]) end

-- a player whose window stands with its x on the icon's usual place. wide: a driver with the wide window; else a rider
local function onTheIcon(wide)
	local w = T.newWorld()
	local d = wide and T.driver(w, T.ANA) or w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARRIOR" })
	T.settle(w)
	d.W.db.coach, d.W.db.sizeAsked = true, true
	local env, S = d.env, d.W.UI.state
	local mm = env.WuberMinimapButton
	w:advance(1)
	local home = rect(mm)
	if wide then d.W.UI.Show("drive") else d.W.UI.Toggle(true) end
	w:advance(1)
	if wide then d.W.UI.Fold.Toggle() w:advance(1) end
	local win = env.WuberFrame
	local x, e = rect(S.close), win:GetEffectiveScale()
	local dx, dy = (home[1] + home[2] - x[1] - x[2]) / 2 / e, (home[3] + home[4] - x[3] - x[4]) / 2 / e
	local l, t = win:GetLeft() + dx, win:GetTop() + dy - env.UIParent:GetTop() * env.UIParent:GetEffectiveScale() / e
	return w, d, mm, home, function()
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", l, t)
	end
end

local function clear(d, mm, what)
	local S, r = d.W.UI.state, rect(mm)
	for name, b in pairs({ x = S.close, settings = S.gear, fold = S.phone.fold }) do
		if b and b:IsVisible() then ok(not meet(r, rect(b)), ("%s: the icon %s is clear of %s %s"):format(what, fmt(r), name, fmt(rect(b)))) end
	end
end

test("minimap icon: never stands on the window's own buttons, and goes back to its place when the window shuts", function()
	for _, wide in ipairs({ false, true }) do
		local what = wide and "wide" or "narrow"
		local w, d, mm, home, move = onTheIcon(wide)
		move()
		ok(meet(home, rect(d.W.UI.state.close)), what .. ": control: the x stands where the icon was")
		d:drag(d.W.UI.state.top, 0, 0) -- (the player lets go of the window there)
		w:advance(1)
		ok(meet(home, rect(d.W.UI.state.close)), what .. ": control: and it still does")
		clear(d, mm, what)
		-- shut and opened again: its own place while it is shut, clear again at once
		d:clickOn(d.W.UI.state.close)
		w:advance(1)
		ok(not d.env.WuberFrame:IsShown(), what .. ": the click on the x reaches the x")
		local r = rect(mm)
		ok(math.abs(r[1] - home[1]) < 1 and math.abs(r[3] - home[3]) < 1, ("%s: back at its own place (%s, was %s)"):format(what, fmt(r), fmt(home)))
		T.clean(w)
	end
end)

test("minimap icon: clear of the window's buttons as soon as the window opens over it", function()
	local w, d, mm, home, move = onTheIcon(false)
	move()
	d:drag(d.W.UI.state.top, 0, 0)
	d.W.UI.Toggle(false)
	w:advance(1)
	d.W.UI.Toggle(true)
	w:advance(1)
	ok(d.env.WuberFrame:IsShown() and meet(home, rect(d.W.UI.state.close)), "control: open, its x where the icon was")
	clear(d, mm, "opened")
	T.clean(w)
end)

-- the window lies over the icon's usual place and the player let go of it there
local function covered(wide)
	local w, d, mm, home, move = onTheIcon(wide)
	move()
	d:drag(d.W.UI.state.top, 0, 0)
	w:advance(1)
	ok(meet(home, rect(d.W.UI.state.close)), "control: the x stands where the icon was")
	return w, d, mm, home
end
local function same(a, b) return math.abs(a[1] - b[1]) < 1 and math.abs(a[3] - b[3]) < 1 end

test("minimap icon: stays at its place while the window is open and its buttons are somewhere else", function()
	local w, d, mm, home = onTheIcon(false)
	ok(d.env.WuberFrame:IsShown() and not meet(home, rect(d.W.UI.state.close)), "control: open, away from the icon")
	ok(same(rect(mm), home), "the window opened: " .. fmt(rect(mm)))
	d:drag(d.W.UI.state.top, 30, -30)
	w:advance(1)
	ok(not meet(home, rect(d.W.UI.state.close)), "control: still away")
	ok(same(rect(mm), home), "the window was moved: " .. fmt(rect(mm)))
	T.clean(w)
end)

test("minimap icon: the place the player gave it is never changed by stepping aside: /reload, logout, an error with the window open", function()
	for _, how in ipairs({ "reload", "logout", "error" }) do
		local w, d, mm, home = covered(false)
		ok(not same(rect(mm), home), how .. ": control: it stepped aside")
		ok(d.W.db.minimapAngle == 215, how .. ": the saved place is as it was (" .. tostring(d.W.db.minimapAngle) .. ")")
		if how == "error" then
			-- the icon's own placing breaks while it stands aside
			local x = d.W.UI.state.phone -- (the window: measured first)
			local was = x.GetRect
			rawset(x, "GetRect", function() error("made up for this test") end)
			d.W.Fire("PAGE", "ride")
			w:advance(1)
			ok(tostring(d.W.lastError):find("made up for this test", 1, true), "control: the error happened there: " .. tostring(d.W.lastError))
			rawset(x, "GetRect", was)
			for i = #d.W.errorLog, 1, -1 do d.W.errorLog[i] = nil end
			ok(not same(rect(mm), home) and d.W.db.minimapAngle == 215, "after the error it stands aside as before")
		end
		local d2
		if how == "logout" then
			local saved = w:logout(d)
			d2 = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARRIOR", saved = saved })
		else d2 = w:reload(d) end
		w:advance(2)
		ok(d2.W.db.minimapAngle == 215, how .. ": and after it (" .. tostring(d2.W.db.minimapAngle) .. ")")
		ok(not d2.env.WuberFrame:IsShown(), how .. ": control: the window is shut")
		ok(same(rect(d2.env.WuberMinimapButton), home), how .. ": the icon is back at its place: " .. fmt(rect(d2.env.WuberMinimapButton)))
		T.clean(w)
	end
end)

test("minimap icon: while the player drags it, it follows the pointer and nothing else moves it, also over the window's buttons", function()
	local w, d, mm, home = covered(false)
	local env, S = d.env, d.W.UI.state
	local mx, my = env.Minimap:GetCenter()
	local sc = env.Minimap:GetEffectiveScale()
	mm:GetScript("OnDragStart")(mm)
	d.cursorX, d.cursorY = (home[1] + home[2]) / 2, (home[3] + home[4]) / 2 -- on the x, where it stood
	mm:GetScript("OnUpdate")(mm)
	ok(meet(rect(mm), rect(S.close)), "it follows the pointer over the x: " .. fmt(rect(mm)))
	local held = rect(mm)
	for _, e in ipairs({ { "PAGE", "ride" }, { "WINDOW_DRAG", false }, { "FOLD", true, "ride" }, { "DRIVE" }, { "DRIVERS" } }) do
		d.W.Fire(unpack(e))
		ok(same(rect(mm), held), e[1] .. " leaves it in the player's hand")
	end
	d.cursorX, d.cursorY = mx * sc, (my + 100) * sc -- straight above the minimap's centre
	mm:GetScript("OnUpdate")(mm)
	mm:GetScript("OnDragStop")(mm)
	w:advance(1)
	ok(d.W.db.minimapAngle == 90, "the place is the one the player let go at (" .. tostring(d.W.db.minimapAngle) .. ")")
	T.clean(w)
end)

test("minimap icon: held by another addon, or hidden, it is left alone while the window opens, moves and shuts", function()
	for _, how in ipairs({ "in a frame of its own", "only pinned to it", "hidden by another addon", "hidden in Settings" }) do
		local w, d, mm, _, move = onTheIcon(false)
		local env, S = d.env, d.W.UI.state
		if how == "hidden by another addon" then mm:Hide()
		elseif how == "hidden in Settings" then
			d.W.db.minimapHidden = true
			d.W.Fire("SETTINGS", "minimapHidden")
			w:advance(1)
		else
			local cell = env.CreateFrame("Frame", nil, env.UIParent)
			cell:SetSize(24, 24)
			cell:SetPoint("CENTER", S.close, "CENTER", 0, 0) -- (a strip that lies over the x: not ours to clear up)
			if how == "in a frame of its own" then mm:SetParent(cell) end
			mm:ClearAllPoints()
			mm:SetPoint("CENTER", cell, "CENTER", 0, 0)
		end
		ok(mm:IsShown() == (how:sub(1, 6) ~= "hidden"), how .. ": control")
		local calls = 0
		local set, clear2 = mm.SetPoint, mm.ClearAllPoints
		rawset(mm, "SetPoint", function(...) calls = calls + 1 return set(...) end)
		rawset(mm, "ClearAllPoints", function(...) calls = calls + 1 return clear2(...) end)
		move()
		d:drag(S.top, 0, 0)
		w:advance(1)
		d.W.UI.Toggle(false)
		w:advance(1)
		d.W.UI.Toggle(true)
		w:advance(1)
		ok(calls == 0, how .. ": placed " .. calls .. " times")
		ok(mm:IsShown() == (how:sub(1, 6) ~= "hidden"), how .. ": still as it was, shown or not")
		T.clean(w)
	end
end)

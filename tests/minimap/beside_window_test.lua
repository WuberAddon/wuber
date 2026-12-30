-- The minimap icon stands beside Wuber's open window, not on a corner of it, wherever the minimap has such a place: on a row of the page
-- it looked like a part of that page. Loaded by tests/run.lua.
local T = ...
local test, ok = T.test, T.ok

local function rect(f)
	local e = f:GetEffectiveScale()
	return { f:GetLeft() * e, f:GetRight() * e, f:GetBottom() * e, f:GetTop() * e }
end
local function meet(a, b) return a[1] < b[2] and a[2] > b[1] and a[3] < b[4] and a[4] > b[3] end
local function fmt(r) return ("%.0f..%.0f x %.0f..%.0f"):format(r[1], r[2], r[3], r[4]) end

-- the window with the middle of its right edge on the icon's usual place
local function halfUnder(wide)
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
	if wide and not d.W.UI.Fold.IsUnfolded() then d.W.UI.Fold.Toggle() w:advance(1) end
	local win, e = env.WuberFrame, env.WuberFrame:GetEffectiveScale()
	local box = rect(S.phone)
	local l = win:GetLeft() + ((home[1] + home[2]) / 2 - box[2]) / e
	local t = win:GetTop() + ((home[3] + home[4]) / 2 - (box[3] + box[4]) / 2) / e - env.UIParent:GetTop() * env.UIParent:GetEffectiveScale() / e
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", l, t)
	return w, d, mm, home
end

test("minimap icon: beside the open window, never on its edge, and back at its place when the window shuts", function()
	for _, wide in ipairs({ false, true }) do
		local what = wide and "wide" or "narrow"
		local w, d, mm, home = halfUnder(wide)
		local S = d.W.UI.state
		ok(meet(home, rect(S.phone)), what .. ": control: the window's edge lies on the icon's place")
		ok(not meet(home, rect(S.close)), what .. ": control: its buttons do not")
		d:drag(S.top, 0, 0) -- (the player lets go of the window there)
		w:advance(1)
		ok(meet(home, rect(S.phone)), what .. ": control: and it still does")
		ok(not meet(rect(mm), rect(S.phone)), ("%s: the icon %s is clear of the window %s"):format(what, fmt(rect(mm)), fmt(rect(S.phone))))
		ok(d.W.db.minimapAngle == 215 or d.W.db.minimapAngle == nil, what .. ": the saved place is as it was")
		d.W.UI.Toggle(false)
		w:advance(1)
		local r = rect(mm)
		ok(math.abs(r[1] - home[1]) < 1 and math.abs(r[3] - home[3]) < 1, what .. ": back at its own place: " .. fmt(r))
		T.clean(w)
	end
end)

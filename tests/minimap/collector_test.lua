-- The minimap button and a minimap-button collector addon (decision: leave a collected button to the collector).
-- A collector re-parents the button into its own clipped strip. Wuber must then stop placing it, but while the
-- button is still on the minimap it must sit on the ring, follow a drag, keep the saved angle and step away
-- from the big Drive button.
local T = ...
local test, ok, H = T.test, T.ok, T.H

local function nm(f) return f and f.GetName and (f:GetName() or "?") or tostring(f) end

local function newClient()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(2)
	return w, a, a.env, a.env.WuberMinimapButton
end

local function adopt(env, b)
	local strip = env.CreateFrame("Frame", nil, env.UIParent)
	strip:SetSize(200, 30)
	strip:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -10, -260)
	strip:SetClipsChildren(true)
	local cell = env.CreateFrame("Frame", nil, strip)
	cell:SetSize(24, 24)
	cell:SetPoint("LEFT", strip, "LEFT", 4, 0)
	b:SetParent(cell)
	b:ClearAllPoints()
	b:SetPoint("CENTER", cell, "CENTER", 0, 0)
	return cell
end

-- a stand-in for the big Drive button, right on top of the button's resting spot
local function coverButton(env, b)
	local r = H.rect(b)
	local f = env.CreateFrame("Frame", nil, env.UIParent)
	f:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", r.l - 4, r.b - 4)
	f:SetSize(r.w + 8, r.h + 8)
	f:Show()
	return f
end

test("minimap collector: a collector's re-parenting of the button survives every Wuber refresh", function()
	local w, a, env, b = newClient()
	local cell = adopt(env, b)
	a.W.Drive.SetOpen(true)
	w:advance(1)
	a.W.Drive.SetOpen(false)
	w:advance(12)
	local _, rel = b:GetPoint(1)
	ok(b:GetParent() == cell and rel == cell, "still in the collector's cell (parent " .. nm(b:GetParent()) .. ", anchor " .. nm(rel) .. ")")
	T.clean(w)
end)

test("minimap collector: with no collector the button sits on the ring and follows a drag, saving the angle", function()
	local w, a, env, b = newClient()
	ok(b:GetParent() == env.Minimap, "the button is on the minimap")
	ok(a.W.db.minimapAngle == 215 or a.W.db.minimapAngle == nil, "the default angle")
	local mx, my = env.Minimap:GetCenter()
	local sc = env.Minimap:GetEffectiveScale()
	b:GetScript("OnDragStart")(b)
	a.cursorX, a.cursorY = mx * sc, (my + 100) * sc -- straight above the minimap centre
	b:GetScript("OnUpdate")(b)
	b:GetScript("OnDragStop")(b)
	ok(a.W.db.minimapAngle == 90, "the saved angle follows the cursor (got " .. tostring(a.W.db.minimapAngle) .. ")")
	local br, mr = H.rect(b), H.rect(env.Minimap)
	ok(br.b > mr.b + mr.h / 2, "the button now sits above the minimap centre")
	ok(b:GetParent() == env.Minimap, "still on the minimap")
	w:advance(12)
	ok(a.W.db.minimapAngle == 90, "a refresh keeps the saved angle")
	T.clean(w)
end)

test("minimap collector: on the minimap the button steps away from the big Drive button, without changing the saved angle", function()
	local w, a, env, b = newClient()
	local before = H.rect(b)
	local blocker = coverButton(env, b)
	rawset(env, "WuberDriveButton", blocker)
	a.W.Mod("UI.Minimap").placeMinimap(b)
	local after = H.rect(b)
	ok(after.l ~= before.l or after.b ~= before.b, "the button moved off the covered spot")
	ok(a.W.db.minimapAngle == 215 or a.W.db.minimapAngle == nil, "the saved angle is unchanged")
	T.clean(w)
end)

test("minimap collector: once a collector has the button it no longer steps away or moves", function()
	local w, a, env, b = newClient()
	local blocker = coverButton(env, b)
	local cell = adopt(env, b)
	rawset(env, "WuberDriveButton", blocker)
	local before = H.rect(b)
	a.W.Mod("UI.Minimap").placeMinimap(b)
	w:advance(12)
	local after = H.rect(b)
	local _, rel = b:GetPoint(1)
	ok(rel == cell and after.l == before.l and after.b == before.b, "the button stayed in the collector's cell")
	T.clean(w)
end)

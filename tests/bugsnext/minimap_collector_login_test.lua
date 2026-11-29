-- The minimap button must stay where a minimap-button collector addon put it after login.
-- A collector adopts the button a moment after login (re-parents it into a clipped strip); Wuber's own
-- settle step (0.6 s after the first refresh) and its 10 s refresh then re-anchored it to the minimap ring
-- while it was still parented to the strip, so the icon was cut off and could not be clicked.
local T = ...
local test, ok, H = T.test, T.ok, T.H

local function nm(f) return f and f.GetName and (f:GetName() or "?") or tostring(f) end

local function adopt(env, b)
	local strip = env.CreateFrame("Frame", "CollectorStripTest", env.UIParent)
	strip:SetSize(200, 30)
	strip:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -10, -260)
	strip:SetClipsChildren(true)
	strip:SetFrameStrata("MEDIUM")
	strip:SetFrameLevel(20)
	local cell = env.CreateFrame("Frame", nil, strip)
	cell:SetSize(24, 24)
	cell:SetPoint("LEFT", strip, "LEFT", 4, 0)
	b:SetParent(cell)
	b:ClearAllPoints()
	b:SetPoint("CENTER", cell, "CENTER", 0, 0)
	b:SetSize(24, 24)
	return cell
end

test("minimap login: a collector that adopts the button after login keeps it through the settle step and the 10 s refresh", function()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(0.3)
	local env = a.env
	local b = env.WuberMinimapButton
	ok(b, "the button is built at login")
	ok(b:GetParent() == env.Minimap, "at login the button sits on the minimap")
	local cell = adopt(env, b)
	w:advance(1)
	a.W.Drive.SetOpen(true)
	w:advance(15)
	local _, rel = b:GetPoint(1)
	ok(b:GetParent() == cell, "the collector still owns the button (parent " .. nm(b:GetParent()) .. ")")
	ok(rel == cell, "the button is still anchored in the collector's cell (got " .. nm(rel) .. ")")
	ok(a:topAt(b) == b, "a click on the button reaches it (top " .. nm(a:topAt(b)) .. ")")
	T.clean(w)
end)

test("minimap login: without a collector the button sits on the minimap ring after login and after the refresh", function()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Ratchet", class = "WARLOCK", addons = { "Wuber" } })
	w:advance(15)
	local env = a.env
	local b = env.WuberMinimapButton
	local _, rel = b:GetPoint(1)
	ok(b:GetParent() == env.Minimap and rel == env.Minimap, "parent and anchor are the minimap")
	ok(b:IsVisible(), "the button is shown")
	ok(a:topAt(b) == b, "a click reaches it")
	T.clean(w)
end)

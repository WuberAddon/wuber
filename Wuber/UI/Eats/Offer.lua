-- Module: UI.Eats.Offer
-- Purpose: the Wuber Eats mark beside Wuber's minimap button while a Mage is open for Wuber Eats (the number of Mages; a click opens the
--   order screen), never over the minimap or another addon's button. Nothing is sent: no whisper, chat line or sound.
--   (3.0.0) The cards that came by themselves ("Hungry? A Mage can bring you food.", "Wuber Eats is here") and their switch are gone.
-- API: Mod.Mark, Mod.MarkTip, Mod.RefreshMark
-- Internals: st, call, num, buildMark, placeMark
-- Uses: Eats.Core, Eats.Switch, Eats.Mage, Eats.Order
-- Later: UI.Minimap (WuberMinimapButton): looked up when used
-- Events: listens login, Listen EATS, SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/eats/eats_offer_test.lua
-- From: new in Wuber 2.7.7
--
-- Setting (WuberDB): eatsMark ("Show when Mages are delivering"; default on), under Wuber Eats in Settings.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Offer", { "Eats.Core", "Eats.Switch", "Eats.Mage", "Eats.Order" })
if not Eats.ENABLED then return end
local T = W.Theme

local st = { mark = nil }

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
	return nil
end
local function num(v)
	v = W.Plain(v)
	return type(v) == "number" and v or nil
end

---------------------------------------------------------------------------
-- The mark beside the minimap button
---------------------------------------------------------------------------

function Mod.Mark() return st.mark end

function Mod.MarkTip()
	local n = #Eats.OpenCouriers()
	return W.Plural(n, "Wuber Eats: %d Mage delivering. Click to order.", "Wuber Eats: %d Mages delivering. Click to order.") -- drawn in Wuber's tip card (T.TipShow: wraps)
end

local function buildMark()
	local mm = rawget(_G, "Minimap")
	if type(mm) ~= "table" then return nil end
	-- (3.0.0) a part of Wuber's own button: an addon that gathers the minimap's buttons (EllesmereUI) took the mark for one more
	local f = CreateFrame("Button", "WuberEatsMinimapMark", rawget(_G, "WuberMinimapButton") or mm)
	f:SetSize(22, 22)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(9)
	f:RegisterForClicks("LeftButtonUp")
	f.mark = Eats.Mark(f, 22)
	f.mark:SetAllPoints(f)
	-- the number of Mages on a badge above the mark (a frame of its own: the mark is a child frame, drawn over f's own regions)
	-- (sized to hold the number's whole line height in every language, so the text never runs out of it)
	f.badge = CreateFrame("Frame", nil, f)
	f.badge:SetSize(20, 20)
	f.badge:SetPoint("CENTER", f, "BOTTOMRIGHT", -6, 8)
	f.badge:SetFrameLevel((tonumber((f:GetFrameLevel())) or 9) + 3)
	f.countBg = T.Circle(f.badge, 13, "gold", "ARTWORK", 0)
	f.countBg:SetPoint("CENTER", f.badge, "CENTER", 0, 0)
	f.count = T.Text(f.badge, "caption", "ink", "CENTER", "bold", "OVERLAY")
	f.count:SetPoint("CENTER", f.badge, "CENTER", 0, 0)
	f:SetScript("OnClick", function() Eats.Safe("offer-mark", function() Eats.OpenOrder(nil) end) end)
	f:SetScript("OnEnter", function(self) W.Safe("offer-mark-tip", T.TipShow, self, "Wuber Eats", { { Mod.MarkTip(), "white" } }, "ANCHOR_LEFT") end)
	f:SetScript("OnLeave", function(self) W.Safe("offer-mark-tip", T.TipHide, self) end)
	f:Hide()
	return f
end

-- a frame's box in UIParent units (l, r, b, t) or nil
local function box(f)
	if type(f) ~= "table" or type(f.GetLeft) ~= "function" then return nil end
	local l, r, t, b = num(call(f.GetLeft, f)), num(call(f.GetRight, f)), num(call(f.GetTop, f)), num(call(f.GetBottom, f))
	if not (l and r and t and b) then return nil end
	local fs, us = num(call(f.GetEffectiveScale, f)) or 1, num(call(UIParent.GetEffectiveScale, UIParent)) or 1
	local k = us > 0 and fs / us or 1
	return { l * k, r * k, b * k, t * k }
end
local function hits(a, b) return a[1] < b[2] and b[1] < a[2] and a[3] < b[4] and b[3] < a[4] end

-- the small buttons round the minimap (other addons' buttons, the game's own): what the mark must never cover
local function smallNeighbours(mark, btn)
	local out = {}
	for _, holder in ipairs({ rawget(_G, "Minimap"), rawget(_G, "MinimapCluster") }) do
		if type(holder) == "table" and type(holder.GetChildren) == "function" then
			for _, kid in ipairs({ holder:GetChildren() }) do
				if kid ~= mark and kid ~= btn and W.Plain(call(kid.IsShown, kid)) == true then
					local w, h = num(call(kid.GetWidth, kid)) or 0, num(call(kid.GetHeight, kid)) or 0
					if w > 0 and h > 0 and w <= 64 and h <= 64 then
						local b = box(kid)
						if b then out[#out + 1] = b end
					end
				end
			end
		end
	end
	return out
end

-- beside Wuber's minimap button, outward from the minimap's middle (never over the round minimap), turned a little either
-- way when another button or the screen's edge is there; false when no place is clear
local function placeMark(f)
	local mm, btn = rawget(_G, "Minimap"), rawget(_G, "WuberMinimapButton")
	if type(mm) ~= "table" or type(btn) ~= "table" then return false end
	if W.Plain(call(btn.IsShown, btn)) ~= true or call(btn.GetParent, btn) ~= mm then return false end
	local bx, by = call(btn.GetCenter, btn)
	local mx, my = call(mm.GetCenter, mm)
	bx, by, mx, my = num(bx), num(by), num(mx), num(my)
	if not (bx and by and mx and my) then return false end
	local dx, dy = bx - mx, by - my
	local rb = math.sqrt(dx * dx + dy * dy)
	if rb < 1 then return false end
	local fw = num(call(f.GetWidth, f)) or 22
	local bw = num(call(btn.GetWidth, btn)) or 32
	local r = math.max(rb + bw / 2 + fw / 2 + 2, (num(call(mm.GetWidth, mm)) or 140) / 2 + fw / 2 + 2)
	local base = math.atan2(dy, dx)
	local sw, sh = num(call(UIParent.GetWidth, UIParent)) or 0, num(call(UIParent.GetHeight, UIParent)) or 0
	local others = smallNeighbours(f, btn)
	others[#others + 1] = box(btn) -- (its square too: the corners of the two never touch)
	for _, out in ipairs({ 0, 6, 12 }) do
		for _, deg in ipairs({ 0, 15, -15, 30, -30, 45, -45, 60, -60 }) do
			local a = base + math.rad(deg)
			f:ClearAllPoints()
			f:SetPoint("CENTER", mm, "CENTER", math.cos(a) * (r + out), math.sin(a) * (r + out))
			local b = box(f)
			local clear = b ~= nil and b[1] >= 0 and b[3] >= 0 and (sw <= 0 or b[2] <= sw) and (sh <= 0 or b[4] <= sh)
			if clear then
				for _, o in ipairs(others) do
					if hits(b, o) then clear = false break end
				end
			end
			if clear then return true end
		end
	end
	return false
end

local function openCount()
	if Eats.OpenCourierCount then return Eats.OpenCourierCount() end
	return #Eats.OpenCouriers()
end

function Mod.RefreshMark(n)
	n = n or openCount()
	local want = n > 0 and W.db ~= nil and W.db.eatsMark ~= false and Eats.IsOn() and call(Eats.IsMage) ~= true
		and not W.db.minimapHidden
	local f = st.mark
	if not want then
		if f then f:Hide() end
		return
	end
	f = f or buildMark()
	st.mark = f
	if not f then return end
	f.count:SetText(tostring(n))
	local round = math.max(13, math.ceil(T.FitWidth(f.count, tostring(n))) + 5) -- (two figures stay inside it)
	f.countBg:SetSize(round, round)
	if placeMark(f) then f:Show() else f:Hide() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

W.OnLogin(function()
	W.Every(5, function() Eats.Safe("offer-tick", Mod.RefreshMark) end)
end)
W.Listen("EATS", function(what)
	if what == "off" then
		W.Safe("offer-eats", Mod.RefreshMark, 0)
	elseif what == "couriers" then
		Eats.Safe("offer-eats", Mod.RefreshMark)
	end
end)
W.Listen("SETTINGS", function()
	if Eats.broken then
		W.Safe("offer-settings", Mod.RefreshMark, 0)
	else
		Eats.Safe("offer-settings", Mod.RefreshMark)
	end
end)

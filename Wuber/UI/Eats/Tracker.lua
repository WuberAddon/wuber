-- Module: UI.Eats.Tracker
-- Purpose: Wuber Eats (2.6.0), the map on an accepted order. The buyer's order status (Eats.TrackerDraw, called by
--   UI.Eats.Shop under the status): the courier tag (the Mage's name and title), a map strip made by UI.Rider.HomeMap's
--   panel builder (Mod.NewPanel) with a Mage pin at the Mage's last real reported position (the panel's driver pin look,
--   tinted; no new art), the buyer's own spot and the straight route dots (W.Map.RouteOnPanel); under it one line for
--   the pin's state (Eats.PinView: "Last seen %s ago", "Your Mage's position stopped arriving.", "Your Mage is in %s",
--   the boat line, "Position not shared by the game here"), the honest estimate line (no joke number) and the joke a
--   real fact allows (Eats.TrackJoke). The Mage's console (Eats.DrawTrack fills console.track): the buyer's pin, the
--   same estimate line; (2.9.2) when the pin cannot be placed on the strip, the buyer line ("<buyer> is in <zone>", or near
--   a place) and the compass line with the yards instead (Eats.FindLines / PinView). Alpha and translation only: no frame that holds text is ever scaled. Under Reduce motion the
--   route dots stand still (UI.Map.Route); under Effects Off no route is drawn. No trail footprints.
-- API: Eats.TrackerDraw, Eats.DrawTrack
-- Internals: PANEL_H, GAP, build, newPin, line, route, courierText, draw
-- Uses: Eats.Core, Eats.Switch, Eats.Track, UI.Rider.HomeMap
-- Later: UI.Eats.Shop (the buyer's status), UI.Eats.Console (console.track)
-- Events: listens (none: the card and the console redraw on EATS, and Eats.Track fires "track")
-- Standalone: no
-- Test: tests/eats/pin_test.lua
-- From: new in Wuber 2.6.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Tracker", { "Eats.Core", "Eats.Switch", "Eats.Track", "UI.Rider.HomeMap" })
if not Eats.ENABLED then return end
local T = W.Theme
local HM = W.Mod("UI.Rider.HomeMap")

local PANEL_H, GAP = 150, 8

-- the panel's driver pin look (a ring, a tinted dot, the glyph), the Mage's tint; its tip names who it is
local function newPin(tr)
	local m = tr.panel
	local p = CreateFrame("Button", nil, m.dots)
	p:SetSize(22, 22)
	p.halo = T.Tex(p, "glow", "BACKGROUND")
	p.halo:SetSize(48, 48)
	p.halo:SetPoint("CENTER", p, "CENTER")
	p.halo:SetVertexColor(T.RGB("glow", 0.6))
	T.Try(p.halo, "SetBlendMode", "ADD")
	p.ring = T.Circle(p, 20, "white", "ARTWORK", 0)
	p.ring:SetPoint("CENTER", p, "CENTER")
	p.dot = T.Circle(p, 14, "glow", "ARTWORK", 1)
	p.dot:SetPoint("CENTER", p, "CENTER")
	p.glyph = T.Icon(p, "summon", 10, "white", "OVERLAY")
	p.glyph:SetPoint("CENTER", p, "CENTER")
	p:SetFrameLevel((tonumber((m.dots:GetFrameLevel())) or 0) + 6)
	p:SetScript("OnEnter", function(self)
		Eats.Safe("pin-tip", function()
			local id = tr.id
			if tr.role == "buyer" then
				local first, second = Eats.PinTip(id)
				if first then T.TipShow(self, first, { { second, "glow" } }, "ANCHOR_RIGHT") end
			elseif tr.buyerName then
				T.TipShow(self, W.ShowName(tostring(tr.buyerName), "rider", "as"), {}, "ANCHOR_RIGHT")
			end
		end)
	end)
	p:SetScript("OnLeave", function(self) T.TipHide(self) end)
	p:Hide()
	return p
end

local function build(holder, inner, role)
	local f = CreateFrame("Frame", nil, holder)
	f:SetSize(inner, 1)
	local tr = { frame = f, role = role, inner = inner }
	tr.courier = T.Para(f, "sub", "white", inner, "medium")
	tr.panel = HM.NewPanel(f, { w = inner, h = PANEL_H })
	tr.pin = newPin(tr)
	tr.status = T.Para(f, "sub", "muted", inner)
	tr.estimate = T.Para(f, "sub", "white", inner)
	tr.joke = T.Para(f, "sub", "muted", inner)
	f:Hide()
	return tr
end

-- one T.Para line under the last (both sides: it wraps inside the frame), or hidden; returns the y below it
local function line(tr, fs, text, y)
	if not text or text == "" then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", tr.frame, "TOPLEFT", 0, -y)
	fs:SetPoint("TOPRIGHT", tr.frame, "TOPRIGHT", 0, -y)
	local h = fs:SetPara(text)
	fs:Show()
	return y + h + GAP
end

-- the straight route dots from this client's spot to the pin (none under Effects Off; Reduce motion: they stand still)
local function route(tr, lay, x, y)
	local M = W.Map
	local m = tr.panel
	local fxOff = type(W.db) == "table" and W.db.fx == "off"
	if not (M and type(M.RouteOnPanel) == "function") then return end
	if fxOff or not (lay and lay.px and lay.py and x and y) then
		if type(M.HideRouteOnPanel) == "function" then M.HideRouteOnPanel(m) end
		return
	end
	local w, h = tr.inner, PANEL_H
	local function frac(px, py)
		return { math.max(0.03, math.min(0.97, (lay.ox + px * lay.cw) / w)), math.max(0.05, math.min(0.95, (py * lay.ch - lay.up) / h)) }
	end
	M.RouteOnPanel(m, frac(lay.px, lay.py), frac(x, y), { level = 3 })
end

-- the courier tag: the Mage's name and title (the rank its beacon carries)
local function courierText(o)
	local name = W.ShowName(tostring(o.mageName or "?"), "mage", "as")
	local rank
	for _, c in ipairs(type(Eats.Couriers) == "function" and Eats.Couriers() or {}) do
		if c.key == o.mage then rank = c.rank end
	end
	local title = rank and type(Eats.TitleName) == "function" and Eats.TitleName(rank) or nil
	if not title then return name end
	return name .. " \194\183 " .. title
end

local function draw(tr, o)
	tr.id, tr.buyerName = o.id, o.buyerName
	local buyer = tr.role == "buyer"
	local y = 0
	y = line(tr, tr.courier, buyer and courierText(o) or nil, y)
	local m = tr.panel
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", tr.frame, "TOPLEFT", 0, -y)
	m:Show()
	local lay = HM.UpdatePanel(m)
	local v = Eats.PinView(o.id)
	local placed = lay and (v.state == "shown" or v.state == "faded") and v.map == lay.mapID and v.x and v.y
	if placed then
		tr.pin:ClearAllPoints()
		tr.pin:SetPoint("CENTER", m.canvas, "TOPLEFT", v.x * lay.cw, -v.y * lay.ch)
		tr.pin:SetAlpha(v.alpha or 1)
		tr.pin:Show()
		route(tr, lay, v.x, v.y)
	else
		tr.pin:Hide()
		route(tr, nil)
	end
	y = y + PANEL_H + GAP
	local now = W.Num(GetTime and GetTime()) or 0
	local posAge = now - (o.acceptedAt or 0)
	local awaitingPos = not buyer and not placed and (v.state == "none" or v.state == "wait")
	if awaitingPos and posAge < 4.5 and tr.posGraceId ~= o.id and W.After then
		tr.posGraceId = o.id
		W.After(math.max(0.1, 4.5 - posAge + 0.05), function()
			if Eats.IsOn() and type(Eats.RefreshConsole) == "function" then
				Eats.Safe("pos-grace", Eats.RefreshConsole)
			end
		end)
	end
	local noBuyerPos = awaitingPos and posAge >= 4.5
	-- (2.9.2) the Mage, the pin not on the strip: where the buyer is (zone, place) and the compass line with yards
	local where, heading = nil, nil
	if not buyer and not placed and v.state ~= "hidden" then
		if type(Eats.FindLines) == "function" then where, heading = Eats.FindLines(o.id) end
		where = where or v.line
		heading = heading or v.heading
	end
	local status = Eats.TrackLine(o.id) or (buyer and v.line) or where or (noBuyerPos and W.L["Position not shared by the game here"]) or nil -- drawn by a T.Para line (wraps; the console grows)
	y = line(tr, tr.status, status, y)
	y = line(tr, tr.estimate, heading or Eats.EstimateText(o.id), y)
	local _, joke = nil, nil
	if buyer then _, joke = Eats.TrackJoke(o.id) end
	y = line(tr, tr.joke, joke, y)
	tr.frame:SetHeight(math.max(1, y - GAP))
	tr.frame:Show()
	return y - GAP
end

-- Eats.TrackerDraw(holder, inner, y) -> the y below the tracker in the buyer's status (y itself while the latest order
-- is not accepted: nothing shows); kind: "food" (the default) or "portal". Made once per holder (holder.wuberEatsTracker).
function Eats.TrackerDraw(holder, inner, y, kind)
	y = tonumber(y) or 0
	if type(holder) ~= "table" then return y end
	local tr = holder.wuberEatsTracker
	local o = type(Eats.MyOrder) == "function" and Eats.MyOrder(kind or "food") or nil
	if not (o and o.state == "accepted") then
		if tr then
			tr.frame:Hide()
			tr.pin:Hide()
			route(tr, nil)
		end
		return y
	end
	if not tr then
		tr = build(holder, tonumber(inner) or 300, "buyer")
		holder.wuberEatsTracker = tr
	end
	tr.frame:ClearAllPoints()
	tr.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
	local ok, h = Eats.Safe("tracker", draw, tr, o)
	if not ok then
		tr.frame:Hide()
		return y
	end
	return y + h + GAP
end

-- Eats.DrawTrack(holder, inner): console.track on the Mage's console: shown and sized for the Mage's accepted order
-- (the buyer's pin, the estimate line), hidden when there is none
function Eats.DrawTrack(holder, inner, kind)
	kind = kind or "food"
	if type(holder) ~= "table" then return end
	local o = type(Eats.ActiveOrder) == "function" and Eats.ActiveOrder(kind) or nil
	if not o then
		for _, x in ipairs(type(Eats.Offers) == "function" and Eats.Offers(kind) or {}) do
			if x.state == "accepted" and not o then o = x end
		end
	end
	local tr = holder.wuberEatsTrack
	if not o then
		if tr then
			tr.pin:Hide()
			route(tr, nil)
		end
		holder:Hide()
		return
	end
	if not tr then
		tr = build(holder, tonumber(inner) or 300, "mage")
		holder.wuberEatsTrack = tr
	end
	tr.frame:ClearAllPoints()
	tr.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	local ok, h = Eats.Safe("console-track", draw, tr, o)
	if not ok then
		holder:Hide()
		return
	end
	holder:SetSize(tonumber(inner) or 300, math.max(1, h))
	holder:Show()
end

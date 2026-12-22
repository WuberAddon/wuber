-- Module: UI.Eats.Tracker
-- Purpose: Wuber Eats, the map of an order on its way. On the buyer's order (Eats.TrackerDraw, called by UI.Eats.Shop): the Mage's name and
--   title, a strip of map with the courier at the Mage's last real reported position, the buyer's own spot and the straight dots between
--   them, how far and how long (an honest estimate) and the joke a real fact allows. On the Mage's console (Eats.DrawTrack fills
--   console.track): the same for the buyer. When the other one is not on this map the words say where they are, and no map is
--   drawn. Nothing that holds words is ever drawn bigger or smaller. Under Reduce motion the dots stand still (UI.Map.Route); with
--   effects off there are none.
-- API: Mod.Data, Eats.TrackerDraw, Eats.DrawTrack
-- Internals: GRACE, EDGE, MAP_H, GAP, whereIs, mineToBring, newPin, build, paint, dots, draw
-- Uses: Eats.Core, Eats.Switch, Eats.Track, UI.Rider.HomeMap, UI.Eats.Card
-- Later: UI.Eats.Shop (the buyer's order), UI.Eats.Console (console.track, Eats.RefreshConsole)
-- Events: listens (none: the card and the console redraw on EATS, and Eats.Track fires "track")
-- Standalone: no
-- Test: tests/eats/pin_test.lua
-- Also tested in: tests/v3_eats/data_test.lua, tests/v3_eats/card_test.lua, tests/eats/find_buyer_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Tracker", { "Eats.Core", "Eats.Switch", "Eats.Track", "UI.Rider.HomeMap", "UI.Eats.Card" })
if not Eats.ENABLED then return end
local T = W.Theme
local HM = W.Mod("UI.Rider.HomeMap")
local Look = W.Mod("UI.Eats.Card") -- (the courier's face)
local GAP = 8 -- under it, for the screens that stack their parts by hand

-- where the other one is (Eats.PinView only looks, whatever tools/marks.lua makes of its name)
local function whereIs(id) return Eats.PinView(id) end

-- [data]
-- The order on its way, for the buyer (arg.role "buyer") or the Mage who brings it ("mage"): no id, no order on its way.
--   name, title        the Mage's name and title (the buyer sees them)
--   pin                { map, x, y, alpha }: where the other one was last seen; nil: not known
--   line               what there is to say about that place, wherever it is drawn
--   away, heading      said instead when the pin is not on this map: where the other one is, and which way
--   estimate, joke     how far and how long; and the joke a real fact allows
--   asking             the Mage only: no place yet, and it is too early to say that there will be none
local GRACE = 4.5 -- seconds a buyer's first position may take
local FIELDS = { "id", "name", "title", "line", "away", "heading", "estimate", "joke", "asking" }

local function mineToBring()
	local o = Eats.ActiveOrder()
	if o then return o end
	for _, x in ipairs(Eats.Offers()) do if x.state == "accepted" then return x end end
	return nil
end

function Mod.Data(arg, out)
	out = out or {}
	for _, k in ipairs(FIELDS) do out[k] = nil end
	local buyer = arg.role == "buyer"
	local o
	if buyer then o = Eats.MyOrder() else o = mineToBring() end
	if not o or buyer and o.state ~= "accepted" then
		out.pin = nil
		return out
	end
	local v = whereIs(o.id)
	out.id = o.id
	if (v.state == "shown" or v.state == "faded") and v.x and v.y then
		local pin = out.pin or {}
		pin.map, pin.x, pin.y, pin.alpha = v.map, v.x, v.y, v.alpha or 1
		out.pin = pin
	else
		out.pin = nil
	end
	out.line, out.estimate = Eats.TrackLine(o.id), Eats.EstimateText(o.id)
	if buyer then
		out.name = W.ShowName(tostring(o.mageName or "?"), "mage", "as")
		for _, c in ipairs(Eats.Couriers()) do
			if c.key == o.mage and c.rank then out.title = Eats.TitleName(c.rank) end
		end
		out.line = out.line or v.line
		local _, joke = Eats.TrackJoke(o.id)
		out.joke = joke
		return out
	end
	out.name = o.buyerName and W.ShowName(tostring(o.buyerName), "rider", "as") or nil
	if v.state ~= "hidden" then
		local where, heading = Eats.FindLines(o.id)
		out.away, out.heading = where or v.line, heading or v.heading
	end
	if v.state == "none" or v.state == "wait" then
		local left = GRACE - ((W.Num(GetTime()) or 0) - (o.acceptedAt or 0))
		if left > 0 then out.asking = left else out.away = out.away or W.L["Position not shared by the game here"] end -- (a T.Para line: it wraps)
	end
	return out
end
-- [draw]
local EDGE = 17 -- a pin stays this far inside the strip, whole: one further away stands at the edge, on its side
local MAP_H = 96 -- a strip: in the narrow window how far and how long still show under it
-- the other one on the map: the buyer sees the courier's face, the Mage a rider's dot
local function newPin(m, buyer)
	local p = CreateFrame("Button", nil, m.dots)
	p:SetSize(28, 28)
	p.halo = T.Tex(p, "glow", "BACKGROUND")
	p.halo:SetSize(56, 56)
	p.halo:SetPoint("CENTER", p, "CENTER", 0, 0)
	T.Try(p.halo, "SetBlendMode", "ADD")
	local function light() p.halo:SetVertexColor(T.RGB("glow", 0.6)) end
	light()
	T.OnTheme(p, light)
	p.ring = T.Circle(p, buyer and 28 or 22, buyer and "accent" or "white", "ARTWORK", 0)
	p.ring:SetPoint("CENTER", p, "CENTER", 0, 0)
	if buyer then
		p.face = Look.Mark(p, 24)
		p.face:SetPoint("CENTER", p, "CENTER", 0, 0)
	else
		p.dot = T.Circle(p, 16, "accent", "ARTWORK", 1)
		p.dot:SetPoint("CENTER", p, "CENTER", 0, 0)
	end
	p:SetFrameLevel((tonumber((m.dots:GetFrameLevel())) or 0) + 6)
	p:SetScript("OnLeave", function(self) T.TipHide(self) end)
	p:Hide()
	return p
end

local function build(holder, inner, role)
	local f = CreateFrame("Frame", nil, holder)
	f:SetSize(inner, 1)
	local tr = { frame = f, role = role, inner = inner, data = {}, asks = { role = role } }
	local c = T.Column(f, { pad = 0, gap = "gap.small" })
	tr.courier = c:Add(T.Text(c.body, "body", "white", "LEFT", "bold"))
	tr.title = c:Add(T.Text(c.body, "caption", "quiet", "LEFT", "regular"), { gap = 0 })
	-- the strip goes from one side of the card to the other, so it needs no corners of its own
	local over = T.Look("pad.card") - 1
	tr.map = c:Add(CreateFrame("Frame", nil, c.body), { gap = "gap.usual" })
	tr.map:SetSize(inner, MAP_H + T.Look("gap.small")) -- (and the air under it, whichever line comes next)
	tr.panel = HM.NewPanel(tr.map, { w = inner + 2 * over, h = MAP_H })
	tr.panel:ClearAllPoints()
	tr.panel:SetPoint("TOPLEFT", tr.map, "TOPLEFT", -over, 0)
	tr.panel.shade:Hide() -- (no words on it: nothing to darken)
	tr.pin = newPin(tr.panel, role == "buyer")
	tr.status = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"))
	tr.estimate = c:Add(T.Text(c.body, "sub", "white", "LEFT", "medium"))
	tr.joke = c:Add(T.Text(c.body, "sub", "quiet", "LEFT", "regular"))
	return tr
end

-- d as Mod.Data says; lay: how the map lies in its strip (nil: no map here) -> the height
local function paint(tr, d, lay)
	local pin = d.pin and lay and d.pin.map == lay.mapID and d.pin or nil
	local status, estimate = d.line, d.estimate
	if not pin then status, estimate = d.line or d.away, d.heading or d.estimate end
	-- a map that can't show the other one has nothing to say, once words do
	tr.map:SetShown(pin ~= nil or status == nil)
	if pin then
		tr.pin:ClearAllPoints()
		local x = math.max(EDGE, math.min(tr.panel.mapW - EDGE, lay.ox + pin.x * lay.cw)) - lay.ox
		local y = math.max(EDGE, math.min(MAP_H - EDGE, pin.y * lay.ch - lay.up)) + lay.up
		tr.pin:SetPoint("CENTER", tr.panel.canvas, "TOPLEFT", x, -y)
		tr.pin:SetAlpha(pin.alpha)
	end
	tr.pin:SetShown(pin ~= nil)
	-- (where the other one is comes first: strong while no map shows it)
	tr.status:SetTextColor(T.RGB(pin and "quiet" or "white"))
	for part, words in pairs({ courier = tr.role == "buyer" and d.name or "", title = d.title or "", status = status or "", estimate = estimate or "", joke = d.joke or "" }) do
		tr[part]:SetText(words)
		tr[part]:SetShown(words ~= "")
	end
	tr.frame:Show()
	return tr.frame:Fit(tr.inner), pin
end
-- [end]

-- the straight dots from this client's own spot to the pin; none with effects off (Reduce motion: they stand still)
local function dots(tr, lay, pin)
	local m, map = tr.panel, W.Map
	if not (pin and lay.px and lay.py) or W.db.fx == "off" then return map.HideRouteOnPanel(m) end
	local w = m.mapW
	local function at(x, y)
		return { math.max(0.03, math.min(0.97, (lay.ox + x * lay.cw) / w)), math.max(0.05, math.min(0.95, (y * lay.ch - lay.up) / MAP_H)) }
	end
	map.RouteOnPanel(m, at(lay.px, lay.py), at(pin.x, pin.y), { level = 3 })
end

-- the tracker in this holder (made once, holder[field]) for the state now -> its height, nil: no order on its way
local function draw(holder, field, inner, role)
	local tr = holder[field]
	local d = Mod.Data(tr and tr.asks or { role = role }, tr and tr.data)
	if not d.id then
		if tr then
			tr.frame:Hide()
			tr.pin:Hide()
			dots(tr)
		end
		return nil
	end
	if not tr then
		tr = build(holder, inner, role)
		holder[field] = tr
		tr.pin:SetScript("OnEnter", function(self)
			Eats.Safe("pin-tip", function()
				if role == "mage" then
					if tr.data.name then T.TipShow(self, tr.data.name, {}, "ANCHOR_RIGHT") end
					return
				end
				local first, second = Eats.PinTip(tr.data.id)
				if first then T.TipShow(self, first, { { second, "glow" } }, "ANCHOR_RIGHT") end
			end)
		end)
	end
	tr.data, tr.id = d, d.id
	tr.map:Show()
	local lay = HM.UpdatePanel(tr.panel)
	local h, pin = paint(tr, d, lay)
	dots(tr, lay, pin)
	-- the buyer's place may come a moment after the yes: once more when that moment is over
	if d.asking and not pin and tr.askedFor ~= d.id then
		tr.askedFor = d.id
		W.After(d.asking + 0.05, function() if Eats.IsOn() then Eats.Safe("pos-grace", Eats.RefreshConsole) end end)
	end
	return h
end

-- Eats.TrackerDraw(holder, inner, y) -> the y below the tracker on the buyer's order (y itself while no order is on its way: nothing
-- shows). holder.wuberEatsTracker = { id (the order's), frame, panel, pin, courier, title, status, estimate, joke }
function Eats.TrackerDraw(holder, inner, y)
	y = tonumber(y) or 0
	if type(holder) ~= "table" then return y end
	local ok, h = Eats.Safe("tracker", draw, holder, "wuberEatsTracker", tonumber(inner) or 300, "buyer")
	local tr = holder.wuberEatsTracker
	if not (ok and h) then
		if tr then tr.frame:Hide() end
		return y
	end
	tr.frame:ClearAllPoints()
	tr.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
	return y + h + GAP
end

-- Eats.DrawTrack(holder, inner): console.track on the Mage's console, shown and sized for the order the Mage brings (holder.wuberEatsTrack,
-- as above), hidden when there is none
function Eats.DrawTrack(holder, inner)
	if type(holder) ~= "table" then return end
	inner = tonumber(inner) or 300
	local ok, h = Eats.Safe("console-track", draw, holder, "wuberEatsTrack", inner, "mage")
	if not (ok and h) then return holder:Hide() end
	holder.wuberEatsTrack.frame:ClearAllPoints()
	holder.wuberEatsTrack.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	holder:SetSize(inner, math.max(1, h))
	holder:Show()
end

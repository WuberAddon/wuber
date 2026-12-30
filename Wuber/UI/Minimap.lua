-- Module: UI.Minimap
-- Purpose: The minimap button (UI.FlashMinimap, UI.RefreshMinimap, UI.MayPause).
-- API: UI.MayPause, UI.FlashMinimap, UI.RefreshMinimap, UI.PlaceMinimap
-- Internals: Data, TipLines ([data]); Soon (the lights and the Drive tab's mark, once a second at most); buildMinimap, placeMinimap, refreshMinimap, hookDriveButton, watchStandIn (another addon's button in place of Wuber's)
-- Uses: UI.Kit
-- Later: UI.Driver.Demand (ridersLooking, ridersLookingTipLine, run time), UI.Window (syncDriveTabMark, run time)
-- Events: listens On PLAYER_REGEN_ENABLED, Listen DRIVE, FOLD, the big button's place (DR.Button.onPlace); fires (none)
-- Standalone: no
-- Test: tests/ui/minimap_test.lua
-- From: UI.lua 4962-5095 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Minimap", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local N = KitMod.N
local call = KitMod.call
local rideActive = KitMod.rideActive
local rideView = KitMod.rideView
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local ui = KitMod.ui
local T = W.Theme
local A = T.Animate
local UI = W.UI

-- [data]
-- Whether this character may pause the crew (not a helper: review #17)
function UI.MayPause()
	local D = W.Driver
	if type(D) == "table" and type(D.CanPause) == "function" then return call(D.CanPause) ~= false end
	local DR = W.Drive
	return not (type(DR) == "table" and type(DR.Role) == "function" and call(DR.Role) == "helper")
end

local function isDriving()
	local DR = W.Drive
	return type(DR) == "table" and type(DR.IsOpen) == "function" and call(DR.IsOpen) == true
end

local function placeKey(dest)
	if type(dest) ~= "string" or dest == "" then return "" end
	return type(W.PlaceKey) == "function" and W.PlaceKey(dest) or dest:lower()
end

local function usualPlaceKey()
	local u = type(W.Usual) == "function" and call(W.Usual, true) or nil
	if type(u) == "table" then return placeKey(u.dest) end
	return ""
end

local function isWatchedPlace(dest)
	return type(W.IsWatched) == "function" and call(W.IsWatched, dest) == true
end

-- Up to two best open places (usual first, then watched, then list order), per place the driver whose fare is the one to name (W.LowerFare).
local function bestPlacesLine(list)
	local uKey = usualPlaceKey()
	local best, order = {}, {}
	for _, d in ipairs(list or {}) do
		if d.state == "open" then
			local pk = placeKey(d.dest)
			if pk ~= "" then
				local cur = best[pk]
				if not cur then
					best[pk] = d
					order[#order + 1] = pk
				elseif N(d.price) and W.LowerFare(d, cur) then
					best[pk] = d
				end
			end
		end
	end
	local t1, t2, t3 = {}, {}, {}
	for _, pk in ipairs(order) do
		local d = best[pk]
		local label = W.PlaceLabel(d.dest) .. " " .. W.Money(d.price)
		if uKey ~= "" and pk == uKey then t1[#t1 + 1] = label
		elseif isWatchedPlace(d.dest) then t2[#t2 + 1] = label
		else t3[#t3 + 1] = label end
	end
	local out = {}
	for _, group in ipairs({ t1, t2, t3 }) do
		for _, label in ipairs(group) do
			out[#out + 1] = label
			if #out == 2 then return table.concat(out, " · ") end
		end
	end
	if #out == 0 then return nil end
	return table.concat(out, " · ")
end

-- a Warlock who is not driving: how many riders asked and looked in the last 10 minutes ("20+" where the counter stops)
local function askedLines()
	local BZ = W.BusyZones
	if isDriving() or type(W.IsWarlock) ~= "function" or call(W.IsWarlock) ~= true then return {} end
	local s = type(BZ) == "table" and type(BZ.Summary) == "function" and call(BZ.Summary) or nil
	if type(s) ~= "table" or not N(s.riders) or s.riders < 1 then return {} end
	local out, asking, checking = {}, N(s.asking) or 0, N(s.checking) or 0
	local cap = s.capped == true and BZ.MAX or math.huge
	if asking > 0 then
		out[1] = { asking >= cap and W.Plural(asking, "%d+ riders asked for a summon in the last 10 minutes", "%d+ riders asked for a summon in the last 10 minutes")
			or W.Plural(asking, "%d rider asked for a summon in the last 10 minutes", "%d riders asked for a summon in the last 10 minutes"), "white" }
	end
	if checking > 0 then
		out[#out + 1] = { checking >= cap and W.Plural(checking, "%d+ Wuber players checked for drivers", "%d+ Wuber players checked for drivers")
			or W.Plural(checking, "%d Wuber player checked for drivers", "%d Wuber players checked for drivers"), asking > 0 and "muted" or "white" }
	end
	return out
end

-- where the player put it: degrees round the minimap
local function savedAngle() return N(W.db and W.db.minimapAngle) or 215 end

local function hidden() return W.db ~= nil and W.db.minimapHidden and true or false end

-- "magenta": the summon is up, "gold": the driver's click is due
local function pulseNow()
	local rv = rideView()
	if rv and rv.portalUp then
		-- (HUNT-46) the summon's magenta pulse comes back whenever the window is shut
		if not UI.IsShown() then return "magenta" end
	elseif UI.DriveWantsClick and UI.DriveWantsClick() == true and not (UI.IsShown() and ui.tab == "Drive") then
		return "gold" -- the driver: while the big button has a click for you (and the console isn't showing)
	end
	return nil
end

-- What the button shows now: open (somebody drives), wanted (riders look and nobody drives), count (open drivers to the player's
-- usual or watched places, with the bell for any driver on all it would ring for, 0 while driving), pulse ("magenta": the summon is up, "gold": the driver's click is due).
local function data()
	local open, count, driving, uKey, any = false, 0, isDriving(), nil, nil
	local drivers = UI.Drivers(nil, "rows") -- (a view of every driver heard, for three lights, was most of what a heard driver cost)
	for _, d in ipairs(drivers) do
		if d.state == "open" then
			open = true
			if not driving then
				uKey = uKey or usualPlaceKey()
				if any == nil then any = isWatchedPlace(W.WATCH_ANY) end
				if (uKey ~= "" and placeKey(d.dest) == uKey) or isWatchedPlace(d.dest) or any and call(W.AnyBellRings, d) == true then count = count + 1 end
			end
		end
	end
	local dm = W.Mod("UI.Driver.Demand")
	-- (the list just read is handed on: ridersLooking would read the same drivers again)
	local wanted = type(dm) == "table" and type(dm.ridersLooking) == "function" and call(dm.ridersLooking, drivers) ~= nil
	return { open = open, wanted = wanted, count = count, pulse = pulseNow() }
end

-- the lines of its tip: { words, colour } or words
local function tipLines()
	local lines = {}
	local list = UI.Drivers()
	local open = 0
	for _, d in ipairs(list) do if d.state == "open" then open = open + 1 end end
	local seenLine = nil
	if open == 0 then
		local DL = W.DriverList
		local seen = type(DL) == "table" and type(DL.SeenToday) == "function" and call(DL.SeenToday) or nil
		if type(seen) == "table" and seen[1] and seen[1].place then
			seenLine = W.Lf("No driver open. Seen earlier: %s.", W.PlaceLabel(seen[1].place))
		end
	end
	if seenLine then
		lines[#lines + 1] = { seenLine, "white" }
	else
		lines[#lines + 1] = { W.Plural(open, "%d driver open now", "%d drivers open now"), "white" }
	end
	local places = bestPlacesLine(list)
	if places then lines[#lines + 1] = { places, "white" } end
	local rv = rideView()
	if rideActive(rv) then lines[#lines + 1] = { W.Lf("Your ride: %s to %s", rv.short, W.PlaceLabel(rv.dest)), "glow" } end
	local drive = UI.DriveSummary and UI.DriveSummary()
	if drive then lines[#lines + 1] = { drive, "white" } end
	local dm = W.Mod("UI.Driver.Demand")
	local wantedLine = type(dm) == "table" and type(dm.ridersLookingTipLine) == "function" and call(dm.ridersLookingTipLine) or nil
	if wantedLine then lines[#lines + 1] = { wantedLine, "gold" } end
	for _, line in ipairs(askedLines()) do lines[#lines + 1] = line end
	if call(W.Advanced) == false then
		lines[#lines + 1] = W.L["Left-click: open or close. Drag: move."]
		if not isDriving() then
			local TipLine = W.L["Right-click: sell summons with Wuber"]
			lines[#lines + 1] = TipLine
		end
	else
		if UI.MayPause() and type(W.Drive) == "table" and type(W.Drive.IsOpen) == "function" and call(W.Drive.IsOpen) == true then
			lines[#lines + 1] = W.L["Left-click: open or close. Right-click: your driver console. Shift-right-click: pause or resume driving. Drag: move."]
		else
			lines[#lines + 1] = W.L["Left-click: open or close. Right-click: your driver console. Drag: move."]
		end
	end
	return lines
end

-- [acts]
local function saveAngle(deg)
	if W.db then W.db.minimapAngle = deg end
end

local function click(self, which)
	if which ~= "RightButton" then return UI.Toggle(nil, self) end
	local DR = W.Drive
	-- (helpers don't pause: only the crew's Warlocks do, review #17)
	if call(IsShiftKeyDown) == true and type(DR) == "table" and type(DR.SetPaused) == "function" and isDriving() and UI.MayPause() then
		local paused = call(DR.IsPaused) == true
		call(DR.SetPaused, not paused)
		UI.Toast(paused and W.L["Resumed: inviting riders again"] or W.L["Paused: no new invites"], "info")
	elseif not UI.Show("drive") and not UI.NeedsRestart() then UI.Toast(W.L["Driving isn't available here"], "info") end
end

-- The icon shares its layer (MEDIUM) with the floating big button: it looks for a clear place again each
-- time the button is placed (DR.Button.onPlace, chained as Console.lua and Mini.lua do), not only on the DRIVE
-- and FOLD events, so the button floating onto the icon's place (the window shut, a size of 2.2) is never left
-- under the icon until the next event or the 0.6 s settle.
local function hookDriveButton(place)
	local DR = W.Drive
	local B = type(DR) == "table" and DR.Button
	if type(B) ~= "table" or B.wuberMinimapHook then return end
	local before = B.onPlace
	B.onPlace = function(...)
		if type(before) == "function" then pcall(before, ...) end
		W.Safe("minimap", place)
	end
	B.wuberMinimapHook = true
end

-- [draw]
local function shownFrame(name)
	local f = rawget(_G, name)
	if type(f) == "table" and type(f.IsVisible) == "function" and f:IsVisible() then return f end
	return nil
end

local function boxOf(f, ue)
	if not f then return nil end
	local l, bt, w, h = f:GetRect()
	l, bt, w, h = N(l), N(bt), N(w), N(h)
	local e = N(f:GetEffectiveScale())
	if not (l and bt and w and h and e) then return nil end
	local k = e / ue
	return l * k, (l + w) * k, bt * k, (bt + h) * k
end

-- (3.0.0) the row of the open window's own buttons (Wide, Settings and the x), as one box: the icon lies above the window, and
-- the wide window reaches the minimap, so it must not stand on them
local function headBox(ue)
	local l, r, b, t
	for i = 1, 3 do
		local f = i == 1 and ui.close or i == 2 and ui.gear or i == 3 and ui.phone and ui.phone.fold
		if f and f:IsVisible() then
			local x1, x2, y1, y2 = boxOf(f, ue)
			if x1 then l, r, b, t = math.min(l or x1, x1), math.max(r or x2, x2), math.min(b or y1, y1), math.max(t or y2, y2) end
		end
	end
	return l, r, b, t
end

-- what the icon steps away from: four numbers (left, right, bottom, top) a frame, the same table every time
local walls, wallN = {}, 0
local function wall(l, r, b, t)
	if not l then return end
	walls[wallN + 1], walls[wallN + 2], walls[wallN + 3], walls[wallN + 4] = l, r, b, t
	wallN = wallN + 4
end

-- where on the minimap's edge the icon stands: from the middle, for a turn of deg. (3.0.0) A UI addon that makes the minimap square
-- says so with GetMinimapShape: then it follows the square's sides, with the corners a little cut, as other addons' buttons do
local function onEdge(deg, r)
	local rad = math.rad(deg)
	local x, y = math.cos(rad), math.sin(rad)
	if call(rawget(_G, "GetMinimapShape")) == "SQUARE" then
		x, y = math.max(-1, math.min(1, x * 1.29)), math.max(-1, math.min(1, y * 1.29))
	end
	return x * r, y * r
end

local function clearAt(deg, checkScreen, cx0, cy0, rk, hw, hh, sw, sh)
	local cx, cy = onEdge(deg, rk)
	cx, cy = cx0 + cx, cy0 + cy
	local b1, b2, b3, b4 = cx - hw, cx + hw, cy - hh, cy + hh
	if checkScreen and (b1 < 0 or b2 > sw or b3 < 0 or b4 > sh) then return false end
	for i = 1, wallN, 4 do
		if b1 < walls[i + 1] and b2 > walls[i] and b3 < walls[i + 3] and b4 > walls[i + 2] then return false end
	end
	return true
end
-- the clear angle nearest to baseDeg, or nil
local function clearDeg(baseDeg, ...)
	if clearAt(baseDeg, ...) then return baseDeg end
	for step = 15, 180, 15 do
		if clearAt(baseDeg + step, ...) then return baseDeg + step end
		if step < 180 and clearAt(baseDeg - step, ...) then return baseDeg - step end
	end
	return nil
end

local function dodgeAngle(b, baseDeg, r)
	if type(InCombatLockdown) == "function" and call(InCombatLockdown) == true then return baseDeg end
	if type(UIParent) ~= "table" then return baseDeg end
	-- with neither drive frame nor the window on screen there is nothing to step away from: measure nothing
	local drive, mini = shownFrame("WuberDriveButton"), shownFrame("WuberDriveMini")
	local win = ui.win and ui.win:IsVisible()
	if not (drive or mini or win) then return baseDeg end
	local ue = N(UIParent:GetEffectiveScale())
	local sw, sh = UIParent:GetSize()
	sw, sh = N(sw), N(sh)
	local me = N(Minimap:GetEffectiveScale())
	local mx, my = Minimap:GetCenter()
	mx, my = N(mx), N(my)
	if not (ue and ue > 0 and sw and sh and me and me > 0 and mx and my) then return baseDeg end
	local k = me / ue
	local bw, bh = b:GetSize()
	local hw, hh = ((N(bw) or 32) * k) / 2, ((N(bh) or 32) * k) / 2
	local cx0, cy0, rk = mx * k, my * k, r * k
	wallN = 0
	wall(boxOf(drive, ue))
	wall(boxOf(mini, ue))
	local bars = wallN
	if win then
		-- (3.0.0) beside the whole window, where the minimap has such a place: on a row of it the icon looks like a part of the page
		wall(boxOf(ui.phone or ui.win, ue))
		local deg = clearDeg(baseDeg, true, cx0, cy0, rk, hw, hh, sw, sh)
		if deg then return deg end
		wallN = bars -- (the window lies over the whole minimap: the icon stays on it, off its buttons)
		wall(headBox(ue))
	end
	if wallN == 0 then return baseDeg end
	return clearDeg(baseDeg, true, cx0, cy0, rk, hw, hh, sw, sh) or clearDeg(baseDeg, false, cx0, cy0, rk, hw, hh, sw, sh) or baseDeg
end

local function placeMinimap(b)
	if not (b and type(Minimap) == "table") then return end
	-- a minimap-button collector may have taken the button into its own strip: leave it where the collector put it
	if type(b.GetParent) == "function" and b:GetParent() ~= Minimap then return end
	-- (3.0.0) the same for one that only pinned it to a frame of its own, and for a hidden button (its setting, another addon)
	local _, rel = b:GetPoint(1)
	if (rel and rel ~= Minimap or not b:IsShown()) and not b.dragging then return end
	if not b.dragging and type(InCombatLockdown) == "function" and call(InCombatLockdown) == true then return end
	local baseDeg = savedAngle()
	local r = ((N(Minimap:GetWidth()) or 140) / 2) + 10
	local deg = b.dragging and baseDeg or dodgeAngle(b, baseDeg, r)
	-- (placed again on every big-button place, see hookDriveButton) the same spot and still on the minimap: nothing to move
	local x, y = onEdge(deg, r)
	local at = ("%.2f:%.2f"):format(x, y)
	if b.wuberAt == at and rel == Minimap then return end
	b.wuberAt = at
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

-- (the big button was placed) unless the player holds the button right now
local function placeAgain()
	if ui.minimap and not ui.minimap.dragging then placeMinimap(ui.minimap) end
end

local function dragTick(self)
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	mx, my, x, y, scale = N(mx), N(my), N(x), N(y), N(scale)
	if not (mx and my and x and y and scale and scale > 0) then return end
	saveAngle(math.floor(math.deg(math.atan2(y / scale - my, x / scale - mx)) + 0.5))
	placeMinimap(self)
end

local function onDragUpdate(self)
	local ok = pcall(dragTick, self)
	if not ok then
		self.dragging = nil
		self:SetScript("OnUpdate", nil)
	end
end

-- Wuber's sign: a small portal in a lit rim (2.9.5's coin until the game was restarted: the new pictures are not there yet). It
-- stands still, so it costs nothing, and turns while the mouse is on it or the button calls the player (turnFace).
local function drawFace(b)
	b.shadow = T.Circle(b, 38, { 0, 0, 0, 0.5 }, "BACKGROUND")
	b.shadow:SetPoint("CENTER", b, "CENTER", 0, -1)
	if T.HasArt() and type(W.FX) == "table" and type(W.FX.Portal) == "function" then
		b.portal = W.FX.Portal(b, 28, { disc = true })
	end
	if b.portal then
		b.face = T.Circle(b, 32, "accent", "ARTWORK")
		b.portal:SetPoint("CENTER", b, "CENTER")
		b.portal:Stop()
	else
		b.face = T.Tex(b, "minimap", "ARTWORK")
		b.face:SetSize(30, 30)
	end
	b.face:SetPoint("CENTER", b, "CENTER")
end
local function turnFace(b)
	if not b.portal then return end
	local want = b.pulse.running and b.pulseColour or b.hover:IsShown() and "hover" or nil
	if b.turns == want then return end
	b.turns = want
	local calls = want ~= "hover" and want or nil
	b.face:SetVertexColor(T.RGB(calls or "accent"))
	b.portal:Set({ colour = calls or false, hot = calls and 0.6 or false })
	if want then b.portal:Play() else b.portal:Stop() end
end

-- a small light on a dark rim, so that it reads on any map: answers the light and its rim
local RIM = { 0.04, 0.03, 0.09, 0.9 }
local function light(b, size, colour, sub)
	local rim = T.Circle(b.signs, size + 4, RIM, "BORDER", sub)
	local dot = T.Circle(b.signs, size, colour, "ARTWORK", sub)
	rim:SetPoint("CENTER", dot, "CENTER")
	dot:Hide()
	rim:Hide()
	return dot, rim
end
-- what lies on the face: the ring under the mouse, the light at the upper right, the number at the lower right
local function drawSigns(b)
	b.signs = CreateFrame("Frame", nil, b)
	b.signs:SetAllPoints(b)
	b.signs:EnableMouse(false)
	b.signs:SetFrameLevel(b:GetFrameLevel() + 4)
	b.hover = T.Tex(b.signs, "ring", "BACKGROUND")
	b.hover:SetSize(34, 34)
	b.hover:SetPoint("CENTER", b, "CENTER")
	b.hover:SetVertexColor(T.RGB("glow"))
	b.hover:Hide()
	b.badge, b.badgeRim = light(b, 9, "glow", 1)
	b.badge:SetPoint("TOPRIGHT", b, "TOPRIGHT", 1, 1)
	b.wantedDot, b.wantedRim = light(b, 9, "gold", 3)
	b.wantedDot:SetPoint("TOPRIGHT", b, "TOPRIGHT", 1, 1)
end
local function drawCount(b, count)
	if count > 0 and not b.countBg then
		b.countBg, b.countRim = light(b, 15, "glow", 4)
		b.countBg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -1)
		b.count = T.Text(b.signs, "caption", "ink", "CENTER", "bold", "OVERLAY")
		b.count:SetPoint("CENTER", b.countBg, "CENTER", 0, 0)
	end
	if not b.countBg then return end
	for _, part in ipairs({ b.countBg, b.countRim, b.count }) do setShown(part, count > 0) end
	if count > 0 then b.count:SetText(tostring(count)) end
end

-- another theme: every part takes its colour of the new one at once (the portal paints itself)
local function newTheme(b)
	for part, colour in pairs({ hover = "glow", badge = "glow", wantedDot = "gold", countBg = "glow" }) do
		if b[part] then b[part]:SetVertexColor(T.RGB(colour)) end
	end
	if b.pulseColour then b.pulse:SetColor(b.pulseColour) end
	b.turns = false -- (not what turnFace would answer: it paints the rim again)
	turnFace(b)
end

local function showTip(on) T.TipShow(on, "Wuber", tipLines(), "ANCHOR_LEFT") end -- (design 4) Wuber's own tip card, beside the button

-- (3.0.0) Leatrix Plus can hide the minimap buttons of other addons and put one of its own there for each, up to 16 s after login. Its
-- tip on the one for Wuber says nothing about Wuber: Wuber's own stands there instead. A click on it reaches Wuber's button already.
local STAND_IN = "LeaPlusCustomIcon_WuberMinimapButton"
local function takeStandIn(lib)
	if Mod.standIn then return end
	local b = call(lib.GetMinimapButton, lib, STAND_IN)
	if type(b) ~= "table" or type(b.HookScript) ~= "function" then return end
	Mod.standIn = b
	b:HookScript("OnEnter", function(self)
		W.Safe("minimap", function()
			local theirs = GameTooltip
			if theirs:IsOwned(self) then theirs:Hide() end
			showTip(self)
		end)
	end)
	b:HookScript("OnLeave", function(self) W.Safe("minimap", T.TipHide, self) end)
end
local function watchStandIn()
	local stub = rawget(_G, "LibStub")
	local lib = type(stub) == "table" and type(stub.GetLibrary) == "function" and call(stub.GetLibrary, stub, "LibDBIcon-1.0", true) or nil
	if type(lib) ~= "table" or type(lib.GetMinimapButton) ~= "function" then return end
	takeStandIn(lib)
	if Mod.standIn or type(lib.RegisterCallback) ~= "function" then return end
	-- (a moment later: the button is announced before its own tip is put on, and the last one to come is the one that shows)
	call(lib.RegisterCallback, Mod, "LibDBIcon_IconCreated", function(_, _, name)
		if name == STAND_IN then W.After(0, function() takeStandIn(lib) end) end
	end)
end

local STILL = { running = false } -- the pulse until the button first calls the player: its rings are 23 KB nobody needs at login

local function buildMinimap()
	if ui.minimap or type(Minimap) ~= "table" then return end
	local b = CreateFrame("Button", "WuberMinimapButton", Minimap)
	ui.minimap = b
	b:SetSize(32, 32)
	-- (3.0.0) in the layer of every other button round the minimap, under Wuber's window (HIGH): where the window reaches the minimap
	-- it covers the icon. Above it (DIALOG) the icon lay over the rows and cards of the wide window, as if it were a part of them
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	ui.minimapButton = b
	drawFace(b)
	drawSigns(b)
	b.pulse = STILL
	T.OnTheme(b, newTheme)
	safeScript(b, "OnClick", click)
	safeScript(b, "OnDragStart", function(self)
		self.dragging = true
		self:SetScript("OnUpdate", onDragUpdate)
	end)
	safeScript(b, "OnDragStop", function(self)
		self.dragging = nil
		self:SetScript("OnUpdate", nil)
		placeMinimap(self)
	end)
	safeScript(b, "OnEnter", function(self)
		self.hover:Show()
		turnFace(self)
		showTip(self)
	end)
	safeScript(b, "OnLeave", function(self)
		self.hover:Hide()
		turnFace(self)
		T.TipHide(self)
	end)
	hookDriveButton(placeAgain)
	placeMinimap(b)
	if hidden() then b:Hide() end
end

-- Pulses the minimap button: magenta while the summon is up and the window is closed, gold
-- (colour "gold") while the big driver button has a click for you.
function UI.FlashMinimap(on, colour)
	local b = ui.minimap
	if not b then return end
	if on then
		colour = colour or "magenta"
		if b.pulse == STILL then b.pulse = A.Pulse(b, { size = 64, colour = colour, alpha = 0.8, period = 1.2, rings = 2, start = false }) end
		if b.pulseColour ~= colour then
			b.pulseColour = colour
			b.pulse:SetColor(colour)
		end
		if not b.pulse.running then b.pulse:Start() end
	elseif b.pulse.running then
		b.pulse:Stop()
	end
	turnFace(b)
end

local settlePending = false
local function settlePlace()
	settlePending = false
	placeAgain()
end

local function schedulePlace()
	placeAgain()
	if not settlePending and type(W.After) == "function" then
		settlePending = true
		W.After(0.6, settlePlace)
	end
end

local function refreshMinimap()
	local b = ui.minimap
	if not b then return end
	hookDriveButton(placeAgain)
	if not b.dragging then schedulePlace() end
	local d = data()
	Mod.wantedNow = d.wanted -- the Drive tab's mark takes it (Mod.Soon), the same question a moment later
	setShown(b.badge, d.open)
	setShown(b.badgeRim, d.open)
	setShown(b.wantedDot, d.wanted)
	setShown(b.wantedRim, d.wanted)
	drawCount(b, d.count)
	UI.FlashMinimap(d.pulse ~= nil, d.pulse)
end
-- [end]

UI.RefreshMinimap = function() W.Safe("minimap", refreshMinimap) end

-- (3.0.3) The lights, the number and the Drive tab's mark for what comes many times a second on a busy evening (a driver heard, a rider
-- asking, a redraw of the window): read once a second at most, and not twice for one driver. The pulse calls the player: it never waits.
local LIGHTS_EVERY = 1
local lights = KitMod.Calm(LIGHTS_EVERY, function()
	Mod.wantedNow = nil
	UI.RefreshMinimap()
	local mark = W.Mod("UI.Window")
	if type(mark) == "table" and type(mark.syncDriveTabMark) == "function" then pcall(mark.syncDriveTabMark, Mod.wantedNow) end
	Mod.wantedNow = nil
end)
local function pulseAgain()
	local pulse = pulseNow()
	UI.FlashMinimap(pulse ~= nil, pulse)
end
function Mod.Soon()
	if ui.minimap then W.Safe("minimap", pulseAgain) end
	lights()
end

UI.PlaceMinimap = schedulePlace -- (3.0.0) Window.lua: the window opened

W.OnLogin(watchStandIn)
W.Listen("DRIVE", schedulePlace)
W.Listen("FOLD", schedulePlace)
W.Listen("PAGE", schedulePlace)
W.Listen("WINDOW_DRAG", function(on) if not on then schedulePlace() end end)
W.Listen("DRIVERS", Mod.Soon)
W.Listen("SETTINGS", UI.RefreshMinimap)
W.On("PLAYER_REGEN_ENABLED", schedulePlace)

-- internals other modules use (bound at load by later modules, or called late)
Mod.Data = data
Mod.TipLines = tipLines
Mod.buildMinimap = buildMinimap
Mod.placeMinimap = placeMinimap
Mod.refreshMinimap = refreshMinimap

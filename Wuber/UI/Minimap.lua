-- Module: UI.Minimap
-- Purpose: The minimap button (UI.FlashMinimap, UI.RefreshMinimap, UI.MayPause).
-- API: UI.MayPause, UI.FlashMinimap, UI.RefreshMinimap
-- Internals: Data, TipLines ([data]); buildMinimap, placeMinimap, refreshMinimap, hookDriveButton
-- Uses: UI.Kit
-- Later: UI.Window (tabShown, run time), UI.Driver.Demand (ridersLooking, ridersLookingTipLine, run time)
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

-- Up to two best open places (usual first, then watched, then list order), cheapest driver per place.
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
				elseif (N(d.price) or math.huge) < (N(cur.price) or math.huge) then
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

-- What the button shows now: open (somebody drives), wanted (riders look and nobody drives), count (open drivers to the player's
-- usual or watched places, 0 while driving), pulse ("magenta": the summon is up, "gold": the driver's click is due).
local function data()
	local open, count, driving, uKey = false, 0, isDriving(), nil
	local drivers = UI.Drivers(nil, "any")
	for _, d in ipairs(drivers) do
		if d.state == "open" then
			open = true
			if not driving then
				uKey = uKey or usualPlaceKey()
				if (uKey ~= "" and placeKey(d.dest) == uKey) or isWatchedPlace(d.dest) then count = count + 1 end
			end
		end
	end
	local dm = W.Mod("UI.Driver.Demand")
	-- (the list just read is handed on: ridersLooking would read the same drivers again)
	local wanted = type(dm) == "table" and type(dm.ridersLooking) == "function" and call(dm.ridersLooking, drivers) ~= nil
	local rv, pulse = rideView(), nil
	if rv and rv.portalUp then
		-- (HUNT-46) the summon's magenta pulse comes back whenever the window is shut
		if not UI.IsShown() then pulse = "magenta" end
	elseif UI.DriveWantsClick and UI.DriveWantsClick() == true and not (UI.IsShown() and ui.tab == "Drive") then
		pulse = "gold" -- the driver: while the big button has a click for you (and the console isn't showing)
	end
	return { open = open, wanted = wanted, count = count, pulse = pulse }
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
		local wm = W.Mod("UI.Window")
		if not isDriving() and type(wm) == "table" and type(wm.tabShown) == "function" and wm.tabShown("Drive") then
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

-- The icon lies above the floating big button (DIALOG over its MEDIUM): it looks for a clear place again each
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

local function clearAt(deg, checkScreen, cx0, cy0, rk, hw, hh, sw, sh, d1, d2, d3, d4, m1, m2, m3, m4)
	local rad = math.rad(deg)
	local cx = cx0 + math.cos(rad) * rk
	local cy = cy0 + math.sin(rad) * rk
	local b1, b2, b3, b4 = cx - hw, cx + hw, cy - hh, cy + hh
	if checkScreen and (b1 < 0 or b2 > sw or b3 < 0 or b4 > sh) then return false end
	if d1 and b1 < d2 and b2 > d1 and b3 < d4 and b4 > d3 then return false end
	if m1 and b1 < m2 and b2 > m1 and b3 < m4 and b4 > m3 then return false end
	return true
end

local function dodgeAngle(b, baseDeg, r)
	if type(InCombatLockdown) == "function" and call(InCombatLockdown) == true then return baseDeg end
	if type(UIParent) ~= "table" then return baseDeg end
	-- with neither drive frame on screen there is nothing to step away from: measure nothing
	local drive, mini = shownFrame("WuberDriveButton"), shownFrame("WuberDriveMini")
	if not (drive or mini) then return baseDeg end
	local ue = N(UIParent:GetEffectiveScale())
	local sw, sh = UIParent:GetSize()
	sw, sh = N(sw), N(sh)
	local me = N(Minimap:GetEffectiveScale())
	local mx, my = Minimap:GetCenter()
	mx, my = N(mx), N(my)
	if not (ue and ue > 0 and sw and sh and me and me > 0 and mx and my) then return baseDeg end
	local d1, d2, d3, d4 = boxOf(drive, ue)
	local m1, m2, m3, m4 = boxOf(mini, ue)
	if not (d1 or m1) then return baseDeg end
	local k = me / ue
	local bw, bh = b:GetSize()
	local hw, hh = ((N(bw) or 32) * k) / 2, ((N(bh) or 32) * k) / 2
	local cx0, cy0 = mx * k, my * k
	local rk = r * k
	if clearAt(baseDeg, true, cx0, cy0, rk, hw, hh, sw, sh, d1, d2, d3, d4, m1, m2, m3, m4) then return baseDeg end
	for step = 15, 180, 15 do
		if clearAt(baseDeg + step, true, cx0, cy0, rk, hw, hh, sw, sh, d1, d2, d3, d4, m1, m2, m3, m4) then return baseDeg + step end
		if step < 180 and clearAt(baseDeg - step, true, cx0, cy0, rk, hw, hh, sw, sh, d1, d2, d3, d4, m1, m2, m3, m4) then return baseDeg - step end
	end
	for step = 0, 180, 15 do
		if clearAt(baseDeg + step, false, cx0, cy0, rk, hw, hh, sw, sh, d1, d2, d3, d4, m1, m2, m3, m4) then return baseDeg + step end
		if step > 0 and step < 180 and clearAt(baseDeg - step, false, cx0, cy0, rk, hw, hh, sw, sh, d1, d2, d3, d4, m1, m2, m3, m4) then return baseDeg - step end
	end
	return baseDeg
end

local function placeMinimap(b)
	if not (b and type(Minimap) == "table") then return end
	-- a minimap-button collector may have taken the button into its own strip: leave it where the collector put it
	if type(b.GetParent) == "function" and b:GetParent() ~= Minimap then return end
	if not b.dragging and type(InCombatLockdown) == "function" and call(InCombatLockdown) == true then return end
	local baseDeg = savedAngle()
	local r = ((N(Minimap:GetWidth()) or 140) / 2) + 10
	local deg = b.dragging and baseDeg or dodgeAngle(b, baseDeg, r)
	-- (placed again on every big-button place, see hookDriveButton) the same spot and still on the minimap: nothing to move
	local at = ("%.2f:%.2f"):format(deg, r)
	local _, rel = b:GetPoint(1)
	if b.wuberAt == at and rel == Minimap then return end
	b.wuberAt = at
	local angle = math.rad(deg)
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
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

local STILL = { running = false } -- the pulse until the button first calls the player: its rings are 23 KB nobody needs at login

local function buildMinimap()
	if ui.minimap or type(Minimap) ~= "table" then return end
	local b = CreateFrame("Button", "WuberMinimapButton", Minimap)
	ui.minimap = b
	b:SetSize(32, 32)
	-- above the window (HIGH): a window dragged over the minimap must not swallow the click that closes it
	b:SetFrameStrata("DIALOG")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	ui.minimapButton = b
	drawFace(b)
	drawSigns(b)
	b.pulse = STILL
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
		T.TipShow(self, "Wuber", tipLines(), "ANCHOR_LEFT") -- (design 4) Wuber's own tip card, beside the button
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
	Mod.wantedNow = d.wanted -- UI.RefreshNow takes it for the Drive tab's mark, the same question a moment later
	setShown(b.badge, d.open)
	setShown(b.badgeRim, d.open)
	setShown(b.wantedDot, d.wanted)
	setShown(b.wantedRim, d.wanted)
	drawCount(b, d.count)
	UI.FlashMinimap(d.pulse ~= nil, d.pulse)
end
-- [end]

UI.RefreshMinimap = function() W.Safe("minimap", refreshMinimap) end

W.Listen("DRIVE", schedulePlace)
W.Listen("FOLD", schedulePlace)
W.Listen("DRIVERS", UI.RefreshMinimap)
W.Listen("SETTINGS", UI.RefreshMinimap)
W.On("PLAYER_REGEN_ENABLED", schedulePlace)

-- internals other modules use (bound at load by later modules, or called late)
Mod.Data = data
Mod.TipLines = tipLines
Mod.buildMinimap = buildMinimap
Mod.placeMinimap = placeMinimap
Mod.refreshMinimap = refreshMinimap

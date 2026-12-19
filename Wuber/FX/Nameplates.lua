-- Module: FX.Nameplates
-- Purpose: crowns and badges over heads, and the mouse-over tooltip line (was Nameplates.lua).
-- API: W.Plates (2.6.5: P.CastPortalOn, P.CastPortalOff, P.CastPortalUpdate, P.CastPortal: the warlock's portal;
--   P.BeamOn, P.BeamOff, P.Beam: the rider beamed up; 2.8.1/2.8.2 BALLER MODE: W.BallerMark, W.BallerMarked,
--   W.BallerMarkLeft, P.BallerSweep, P.BallerEnsureSelf, P.BallerSelf, P.BallerSelfTicking, P.BallerRestore, P.MarkTop, P.StackBottom,
--   P.SelfShadesUp: the Gold Aviator Shades and the one over-head stack; 2.9.0 GLOW UP: P.GlowSweep, P.GlowSelf,
--   P.GlowHolder, P.GlowCount, P.GlowReleaseAll, P.GLOW, and the stack's "glow" layer)
-- Internals: hook slot emblem (set by FX.Emblem: the Pioneers' emblems follow the same plates)
-- Uses: Theme.Widgets
--   (T.PioneerLook, T.PioneerBadge, T.PIONEER are read at run time)
-- Later: (none)
-- Events: listens On NAME_PLATE_UNIT_ADDED, On NAME_PLATE_UNIT_REMOVED, On PLAYER_ENTERING_WORLD, Listen
--   SETTINGS, Listen DRIVERS, Listen RITUAL, Listen RIDE, Listen DRIVE_RITUAL, Listen DRIVE_GLOW, Listen RIDE_GLOW, On PLAYER_REGEN_DISABLED, On
--   PLAYER_REGEN_ENABLED, login;
--   fires (none)
-- Standalone: no
-- Test: tests/fx/nameplates_test.lua
-- From: Nameplates.lua 1-481 (Wuber 2.2.1)
--
-- Wuber: crowns and badges over heads. The founder's characters (W.CREATOR) get the spinning
-- crown above their nameplate; known Wuber drivers with a fresh beacon get their badge. Your
-- own crown (when you are the founder) sits over your character in the middle of the screen.
-- Plus a tooltip line on mouse-over: "Wuber founder" or "Wuber driver · 50s to Undercity".
-- A Pioneer (the shipped W.PIONEERS lists only, never a network claim) gets the Pioneer
-- variant instead of the plain driver badge, and the Pioneer line; the founder's crown wins.
--
-- Moo's proven rules for anything drawn on a nameplate: GetNamePlateForUnit under pcall,
-- skip secret and forbidden (instance) plates, ONE anchor point to the plate and an explicit
-- size, never read the plate's size, scale or position, parent to the plate under pcall
-- (UIParent if refused), drop any old frame when a token is re-added, release on
-- NAME_PLATE_UNIT_REMOVED, a 2 s sweep for names that arrive late and badges that expire,
-- at most 10 frames, pooled. Game settings (CVars) change only from the Settings button.
--
--   W.Plates.Refresh(), W.Plates.TurnOnFriendlyPlates(), W.Plates.FriendlyPlatesOn(),
--   W.Plates.Count()

local _, W = ...
local Mod = W.Module("FX.Nameplates", { "Theme.Widgets" })

local P = {}
W.Plates = P

local MAX_FRAMES = 10
local CROWN_SIZE = 46        -- px: the crown frame (the crown fills about 80% of it)
local BADGE_SIZE = 26
local CROWN_GAP = 2          -- px between the plate's top and the crown frame's bottom
local BADGE_GAP = 2
local PIONEER_SIZE = 22      -- the Pioneer variant's disc
local MOO_LIFT = 40          -- Moo draws a cow over guildies: sit clear above it
local FRIENDLY_CVARS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers" }
local SELF_REF_ZOOM = 12     -- camera distance (yards) at which your own crown is its base size

local byUnit = {}            -- [unit token] = holder
local free = { crown = {}, vig = {}, badge = {}, pioneer = {} }
local count = 0

-- FX.Emblem's hook slot (it loads later and fills it): plate events and the 2 s sweep reach it.
Mod.emblem = nil
local function emblem(what, unit)
	local e = Mod.emblem
	if type(e) == "table" and type(e[what]) == "function" then W.Safe("emblem", e[what], unit) end
end

local function call(obj, m, ...)
	if obj == nil then return nil end
	local f = obj[m]
	if type(f) ~= "function" then return nil end
	local ok, a, b, c = pcall(f, obj, ...)
	if ok then return a, b, c end
	return nil
end

local function api(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return W.Plain(a), W.Plain(b) end
	return nil
end

local function wanted()
	return not (W.db and W.db.plates == false)
end

local mooLoaded
local function mooHere()
	if mooLoaded ~= nil then return mooLoaded end
	mooLoaded = false
	local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	for _, name in ipairs({ "Moo", "MooForever" }) do
		if api(isLoaded, name) then mooLoaded = true end
	end
	return mooLoaded
end
P.MooLoaded = function() mooLoaded = nil return mooHere() end

---------------------------------------------------------------------------
-- Who gets what
---------------------------------------------------------------------------

-- The key of a nameplate's player, or nil (not a player, secret, unknown).
local function playerKey(unit)
	if api(UnitIsPlayer, unit) ~= true then return nil end
	local name = W.UnitName(unit)
	if not name then return nil end
	return W.Key(name), name
end

local function driverFor(key)
	local d = key and type(W.drivers) == "table" and W.drivers[key]
	if type(d) ~= "table" then return nil end
	if W.db and type(W.db.hidden) == "table" and W.db.hidden[key] then return nil end
	return d
end

-- "rider" / "driver" for a Pioneer (Theme.Widgets: the shipped list; a founder: nil), else nil
local function pioneerOf(key)
	local T = W.Theme
	if not key or type(T) ~= "table" or type(T.PioneerLook) ~= "function" then return nil end
	return T.PioneerLook(key)
end

-- "crown", "pioneer" (with "rider" / "driver"), "vig", "badge" (with the badge id) or nil
local function lookFor(key)
	if not key then return nil end
	if W.IsCreator(key) then return "crown" end
	local pioneer = pioneerOf(key)
	if pioneer then return "pioneer", pioneer end
	if type(W.IsVig) == "function" and W.IsVig(key) == true then return "vig" end
	local d = driverFor(key)
	local badge = d and W.Str(d.badge)
	if badge and W.FX and W.FX.Has("badge_" .. badge) then return "badge", badge end
	return nil
end
P.LookFor = lookFor

---------------------------------------------------------------------------
-- Plates
---------------------------------------------------------------------------

local function getPlate(unit)
	if not (C_NamePlate and type(C_NamePlate.GetNamePlateForUnit) == "function") then return nil end
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if not ok or W.Plain(plate) == nil or type(plate) ~= "table" then return nil end
	if plate.IsForbidden then
		local okF, forbidden = pcall(plate.IsForbidden, plate)
		if not okF or W.Plain(forbidden) ~= false then return nil end -- (a secret is never compared)
	end
	return plate
end
P.GetPlate = getPlate

local function newHolder(kind, badge)
	local fx = W.FX
	if not fx then return nil end
	local h
	if kind == "crown" then
		h = fx.Crown(UIParent, CROWN_SIZE, 0)
	elseif kind == "vig" then
		h = fx.Crown(UIParent, CROWN_SIZE, 0, "gold")
	elseif kind == "pioneer" then
		local T = W.Theme
		h = T and type(T.PioneerBadge) == "function" and T.PioneerBadge(UIParent, badge, PIONEER_SIZE, false) or nil
	else
		h = fx.Badge(UIParent, badge, BADGE_SIZE)
	end
	if not h then return nil end
	h.plateKind = kind
	call(h, "SetFrameStrata", "BACKGROUND") -- behind the Drive button's and console's text, like your own crown
	call(h, "EnableMouse", false)
	h:Hide()
	return h
end

local function release(h)
	if not h then return end
	h:Hide()
	h:ClearAllPoints()
	pcall(h.SetParent, h, UIParent)
	h.unit, h.plate, h.key = nil, nil, nil
	local list = free[h.plateKind or "badge"]
	list[#list + 1] = h
end

local function drop(unit)
	local h = byUnit[unit]
	if h then
		byUnit[unit] = nil
		count = count - 1
		release(h)
		P.glowRestack = true -- (2.9.0) the GLOW UP roof light above it moves down at the next glow sweep
	end
end

local function place(h, plate)
	h:ClearAllPoints()
	if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
	call(h, "SetScale", 1)
	if h.plateKind == "crown" or h.plateKind == "vig" then
		h:SetSize(CROWN_SIZE, CROWN_SIZE)
		h:SetPoint("BOTTOM", plate, "TOP", 0, CROWN_GAP + (mooHere() and MOO_LIFT or 0))
	else
		local size = h.plateKind == "pioneer" and PIONEER_SIZE or BADGE_SIZE
		h:SetSize(size, size)
		h:SetPoint("BOTTOM", plate, "TOP", 0, BADGE_GAP)
	end
end

local function attach(unit, plate, kind, badge, key)
	local h = table.remove(free[kind])
	if h and kind == "badge" and h.SetBadge then
		if not h:SetBadge(badge) then
			free[kind][#free[kind] + 1] = h
			h = nil
		end
	end
	if h and kind == "pioneer" and h.SetKind then h:SetKind(badge) end
	if not h then h = newHolder(kind, badge) end
	if not h then return nil end
	local ok = pcall(place, h, plate)
	if not ok then
		release(h)
		return nil
	end
	if (kind == "crown" or kind == "vig") and h.SetSeed then h:SetSeed(key) end
	h.unit, h.plate, h.key, h.badgeId = unit, plate, key, badge
	h:Show()
	if h.Refresh then h:Refresh() end
	return h
end

local function tryUnit(unit)
	if byUnit[unit] or not wanted() then return end
	if count >= MAX_FRAMES then return end
	if api(UnitIsUnit, unit, "player") == true then return end -- yours is drawn mid-screen
	local key = playerKey(unit)
	local kind, badge = lookFor(key)
	if not kind then return end
	local plate = getPlate(unit)
	if not plate then return end
	local h = attach(unit, plate, kind, badge, key)
	if h then
		byUnit[unit] = h
		count = count + 1
		P.glowRestack = true
	end
end

function P.OnPlateAdded(unit)
	unit = W.Str(unit)
	if not unit then return end
	drop(unit) -- tokens are recycled: never keep an old frame on a re-added token
	tryUnit(unit)
	emblem("Added", unit)
end

function P.OnPlateRemoved(unit)
	unit = W.Str(unit)
	if not unit then return end
	drop(unit)
	emblem("Removed", unit)
end

function P.ReleaseAll()
	for unit in pairs(byUnit) do drop(unit) end
end

-- Every 2 s: pick up players whose names arrived after their plate, and drop frames whose
-- player changed, stopped driving, changed badge or moved to another plate.
function P.Sweep()
	emblem("Sweep") -- its own setting: not tied to the crowns and badges
	if not wanted() then
		P.ReleaseAll()
		return
	end
	for unit, h in pairs(byUnit) do
		local keep = api(UnitExists, unit) == true
		if keep then
			local key = playerKey(unit)
			local kind, badge = lookFor(key)
			keep = key == h.key and kind == h.plateKind and (kind == "crown" or kind == "vig" or badge == h.badgeId) and getPlate(unit) == h.plate
		end
		if not keep then drop(unit) end
	end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if not byUnit[unit] and api(UnitExists, unit) == true then tryUnit(unit) end
	end
end

function P.Count() return count end

---------------------------------------------------------------------------
-- Your own crown: your character stays in the middle of the screen while the camera follows
-- you, so the crown is pinned just above the middle and scaled with the camera's zoom.
---------------------------------------------------------------------------

local selfCrown
local selfTicker

local function cameraZoom()
	local z = W.Num(api(GetCameraZoom))
	if z and z >= 0 then return z end
	return nil
end

local function placeSelf()
	local h = selfCrown
	if not h then return end
	local zoom = cameraZoom()
	if zoom and zoom < 0.8 then
		h:SetAlpha(0) -- first person: nothing to crown
		return
	end
	if not h.alphaHold then h:SetAlpha(1) end
	local k = zoom and math.max(0.35, math.min(2.5, SELF_REF_ZOOM / zoom)) or 1
	local up = 34
	if api(IsMounted) == true then up = up + 22 end
	if mooHere() then up = up + MOO_LIFT * 0.5 end
	if h.lastK ~= k or h.lastUp ~= up then
		h.lastK, h.lastUp = k, up
		call(h, "SetScale", k)
		h:ClearAllPoints()
		-- offsets are in the crown's own (scaled) units: up px of screen at zoom k is up * k / k
		h:SetPoint("BOTTOM", UIParent, "CENTER", 0, up)
	end
end

local function selfWanted()
	if not wanted() then return false end
	local me = W.myKey or W.Me()
	return W.IsCreator(me) or (type(W.IsVig) == "function" and W.IsVig(me) == true)
end

function P.EnsureSelf()
	if not selfWanted() then
		if selfCrown then selfCrown:Hide() end
		if selfTicker then
			selfTicker:Cancel()
			selfTicker = nil
		end
		return
	end
	local me = W.myKey or W.Me()
	local isFounder = W.IsCreator(me)
	local wantKind = isFounder and "founder" or "vig"
	if selfCrown and selfCrown.selfKind ~= wantKind then
		selfCrown:Hide()
		selfCrown = nil
	end
	if not selfCrown then
		selfCrown = W.FX and W.FX.Crown(UIParent, CROWN_SIZE, W.myKey or "me", isFounder and nil or "gold")
		if not selfCrown then return end
		call(selfCrown, "SetFrameStrata", "BACKGROUND")
		call(selfCrown, "EnableMouse", false)
		selfCrown.isSelf = true
		selfCrown.selfKind = wantKind
		-- (decisions H) a tooltip that says what the floating crown is. It answers the mouse moving over it only,
		-- and only where the client can turn clicks off for a frame: a click always goes through to the game world.
		if type(selfCrown.SetMouseMotionEnabled) == "function" and type(selfCrown.SetMouseClickEnabled) == "function" then
			call(selfCrown, "SetMouseMotionEnabled", true)
			call(selfCrown, "SetMouseClickEnabled", false)
		end
		if W.Theme and W.Theme.Tip then
			if isFounder then
				W.Theme.Tip(selfCrown, W.L["Wuber founder"], W.L["Your founder's crown. It shows on your card, pin and over your head by itself; it can't be picked or given to anyone else."])
			else
				W.Theme.Tip(selfCrown, W.L["VIG"], W.L["Very Important Geezer"])
			end
		end
	end
	placeSelf()
	selfCrown:Show()
	if selfCrown.Refresh then selfCrown:Refresh() end
	if not selfTicker then selfTicker = W.Every(0.2, placeSelf) end
end
P.SelfCrown = function() return selfCrown end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

function P.Refresh()
	if not wanted() then
		P.ReleaseAll()
	else
		-- re-place every frame (Moo may have loaded) and pick up new ones
		for unit, h in pairs(byUnit) do
			if not pcall(place, h, h.plate) then drop(unit) end
		end
		P.Sweep()
	end
	P.EnsureSelf()
end

local function readCVar(name)
	local v
	if C_CVar and type(C_CVar.GetCVar) == "function" then
		v = api(C_CVar.GetCVar, name)
	elseif type(GetCVar) == "function" then
		v = api(GetCVar, name)
	end
	if v == nil then return nil end
	return tostring(v)
end

local function writeCVar(name, value)
	local ok = false
	if C_CVar and type(C_CVar.SetCVar) == "function" then
		ok = pcall(C_CVar.SetCVar, name, tostring(value))
	elseif type(SetCVar) == "function" then
		ok = pcall(SetCVar, name, tostring(value))
	end
	return ok
end

-- true / false, or nil when the client does not say.
function P.FriendlyPlatesOn()
	local known = false
	for _, name in ipairs(FRIENDLY_CVARS) do
		local v = readCVar(name)
		if v ~= nil then
			known = true
			if v == "1" then return true end
		end
	end
	if known then return false end
	return nil
end

local function tell(text, kind)
	if W.UI and type(W.UI.Toast) == "function" then
		local ok = pcall(W.UI.Toast, text, kind)
		if ok then return end
	end
	W.Print(text)
end

-- Only ever from the Settings button (a click), out of combat.
function P.TurnOnFriendlyPlates()
	if W.InCombat() then
		tell(W.L["Can't change nameplates in combat. Try again after the fight."], "error")
		return false
	end
	local done = false
	for _, name in ipairs(FRIENDLY_CVARS) do
		if readCVar(name) ~= nil then done = writeCVar(name, "1") or done end
	end
	if done then
		tell(W.L["Friendly nameplates are on: crowns and badges show over heads. Shift+V turns them off."])
		W.After(0.5, P.Sweep)
	else
		tell(W.L["Couldn't switch them on from here. Press Shift+V, or turn on friendly nameplates in the game's settings."], "error")
	end
	return done
end

---------------------------------------------------------------------------
-- Tooltip line: "Wuber founder" / "Wuber driver · 50s to Undercity"
---------------------------------------------------------------------------

local CROWN_ICON = "|TInterface\\AddOns\\Wuber\\Media\\fx\\crown:16:16:0:0:512:256:2:62:2:62|t"
local CROWN_ICON_GOLD = "|TInterface\\AddOns\\Wuber\\Media\\fx\\crown_gold:16:16:0:0:512:256:2:62:2:62|t"

local function badgeIcon(id, key)
	if id and type(W.VigGold) == "function" and W.VigGold(key) == true and W.FX and type(W.FX.BADGE_IDS) == "table" then
		for i, bid in ipairs(W.FX.BADGE_IDS) do
			if bid == id then
				local n = i - 1
				return ("|TInterface\\AddOns\\Wuber\\Media\\fx\\marks_gold:14:14:0:0:512:128:%d:%d:2:62|t "):format(
					n * 64 + 2, n * 64 + 62)
			end
		end
	end
	local first = W.FX and W.FX.BadgeFirst and W.FX.BadgeFirst(id)
	if not first then return "" end
	local col, row = first % 8, math.floor(first / 8)
	return ("|TInterface\\AddOns\\Wuber\\Media\\fx\\badges:14:14:0:0:512:512:%d:%d:%d:%d|t "):format(
		col * 64 + 2, col * 64 + 62, row * 64 + 2, row * 64 + 62)
end

local PIN_ICON = "|TInterface\\AddOns\\Wuber\\Media\\pin:14:14|t"

local function lineFor(key)
	local isVig = type(W.IsVig) == "function" and W.IsVig(key) == true
	local vigSub = isVig and ("\n" .. W.Theme.Code("amber") .. CROWN_ICON_GOLD .. " " .. W.L["Very Important Geezer"] .. "|r") or ""
	if W.IsCreator(key) then
		return CROWN_ICON .. " " .. W.L["Wuber founder"] .. vigSub, 0.976, 0.773, 0.243
	end
	-- a Pioneer's line (under the driver's, when he drives)
	local pioneer = pioneerOf(key)
	local pio = pioneer and W.Theme.PIONEER[pioneer]
	local d = driverFor(key)
	if not d then
		if pio then
			local r, g, b = W.Theme.RGB(pio.colour)
			return PIN_ICON .. " " .. pio.tip .. vigSub, r, g, b
		end
		if isVig then
			local r, g, b = W.Theme.RGB("amber")
			return CROWN_ICON_GOLD .. " " .. W.L["Very Important Geezer"], r, g, b
		end
		return nil
	end
	local text = W.L["Wuber driver"]
	local price = W.Num(d.price)
	local dest = W.Str(d.dest)
	if price and dest then
		text = text .. " · " .. W.Lf("%s to %s", W.Money(price), dest)
	elseif dest then
		text = text .. " · " .. W.Lf("to %s", dest)
	end
	if pio then text = text .. "\n" .. W.Theme.Code(pio.colour) .. pio.tip .. "|r" end
	if isVig then text = text .. vigSub end
	local rode = W.RodeWith(key)
	if rode == 1 then
		text = text .. "\n" .. W.L["You rode with them once"] -- Tooltip line (GameTooltip:AddLine)
	elseif rode >= 2 then
		text = text .. "\n" .. W.Plural(rode, "You rode with them %d time", "You rode with them %d times") -- Tooltip line (GameTooltip:AddLine)
	end
	return badgeIcon(W.Str(d.badge), key) .. text, 0.804, 0.490, 0.961
end
P.TooltipLine = lineFor

local lastAdded -- the text added to the tooltip last time (a tooltip can be rebuilt twice)
local HEARTH_ITEM_ID = 6948

local function addTipLine(tooltip, text, r, g, b)
	-- already there (the same tooltip passed through twice)?
	local n = W.Num(call(tooltip, "NumLines")) or 0
	if n > 0 and lastAdded == text then
		local fs = _G and _G["GameTooltipTextLeft" .. n]
		local have = fs and W.Str(call(fs, "GetText"))
		if have == text then return end
	end
	pcall(tooltip.AddLine, tooltip, text, r, g, b)
	lastAdded = text
end

local function tipReady(tooltip)
	return tooltip == GameTooltip and not W.InCombat()
end

local function onTooltip(tooltip)
	if not tipReady(tooltip) then return end
	if api(UnitIsPlayer, "mouseover") ~= true then return end
	local name = W.UnitName("mouseover")
	local key = name and W.Key(name)
	if not key then return end
	local text, r, g, b = lineFor(key)
	if not text then return end
	addTipLine(tooltip, text, r, g, b)
end

local function tooltipItemId(tooltip, data)
	if type(data) == "table" then
		local id = W.Num(data.id)
		if id then return id end
	end
	local _, link = call(tooltip, "GetItem")
	local plainLink = W.Str(link)
	if plainLink then
		local id = plainLink:match("item:(%d+)")
		if id then return tonumber(id) end
	end
	return nil
end

local function hearthOnCooldown()
	local getCd
	if type(GetItemCooldown) == "function" then
		getCd = GetItemCooldown
	elseif type(C_Container) == "table" and type(C_Container.GetItemCooldown) == "function" then
		getCd = C_Container.GetItemCooldown
	elseif type(C_Item) == "table" and type(C_Item.GetItemCooldown) == "function" then
		getCd = C_Item.GetItemCooldown
	end
	if type(getCd) ~= "function" then return false end
	local s, d = api(getCd, HEARTH_ITEM_ID)
	local start, dur = W.Num(s), W.Num(d)
	if not start or not dur then return false end
	local t = type(GetTime) == "function" and W.Num(api(GetTime)) or 0
	return start > 0 and dur > 1.5 and (start + dur) > t
end

local function hearthLine()
	if not hearthOnCooldown() then return nil end
	if type(GetBindLocation) ~= "function" then return nil end
	local bind = W.Str(api(GetBindLocation))
	if not bind then return nil end
	local place = W.ExactPlace(bind)
	if not place then return nil end
	local list = W.DriverList.Sorted("best", {
		match = function(d)
			if type(d) ~= "table" or d.state ~= "open" then return false end
			if d.dest == place.name then return true end
			return W.ExactPlace(d.dest) == place
		end,
	})
	local d = list[1]
	if not d then return nil end
	local rawName = W.Str(d.short or d.name)
	local name = rawName and W.ShowName(rawName, "driver")
	local price = W.Num(d.price)
	if not name or not price then return nil end
	local dest = W.PlaceLabel(place.name)
	return W.Lf("Wuber: %s summons to %s · %s", name, dest, W.Money(price))
end

local function onItemTooltip(tooltip, data)
	if not tipReady(tooltip) then return end
	if tooltipItemId(tooltip, data) ~= HEARTH_ITEM_ID then return end
	local text = hearthLine()
	if not text then return end
	addTipLine(tooltip, text, 0.804, 0.490, 0.961)
end

local hooked = false
local itemHooked = false
local function hookTooltip()
	local fn = function(tooltip)
		local ok, err = pcall(onTooltip, tooltip)
		if not ok then W.Error("tooltip", err) end
	end
	local itemFn = function(tooltip, data)
		local ok, err = pcall(onItemTooltip, tooltip, data)
		if not ok then W.Error("tooltip", err) end
	end
	local tdp = TooltipDataProcessor
	local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
	local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
	if type(tdp) == "table" and type(tdp.AddTooltipPostCall) == "function" and (unitType ~= nil or itemType ~= nil) then
		if not hooked and unitType ~= nil and pcall(tdp.AddTooltipPostCall, unitType, fn) then hooked = true end
		if not itemHooked and itemType ~= nil and pcall(tdp.AddTooltipPostCall, itemType, itemFn) then itemHooked = true end
		return -- one path only
	end
	local gt = GameTooltip
	if gt and type(gt.HookScript) == "function" then
		if not hooked and pcall(gt.HookScript, gt, "OnTooltipSetUnit", fn) then hooked = true end
		if not itemHooked and pcall(gt.HookScript, gt, "OnTooltipSetItem", itemFn) then itemHooked = true end
	end
end
P.HookTooltip = hookTooltip

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- (2.6.5) The warlock's portal: while a Wuber driver casts the summon for MY ride (Net.Portal's RITUAL, phase "c",
-- its casterKey: the driver or one of their crew, any doubt nil), a portal sprite turns on that warlock's nameplate,
-- behind the name (a genuine founder's or VIG's gold summon in gold). Only on a
-- nameplate the game shows; never in combat (hidden at once, nothing re-parented or moved then); not under Reduce
-- motion or with effects off. It opens over 0.39 s from 67% size, turns while the cast lasts and closes the same way
-- when the cast ends, the ride ends or the plate goes. The same rules as the over-head marks: one anchor, an explicit
-- size, never the plate's size or position, parented under pcall. No text in it, so its size may move.
---------------------------------------------------------------------------

local function clock() return W.Num(GetTime()) or 0 end

local CAST_SIZE = 72         -- px: the portal on the plate
local CAST_OPEN = 7 / 18     -- s: opening and closing (seven frames at the art's 18 fps)
local CAST_MAX = 30          -- s: a cast never heard to end closes by itself
local cast = { key = nil, unit = nil, holder = nil, at = 0, gold = false }

local function castWanted()
	local fx = W.FX
	if not (fx and type(fx.Mode) == "function") or fx.Mode() == "off" then return false end -- Reduce motion reads "off" too
	return not W.InCombat()
end

local function castHolder()
	if cast.holder then return cast.holder end
	local fx = W.FX
	if not (fx and type(fx.Variant) == "function") then return nil end
	local h = CreateFrame("Frame", nil, UIParent)
	call(h, "SetFrameStrata", "BACKGROUND") -- behind the plate's name
	call(h, "EnableMouse", false)
	h:SetSize(CAST_SIZE, CAST_SIZE)
	h:Hide()
	cast.holder = h
	return h
end

local function castRelease()
	local h = cast.holder
	cast.unit, cast.closing, cast.opened = nil, nil, nil
	if not h then return end
	h:SetScript("OnUpdate", nil)
	h:Hide()
	h:ClearAllPoints()
	pcall(h.SetParent, h, UIParent)
end

local function castAnimate(h)
	local t = clock()
	local k
	if cast.closing then
		k = 1 - (t - cast.closing) / CAST_OPEN
		if k <= 0 then castRelease() return end
	else
		k = math.min(1, (t - (cast.opened or t)) / CAST_OPEN)
	end
	k = math.max(0, math.min(1, k))
	local ease = 1 - (1 - k) ^ 3
	local s = math.floor(CAST_SIZE * (0.67 + 0.33 * ease) + 0.5)
	if h.book then h.book:SetSize(s, s) end
	h:SetAlpha(ease)
end

-- the plate of the caster, or nil (a visible nameplate unit whose name is the caster's)
local function castUnit()
	if not cast.key then return nil end
	if cast.unit and playerKey(cast.unit) == cast.key and getPlate(cast.unit) then return cast.unit end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if playerKey(unit) == cast.key then return unit end
	end
	return nil
end

-- puts the portal on the caster's plate now (or takes it off): every change goes through here
function P.CastPortalUpdate()
	if not cast.key or not castWanted() then
		if cast.holder and cast.holder:IsShown() then
			if W.InCombat() then cast.holder:Hide() cast.unit = nil else castRelease() end -- in combat: only hidden
		end
		return false
	end
	if clock() - cast.at > CAST_MAX then P.CastPortalOff() return false end
	local unit = castUnit()
	local plate = unit and getPlate(unit)
	if not plate then
		if cast.holder and cast.holder:IsShown() then castRelease() end
		return false
	end
	local h = castHolder()
	if not h then return false end
	if cast.unit ~= unit or not h:IsShown() then
		h:ClearAllPoints()
		if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
		call(h, "SetFrameStrata", "BACKGROUND")
		h:SetSize(CAST_SIZE, CAST_SIZE)
		h:SetPoint("CENTER", plate, "CENTER", 0, 0)
		if not h.book then
			local fx = W.FX
			local name = fx.ResolveBook("plate", fx.Variant("plate"))
			h.book = fx.Flipbook(h, name, CAST_SIZE)
			if not h.book then return false end
			h.book:ClearAllPoints()
			h.book:SetPoint("CENTER", h, "CENTER", 0, 0)
		end
		if cast.gold then h.book.tintOverride = { 0.976, 0.773, 0.243 } else h.book.tintOverride = nil end
		h.book.texSet = false
		cast.unit, cast.opened, cast.closing = unit, cast.opened or clock(), nil
		h:SetScript("OnUpdate", castAnimate)
		h:SetAlpha(0)
		h:Show()
		if h.book.Refresh then pcall(h.book.Refresh, h.book) end
	end
	return true
end

-- my driver's warlock started casting my summon (casterKey: a key Net.Portal trusts; gold: W.GoldSummon said so)
function P.CastPortalOn(casterKey, gold)
	casterKey = W.Str(casterKey)
	if not casterKey then return P.CastPortalOff() end
	if cast.key ~= casterKey then
		castRelease()
		if cast.holder and cast.holder.book then
			cast.holder.book:Hide()
			cast.holder.book = nil -- a new cast draws its book again
		end
	end
	cast.key, cast.at, cast.gold = casterKey, clock(), gold == true
	return P.CastPortalUpdate()
end

-- the cast ended (any other phase, the ride over): it closes the way it opened
function P.CastPortalOff()
	cast.key = nil
	local h = cast.holder
	if not (h and h:IsShown()) then castRelease() return false end
	if W.InCombat() then h:Hide() cast.unit = nil return false end
	if not cast.closing then cast.closing = clock() end
	return false
end

-- (the tests) the holder while it shows, its caster's key and unit
function P.CastPortal()
	local h = cast.holder
	return (h and h:IsShown()) and h or nil, cast.key, cast.unit
end

local function onRitual(rit, r)
	if type(rit) ~= "table" or type(r) ~= "table" or r ~= W.ride then return end
	if rit.phase == "c" and rit.casterKey then
		local gold = false
		local f = W.GoldSummon or W.FounderSummon
		if type(f) == "function" then
			local okG, res = pcall(f, r)
			gold = okG and res == true
		end
		P.CastPortalOn(rit.casterKey, gold)
	else
		P.CastPortalOff()
	end
end
W.Listen("RITUAL", function(rit, r) W.Safe("cast portal", onRitual, rit, r) end)

---------------------------------------------------------------------------
-- (2.6.5, moment 12) The rider beamed up, seen by others: when this window's crew sends a rider's summon (Drive.Queue's
-- DRIVE_RITUAL phase "s", in every crew window) and that rider's nameplate shows here, the beam (FX BOOKS.beam, the
-- same art as the rider's own screen) plays once over it: the column stands on the plate and rises above the name.
-- Only the driver's crew knows a summon went out (no new message is sent for a look). Only on a nameplate the game
-- shows; never in combat (hidden at once, released after it); not under Reduce motion or with effects off; it ends
-- by itself after its 1.8 s, or when the plate goes. The same rules as the marks: one anchor, an explicit size,
-- never the plate's size or position, parented under pcall. Gold when the rider is a founder or a VIG, or the
-- summoning driver is.
---------------------------------------------------------------------------

local BEAM_W, BEAM_H = 48, 96 -- px on the plate
local beamP = { holder = nil, unit = nil, key = nil, seen = {} }

local function beamRelease()
	local h = beamP.holder
	beamP.unit, beamP.key, beamP.run = nil, nil, nil
	if not h then return end
	h:SetScript("OnUpdate", nil)
	h:Hide()
	h:ClearAllPoints()
	pcall(h.SetParent, h, UIParent)
end
P.BeamOff = beamRelease

local function beamGoldFor(riderKey, casterKey)
	for _, k in ipairs({ riderKey, casterKey }) do
		if k then
			local okC, c = pcall(W.IsCreator, k)
			if okC and c == true then return true end
			if type(W.IsVig) == "function" then
				local okV, v = pcall(W.IsVig, k)
				if okV and v == true then return true end
			end
		end
	end
	return false
end
P.BeamGoldFor = beamGoldFor

-- plays the beam on this rider's plate now (riderKey: a key; gold: nil = decide). true when it shows.
function P.BeamOn(riderKey, casterKey, gold)
	riderKey = W.Str(riderKey)
	local fx = W.FX
	if not riderKey or not (fx and type(fx.BookInfo) == "function") or not castWanted() then return false end
	local info = fx.BookInfo("beam")
	local sheet = info and fx.SheetInfo(info.sheet)
	if not sheet then return false end
	local unit
	for i = 1, 40 do
		if playerKey("nameplate" .. i) == riderKey then unit = "nameplate" .. i break end
	end
	local plate = unit and getPlate(unit)
	if not plate then return false end
	beamRelease()
	local h = beamP.holder
	if not h then
		h = CreateFrame("Frame", nil, UIParent)
		call(h, "EnableMouse", false)
		h.art = h:CreateTexture(nil, "ARTWORK")
		h.art:SetAllPoints(h)
		beamP.holder = h
	end
	if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
	call(h, "SetFrameStrata", "BACKGROUND") -- behind the plate's name
	h:SetSize(BEAM_W, BEAM_H)
	-- the art's foot (FX.BEAM_FOOT down the frame) on the plate's bottom edge: the column rises through the name
	h:SetPoint("BOTTOM", plate, "BOTTOM", 0, -math.floor(BEAM_H * (1 - (fx.BEAM_FOOT or 0.879)) + 0.5))
	local okT = pcall(h.art.SetTexture, h.art, "Interface\\AddOns\\Wuber\\Media\\fx\\" .. sheet.file)
	if okT then pcall(h.art.SetBlendMode, h.art, "ADD") end
	if gold == nil then gold = beamGoldFor(riderKey, W.Str(casterKey) and W.Key(W.Str(casterKey)) or nil) end
	local c = gold and { 0.976, 0.773, 0.243 } or info.tint or fx.AD_VIOLET
	h.art:SetVertexColor(c[1], c[2], c[3], 1)
	h.art:SetTexCoord(fx.FrameCoords(info.sheet, info.first))
	local run = { start = clock(), gold = gold == true, dur = info.count / info.fps }
	beamP.unit, beamP.key, beamP.run = unit, riderKey, run
	h:SetAlpha(0)
	h:Show()
	h:SetScript("OnUpdate", function()
		if beamP.run ~= run then return end
		local t = clock() - run.start
		if t >= run.dur then beamRelease() return end
		local fr = math.min(info.count - 1, math.floor(t * info.fps))
		if fr ~= run.frame then
			run.frame = fr
			h.art:SetTexCoord(fx.FrameCoords(info.sheet, info.first + fr))
		end
		h:SetAlpha(math.max(0, math.min(1, t / 0.1, (run.dur - t) / 0.2)))
	end)
	return true
end

-- (the tests) the holder while it shows, its rider's key and unit, the run
function P.Beam()
	local h = beamP.holder
	return (h and h:IsShown()) and h or nil, beamP.key, beamP.unit, beamP.run
end

---------------------------------------------------------------------------
-- BALLER MODE: the over-head Gold Aviator Shades with a calm sparkle (2.8.1; 2.8.2: one stack, 3 days, your own).
-- Seen by Wuber users only; hidden in combat and inside instances; texture-only (no text, no Scale animation).
--
-- One stack over every head, bottom to top, so nothing covers anything else: the mark (founder's crown, VIG crown,
-- Pioneer badge or driver badge, while "Badges over heads" is on), the Pioneer emblem (FX.Emblem), then the shades.
-- P.MarkTop(key) and P.StackBottom(key, layer) give each layer's bottom on a nameplate (px above the plate's top,
-- which the game already puts over the head of every race and size); FX.Emblem places its emblem with them, the
-- shades go above both. Over your own head (mid-screen, as your crown: no nameplate needed) the same order: the
-- crown, your emblem, the shades, each above the top of the one under it, at one scale (the camera's zoom).
-- Others' shades need "Show shades on other players" (W.db.ballerOthers) and friendly nameplates; yours need "Show my
-- BALLER shades" (W.db.ballerShades). The ends are time() values: a heard "2"/"4" is saved (W.db.ballerHeard) so a
-- /reload keeps showing them.
---------------------------------------------------------------------------

local BALLER_SIZE = 44
local BALLER_MAX = 8
local BALLER_RIDE_TTL = 1200 -- s: a BALLER ride under way ("1") shows at most this long without news
local BALLER_OLD_SECS = 600  -- s: a 2.8.1 sender's "2" carries no time left: its own 10 minutes
local BALLER_HEARD_MAX = 200 -- heard shades kept over a /reload, at most
local STACK_GAP = 2          -- px between two layers of the stack
local SELF_BASE = 34         -- your crown's own lift over the middle of the screen (placeSelf)
local BALLER_COLS = 8
local BALLER_ROWS = 4
local BALLER_FRAMES = 32
local BALLER_DU = 1 / BALLER_COLS
local BALLER_DV = 1 / BALLER_ROWS
local BALLER_SPIN_SECS = 2.4 -- full 360-deg 3D yaw turn (calm, matches crown rhythm)
local ballerActive = {}      -- [key] = { untilAt = time() value, ride = bool }
local ballerByUnit = {}      -- [unit] = holder
local ballerFree = {}
local ballerCount = 0
local ballerTicker
local ballerAcc = 0
local ballerSelf             -- the shades over your own head (mid-screen)
local ballerSelfTicker

local function ballerSetFrame(h, idx)
	if not (h and h.art) then return end
	idx = idx % BALLER_FRAMES
	if h.frame == idx then return end
	h.frame = idx
	local col = idx % BALLER_COLS
	local row = math.floor(idx / BALLER_COLS)
	local u0 = col * BALLER_DU
	local v0 = row * BALLER_DV
	h.art:SetTexCoord(u0, u0 + BALLER_DU, v0, v0 + BALLER_DV)
end

-- the animation's clock (GetTime) and the ends' clock (time(): real time, the same after a /reload or a restart)
local function ballerNow()
	if type(W.Now) == "function" then return W.Now() end
	return clock()
end
local function ballerWall()
	local t = type(W.WallNow) == "function" and W.WallNow() or nil
	return t or ballerNow()
end

local function myKeyNow() return W.myKey or (W.Me and W.Key(W.Me())) end
local function ownWanted() return not (W.db and W.db.ballerShades == false) end
local function othersWanted() return not (W.db and W.db.ballerOthers == false) end

---------------------------------------------------------------------------
-- The stack on a nameplate
---------------------------------------------------------------------------

-- The top of the mark on this key's plate (px above the plate's top), 0 when no mark is drawn there.
local function markTop(key)
	if not key or not wanted() then return 0 end
	local kind = lookFor(key)
	if kind == "crown" or kind == "vig" then return CROWN_GAP + (mooHere() and MOO_LIFT or 0) + CROWN_SIZE end
	if kind == "pioneer" then return BADGE_GAP + PIONEER_SIZE end
	if kind then return BADGE_GAP + BADGE_SIZE end
	return 0
end
P.MarkTop = markTop

-- Where a layer starts on this key's plate (px above the plate's top). layer "emblem": the base the emblem adds its
-- look's own lift to; "shades": above the mark and the emblem, whichever is higher; (2.9.0) "glow": the GLOW UP roof
-- light, above the shades when they show on that plate.
function P.StackBottom(key, layer)
	local top = markTop(key)
	if layer == "emblem" then return top > 0 and (top + STACK_GAP) or 0 end
	local E = W.Emblem
	local eTop = type(E) == "table" and type(E.PlateTop) == "function" and W.Num(E.PlateTop(key)) or nil
	if eTop and eTop > top then top = eTop end
	if layer == "glow" and othersWanted() and W.BallerMarked(key) == true then top = top + STACK_GAP + BALLER_SIZE end
	return top + STACK_GAP
end

---------------------------------------------------------------------------
-- The holders and their sparkle
---------------------------------------------------------------------------

local function ballerAny()
	return ballerCount > 0 or (ballerSelf ~= nil and ballerSelf:IsShown())
end

local function ballerSparkleStop()
	if ballerTicker then ballerTicker:SetScript("OnUpdate", nil) ballerTicker:Hide() end
end

local function ballerStep(h, pulse, frame)
	if h and h:IsShown() then
		if h.sparkle then h.sparkle:SetAlpha(h.glowRest and 0.35 or pulse) end -- (2.9.0) resting under a GLOW UP tier 3-4
		ballerSetFrame(h, frame)
	end
end

local function ballerTickerOnUpdate(_, dt)
	ballerAcc = ballerAcc + (tonumber(dt) or 0)
	if ballerAcc < 0.05 then return end
	ballerAcc = 0
	if not ballerAny() or W.InCombat() then ballerSparkleStop() return end
	local now = ballerNow()
	local pulse = 0.25 + 0.25 * (0.5 + 0.5 * math.sin(now * 2.4))
	local frame = math.floor((now / BALLER_SPIN_SECS) * BALLER_FRAMES) % BALLER_FRAMES
	for _, h in pairs(ballerByUnit) do ballerStep(h, pulse, frame) end
	ballerStep(ballerSelf, pulse, frame)
end

local function ballerSparkleStart()
	local T = W.Theme
	if (T and type(T.ReduceMotion) == "function" and T.ReduceMotion() == true)
		or (W.FX and type(W.FX.Mode) == "function" and W.FX.Mode() == "off") then
		ballerSparkleStop()
		for _, h in pairs(ballerByUnit) do
			if h.sparkle then h.sparkle:SetAlpha(0.35) end
			ballerSetFrame(h, 0)
		end
		if ballerSelf then
			if ballerSelf.sparkle then ballerSelf.sparkle:SetAlpha(0.35) end
			ballerSetFrame(ballerSelf, 0)
		end
		return
	end
	if not ballerTicker then
		ballerTicker = CreateFrame("Frame", nil, UIParent)
	end
	ballerAcc = 0
	ballerTicker:Show()
	ballerTicker:SetScript("OnUpdate", ballerTickerOnUpdate)
end

local function ballerNewHolder()
	local h = CreateFrame("Frame", nil, UIParent)
	call(h, "EnableMouse", false)
	call(h, "SetFrameStrata", "BACKGROUND")
	h.sparkle = h:CreateTexture(nil, "BACKGROUND")
	h.sparkle:SetTexture("Interface\\AddOns\\Wuber\\Media\\glow")
	call(h.sparkle, "SetBlendMode", "ADD")
	h.sparkle:SetVertexColor(0.976, 0.773, 0.243, 0.35)
	h.sparkle:SetSize(BALLER_SIZE * 1.4, BALLER_SIZE * 1.4)
	h.sparkle:SetPoint("CENTER", h, "CENTER", 0, 0)
	h.art = h:CreateTexture(nil, "ARTWORK")
	h.art:SetTexture(W.BALLER_SHADES_TEX or "Interface\\AddOns\\Wuber\\Media\\fx\\baller_shades")
	h.art:SetAllPoints(h)
	ballerSetFrame(h, 0)
	h:SetSize(BALLER_SIZE, BALLER_SIZE)
	h:Hide()
	return h
end

local function ballerRelease(h)
	if not h then return end
	h:Hide()
	h:ClearAllPoints()
	if not W.InCombat() then pcall(h.SetParent, h, UIParent) end
	h.unit, h.plate, h.key, h.lift, h.glowRest = nil, nil, nil, nil, nil
	ballerFree[#ballerFree + 1] = h
end

local function ballerDrop(unit)
	local h = ballerByUnit[unit]
	if h then
		ballerByUnit[unit] = nil
		ballerCount = ballerCount - 1
		ballerRelease(h)
		P.glowRestack = true
		if not ballerAny() then ballerSparkleStop() end
	end
end

function W.BallerMarked(nameOrKey)
	local key = W.Key(W.Str(nameOrKey))
	if not key then return false end
	local e = ballerActive[key]
	if not e then return false end
	if ballerWall() >= (e.untilAt or 0) then
		ballerActive[key] = nil
		return false
	end
	return true
end

-- seconds left on a key's shades (any key), or nil
function W.BallerMarkLeft(nameOrKey)
	local key = W.Key(W.Str(nameOrKey))
	local e = key and ballerActive[key]
	if not e or not W.BallerMarked(key) then return nil end
	return math.max(0, (e.untilAt or 0) - ballerWall())
end

-- (re)anchors a plate holder at its key's place in the stack; true when it moved
local function ballerPlace(h, plate, key)
	local lift = P.StackBottom(key, "shades")
	if h.lift == lift and h.plate == plate then return false end
	h:ClearAllPoints()
	h:SetSize(BALLER_SIZE, BALLER_SIZE)
	h:SetPoint("BOTTOM", plate, "TOP", 0, lift)
	h.lift = lift
	return true
end

local function ballerTryUnit(unit)
	if not unit or ballerByUnit[unit] or ballerCount >= BALLER_MAX then return false end
	if not othersWanted() or W.InInstance() or W.InCombat() then return false end
	if next(ballerActive) == nil then return false end
	if api(UnitIsUnit, unit, "player") == true then return false end -- yours is drawn mid-screen
	local key = playerKey(unit)
	if not key or not W.BallerMarked(key) then return false end
	local myK = myKeyNow()
	if myK and key == myK and not ownWanted() then return false end
	local plate = getPlate(unit)
	if not plate then return false end
	local h = table.remove(ballerFree) or ballerNewHolder()
	h:ClearAllPoints()
	if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
	call(h, "SetFrameStrata", "BACKGROUND")
	call(h, "SetScale", 1)
	h.lift, h.plate = nil, nil
	ballerPlace(h, plate, key)
	h.unit, h.plate, h.key = unit, plate, key
	h:Show()
	ballerByUnit[unit] = h
	ballerCount = ballerCount + 1
	P.glowRestack = true
	ballerSparkleStart()
	return true
end

---------------------------------------------------------------------------
-- Your own shades: over the middle of the screen, above your crown and your emblem
---------------------------------------------------------------------------

-- the top of one of your own over-head frames (its own scaled units), or nil when it isn't showing
local function selfTop(h, size)
	if not (h and h:IsShown()) or (tonumber(call(h, "GetAlpha")) or 1) <= 0 then return nil end
	local up = W.Num(h.lastUp)
	if not up and type(h.GetPoint) == "function" then
		local okP, _, _, _, _, y = pcall(h.GetPoint, h, 1)
		up = okP and W.Num(y) or nil
	end
	if not up then return nil end
	return up + (size or 0)
end

-- Where your shades go (in their own scaled units): over the crown and the emblem, whichever is higher.
function P.SelfShadesUp()
	local up = SELF_BASE
	if api(IsMounted) == true then up = up + 22 end
	if mooHere() then up = up + MOO_LIFT * 0.5 end
	local crownTop = selfTop(selfCrown, CROWN_SIZE)
	if crownTop and crownTop + STACK_GAP > up then up = crownTop + STACK_GAP end
	local E = W.Emblem
	local eh = type(E) == "table" and type(E.SelfHolder) == "function" and E.SelfHolder() or nil
	local eSize = eh and W.Num(eh.stackSize) or nil
	local eTop = eh and selfTop(eh, eSize or 0) or nil
	if eTop and eTop + STACK_GAP > up then up = eTop + STACK_GAP end
	return up
end

local function placeSelfShades()
	local h = ballerSelf
	if not (h and h:IsShown()) then return end
	local zoom = W.Num(api(GetCameraZoom))
	if zoom and zoom < 0.8 then
		h:SetAlpha(0) -- first person: nothing over the head
		return
	end
	h:SetAlpha(1)
	local k = zoom and zoom > 0 and math.max(0.35, math.min(2.5, SELF_REF_ZOOM / zoom)) or 1
	local up = P.SelfShadesUp()
	if h.lastK ~= k or h.lastUp ~= up then
		h.lastK, h.lastUp = k, up
		call(h, "SetScale", k)
		h:ClearAllPoints()
		h:SetPoint("BOTTOM", UIParent, "CENTER", 0, up)
	end
end

local function hideSelfShades()
	if ballerSelf then ballerSelf:Hide() end
	if ballerSelfTicker then
		ballerSelfTicker:Cancel()
		ballerSelfTicker = nil
	end
	if not ballerAny() then ballerSparkleStop() end
end

function P.BallerEnsureSelf()
	local myK = myKeyNow()
	if not myK or not ownWanted() or W.InCombat() or W.InInstance() or not W.BallerMarked(myK) then
		if (ballerSelf and ballerSelf:IsShown()) or ballerSelfTicker then hideSelfShades() end
		return false
	end
	if not ballerSelf then
		ballerSelf = ballerNewHolder()
		ballerSelf.isSelf = true
	end
	if not ballerSelf:IsShown() then
		ballerSelf.lastK, ballerSelf.lastUp = nil, nil
		ballerSelf:Show()
	end
	placeSelfShades()
	if not ballerSelfTicker then ballerSelfTicker = W.Every(0.2, placeSelfShades) end
	ballerSparkleStart()
	return true
end
P.BallerSelf = function() return (ballerSelf and ballerSelf:IsShown()) and ballerSelf or nil end
P.BallerSelfTicking = function() return ballerSelfTicker ~= nil end -- (tests: the 0.2 s placer runs only while they show)

---------------------------------------------------------------------------
-- The sweep, the marks and the saved heard ones
---------------------------------------------------------------------------

function P.BallerSweep()
	if W.InCombat() then return end
	-- nobody BALLER and nothing held: nothing to look at (no plate, no unit read)
	if ballerCount <= 0 and next(ballerActive) == nil then
		if (ballerSelf and ballerSelf:IsShown()) or ballerSelfTicker then hideSelfShades() end
		return
	end
	local t = ballerWall()
	for k, e in pairs(ballerActive) do
		if t >= (e.untilAt or 0) then ballerActive[k] = nil end
	end
	P.BallerEnsureSelf()
	local myK = myKeyNow()
	local others = othersWanted() and not W.InInstance()
	for unit, h in pairs(ballerByUnit) do
		if not others or not W.BallerMarked(h.key) or playerKey(unit) ~= h.key
			or (not ownWanted() and myK and h.key == myK) or getPlate(unit) ~= h.plate then
			ballerDrop(unit)
		else
			ballerPlace(h, h.plate, h.key) -- a crown, badge or emblem came or went under it
		end
	end
	if not others then return end
	-- only my own key is marked: no plate to look for (mine is mid-screen)
	local any = false
	for k in pairs(ballerActive) do
		if k ~= myK then any = true break end
	end
	if not any then return end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if not ballerByUnit[unit] then ballerTryUnit(unit) end
	end
end

function P.BallerReleaseAll()
	for unit in pairs(ballerByUnit) do ballerDrop(unit) end
	ballerSparkleStop()
end

function P.BallerHolder(unit)
	local h = unit and ballerByUnit[unit]
	return (h and h:IsShown()) and h or nil
end

function P.BallerCount()
	return ballerCount
end

-- the heard shades kept for a /reload: W.db.ballerHeard[key] = end (time()); never my own (Net.Rides keeps those)
local function saveHeard(key, untilAt)
	local db = W.db
	if type(db) ~= "table" or not key or key == myKeyNow() then return end
	if type(db.ballerHeard) ~= "table" then
		if not untilAt then return end
		db.ballerHeard = {}
	end
	local list = db.ballerHeard
	if not untilAt then list[key] = nil return end
	if list[key] == nil then
		local n, t = 0, ballerWall()
		for k, v in pairs(list) do
			if (tonumber(v) or 0) <= t then list[k] = nil else n = n + 1 end
		end
		if n >= BALLER_HEARD_MAX then return end
	end
	list[key] = untilAt
end

-- Marks a key's shades. flag "1": a BALLER ride under way (at most BALLER_RIDE_TTL); "2" (paid) and "4" (still wearing
-- them): until expiresAt (a time() value; "2" without one: W.BALLER_SHADES_SECS from now); "0" (undone) and "3"
-- (hidden by their owner): gone.
function W.BallerMark(nameOrKey, flag, expiresAt)
	local key = W.Key(W.Str(nameOrKey))
	if not key or key == "" then return false end
	if flag == "0" or flag == "3" or flag == false or flag == nil then
		ballerActive[key] = nil
		saveHeard(key, nil)
		for unit, h in pairs(ballerByUnit) do
			if h.key == key then ballerDrop(unit) end
		end
		if key == myKeyNow() then P.BallerEnsureSelf() end
		return true
	end
	local t = ballerWall()
	expiresAt = W.Num(expiresAt)
	if flag == "2" or flag == "4" then
		local untilAt = expiresAt or (t + (W.BALLER_SHADES_SECS or 259200))
		ballerActive[key] = { untilAt = untilAt, ride = false }
		saveHeard(key, untilAt)
	else
		ballerActive[key] = { untilAt = expiresAt or (t + BALLER_RIDE_TTL), ride = true }
	end
	P.glowRestack = true
	if not W.InCombat() then P.BallerSweep() end
	return true
end

-- after a /reload or a login: the heard shades that have not ended yet
function P.BallerRestore()
	local db = W.db
	local list = type(db) == "table" and type(db.ballerHeard) == "table" and db.ballerHeard or nil
	if not list then return 0 end
	local t, n = ballerWall(), 0
	for k, v in pairs(list) do
		local untilAt = tonumber(v)
		if type(k) ~= "string" or not untilAt or untilAt <= t or k == myKeyNow() then
			list[k] = nil
		elseif not ballerActive[k] then
			ballerActive[k] = { untilAt = untilAt, ride = false }
			n = n + 1
		end
	end
	return n
end
P.BALLER_OLD_SECS = BALLER_OLD_SECS


---------------------------------------------------------------------------
-- (2.9.0) GLOW UP over heads: riders' tips light up their driver. The roof light is the top layer of the one stack
-- (P.StackBottom "glow": above the mark, the emblem and the shades; 28 px instead of 40 with a mark AND shades under
-- it); everything else (the still glow, beam, aura, sparks, searchlights, starburst, spark ring and the tier-up burst)
-- is ONE backdrop frame per head, at the plate's top centre BEHIND the whole stack (a lower frame level than every
-- mark). Its own pool (W.GLOW.MAX_PLATES), at most W.GLOW.MAX_MOVING of them animated (yours first, then the plates in
-- the order the sweep meets them), the rest stills. Animation groups only, built once per holder the first time a
-- tier needs them, played and stopped with the holder: no OnUpdate, no ticker for the motion, nothing made per sweep.
-- Texture-only (no text anywhere in a holder), one anchor point and an explicit size per texture, parented under pcall.
-- Shows while W.GlowOf(key) >= 1, "Badges over heads" on, out of combat, outside instances, never for a hidden driver
-- (W.GlowOf), others' only with "Show GLOW UP on other players" (W.db.glowOthers), yours (mid-screen, as your shades,
-- while you are on the road) only with "Show my GLOW UP" (DR.GlowTierNow reads 0 when it is off).
-- The tier-up burst: on a rise against the tier this client held for that head (never on the first beacon heard: a
-- new holder starts quiet; a stale row released the holder), your own from DRIVE_GLOW, the paying rider's at once from
-- RIDE_GLOW (a forecast, held GL.FORECAST s at most, until the beacon says it); bystanders on the beacon. Reduce motion
-- or effects Light/Off (FX.Mode): every part a still (the searchlights 27 degrees each side), a tier-up one 0.6 s fade.
---------------------------------------------------------------------------

local GL = {
	byUnit = {}, free = {}, count = 0, self = nil, selfTicker = nil, forecast = {}, held = nil, dirty = true, lit = false,
	ROOF_W = 40, ROOF_H = 20, SMALL_W = 28, SMALL_H = 14, GLOW = 64, BEAM_W = 24, BEAM_H = 150, NOVA_BEAM_W = 32,
	NOVA_BEAM_H = 180, AURA_W = 96, AURA_H = 84, SPARK = 8, SPARK_RISE = 60, CONE_W = 56, CONE_H = 190, CONE_SWEEP = 30,
	CONE_SECS = 5, CONE_STILL = 27, CONE_BASE = 12, RAYS = 150, RAYS_SECS = 14, RING_R = 44, RING_SECS = 6, BURST_DONE = 1.6,
	CALM = 0.6, FORECAST = 20, RING_BURST = 40, SPARK_X = { -18, -6, 6, 18 }, SPARK_STILL = { 10, 25, 40, 55 },
	GOLD = { 0.976, 0.773, 0.243 }, VIOLET = { 0.663, 0.455, 0.961 }, AMBER = { 1, 0.62, 0.18 }, WHITE = { 1, 1, 1 },
	GLOW_TEX = "Interface\\AddOns\\Wuber\\Media\\glow", RAYS_TEX = "Interface\\AddOns\\Wuber\\Media\\fx\\rays",
	UNITS = {},
}
for i = 1, 40 do GL.UNITS[i] = "nameplate" .. i end
P.glowRestack = true -- (set by whatever changes the stack under a roof light; the glow sweep re-places then)
P.GLOW = GL -- (the tests)

function GL.max(what) return (W.GLOW and W.GLOW[what]) or (what == "MAX_PLATES" and 8 or 3) end
function GL.othersOk() return wanted() and not (W.db and W.db.glowOthers == false) and not W.InInstance() and not W.InCombat() end
function GL.calm()
	local fx = W.FX
	return not (fx and type(fx.Mode) == "function" and fx.Mode() == "full")
end

-- the tier over this key's head now: the beacon's (W.GlowOf), or the paying rider's forecast while it is newer
function GL.tierOf(key)
	if not key or type(W.GlowOf) ~= "function" then return 0 end
	local tier = tonumber((W.GlowOf(key))) or 0
	local f = GL.forecast[key]
	if f then
		if ballerWall() >= f.untilAt or tier >= f.tier then GL.forecast[key] = nil
		elseif f.tier > tier then tier = f.tier end
	end
	return tier
end

-- is anybody lit (a heard row with field 30, or a forecast)? Worked out again only after DRIVERS.
function GL.anyLit()
	if next(GL.forecast) ~= nil then return true end
	if not GL.dirty then return GL.lit end
	GL.dirty, GL.lit = false, false
	if type(W.drivers) == "table" then
		for _, d in pairs(W.drivers) do
			local g = type(d) == "table" and d.glow
			if g ~= nil and g ~= "0" then GL.lit = true break end
		end
	end
	return GL.lit
end

-- shades drawn on this key's plate (the layer under the roof light)
function GL.shadesOn(key) return othersWanted() and W.BallerMarked(key) == true end

-- a texture of the backdrop (or the roof): a cell of the atlas, or a whole file
function GL.tex(parent, layer, sub, cell, w, h, col, a, blend)
	local t = parent:CreateTexture(nil, layer, nil, sub)
	if cell:find("\\", 1, true) then
		t:SetTexture(cell)
	else
		t:SetTexture(W.GLOW.TEX)
		t:SetTexCoord(W.FX.GlowCoords(cell))
	end
	call(t, "SetBlendMode", blend or "ADD")
	t:SetVertexColor(col[1], col[2], col[3], 1)
	t:SetAlpha(a or 1)
	t:SetSize(w, h)
	t:Hide()
	return t
end

-- a looping group on a texture (kind "loop": played only while the holder moves; "hold": the still's fixed turn)
function GL.group(h, t, kind, tier)
	local g = t:CreateAnimationGroup()
	g:SetLooping(kind == "once" and "NONE" or "REPEAT")
	g.kind, g.tier = kind, tier
	local list = h.groups
	list[#list + 1] = g
	return g
end

function GL.anim(g, kind, dur, order, delay, smooth)
	local a = g:CreateAnimation(kind)
	a:SetDuration(dur)
	a:SetOrder(order or 1)
	if delay and delay > 0 then a:SetStartDelay(delay) end
	if smooth then a:SetSmoothing(smooth) end
	return a
end

function GL.new()
	local h = CreateFrame("Frame", nil, UIParent)
	call(h, "EnableMouse", false)
	call(h, "SetFrameStrata", "BACKGROUND")
	h.roof = h:CreateTexture(nil, "ARTWORK")
	h.roof:SetAllPoints(h)
	local b = CreateFrame("Frame", nil, UIParent)
	call(b, "EnableMouse", false)
	call(b, "SetFrameStrata", "BACKGROUND")
	b:SetSize(2, 2)
	h.back, h.groups, h.built = b, {}, 0
	h.glow = GL.tex(b, "BACKGROUND", -1, GL.GLOW_TEX, GL.GLOW, GL.GLOW, GL.GOLD, 0.55)
	h:Hide()
	b:Hide()
	return h
end

-- the parts a tier needs, built once per holder (tier 1 is the roof and the still glow, there from the start)
function GL.build(h, tier)
	local b = h.back
	if tier >= 2 and h.built < 2 then
		h.beam = GL.tex(b, "BACKGROUND", 1, "beam", GL.BEAM_W, GL.BEAM_H, GL.GOLD, 0.8)
		local g = GL.group(h, h.glow, "loop", 2) -- the glow swells slowly
		local s = GL.anim(g, "Scale", 1.6, 1, 0, "IN_OUT")
		s:SetScaleFrom(1, 1) s:SetScaleTo(1.18, 1.18)
		s = GL.anim(g, "Scale", 1.6, 2, 0, "IN_OUT")
		s:SetScaleFrom(1.18, 1.18) s:SetScaleTo(1, 1)
		g = GL.group(h, h.beam, "once", 2) -- (the burst) the beam grows from the bottom
		s = GL.anim(g, "Scale", 0.7, 1, 0, "OUT")
		s:SetScaleFrom(1, 0.05) s:SetScaleTo(1, 1) s:SetOrigin("BOTTOM", 0, 0)
		h.beamIn = g
		h.built = 2
	end
	if tier >= 3 and h.built < 3 then
		h.aura = GL.tex(b, "BACKGROUND", 0, "aura", GL.AURA_W, GL.AURA_H, GL.AMBER, 0.7)
		local g = GL.group(h, h.aura, "once", 3) -- (the burst) the aura snaps in from 30 %
		local s = GL.anim(g, "Scale", 0.6, 1, 0, "OUT")
		s:SetScaleFrom(0.3, 0.3) s:SetScaleTo(1, 1)
		h.auraIn = g
		h.sparks = {}
		for i = 1, 4 do
			local sp = GL.tex(b, "BORDER", 0, "spark", GL.SPARK, GL.SPARK, GL.GOLD, 1)
			h.sparks[i] = sp
			g = GL.group(h, sp, "loop", 3)
			local tr = GL.anim(g, "Translation", 2.4, 1, (i - 1) * 0.6)
			tr:SetOffset(0, GL.SPARK_RISE)
			local al = GL.anim(g, "Alpha", 2.4, 1, (i - 1) * 0.6)
			al:SetFromAlpha(1) al:SetToAlpha(0)
		end
		h.built = 3
	end
	if tier >= 4 and h.built < 4 then
		h.rays = GL.tex(b, "BACKGROUND", -2, GL.RAYS_TEX, GL.RAYS, GL.RAYS, GL.GOLD, 0.35)
		local g = GL.group(h, h.rays, "loop", 4) -- a slow starburst
		GL.anim(g, "Rotation", GL.RAYS_SECS, 1):SetDegrees(-360)
		h.ring = GL.tex(b, "BORDER", 1, "sparkring", 2 * math.floor(GL.RING_R * 64 / 50 + 0.5), 2 * math.floor(GL.RING_R * 64 / 50 + 0.5), GL.WHITE, 0.9, "BLEND")
		g = GL.group(h, h.ring, "loop", 4) -- a turning ring of sparks
		GL.anim(g, "Rotation", GL.RING_SECS, 1):SetDegrees(-360)
		h.cones, h.coneHold, h.coneFan = {}, {}, {}
		for i = 1, 2 do
			local side = i == 1 and 1 or -1 -- (degrees turn anticlockwise: the gold one leans left)
			local c = GL.tex(b, "BACKGROUND", 0, "cone", GL.CONE_W, GL.CONE_H, i == 1 and GL.GOLD or GL.VIOLET, 0.45)
			h.cones[i] = c
			g = GL.group(h, c, "loop", 4) -- sweeping 30 degrees in 5 s, pivot at the bottom centre
			local r = GL.anim(g, "Rotation", 0, 1)
			r:SetDegrees(side * GL.CONE_BASE) r:SetOrigin("BOTTOM", 0, 0)
			r = GL.anim(g, "Rotation", GL.CONE_SECS / 2, 2, 0, "IN_OUT")
			r:SetDegrees(side * GL.CONE_SWEEP) r:SetOrigin("BOTTOM", 0, 0)
			r = GL.anim(g, "Rotation", GL.CONE_SECS / 2, 3, 0, "IN_OUT")
			r:SetDegrees(-side * GL.CONE_SWEEP) r:SetOrigin("BOTTOM", 0, 0)
			g = GL.group(h, c, "hold", 4) -- the still: 27 degrees each side, held
			r = GL.anim(g, "Rotation", 0, 1)
			r:SetDegrees(side * GL.CONE_STILL) r:SetOrigin("BOTTOM", 0, 0)
			r:SetEndDelay(3600)
			h.coneHold[i] = g
			g = GL.group(h, c, "once", 4) -- (the burst) fanning out from upright
			r = GL.anim(g, "Rotation", 0.9, 1, 0, "OUT")
			r:SetDegrees(side * GL.CONE_STILL) r:SetOrigin("BOTTOM", 0, 0)
			h.coneFan[i] = g
		end
		h.built = 4
	end
end

-- (the burst parts, built the first time a burst plays on this holder)
function GL.buildBurst(h)
	if h.rings then return end
	local b = h.back
	h.rings, h.chevs, h.burst = {}, {}, {}
	for i = 1, 3 do
		local t = GL.tex(b, "BORDER", 2, "ring", GL.RING_BURST, GL.RING_BURST, i == 3 and GL.WHITE or GL.GOLD, 0)
		h.rings[i] = t
		local g = GL.group(h, t, "once", 1)
		local s = GL.anim(g, "Scale", 1.0, 1, (i - 1) * 0.2, "OUT")
		s:SetScaleFrom(0.4, 0.4) s:SetScaleTo(2.2, 2.2)
		local a = GL.anim(g, "Alpha", 1.0, 1, (i - 1) * 0.2)
		a:SetFromAlpha(0.9) a:SetToAlpha(0)
		g:SetToFinalAlpha(true)
		h.burst[i] = g
		t = GL.tex(b, "BORDER", 3, "chevron", 20, 10, GL.GOLD, 0)
		h.chevs[i] = t
		g = GL.group(h, t, "once", 1)
		local tr = GL.anim(g, "Translation", 0.9, 1, 0.1 + (i - 1) * 0.15, "OUT")
		tr:SetOffset(0, 26)
		a = GL.anim(g, "Alpha", 0.9, 1, 0.1 + (i - 1) * 0.15)
		a:SetFromAlpha(1) a:SetToAlpha(0)
		g:SetToFinalAlpha(true)
		h.burst[3 + i] = g
	end
	-- the stack dips 5 px and settles (the roof frame and the backdrop: frames with no text)
	for i, f in ipairs({ h, b }) do
		local g = f:CreateAnimationGroup()
		g.kind, g.tier = "once", 1
		local tr = GL.anim(g, "Translation", 0.15, 1, 0, "OUT")
		tr:SetOffset(0, -5)
		tr = GL.anim(g, "Translation", 0.25, 2, 0, "IN")
		tr:SetOffset(0, 5)
		h.burst[6 + i] = g
		g = f:CreateAnimationGroup() -- the calm tier-up: one 0.6 s fade
		g.kind, g.tier = "once", 1
		local a = GL.anim(g, "Alpha", GL.CALM, 1)
		a:SetFromAlpha(0) a:SetToAlpha(1)
		h.burst[8 + i] = g
	end
end

-- where the parts sit, from the roof light's height (rh): the backdrop's centre is the roof light's centre
function GL.layout(h, rw, rh)
	if h.rw == rw and h.rh == rh and h.laidTier == h.tier then return end
	h.rw, h.rh, h.laidTier = rw, rh, h.tier
	h:SetSize(rw, rh)
	local b, top = h.back, rh / 2
	h.glow:ClearAllPoints()
	h.glow:SetPoint("CENTER", b, "CENTER", 0, 0)
	if h.beam then
		local nova = (h.tier or 0) >= 4
		h.beam:SetSize(nova and GL.NOVA_BEAM_W or GL.BEAM_W, nova and GL.NOVA_BEAM_H or GL.BEAM_H)
		h.beam:ClearAllPoints()
		h.beam:SetPoint("BOTTOM", b, "CENTER", 0, top)
	end
	if h.aura then
		h.aura:ClearAllPoints()
		h.aura:SetPoint("CENTER", b, "CENTER", 0, 0)
		for i, sp in ipairs(h.sparks) do
			sp:ClearAllPoints()
			sp:SetPoint("BOTTOM", b, "CENTER", GL.SPARK_X[i], top)
		end
	end
	if h.rays then
		h.rays:ClearAllPoints()
		h.rays:SetPoint("CENTER", b, "CENTER", 0, 0)
		h.ring:ClearAllPoints()
		h.ring:SetPoint("CENTER", b, "CENTER", 0, 0)
		for _, c in ipairs(h.cones) do
			c:ClearAllPoints()
			c:SetPoint("BOTTOM", b, "CENTER", 0, top)
		end
	end
	if h.rings then
		for i = 1, 3 do
			h.rings[i]:ClearAllPoints()
			h.rings[i]:SetPoint("CENTER", b, "CENTER", 0, 0)
			h.chevs[i]:ClearAllPoints()
			h.chevs[i]:SetPoint("BOTTOM", b, "CENTER", 0, top + 2 + (i - 1) * 8)
		end
	end
end

-- shows the parts of a tier (no burst)
function GL.setTier(h, tier)
	GL.build(h, tier)
	h.tier = tier
	W.FX.GlowSign(h.roof, tier >= 4 and "baller" or "lit")
	h.glow:Show()
	if h.beam then if tier >= 2 then h.beam:Show() else h.beam:Hide() end end
	if h.aura then
		if tier >= 3 then h.aura:Show() else h.aura:Hide() end
		for _, sp in ipairs(h.sparks) do if tier >= 3 then sp:Show() else sp:Hide() end end
	end
	if h.rays then
		local on = tier >= 4
		for _, t in ipairs({ h.rays, h.ring, h.cones[1], h.cones[2] }) do if on then t:Show() else t:Hide() end end
	end
	h.laidTier = nil
	GL.motion(h, h.moving == true)
end

-- moving or still: the looping groups of the parts shown play, or stop (the stills' sparks at fixed heights)
function GL.motion(h, on)
	h.moving = on
	local tier = h.tier or 0
	for _, g in ipairs(h.groups) do
		if g.kind == "loop" then
			if on and g.tier <= tier then g:Play() else g:Stop() end
		elseif g.kind == "hold" then
			if not on and g.tier <= tier then g:Play() else g:Stop() end
		end
	end
	if h.sparks then
		for i, sp in ipairs(h.sparks) do
			sp:ClearAllPoints()
			sp:SetPoint("BOTTOM", h.back, "CENTER", GL.SPARK_X[i], (h.rh or GL.ROOF_H) / 2 + (on and 0 or GL.SPARK_STILL[i]))
			sp:SetAlpha(on and 1 or 0.8)
		end
	end
end

-- the tier-up burst (all done by GL.BURST_DONE s; calm: one GL.CALM s fade); baller: a third, white ring
function GL.burst(h, baller)
	if not (h and h:IsShown()) or W.InCombat() then return false end
	GL.buildBurst(h)
	GL.layout(h, h.rw or GL.ROOF_W, h.rh or GL.ROOF_H)
	for _, g in ipairs(h.burst) do g:Stop() end
	if GL.calm() then
		h.burst[9]:Play()
		h.burst[10]:Play()
		h.burstAt, h.burstCalm = GetTime(), true
		return true
	end
	for i = 1, 6 do
		if i ~= 3 or baller then h.burst[i]:Play() end
	end
	h.burst[7]:Play()
	h.burst[8]:Play()
	local tier = h.tier or 0
	if tier == 2 and h.beamIn then h.beamIn:Play()
	elseif tier == 3 and h.auraIn then h.auraIn:Play()
	elseif tier >= 4 and h.coneFan then
		for i = 1, 2 do
			h.coneHold[i]:Stop()
			h.coneFan[i]:Play()
		end
	end
	h.burstAt, h.burstCalm = GetTime(), false
	return true
end

-- the shades' own sparkle rests while the head shows tier 3 or 4 (one sparkle per head)
function GL.rest(shades, on)
	if shades then shades.glowRest = on or nil end
end

function GL.release(h)
	if not h then return end
	h:Hide()
	h.back:Hide()
	for _, g in ipairs(h.groups) do g:Stop() end
	if h.burst then for _, g in ipairs(h.burst) do g:Stop() end end
	h:ClearAllPoints()
	h.back:ClearAllPoints()
	if not W.InCombat() then
		pcall(h.SetParent, h, UIParent)
		pcall(h.back.SetParent, h.back, UIParent)
	end
	h.unit, h.plate, h.key, h.tier, h.moving, h.lift, h.rw, h.rh = nil, nil, nil, nil, nil, nil, nil, nil
end

function GL.drop(unit)
	local h = GL.byUnit[unit]
	if not h then return end
	GL.byUnit[unit] = nil
	GL.count = GL.count - 1
	GL.rest(ballerByUnit[unit], false)
	GL.release(h)
	GL.free[#GL.free + 1] = h
end

-- (re)anchors a plate holder at its key's place in the stack
function GL.place(h, plate, key)
	local lift = P.StackBottom(key, "glow")
	local small = markTop(key) > 0 and GL.shadesOn(key)
	local rw, rh = small and GL.SMALL_W or GL.ROOF_W, small and GL.SMALL_H or GL.ROOF_H
	if h.lift ~= lift or h.plate ~= plate or h.rh ~= rh then
		h:ClearAllPoints()
		h:SetPoint("BOTTOM", plate, "TOP", 0, lift)
		h.back:ClearAllPoints()
		h.back:SetPoint("CENTER", plate, "TOP", 0, lift + rh / 2)
		h.lift = lift
	end
	GL.layout(h, rw, rh)
end

function GL.try(unit)
	if GL.byUnit[unit] or GL.count >= GL.max("MAX_PLATES") then return nil end
	if api(UnitIsUnit, unit, "player") == true then return nil end -- yours is drawn mid-screen
	local key = playerKey(unit)
	local tier = GL.tierOf(key)
	if tier < 1 then return nil end
	local plate = getPlate(unit)
	if not plate then return nil end
	local h = table.remove(GL.free) or GL.new()
	for _, f in ipairs({ h, h.back }) do
		if not pcall(f.SetParent, f, plate) then pcall(f.SetParent, f, UIParent) end
		call(f, "SetFrameStrata", "BACKGROUND")
		call(f, "SetScale", 1)
	end
	-- the backdrop under every mark on this plate: one level below the plate's children
	local lv = tonumber(call(h.back, "GetFrameLevel"))
	if lv and lv > 0 then call(h.back, "SetFrameLevel", lv - 1) end
	h.unit, h.plate, h.key, h.lift, h.moving = unit, plate, key, nil, false
	GL.setTier(h, tier)
	GL.place(h, plate, key)
	h:Show()
	h.back:Show()
	GL.byUnit[unit] = h
	GL.count = GL.count + 1
	GL.rest(ballerByUnit[unit], tier >= 3)
	-- a driver heard before at a lower tier who just rose (0 to LIT makes the holder): the burst, as for a held head
	local d = W.drivers and W.drivers[key]
	if type(d) == "table" and d.glowRoseAt and W.Now() - d.glowRoseAt < 5 then
		d.glowRoseAt = nil
		GL.burst(h, false)
	end
	return h
end

-- moving or still for every holder: yours first, then the plates in the order the sweep meets them
function GL.budget()
	local left = GL.calm() and 0 or GL.max("MAX_MOVING")
	local s = GL.self
	if s and s:IsShown() then
		local on = left > 0
		if on then left = left - 1 end
		if s.moving ~= on then GL.motion(s, on) end
	end
	if GL.count <= 0 then return end
	for i = 1, 40 do
		local h = GL.byUnit[GL.UNITS[i]]
		if h then
			local on = left > 0
			if on then left = left - 1 end
			if h.moving ~= on then GL.motion(h, on) end
		end
	end
end

---------------------------------------------------------------------------
-- Your own: mid-screen over your crown, emblem and shades (P.SelfShadesUp), while you are on the road
---------------------------------------------------------------------------

function GL.selfTier()
	if not wanted() or W.InCombat() or W.InInstance() then return 0 end
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.GlowTierNow) ~= "function" then return 0 end
	if type(DR.Selling) == "function" and DR.Selling() ~= true then return 0 end
	return tonumber((DR.GlowTierNow())) or 0
end

function GL.placeSelf()
	local h = GL.self
	if not (h and h:IsShown()) then return end
	local zoom = W.Num(api(GetCameraZoom))
	local a = (zoom and zoom < 0.8) and 0 or 1 -- first person: nothing over the head
	if h.lastA ~= a then h.lastA = a h:SetAlpha(a) h.back:SetAlpha(a) end
	local k = zoom and zoom > 0 and math.max(0.35, math.min(2.5, SELF_REF_ZOOM / zoom)) or 1
	local sh = P.BallerSelf()
	local up = sh and ((W.Num(sh.lastUp) or P.SelfShadesUp()) + BALLER_SIZE + STACK_GAP) or P.SelfShadesUp()
	local small = sh ~= nil and selfCrown ~= nil and selfCrown:IsShown()
	local rw, rh = small and GL.SMALL_W or GL.ROOF_W, small and GL.SMALL_H or GL.ROOF_H
	if h.lastK ~= k or h.lastUp ~= up or h.rh ~= rh then
		h.lastK, h.lastUp = k, up
		call(h, "SetScale", k)
		call(h.back, "SetScale", k)
		h:ClearAllPoints()
		h:SetPoint("BOTTOM", UIParent, "CENTER", 0, up)
		h.back:ClearAllPoints()
		h.back:SetPoint("CENTER", UIParent, "CENTER", 0, up + rh / 2)
	end
	GL.layout(h, rw, rh)
end

function GL.hideSelf()
	local h = GL.self
	if h and h:IsShown() then
		GL.release(h)
		GL.rest(ballerSelf, false)
	end
	if GL.selfTicker then
		GL.selfTicker:Cancel()
		GL.selfTicker = nil
	end
end

-- shows, updates or hides your own; burst: play the tier-up (baller: the third ring). Returns the holder or nil.
function GL.ensureSelf(burst, baller)
	local tier = GL.selfTier()
	if tier < 1 then GL.hideSelf() return nil end
	local h = GL.self
	if not h then
		h = GL.new()
		h.isSelf = true
		GL.self = h
	end
	if not h:IsShown() then
		h.lastK, h.lastUp, h.lastA, h.rh, h.tier, h.moving = nil, nil, nil, nil, nil, false
		h:Show()
		h.back:Show()
	end
	if h.tier ~= tier then GL.setTier(h, tier) end
	GL.placeSelf()
	GL.rest(ballerSelf, tier >= 3)
	if not GL.selfTicker then GL.selfTicker = W.Every(0.2, GL.placeSelf) end -- placement only (the camera's zoom), as your shades
	GL.budget()
	if burst then GL.burst(h, baller) end
	return h
end
P.GlowSelf = function() return (GL.self and GL.self:IsShown()) and GL.self or nil end

---------------------------------------------------------------------------
-- The sweep (2 s, DRIVERS, DRIVE_GLOW, SETTINGS)
---------------------------------------------------------------------------

function P.GlowSweep()
	if W.InCombat() then return end
	GL.ensureSelf()
	local others = GL.othersOk()
	local restack = P.glowRestack
	P.glowRestack = false
	if GL.count > 0 then
		for i = 1, 40 do
			local unit = GL.UNITS[i]
			local h = GL.byUnit[unit]
			if h then
				local key = others and playerKey(unit) or nil
				local tier = (key and key == h.key) and GL.tierOf(key) or 0
				if tier < 1 or getPlate(unit) ~= h.plate then
					GL.drop(unit)
				else
					local was = h.tier or 0
					if tier ~= was then GL.setTier(h, tier) end
					-- the stack under it is worked out again only after something under it came or went (P.glowRestack:
					-- a mark, shades, a setting, a beacon): reading it makes garbage, and a sweep with eight glows makes none
					if restack then GL.place(h, h.plate, key)
					elseif h.laidTier ~= h.tier then GL.layout(h, h.rw or GL.ROOF_W, h.rh or GL.ROOF_H) end
					GL.rest(ballerByUnit[unit], tier >= 3)
					if tier > was and was >= 1 then
						GL.burst(h, false)
						local d = W.drivers and W.drivers[key]
						if type(d) == "table" then d.glowRoseAt = nil end
					end
				end
			end
		end
	end
	if others and GL.count < GL.max("MAX_PLATES") and GL.anyLit() then
		for i = 1, 40 do
			local unit = GL.UNITS[i]
			if not GL.byUnit[unit] and api(UnitExists, unit) == true then GL.try(unit) end
		end
	end
	GL.budget()
end

function P.GlowReleaseAll()
	for unit in pairs(GL.byUnit) do GL.drop(unit) end
end

function P.GlowHolder(unit)
	local h = unit and GL.byUnit[unit]
	return (h and h:IsShown()) and h or nil
end

function P.GlowCount() return GL.count end

-- the paying rider: the driver's head goes up at once (RIDE_GLOW), without waiting for the beacon
function GL.onRideGlow(r)
	local g = type(r) == "table" and r.glow
	if type(g) ~= "table" or not g.up or not GL.othersOk() then return end
	local key = W.Str(r.driverKey) or (W.Str(r.driver) and W.Key(W.Str(r.driver)))
	local tier = tonumber(g.tier) or 0
	if not key or tier < 1 then return end
	GL.forecast[key] = { tier = tier, untilAt = ballerWall() + GL.FORECAST }
	for i = 1, 40 do
		local unit = GL.UNITS[i]
		if playerKey(unit) == key then
			local h = GL.byUnit[unit]
			if h then
				if (h.tier or 0) < tier then GL.setTier(h, tier) end
				GL.place(h, h.plate, key)
			else
				h = GL.try(unit)
			end
			GL.budget()
			if h then GL.burst(h, g.baller == true) end
			return
		end
	end
end

W.Listen("RIDE_GLOW", function(r) W.Safe("glow ride", GL.onRideGlow, r) end)
W.Listen("DRIVE_GLOW", function(tier, was, why)
	tier, was = tonumber(tier) or 0, tonumber(was) or 0
	W.Safe("glow self", GL.ensureSelf, tier > was and (why == "tip" or why == "baller"), why == "baller")
end)
W.Listen("DRIVERS", function()
	GL.dirty, P.glowRestack = true, true
	if GL.count > 0 or GL.anyLit() then W.Safe("glow sweep", P.GlowSweep) end
end)

W.Listen("DRIVE_RITUAL", function(name, phase, data)
	if phase ~= "s" or type(data) ~= "table" then return end
	local key = W.Str(data.key) or (W.Str(name) and W.Key(W.Str(name)))
	if not key then return end
	local once = tostring(W.Plain(data.ride) or "?") .. ":" .. key
	if beamP.seen[once] then return end
	beamP.seen[once] = true
	W.Safe("plate beam", P.BeamOn, key, data.caster)
end)
W.Listen("RIDE", function(r)
	if not cast.key then return end
	if type(r) ~= "table" or r ~= W.ride or r.state == "arrived" or r.state == "done" or (r.state ~= "portal" and r.state ~= "summoning" and r.state ~= "ingroup" and r.state ~= "invited" and r.state ~= "accepted") then
		P.CastPortalOff()
	end
end)
W.On("PLAYER_REGEN_DISABLED", function()
	if cast.holder and cast.holder:IsShown() then cast.holder:Hide() cast.unit = nil end -- our own frame only
	if beamP.holder and beamP.holder:IsShown() then beamP.holder:Hide() beamP.run = nil end -- (released after combat)
	for _, h in pairs(ballerByUnit) do if h:IsShown() then h:Hide() end end
	hideSelfShades() -- (the ticker stops too; PLAYER_REGEN_ENABLED looks again: gone or switched off meanwhile = not back)
	ballerSparkleStop()
	for _, h in pairs(GL.byUnit) do h:Hide() h.back:Hide() end -- (2.9.0) GLOW UP: hidden at once, nothing moved
	if GL.self and GL.self:IsShown() then GL.self:Hide() GL.self.back:Hide() end
end)
W.On("PLAYER_REGEN_ENABLED", function()
	if cast.key then W.Safe("cast portal", P.CastPortalUpdate) end
	if beamP.holder and not beamP.run and beamP.unit then beamRelease() end
	local myK = myKeyNow()
	for _, h in pairs(ballerByUnit) do
		if h.key and W.BallerMarked(h.key) and othersWanted() and not W.InInstance() and not (not ownWanted() and myK and h.key == myK) then h:Show() end
	end
	W.Safe("baller sweep", P.BallerSweep)
	W.Safe("baller self", P.BallerEnsureSelf)
	if ballerAny() then ballerSparkleStart() end
	for _, h in pairs(GL.byUnit) do h:Show() h.back:Show() end
	if GL.self then GL.self.tier = nil GL.hideSelf() end -- (the sweep shows it again, where it belongs now)
	W.Safe("glow sweep", P.GlowSweep)
end)

W.On("NAME_PLATE_UNIT_ADDED", function(unit)
	P.OnPlateAdded(unit)
	ballerTryUnit(unit)
	if GL.anyLit() and GL.othersOk() then GL.try(W.Str(unit) or "") GL.budget() end
	if cast.key then W.Safe("cast portal", P.CastPortalUpdate) end
end)
W.On("NAME_PLATE_UNIT_REMOVED", function(unit)
	P.OnPlateRemoved(unit)
	ballerDrop(unit)
	GL.drop(W.Str(unit) or "")
	if cast.unit == unit then castRelease() end
	if beamP.unit == unit then beamRelease() end
end)
W.On("PLAYER_ENTERING_WORLD", function()
	-- a new zone rebuilds the plates
	P.ReleaseAll()
	P.BallerReleaseAll()
	P.GlowReleaseAll()
	GL.hideSelf()
	P.glowRestack = true
	if ballerSelf and ballerSelf:IsShown() then hideSelfShades() end -- (an instance hides them; the sweep below brings them back)
	emblem("ReleaseAll")
	W.After(1, function()
		P.Sweep()
		P.BallerSweep()
		P.EnsureSelf()
		P.GlowSweep()
	end)
end)

W.Listen("SETTINGS", function(key)
	if key == nil or key == "plates" or key == "emblems" then P.Refresh() P.BallerSweep()
	elseif key == "ballerShades" or key == "ballerOthers" then P.BallerSweep() P.BallerEnsureSelf() end
	if key == nil or key == "fx" or key == "reduceMotion" then
		if ballerAny() then ballerSparkleStart() end
	end
	if cast.key and (key == nil or key == "fx" or key == "reduceMotion") then W.Safe("cast portal", P.CastPortalUpdate) end
	-- (2.9.0) GLOW UP: its own two settings, the stack under it, and stills under Reduce motion / effects Light or Off
	if key == nil or key == "plates" or key == "emblems" or key == "glowMine" or key == "glowOthers" or key == "ballerShades"
		or key == "ballerOthers" or key == "fx" or key == "reduceMotion" then
		GL.dirty, P.glowRestack = true, true
		if not GL.othersOk() then P.GlowReleaseAll() end
		W.Safe("glow sweep", P.GlowSweep)
	end
end)
W.Listen("DRIVERS", function()
	-- a beacon brought a badge or took one away: the sweep sorts it out (cheap)
	if wanted() then P.Sweep() end
end)

W.OnLogin(function()
	hookTooltip()
	W.Safe("baller restore", P.BallerRestore)
	W.Every(2, function() P.Sweep() P.BallerSweep() P.GlowSweep() end)
	P.EnsureSelf()
end)

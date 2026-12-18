-- Module: FX.Nameplates
-- Purpose: crowns and badges over heads, and the mouse-over tooltip line (was Nameplates.lua).
-- API: W.Plates (2.6.5: P.CastPortalOn, P.CastPortalOff, P.CastPortalUpdate, P.CastPortal: the warlock's portal;
--   P.BeamOn, P.BeamOff, P.Beam: the rider beamed up)
-- Internals: hook slot emblem (set by FX.Emblem: the Pioneers' emblems follow the same plates)
-- Uses: Theme.Widgets
--   (T.PioneerLook, T.PioneerBadge, T.PIONEER are read at run time)
-- Later: (none)
-- Events: listens On NAME_PLATE_UNIT_ADDED, On NAME_PLATE_UNIT_REMOVED, On PLAYER_ENTERING_WORLD, Listen
--   SETTINGS, Listen DRIVERS, Listen RITUAL, Listen RIDE, Listen DRIVE_RITUAL, On PLAYER_REGEN_DISABLED, On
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
-- 2.8.1 BALLER MODE: over-head Gold Aviator Shades with calm sparkle
-- Attached to the rider's nameplate (same pattern as FX.Emblem), for the ride
-- and 10 minutes after, seen by Wuber users only, combat-safe (hidden in combat,
-- never over Blizzard's own frames), texture-only (no text, no Scale).
---------------------------------------------------------------------------

local BALLER_SIZE = 44
local BALLER_MAX = 8
local BALLER_RIDE_TTL = 1200 -- safety cap (20 min) while ride is active
local BALLER_COLS = 8
local BALLER_ROWS = 4
local BALLER_FRAMES = 32
local BALLER_DU = 1 / BALLER_COLS
local BALLER_DV = 1 / BALLER_ROWS
local BALLER_SPIN_SECS = 2.4 -- full 360-deg 3D yaw turn (calm, matches crown rhythm)
local ballerActive = {}      -- [key] = { untilAt = number, ride = bool }
local ballerByUnit = {}      -- [unit] = holder
local ballerFree = {}
local ballerCount = 0
local ballerTicker
local ballerAcc = 0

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

local function ballerNow()
	if type(W.Now) == "function" then return W.Now() end
	return clock()
end

local function ballerSparkleStop()
	if ballerTicker then ballerTicker:SetScript("OnUpdate", nil) ballerTicker:Hide() end
end

local function ballerTickerOnUpdate(_, dt)
	ballerAcc = ballerAcc + (tonumber(dt) or 0)
	if ballerAcc < 0.05 then return end
	ballerAcc = 0
	if ballerCount <= 0 or W.InCombat() then ballerSparkleStop() return end
	local now = ballerNow()
	local pulse = 0.25 + 0.25 * (0.5 + 0.5 * math.sin(now * 2.4))
	local frame = math.floor((now / BALLER_SPIN_SECS) * BALLER_FRAMES) % BALLER_FRAMES
	for _, h in pairs(ballerByUnit) do
		if h:IsShown() then
			if h.sparkle then h.sparkle:SetAlpha(pulse) end
			ballerSetFrame(h, frame)
		end
	end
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
	h.unit, h.plate, h.key = nil, nil, nil
	ballerFree[#ballerFree + 1] = h
end

local function ballerDrop(unit)
	local h = ballerByUnit[unit]
	if h then
		ballerByUnit[unit] = nil
		ballerCount = ballerCount - 1
		ballerRelease(h)
		if ballerCount <= 0 then ballerSparkleStop() end
	end
end

function W.BallerMarked(nameOrKey)
	local key = W.Key(W.Str(nameOrKey))
	if not key then return false end
	local e = ballerActive[key]
	if not e then return false end
	if ballerNow() >= (e.untilAt or 0) then
		ballerActive[key] = nil
		return false
	end
	return true
end

local function ballerTryUnit(unit)
	if not unit or ballerByUnit[unit] or ballerCount >= BALLER_MAX then return false end
	if not wanted() or W.InInstance() or W.InCombat() then return false end
	local key = playerKey(unit)
	if not key or not W.BallerMarked(key) then return false end
	local myK = W.myKey or W.Me()
	if myK and key == myK and W.db and W.db.ballerShades == false then return false end
	local plate = getPlate(unit)
	if not plate then return false end
	local h = table.remove(ballerFree) or ballerNewHolder()
	h:ClearAllPoints()
	if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
	call(h, "SetFrameStrata", "BACKGROUND")
	call(h, "SetScale", 1)
	local under = lookFor(key)
	local lift = (under == "crown" and 50) or (under and 28) or 4
	if under == "crown" and mooHere() then lift = lift + 40 end
	h:SetSize(BALLER_SIZE, BALLER_SIZE)
	h:SetPoint("BOTTOM", plate, "TOP", 0, lift)
	h.unit, h.plate, h.key = unit, plate, key
	h:Show()
	ballerByUnit[unit] = h
	ballerCount = ballerCount + 1
	ballerSparkleStart()
	return true
end

function P.BallerSweep()
	if W.InCombat() then return end
	local t = ballerNow()
	for k, e in pairs(ballerActive) do
		if t >= (e.untilAt or 0) then ballerActive[k] = nil end
	end
	-- (2.8.2) nobody BALLER: drop any shades still held and walk no nameplate (this runs every 2 s and on events)
	if next(ballerActive) == nil then
		if ballerCount > 0 or next(ballerByUnit) ~= nil then
			for unit in pairs(ballerByUnit) do ballerDrop(unit) end
		end
		return
	end
	local myK = W.myKey or W.Me()
	local hideOwn = W.db and W.db.ballerShades == false
	for unit, h in pairs(ballerByUnit) do
		if not wanted() or W.InInstance() or not W.BallerMarked(h.key) or playerKey(unit) ~= h.key
			or (hideOwn and myK and h.key == myK) then
			ballerDrop(unit)
		end
	end
	if not wanted() or W.InInstance() then return end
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

function W.BallerMark(nameOrKey, flag, expiresAt)
	local key = W.Key(W.Str(nameOrKey))
	if not key or key == "" then return false end
	if flag == "0" or flag == false or flag == nil then
		ballerActive[key] = nil
		for unit, h in pairs(ballerByUnit) do
			if h.key == key then ballerDrop(unit) end
		end
		return true
	end
	local t = ballerNow()
	if flag == "2" then
		ballerActive[key] = { untilAt = expiresAt or (t + (W.BALLER_SHADES_SECS or 600)), ride = false }
	else
		ballerActive[key] = { untilAt = expiresAt or (t + BALLER_RIDE_TTL), ride = true }
	end
	if not W.InCombat() then P.BallerSweep() end
	return true
end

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
	ballerSparkleStop()
end)
W.On("PLAYER_REGEN_ENABLED", function()
	if cast.key then W.Safe("cast portal", P.CastPortalUpdate) end
	if beamP.holder and not beamP.run and beamP.unit then beamRelease() end
	local myK = W.myKey or W.Me()
	local hideOwn = W.db and W.db.ballerShades == false
	for _, h in pairs(ballerByUnit) do
		if h.key and W.BallerMarked(h.key) and wanted() and not W.InInstance() and not (hideOwn and myK and h.key == myK) then h:Show() end
	end
	W.Safe("baller sweep", P.BallerSweep)
	if ballerCount > 0 then ballerSparkleStart() end
end)

W.On("NAME_PLATE_UNIT_ADDED", function(unit)
	P.OnPlateAdded(unit)
	ballerTryUnit(unit)
	if cast.key then W.Safe("cast portal", P.CastPortalUpdate) end
end)
W.On("NAME_PLATE_UNIT_REMOVED", function(unit)
	P.OnPlateRemoved(unit)
	ballerDrop(unit)
	if cast.unit == unit then castRelease() end
	if beamP.unit == unit then beamRelease() end
end)
W.On("PLAYER_ENTERING_WORLD", function()
	-- a new zone rebuilds the plates
	P.ReleaseAll()
	P.BallerReleaseAll()
	emblem("ReleaseAll")
	W.After(1, function()
		P.Sweep()
		P.BallerSweep()
		P.EnsureSelf()
	end)
end)

W.Listen("SETTINGS", function(key)
	if key == nil or key == "plates" then P.Refresh() P.BallerSweep()
	elseif key == "ballerShades" then P.BallerSweep() end
	if key == nil or key == "fx" or key == "reduceMotion" then
		if ballerCount > 0 then ballerSparkleStart() end
	end
	if cast.key and (key == nil or key == "fx" or key == "reduceMotion") then W.Safe("cast portal", P.CastPortalUpdate) end
end)
W.Listen("DRIVERS", function()
	-- a beacon brought a badge or took one away: the sweep sorts it out (cheap)
	if wanted() then P.Sweep() end
end)

W.OnLogin(function()
	hookTooltip()
	W.Every(2, function() P.Sweep() P.BallerSweep() end)
	P.EnsureSelf()
end)

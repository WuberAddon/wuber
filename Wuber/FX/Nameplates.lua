-- Module: FX.Nameplates
-- Purpose: crowns and badges over heads, and the mouse-over tooltip line (was Nameplates.lua).
-- API: W.Plates (2.6.5: P.CastPortalOn, P.CastPortalOff, P.CastPortalUpdate, P.CastPortal: the warlock's portal;
--   P.BeamOn, P.BeamOff, P.Beam: the rider beamed up; 2.8.1/2.8.2 BALLER MODE:
--   P.BallerSweep, P.BallerEnsureSelf, P.BallerSelf, P.BallerSelfTicking, P.BallerRestore, P.MarkTop, P.StackBottom,
--   P.SelfShadesUp: the Gold Aviator Shades and the one over-head stack; 2.9.0 GLOW UP: P.GlowSweep, P.GlowSelf,
--   P.GlowHolder, P.GlowCount, P.GlowReleaseAll, P.GLOW, and the stack's "glow" layer; 2.9.0 Christmas hat:
--   P.XmasSweep, P.XmasReleaseAll, P.XmasHolder, P.XmasCount;
--   2.9.2 top driver ranks: P.TopRankHolder; 2.9.5: P.PlateLift, how far everything over a head goes up on a plate another
--   nameplate addon draws; 3.0.0: P.Shine, P.TINT, the theme's and the look's colours as they show in the game world)
-- Internals: hook slot emblem (set by FX.Emblem: the Pioneers' emblems follow the same plates)
-- Uses: Theme.Widgets
--   (T.PioneerLook, T.PioneerBadge, T.PIONEER are read at run time)
-- Later: Drive.Glow (who wears the shades: W.BallerMarked, W.BallerAny, W.BallerRestore; a driver's tier: W.GlowSeen, W.GlowAhead,
--   W.GlowRose)
-- Events: listens On NAME_PLATE_UNIT_ADDED, On NAME_PLATE_UNIT_REMOVED, On PLAYER_ENTERING_WORLD, Listen
--   SETTINGS, Listen DRIVERS, Listen RITUAL, Listen RIDE, Listen DRIVE_RITUAL, Listen DRIVE_GLOW, Listen RIDE_GLOW, Listen BALLER_MARK, On PLAYER_REGEN_DISABLED, On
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

-- Who wears what is Drive.Glow's, a file of its own: a /reload without a restart after an update can run this one without it.
local Worn = {
	marked = function(key) return W.BallerMarked ~= nil and W.BallerMarked(key) end,
	any = function(but) return W.BallerAny ~= nil and W.BallerAny(but) end,
	seen = function(key) return W.GlowSeen and W.GlowSeen(key) or 0 end,
	ahead = function() return W.GlowAhead ~= nil and W.GlowAhead() end,
	rose = function(key) return W.GlowRose and W.GlowRose(key) or nil end,
}

-- (3.0.0) The colours, from the theme and the look in force. What is drawn over heads lies on the game world, never on a page of
-- Wuber's: most of it is light, added to what is behind it, and the words stand on a dark plate of their own. A light theme's
-- violet or amber is a dark ink made for paper and would be next to nothing there, so P.Shine makes it as bright as it takes.
-- Written into the same tables again with every change of theme or look (Tint.paint, at the end of the file): nothing here is
-- worked out while something moves.
local Tint = {
	gold = { 0.976, 0.773, 0.243 }, warm = { 1, 0.847, 0.4 }, amber = { 0.976, 0.635, 0.243 }, -- (Classic's, until the login)
	word = { 0.778, 0.640, 0.974 }, -- (the theme's violet, paler: the driver line in the game's tooltip)
	-- Wuber's own violet, the same in every theme: portal and beam, and SUPERNOVA (nova). In an orange theme they would read as paid gold.
	violet = { 0.663, 0.455, 0.961 }, nova = { 0.784, 0.635, 1 },
	black = { 0, 0, 0 },
}
P.TINT = Tint

-- P.Shine(colour, out) -> out: a colour (as T.RGB takes it) as it shows in the world: itself where it reads on black, else its own hue
-- as bright as it goes, and from there paler until it does
function P.Shine(colour, out)
	local T = W.Theme
	out = out or {}
	out[1], out[2], out[3] = T.RGB(colour)
	local r, g, b = out[1], out[2], out[3]
	local best = math.max(r, g, b, 0.01)
	for i = 0, 20 do
		if T.Contrast(out, Tint.black) >= 4.5 then break end
		local k = i / 20
		out[1], out[2], out[3] = r / best + (1 - r / best) * k, g / best + (1 - g / best) * k, b / best + (1 - b / best) * k
	end
	return out
end

local MAX_FRAMES = 10
local CROWN_SIZE = 46        -- px: the crown frame (the crown fills about 80% of it)
local BADGE_SIZE = 26
local CROWN_GAP = 2          -- px between the plate's top and the crown frame's bottom
local BADGE_GAP = 2
local PIONEER_SIZE = 22      -- the Pioneer variant's disc
local MOO_LIFT = 40          -- Moo draws a cow over guildies: sit clear above it
local CUSTOM_LIFT = 36       -- (2.9.5) Plater / Threat Plates draw their own bar with buff rows over it: sit above two rows
local FRIENDLY_CVARS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers" }
local SELF_REF_ZOOM = 12     -- camera distance (yards) at which your own crown is its base size

local byUnit = {}            -- [unit token] = holder
local free = { crown = {}, badge = {}, pioneer = {}, toprank = {} }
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

local function xmasOn()
	return type(W.XmasHatOn) == "function" and W.XmasHatOn() == true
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

-- (2.9.2) top-rank driver while actively selling (beacon rank >= rung 9 / 5,000+, open/busy only, not hidden)
local function topRankFor(key)
	local d = driverFor(key)
	if not d or (d.state ~= "open" and d.state ~= "busy") then return nil end
	local rank = W.Num(d.rank)
	if not rank or type(W.RankOf) ~= "function" then return nil end
	local rung, title = W.RankOf(rank)
	if not rung or rung < (W.TOP_RANK_RUNG or 9) then return nil end
	local id = W.FX and type(W.FX.TitleForRung) == "function" and W.FX.TitleForRung(rung, false) or nil
	if not id or not (W.FX and W.FX.Has("title_" .. id)) then return nil end
	return id, rung, title, rank, d
end

local function topRankLabel(key, d)
	local raw = (type(d) == "table" and (W.Str(d.short) or W.Str(d.name))) or key or ""
	if type(W.ShowName) == "function" and raw ~= "" then return W.ShowName(raw, "driver") end
	return raw
end

-- "crown", "pioneer" (with "rider" / "driver"), "toprank" (with title id), "badge" (with the badge id) or nil
local function lookFor(key)
	if not key or xmasOn() then return nil end
	if W.IsCreator(key) then return "crown" end
	local pioneer = pioneerOf(key)
	if pioneer then return "pioneer", pioneer end
	local topId = topRankFor(key)
	if topId then return "toprank", topId end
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

-- (2.9.5) Is this plate drawn by Plater (plate.unitFrame, PlaterOnScreen while it shows its own) or by Threat Plates
-- (plate.TPFrame, Active while it shows its own)? Both keep the game's plate as the parent and centre their bar on it, with
-- the cast bar under it and the buff rows over it. Only those two marks are read, never a size or a place; a plate either
-- addon leaves to the game has neither mark set. drawn: it is theirs now; known: the addon is there and may still say so.
local function customPlate(plate)
	if plate.IsForbidden and W.Plain(plate:IsForbidden()) ~= false then return false, false end
	local pf, tf = W.Plain(rawget(plate, "unitFrame")), W.Plain(rawget(plate, "TPFrame"))
	local plater, threat = type(pf) == "table", type(tf) == "table"
	if plater and W.Plain(pf.PlaterOnScreen) == true then return true, true end
	if threat and W.Plain(tf.Active) == true then return true, true end
	return false, plater or threat
end

-- P.PlateLift(plate) -> px everything over the head goes up on this plate (0 on the game's own), known
local function plateLift(plate)
	if type(plate) ~= "table" then return 0, false end
	local ok, drawn, known = pcall(customPlate, plate)
	if not ok then return 0, false end
	return drawn and CUSTOM_LIFT or 0, known
end
P.PlateLift = plateLift

local function newHolder(kind, badge)
	local fx = W.FX
	if not fx then return nil end
	local h
	if kind == "crown" then
		h = fx.Crown(UIParent, CROWN_SIZE, 0)
	elseif kind == "pioneer" then
		local T = W.Theme
		h = T and type(T.PioneerBadge) == "function" and T.PioneerBadge(UIParent, badge, PIONEER_SIZE, false) or nil
	elseif kind == "toprank" then
		-- (2.9.2) top-tier badge + gold driver name while selling: fixed scale 1, never Scale-animated
		local T = W.Theme
		local frame = CreateFrame("Frame", nil, UIParent)
		call(frame, "EnableMouse", false)
		local emb = fx.Flipbook(frame, "title_" .. badge, BADGE_SIZE)
		if not emb then return nil end
		emb:SetPoint("LEFT", frame, "LEFT", 0, 0)
		frame.emblem = emb
		local pill = CreateFrame("Frame", nil, frame)
		call(pill, "EnableMouse", false)
		pill:SetPoint("LEFT", emb, "RIGHT", 4, 0)
		if T and type(T.Rounded) == "function" then
			-- (the island's colours: dark in every theme and look, with a gold that reads on it)
			pill.bg = T.Rounded(pill, T.Look("island.fill"), 8, "BACKGROUND", 0)
			if pill.bg and pill.bg.SetAlpha then pill.bg:SetAlpha(0.78) end
		end
		local fs = T and type(T.Text) == "function" and T.Text(pill, "sub", "gold", "LEFT", "bold") or pill:CreateFontString(nil, "OVERLAY")
		if not (T and type(T.Text) == "function") then
			fs:SetTextColor(0.976, 0.773, 0.243, 1)
		end
		fs:SetPoint("LEFT", pill, "LEFT", 6, 0)
		frame.pill, frame.name = pill, fs
		frame.Paint = function(self)
			if not (T and T.Look) then return end
			if self.pill.bg then self.pill.bg:SetColor(T.Look("island.fill"), 1) end
			self.name:SetTextColor(T.RGB(T.Look("island.tag")))
		end
		frame:Paint()
		frame.SetTopRank = function(self, tid, label)
			label = W.Str(label) or ""
			if tid and self.emblem and self.topTitleId ~= tid then
				self.emblem:SetBook("title_" .. tid)
				self.topTitleId = tid
			end
			self.topLabel = label
			self.name:SetText(label)
			local nw = (T and type(T.MeasureText) == "function" and W.Num(T.MeasureText(label, "sub", "bold"))) or (#label * 7)
			nw = math.max(24, math.ceil(nw * 1.06) + 2)
			self.name:SetWidth(nw)
			self.name:SetJustifyH("CENTER") -- (the spare room on both sides of the name)
			local pw = nw + 12
			self.pill:SetSize(pw, 20)
			self.topW = BADGE_SIZE + 4 + pw
			self:SetSize(self.topW, BADGE_SIZE)
			return true
		end
		frame.Refresh = function(self)
			if self.emblem and self.emblem.Refresh then self.emblem:Refresh() end
		end
		frame.topTitleId = badge
		frame:SetTopRank(badge, "")
		h = frame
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
	if h.plateKind ~= "toprank" or not W.InCombat() then
		pcall(h.SetParent, h, UIParent)
	end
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
		P.glowRestack = true -- (2.9.0) the GLOW UP stars above it move down at the next glow sweep
	end
end

local function place(h, plate)
	h:ClearAllPoints()
	if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
	call(h, "SetScale", 1)
	local up = plateLift(plate)
	h.plateUp = up
	if h.plateKind == "crown" then
		h:SetSize(CROWN_SIZE, CROWN_SIZE)
		h:SetPoint("BOTTOM", plate, "TOP", 0, CROWN_GAP + (mooHere() and MOO_LIFT or 0) + up)
	elseif h.plateKind == "toprank" then
		h:SetSize(h.topW or (BADGE_SIZE + 60), BADGE_SIZE)
		h:SetPoint("BOTTOM", plate, "TOP", 0, BADGE_GAP + up)
	else
		local size = h.plateKind == "pioneer" and PIONEER_SIZE or BADGE_SIZE
		h:SetSize(size, size)
		h:SetPoint("BOTTOM", plate, "TOP", 0, BADGE_GAP + up)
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
	if kind == "toprank" and h.SetTopRank then
		h:SetTopRank(badge, topRankLabel(key, driverFor(key)))
	end
	local ok = pcall(place, h, plate)
	if not ok then
		release(h)
		return nil
	end
	if kind == "crown" and h.SetSeed then h:SetSeed(key) end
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
	if kind == "toprank" and (W.InCombat() or W.InInstance()) then return end
	local plate = getPlate(unit)
	if not plate then return end
	local h = attach(unit, plate, kind, badge, key)
	if h then
		byUnit[unit] = h
		count = count + 1
		P.glowRestack = true
	end
end

-- (2.9.5) the plate changed hands since h was placed (Plater or Threat Plates took it, or gave it back): move h
local function relift(unit)
	local h = byUnit[unit]
	if not h or (h.plateKind == "toprank" and W.InCombat()) then return end
	if plateLift(h.plate) == h.plateUp then return end
	pcall(place, h, h.plate)
end

function P.OnPlateAdded(unit)
	unit = W.Str(unit)
	if not unit then return end
	drop(unit) -- tokens are recycled: never keep an old frame on a re-added token
	tryUnit(unit)
	emblem("Added", unit)
	-- Plater and Threat Plates mark a plate on this same event, maybe after us: look once more on the next frame
	local plate = getPlate(unit)
	local up, known = plateLift(plate)
	if known and up == 0 then
		W.After(0, function()
			if getPlate(unit) ~= plate or plateLift(plate) == up then return end
			relift(unit)
			emblem("Added", unit) -- (shades, stars and hats: the 2 s sweep moves them; a whole sweep per plate costs too much in a crowd)
		end)
	end
end

function P.OnPlateRemoved(unit)
	unit = W.Str(unit)
	if not unit then return end
	drop(unit)
	if P.GlowDrop then P.GlowDrop(unit) end -- (2.9.0) GLOW UP: the pooled holder goes back at once, every effect stopped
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
		if h.plateKind == "toprank" and W.InCombat() then
			-- never reparent or drop in combat (hidden on PLAYER_REGEN_DISABLED)
		else
			local keep = api(UnitExists, unit) == true
			if keep then
				local key = playerKey(unit)
				local kind, badge = lookFor(key)
				keep = key == h.key and kind == h.plateKind
					and (kind == "crown" or badge == h.badgeId)
					and not (kind == "toprank" and W.InInstance())
					and getPlate(unit) == h.plate
				if keep and kind == "toprank" and h.SetTopRank then
					local wantLabel = topRankLabel(key, driverFor(key))
					if h.topLabel ~= wantLabel then h:SetTopRank(badge, wantLabel) end
				end
			end
			if not keep then drop(unit) else relift(unit) end
		end
	end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if not byUnit[unit] and api(UnitExists, unit) == true then tryUnit(unit) end
	end
end

function P.Count() return count end
function P.TopRankHolder(unit)
	local h = unit and byUnit[unit]
	return (h and h.plateKind == "toprank" and h:IsShown()) and h or nil
end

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
	h:SetAlpha(1)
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
	if not wanted() then return false end -- (2.9.12: also at Christmas, your own head has no hat)
	local me = W.myKey or W.Me()
	return W.IsCreator(me) -- (3.0.0) a VIG has no crown over the head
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
	if not selfCrown then
		selfCrown = W.FX and W.FX.Crown(UIParent, CROWN_SIZE, W.myKey or "me")
		if not selfCrown then return end
		call(selfCrown, "SetFrameStrata", "BACKGROUND")
		selfCrown.isSelf = true
		-- (3.0.0) no tooltip and no mouse at all: it hangs in the middle of the game world, where a player points and clicks. Switched
		-- off last: in the game a frame that is given an OnEnter may take the mouse again.
		call(selfCrown, "EnableMouse", false)
		call(selfCrown, "EnableMouseWheel", false)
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

local function topTitleIcon(id, key)
	local first = id and W.FX and W.FX.TitleFirst and W.FX.TitleFirst(id)
	if not first then return "" end
	local sh = W.FX and W.FX.SheetInfo and W.FX.SheetInfo("title_emblems_top")
	local w = (sh and sh.w) or 1024
	local h = (sh and sh.h) or 512
	local cell = (sh and sh.cell) or 64
	local cols = (sh and sh.cols) or math.floor(w / cell)
	local col, row = first % cols, math.floor(first / cols)
	local file = type(W.VigGold) == "function" and W.VigGold(key) == true and "title_emblems_top_gold" or "title_emblems_top"
	return ("|TInterface\\AddOns\\Wuber\\Media\\fx\\%s:14:14:0:0:%d:%d:%d:%d:%d:%d|t "):format(
		file, w, h, col * cell + 2, col * cell + cell - 2, row * cell + 2, row * cell + cell - 2)
end

local PIN_ICON = "|TInterface\\AddOns\\Wuber\\Media\\pin:14:14|t"

local function lineFor(key)
	local isVig = type(W.IsVig) == "function" and W.IsVig(key) == true
	local vigSub = isVig and ("\n" .. W.Theme.Code(Tint.amber) .. CROWN_ICON_GOLD .. " " .. W.L["Very Important Geezer"] .. "|r") or ""
	if W.IsCreator(key) then
		return CROWN_ICON .. " " .. W.L["Wuber founder"] .. vigSub, W.Theme.RGB(Tint.gold)
	end
	-- a Pioneer's line (under the driver's, when he drives)
	local pioneer = pioneerOf(key)
	local pio = pioneer and W.Theme.PIONEER[pioneer]
	local pioTint = pio and P.Shine(pio.colour)
	local d = driverFor(key)
	if not d then
		if pio then
			local r, g, b = W.Theme.RGB(pioTint)
			return PIN_ICON .. " " .. pio.tip .. vigSub, r, g, b
		end
		if isVig then
			local r, g, b = W.Theme.RGB(Tint.amber)
			return CROWN_ICON_GOLD .. " " .. W.L["Very Important Geezer"], r, g, b
		end
		return nil
	end
	local text = W.L["Wuber driver"]
	local price = not W.IsHidden(key) and W.Num(d.price) or nil -- (3.0.2: a listed driver told to ask under the lowest fare by now: no fare)
	local dest = W.PlaceLabel(W.Str(d.dest))
	if price and dest then
		text = text .. " · " .. W.Lf("%s to %s", W.Money(price), dest)
	elseif dest then
		text = text .. " · " .. W.Lf("to %s", dest)
	end
	if pio then text = text .. "\n" .. W.Theme.Code(pioTint) .. pio.tip .. "|r" end
	if isVig then text = text .. vigSub end
	local rode = W.RodeWith(key)
	if rode == 1 then
		text = text .. "\n" .. W.L["You rode with them once"] -- Tooltip line (GameTooltip:AddLine)
	elseif rode >= 2 then
		text = text .. "\n" .. W.Plural(rode, "You rode with them %d time", "You rode with them %d times") -- Tooltip line (GameTooltip:AddLine)
	end
	local topId, _, topTitle = topRankFor(key)
	local icon = topId and topTitleIcon(topId, key) or badgeIcon(W.Str(d.badge), key)
	if topTitle then text = W.L[topTitle] .. " · " .. text end
	local r, g, b = W.Theme.RGB(topId and Tint.gold or Tint.word)
	return icon .. text, r, g, b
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
		-- (without gold only white art takes the theme's violet: the older portal is painted in its own)
		h.book.tintOverride = cast.gold and Tint.gold or h.book.def and h.book.def.tint and Tint.violet or nil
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
		-- the column's top fades into the air: the picture goes on to its own upper edge and would end in a straight line there
		if W.Theme.HasArt() then
			local m = h:CreateMaskTexture()
			m:SetTexture("Interface\\AddOns\\Wuber\\Media\\v3\\fade", "CLAMP", "CLAMP")
			m:SetPoint("TOPLEFT", h, "TOPLEFT")
			m:SetPoint("TOPRIGHT", h, "TOPRIGHT")
			m:SetHeight(BEAM_H / 4)
			h.art:AddMaskTexture(m)
			h.fade = m
		end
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
	local c = gold and Tint.gold or Tint.violet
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
-- BALLER shades" (W.db.ballerShades). Who wears them, and until when, is Drive.Glow's (W.BallerMark; BALLER_MARK says so).
---------------------------------------------------------------------------

local BALLER_SIZE = 44
local BALLER_MAX = 8
local STACK_GAP = 2          -- px between two layers of the stack
local SELF_BASE = 34         -- your crown's own lift over the middle of the screen (placeSelf)
local BALLER_COLS = 8
local BALLER_ROWS = 4
local BALLER_FRAMES = 32
local BALLER_DU = 1 / BALLER_COLS
local BALLER_DV = 1 / BALLER_ROWS
local BALLER_SPIN_SECS = 2.4 -- full 360-deg 3D yaw turn (calm, matches crown rhythm)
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

-- the animation's clock (GetTime)
local function ballerNow()
	if type(W.Now) == "function" then return W.Now() end
	return clock()
end

local function myKeyNow() return W.myKey or (W.Me and W.Key(W.Me())) end
-- (with "Badges over heads" off nobody's shades are drawn, one's own neither)
local function ownWanted() return wanted() and not (W.db and W.db.ballerShades == false) end
local function othersWanted() return wanted() and not (W.db and W.db.ballerOthers == false) end

---------------------------------------------------------------------------
-- The stack on a nameplate
---------------------------------------------------------------------------

-- The top of the mark on this key's plate (px above the plate's top), 0 when no mark is drawn there.
local function markTop(key)
	if not key or not wanted() then return 0 end
	local kind = lookFor(key)
	if kind == "crown" then return CROWN_GAP + (mooHere() and MOO_LIFT or 0) + CROWN_SIZE end
	if kind == "pioneer" then return BADGE_GAP + PIONEER_SIZE end
	if kind == "toprank" then return BADGE_GAP + BADGE_SIZE end
	if kind then return BADGE_GAP + BADGE_SIZE end
	return 0
end
P.MarkTop = markTop

-- Where a layer starts on this key's plate (px above the plate's top). layer "emblem": the base the emblem adds its
-- look's own lift to; "shades": above the mark and the emblem, whichever is higher; (2.9.0) "glow": the GLOW UP five
-- stars, above the shades when they show on that plate.
function P.StackBottom(key, layer)
	local top = markTop(key)
	if layer == "emblem" then return top > 0 and (top + STACK_GAP) or 0 end
	local E = W.Emblem
	local eTop = type(E) == "table" and type(E.PlateTop) == "function" and W.Num(E.PlateTop(key)) or nil
	if eTop and eTop > top then top = eTop end
	if layer == "glow" and othersWanted() and Worn.marked(key) == true then top = top + STACK_GAP + BALLER_SIZE end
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
	h.sparkle:SetVertexColor(Tint.gold[1], Tint.gold[2], Tint.gold[3], 0.35)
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

-- (re)anchors a plate holder at its key's place in the stack; true when it moved
local function ballerPlace(h, plate, key)
	local lift = P.StackBottom(key, "shades") + (plateLift(plate))
	if h.lift == lift and h.plate == plate then return false end
	-- (its one anchor is BOTTOM: SetPoint moves it; ballerTryUnit clears a reused holder's points first)
	h:SetSize(BALLER_SIZE, BALLER_SIZE)
	h:SetPoint("BOTTOM", plate, "TOP", 0, lift)
	h.lift = lift
	return true
end

local function ballerTryUnit(unit)
	if not unit or ballerByUnit[unit] or ballerCount >= BALLER_MAX then return false end
	if not othersWanted() or W.InInstance() or W.InCombat() then return false end
	if not Worn.any() then return false end
	if api(UnitIsUnit, unit, "player") == true then return false end -- yours is drawn mid-screen
	local key = playerKey(unit)
	if not key or not Worn.marked(key) then return false end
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
		h:SetPoint("BOTTOM", UIParent, "CENTER", 0, up) -- (its only anchor: SetPoint moves it)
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
	if not myK or not ownWanted() or W.InCombat() or W.InInstance() or not Worn.marked(myK) then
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
-- The sweep, and a mark that came or went
---------------------------------------------------------------------------

function P.BallerSweep()
	if W.InCombat() then return end
	-- nobody BALLER and nothing held: nothing to look at (no plate, no unit read)
	if ballerCount <= 0 and not Worn.any() then
		if (ballerSelf and ballerSelf:IsShown()) or ballerSelfTicker then hideSelfShades() end
		return
	end
	P.BallerEnsureSelf()
	local myK = myKeyNow()
	local others = othersWanted() and not W.InInstance()
	for unit, h in pairs(ballerByUnit) do
		if not others or not Worn.marked(h.key) or playerKey(unit) ~= h.key
			or (not ownWanted() and myK and h.key == myK) or getPlate(unit) ~= h.plate then
			ballerDrop(unit)
		else
			ballerPlace(h, h.plate, h.key) -- a crown, badge or emblem came or went under it
		end
	end
	if not others then return end
	-- only my own key is marked: no plate to look for (mine is mid-screen)
	if not Worn.any(myK) then return end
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

W.Listen("BALLER_MARK", function(key, on)
	if on then
		P.glowRestack = true
		if not W.InCombat() then P.BallerSweep() end
		return
	end
	for unit, h in pairs(ballerByUnit) do
		if h.key == key then ballerDrop(unit) end
	end
	if key == myKeyNow() then P.BallerEnsureSelf() end
end)

-- (public name kept: the marks are Drive.Glow's)
function P.BallerRestore() return W.BallerRestore and W.BallerRestore() end
P.BALLER_OLD_SECS = W.BALLER_OLD_SECS or 600


---------------------------------------------------------------------------
-- (2.9.2) GLOW UP over heads: riders' tips light up their driver.
-- On OTHER players (not h.isSelf): only a compact capped star crown above the nameplate and one head-anchored halo
-- that ends at GL.GAP above the plate top (no body/floor parts: no aura, vortex, beam, snova, embers, flares, burst,
-- shock or flash). LIT (1), GLOWING (2), BLAZING (3) show five gold stars getting strictly brighter per tier
-- (additive glow, halo alpha/size, colour GOLD/WARM/AMBER, shimmer speed). SUPERNOVA (4) collapses the five stars
-- inward (~0.55 s when rising while moving, not calm) into one big bright gold mega star with a soft pulsing halo
-- (still mega star under Reduce motion, Light/Off, or when first seen at tier 4; downgrading restores the five stars).
-- Your OWN head (h.isSelf == true, mid-screen, no name there) keeps the full v4 body/floor effects unchanged while
-- you are open as a driver (three layers at most, W.GLOW.MAX_LAYERS):
--   LIT        the stars (25 % bigger and brighter than the art: W.GLOW.STAR_BOOST) and a halo behind them that pulses
--              gently; a rare glint (one star lights up again every GL.GLINT_MIN..GLINT_MAX s)
--   GLOWING    the halo + a warm gold sky beam rising from the feet; the stars pulse, one after another
--   BLAZING    an amber beam, an amber aura at the FEET and embers IN FRONT of the body (the halo goes); a wave runs
--              slowly along the stars over the head (each star in its own place)
--   SUPERNOVA  the SUPERNOVA sheet at the CHEST, a vortex at the FEET and flares IN FRONT of the body, their colour
--              turning gold, white-hot, violet-prism (GL.NOVA_CYCLE s); over the head: white-gold stars, the wave fast
--   tier-up    its own three: a floor shockwave, the burst at the chest and a core flash (1x to 4.5x to 0.2x in 0.65 s);
--              the new tier's parts come in one by one UNDER the burst's last bright frames (GL.IN_FIRST, GL.IN_AFTER:
--              never an empty moment between the burst and the new tier, never more than three layers)
-- The front layers (embers, flares) are dimmed (alpha 0.4) so they never hide the armour close up.
-- The art is the painted sheets in Media/fx/glow_up (W.GLOW.ART; GL.SHEETS: columns x rows of frames, fps, the still).
-- Readable: the stars sit in the holder (a frame on the plate) and never leave it: each keeps its place in the row (the
-- wave and the pulse only move it a little up and down and never wider than its place), so nothing covers the name under the stack. Everything else is ONE backdrop frame per head,
-- BEHIND the whole stack and the plate's name (a lower frame level than every mark). The halo never reaches below the
-- plate's top: what would is cut at GL.GAP above it (GL.put). The body parts sit where the v4 pack says (GL.PLACE,
-- GL.body: over the feet, against the character's height GL.CHAR_H; BLAZING and SUPERNOVA bigger, GL.SCALE), whole, behind
-- the name.
-- Your own head (mid-screen, no name there) is neither cut nor lifted.
-- Its own pool (W.GLOW.MAX_PLATES), at most W.GLOW.MAX_MOVING of them moving (yours first, then the plates in the order
-- the sweep meets them), the rest stills. How it moves (the effects study's top 10, only what is proven in this client):
--   * ONE shared driver (GL.driver) whose OnUpdate exists only while a holder moves or a one-shot plays, at most GL.FPS
--     steps a second, that touches a texture only when its frame changed (the sheets' frames by SetTexCoord; the
--     engine FlipBook on a head waits until it is seen working in the real game);
--   * (3.0.1) of a body sheet only the part of the cell that has light in it is drawn (GL.SHEETS .. box); a star is moved and
--     SUPERNOVA's colour set only when it can be seen (GL.STAR_MOVE, GL.HUE_STEP); in first person nothing is drawn or moved;
--   * one flipbook per part instead of many moving textures; white sheets tinted per tier with SetVertexColor (GL.tint,
--     GL.tints); no engine Rotation;
--   * the tier-up: the five stars light up one after another, the burst sheet at the chest and the shockwave on the
--     floor (GL.body), the core flash (grows while fading in and shrinks while fading out: one frame group, after
--     OmniCC's shine, MIT), the stars bloom 1.2x and settle (one frame group, origin at the bottom so they never dip),
--     and the new tier's parts come in one by one after the tier-up's own three (start delays, after LibButtonGlow's
--     bloom-then-settle, BSD-3-Clause);
--     all done by GL.BURST_DONE s;
--   * pooled holders, released when their plate goes (NAME_PLATE_UNIT_REMOVED): every group, one-shot and fade-in
--     stopped, both frames' points cleared (a burst never replays on the next driver).
-- Texture-only (no text anywhere in a holder), one anchor point and an explicit size per texture, parented under pcall.
-- Shows while W.GlowOf(key) >= 1, "Badges over heads" on, out of combat, outside instances, never for a hidden driver
-- (W.GlowOf), others' only with "Show GLOW UP on other players" (W.db.glowOthers), yours (mid-screen, as your shades,
-- while you are on the road) only with "Show my GLOW UP" (DR.GlowTierNow reads 0 when it is off).
-- The tier-up: on a rise against the tier this client held for that head (never on the first beacon heard: a new
-- holder starts quiet; a stale row released the holder), your own from DRIVE_GLOW, the paying rider's at once from
-- RIDE_GLOW (Drive.Glow's forecast, until the beacon says it: W.GlowSeen); bystanders on the beacon. A SUPERNOVA
-- that burns out: the stars dim and come back gold. Reduce motion or effects Light/Off (FX.Mode): five still stars in a
-- row and the tier's parts on the v4 pack's still frames (SUPERNOVA gold, not turning); a tier-up is one 0.6 s fade of
-- the NEW parts only: what stays (the stars, the parts the old tier had too) never blinks out.
---------------------------------------------------------------------------

local GL = {
	byUnit = {}, free = {}, count = 0, self = nil, selfTicker = nil, held = nil,
	played = {}, -- [key] = the rise (W.GlowRose) whose burst was played: once each, however often the head comes back
	dirty = true, lit = false, -- GL.anyLit's answer, and whether it has to be worked out again
	active = {}, driver = nil, acc = 0, FPS = 30,
	STAR = 14, SMALL_STAR = 10, STAR_GAP = 2, BRIGHT = 0.25, PULSE = 0.15, PULSE_SECS = 1.6, ORBIT_K = 0.22,
	ORBIT_SLOW = 9, ORBIT_FAST = 3.2, DEPTH = 0.1, STAR_STEP = 0.06, GAP = 2,
	-- (2.9.2) other players: capped star crown + compact head-anchored halo only (strictly brighter LIT < GLOWING < BLAZING;
	-- SUPERNOVA collapses the 5 stars inward into 1 mega star)
	OTHER_PARTS = { "halo" },
	OTHERS_STAR_BRIGHT = { 0.25, 0.55, 0.90, 1.0 },
	OTHERS_STAR_TINT = { { 0.85, 0.80, 0.70 }, { 0.95, 0.92, 0.84 }, { 1, 1, 1 }, { 1, 1, 1 } },
	OTHERS_HALO_ALPHA = { 0.32, 0.54, 0.80, 0.88 },
	OTHERS_HALO_SCALE = { 0.92, 1.08, 1.24, 2.40 },
	OTHERS_HALO_PULSE_AMP = { 0.08, 0.14, 0.20, 0.18 },
	OTHERS_HALO_PULSE_SECS = { 3.0, 2.2, 1.5, 1.8 },
	OTHERS_SHIMMER_RATE = { 0.6, 1.0, 1.5, 1.0 },
	OTHERS_MAX_CROWN_W = 112,
	OTHERS_MAX_CROWN_H = 44,
	OTHERS_MEGA_PX = 40,
	OTHERS_MEGA_SMALL_PX = 32,
	OTHERS_MAX_MEGA = 44,
	OTHERS_MAX_HALO = 128,
	OTHERS_COLLAPSE_SECS = 0.55,
	OTHERS_COLLAPSE_HOLD = 0.72,
	-- (v4) the body parts sit on the driver as Google's pack says (README: anchor, offset and scale against the character):
	-- CHAR_H is the character's height in plate units, the feet CHAR_H / 2 under the body's middle (h.bodyY); a part's
	-- centre is UP x CHAR_H over the feet, its size S x CHAR_H (TALL: the 8 x 4 sheets' cells are 1 wide to 2 tall, so
	-- the width is half the height; W x H: the beam's own width and height)
	CHAR_H = 80,
	-- BLAZING and SUPERNOVA BIGGER, round the body (the maintainer: "MAKE BLAZING AND SUPER NOVA BIGGER BUT POSITIONED
	-- LOWER SO THEY BOTH APPEAR AROUND THE PLAYER"): each tier's body parts are SCALE[tier] x the pack's size (the art
	-- untouched). A ground part (feet = true: the aura, the vortex, the shockwave, the beam's foot) grows from the feet,
	-- so its ring stays on the floor; the rest grow round their own middle (the chest, the body). SUPERNOVA's sheet is
	-- 2.0 x 80 x 1.75 = 280 wide (the old v3 one was 262), BLAZING's aura 1.85 x 80 x 1.4 = 207 (168).
	SCALE = { 1, 1, 1.4, 1.75 },
	-- where the body is. On a plate: the game draws a plate with its bottom on the unit's over-head point and sizes it
	-- 110 x 45 (Blizzard_NamePlates: baseNamePlateWidth 110, baseNamePlateHeight 45, times the plate scale); the plate's
	-- own height is read (GetHeight; PLATE_H when it has none), and the body's middle is BODY_DROP more under the head.
	-- These are plate units: the backdrop is the plate's child, so it shrinks and grows with the plate. Yours: the
	-- body's middle is SELF_BODY over the middle of the screen in your crown's units (22 higher mounted, as the crown).
	PLATE_H = 45, BODY_DROP = 36, SELF_BODY = -115, -- (2.9.0 RC look, the maintainer: "expecting it from the floor"; was -8, the ring sat at the hips)
	-- RACE_H: a race's height against a medium one (Human, Orc: 1), from UnitRace's file name; the game gives an addon no
	-- height. The feet go RACE_H x as far under the head (plates) or the middle of the screen (yours); the art keeps its
	-- size. An unknown race (or no UnitRace) is 1. (2.9.0, the maintainer: "different races will be different heights")
	RACE_H = { Gnome = 0.55, Goblin = 0.6, Dwarf = 0.75, Vulpera = 0.65, Mechagnome = 0.55, Scourge = 0.95, Undead = 0.95,
		Troll = 1.1, NightElf = 1.1, Draenei = 1.1, Worgen = 1.15, Tauren = 1.25, HighmountainTauren = 1.25 },
	-- RING: a floor part whose painted ring (the ellipse on the ground) sits low in its cell: the ring's centre is RING x
	-- the cell's height under the cell's middle (measured on the v4 sheets: the ellipse's widest row, every frame), so the
	-- cell's middle goes RING x its height over the feet and the character stands IN the ring, not behind it
	PLACE = {
		beam = { ring = 0.40, w = 0.7, h = 2.4, feet = true }, -- 1.4 x the character's width (half its height) x 2.4 its height; its foot ring on the feet
		aura = { ring = 0.26, s = 1.85, feet = true }, -- its ring on the feet
		embers = { up = 0.52, s = 1.65, tall = true }, -- in front of the body
		snova = { up = 0.52, s = 2.0 },             -- the chest
		vortex = { ring = 0.22, s = 1.95, feet = true }, -- its ring on the feet
		flares = { up = 0.50, s = 1.9, tall = true }, -- in front of the body
		burst = { up = 0.52, s = 2.0 },             -- the tier-up at the chest
		shock = { up = 0.06, s = 2.2, feet = true }, -- the tier-up on the floor (its ring is painted at the cell's middle: on the feet already)
		flash = { up = 0.52, s = 0.25 * 4.5 },      -- the core flash at its biggest (it grows 1x to 4.5x, then 0.2x)
	},
	HALO = 1.35,                -- the halo behind the stars: this x the stars' width
	HALO_LIT = 0.75,            -- the share of its picture that has light in it, from the middle out
	FLASH_MAX = 4.5, FLASH_END = 0.2, FLASH_IN = 0.2, FLASH_OUT = 0.45, -- the core flash: 1x to 4.5x to 0.2x in 0.65 s
	NOVA_CYCLE = 6, HALO_PULSE = 2.4,
	-- what the eye cannot see is not sent to the game: a star moves in quarters of a pixel, SUPERNOVA's colour turns in steps of 3 %
	STAR_MOVE = 0.25, HUE_STEP = 0.03,
	-- the tier-up's new parts: the first comes in once the core flash is over (0.65 s) while the burst and the shockwave
	-- still burn (their 16 frames at 20 a second end at 0.8 s), the next ones as those end, IN_STEP apart: no empty moment
	-- between the burst and the new tier, and never more than three layers (flash, burst, shock; burst, shock, first part)
	IN_SECS = 0.25, IN_FIRST = 0.7, IN_AFTER = 0.8, IN_STEP = 0.1, BURST_DONE = 1.3, CALM = 0.6,
	GLINT_MIN = 6, GLINT_MAX = 10,
	-- (the theme's: Tint. White and white-hot are the heat of the light, the same in every theme)
	GOLD = Tint.gold, WARM = Tint.warm, AMBER = Tint.amber, VIOLET = Tint.nova, HOT = { 1, 0.984, 0.902 }, WHITE = { 1, 1, 1 },
	-- the painted sheets (W.GLOW.ART .. file): columns, rows, frames, frames a second, the frame a still shows (Reduce
	-- motion and effects Light/Off: Google's still frames). The v4 sheets are white (tinted in code); the stars keep
	-- their painted colours.
	-- box: the part of a cell that has light in it on ANY of the sheet's frames, with one pixel of dark round it: left, right, top,
	-- foot in the sheet's pixels, of a cell cw x ch. Only that part is drawn (GL.frame, GL.low): the picture stays the same and
	-- the screen fills a quarter less see-through light. (Measured on the art; tests/speed/glow_own_cost_test.lua reads it again.)
	SHEETS = {
		shimmer = { file = "star_gold_shimmer", cols = 4, rows = 2, n = 8, fps = 8, still = 3 },
		nova = { file = "star_nova_shimmer", cols = 4, rows = 2, n = 8, fps = 12, still = 3 },
		lightup = { file = "star_gold_lightup", cols = 4, rows = 2, n = 8, fps = 12, still = 6 },
		fade = { file = "star_gold_fade", cols = 4, rows = 2, n = 8, fps = 10, still = 0 },
		halo = { file = "glow_halo_v4", cols = 1, rows = 1, n = 1, fps = 1, still = 0 },
		beam = { file = "beam_epic_v4", cols = 8, rows = 2, n = 16, fps = 16, still = 0, cw = 64, ch = 256, box = { 4, 60, 6, 252 } },
		aura = { file = "aura_epic_v4", cols = 4, rows = 4, n = 16, fps = 14, still = 4, cw = 128, ch = 128, box = { 5, 123, 17, 120 } },
		embers = { file = "embers_wrap_v4", cols = 8, rows = 4, n = 32, fps = 24, still = 0, cw = 64, ch = 128, box = { 5, 59, 12, 123 } },
		snova = { file = "supernova_epic_v4", cols = 4, rows = 4, n = 16, fps = 14, still = 4, cw = 128, ch = 128, box = { 4, 124, 10, 123 } },
		vortex = { file = "nova_vortex_v4", cols = 4, rows = 4, n = 16, fps = 14, still = 4, cw = 128, ch = 128, box = { 8, 120, 8, 113 } },
		flares = { file = "nova_flares_front_v4", cols = 8, rows = 4, n = 32, fps = 24, still = 0, cw = 64, ch = 128, box = { 5, 58, 9, 119 } },
		burst = { file = "tier_up_epic_v4", cols = 4, rows = 4, n = 16, fps = 20, still = 6, cw = 128, ch = 128, box = { 4, 124, 6, 124 } },
		shock = { file = "ground_shockwave_v4", cols = 4, rows = 4, n = 16, fps = 20, still = 6, cw = 128, ch = 128, box = { 4, 124, 38, 91 } },
		flash = { file = "core_flash_v4", cols = 1, rows = 1, n = 1, fps = 1, still = 0 },
	},
	-- (v4) the effect layers each tier shows: never more than W.GLOW.MAX_LAYERS (3) at once, the stars not counted;
	-- a tier-up shows its own three (shock, burst, flash) and the tier's parts come in after them, in this order: the floor
	-- ring first (BLAZING's aura, SUPERNOVA's vortex), so it takes over from the shockwave's ring while the burst still burns
	TIER_PARTS = { { "halo" }, { "halo", "beam" }, { "aura", "beam", "embers" }, { "vortex", "snova", "flares" } },
	-- each part's draw layer and alpha: the back ones BACKGROUND, the front ones (Google's "front" sheets) BORDER, DIMMED
	-- (alpha 0.4) so they never hide the armour close up (Google's own doubt, REPORT.md)
	PART = {
		halo = { layer = "BACKGROUND", sub = 2, a = 0.6 },
		beam = { layer = "BACKGROUND", sub = 1, a = 0.85, phase = 0 },
		aura = { layer = "BACKGROUND", sub = 0, a = 0.8, phase = 2 },
		embers = { layer = "BORDER", sub = 1, a = 0.4, phase = 5, front = true },
		snova = { layer = "BACKGROUND", sub = -1, a = 0.6, phase = 0 },
		vortex = { layer = "BACKGROUND", sub = 0, a = 0.7, phase = 3 },
		flares = { layer = "BORDER", sub = 1, a = 0.4, phase = 7, front = true },
	},
	UNITS = {},
}
for i = 1, 40 do GL.UNITS[i] = "nameplate" .. i end
-- a frame's place on its sheet: left, right, top, bottom (one that the sheet does not have: its first). Worked out when it is drawn:
-- kept, the places of all the frames took 34 KB in every player's game, most of whom never see a glow
function GL.cell(sh, i)
	if not (i >= 0 and i < sh.n) then i = 0 end
	local col, row = i % sh.cols, math.floor(i / sh.cols)
	return col / sh.cols, (col + 1) / sh.cols, row / sh.rows, (row + 1) / sh.rows
end
P.glowRestack = true -- (set by whatever changes the stack under the stars; the glow sweep re-places then)
P.GLOW = GL -- (the tests)

function GL.max(what) return (W.GLOW and W.GLOW[what]) or (what == "MAX_PLATES" and 8 or 3) end
function GL.othersOk() return wanted() and not xmasOn() and not (W.db and W.db.glowOthers == false) and not W.InInstance() and not W.InCombat() end
function GL.calm()
	local fx = W.FX
	return not (fx and type(fx.Mode) == "function" and fx.Mode() == "full")
end
function GL.stars() return (W.GLOW and W.GLOW.STARS) or 5 end

-- the tier over this key's head now: the beacon's, or the paying rider's forecast while it is newer
function GL.tierOf(key) return key and Worn.seen(key) or 0 end

-- is anybody lit (a heard row with field 30, or a forecast)? Worked out again only after DRIVERS.
function GL.anyLit()
	if Worn.ahead() then return true end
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

-- shades drawn on this key's plate (the layer under the stars)
function GL.shadesOn(key) return othersWanted() and Worn.marked(key) == true end

-- a star's size in px (small: a mark AND shades under it), and the holder's size for it
function GL.starPx(small)
	local boost = (W.GLOW and W.GLOW.STAR_BOOST) or 1
	return math.floor((small and GL.SMALL_STAR or GL.STAR) * boost + 0.5)
end
function GL.dims(S)
	local rx, ry = 2 * (S + GL.STAR_GAP), math.floor(S * GL.ORBIT_K + 0.5)
	local big = S * (1 + GL.PULSE)
	return rx, ry, math.ceil(2 * rx + big), math.ceil(big + 2 * ry)
end

-- (2.9.2) holder box for this owner and tier (other players are strictly capped; tier 4 reserves room for the mega star)
function GL.holderDims(h, S, tier)
	local rx, ry, rw, rh = GL.dims(S)
	if h and h.isSelf then return rx, ry, rw, rh end
	rw = math.min(rw, GL.OTHERS_MAX_CROWN_W)
	rh = math.min(rh, GL.OTHERS_MAX_CROWN_H)
	if (tonumber(tier) or 0) >= 4 then
		rh = math.max(rh, math.min(GL.OTHERS_MAX_MEGA, (h and h.small and (GL.OTHERS_MEGA_SMALL_PX + 4) or GL.OTHERS_MAX_MEGA)))
	end
	return rx, ry, rw, rh
end

function GL.megaPx(h)
	return math.min(GL.OTHERS_MAX_MEGA, h and h.small and GL.OTHERS_MEGA_SMALL_PX or GL.OTHERS_MEGA_PX)
end

function GL.haloSize(h, rw, tier)
	if h and h.isSelf then return math.floor(rw * GL.HALO + 0.5) end
	tier = math.max(1, math.min(4, tonumber(tier) or 1))
	if tier >= 4 then
		return math.min(GL.OTHERS_MAX_HALO, math.floor(GL.megaPx(h) * GL.OTHERS_HALO_SCALE[4] + 0.5))
	end
	return math.min(GL.OTHERS_MAX_HALO, math.floor(rw * GL.OTHERS_HALO_SCALE[tier] + 0.5))
end

function GL.partsFor(h, tier)
	if h and h.isSelf then return GL.TIER_PARTS[tier] end
	return (tonumber(tier) or 0) >= 1 and GL.OTHER_PARTS or nil
end

local function setShown(t, show)
	if show then t:Show() else t:Hide() end
end

function GL.setStarsShown(h, show)
	for i = 1, #h.stars do
		setShown(h.stars[i], show)
		setShown(h.bright[i], show)
	end
end

function GL.setMegaShown(h, show)
	if not h.mega then return end
	setShown(h.mega, show)
	setShown(h.megaBright, show)
end

function GL.megaFrame(h, f)
	if not h.mega then return end
	GL.frame(h.mega, f)
	GL.frame(h.megaBright, f)
end

function GL.ensureMega(h)
	if h.mega then return h.mega end
	local sh = GL.SHEETS.nova
	local m = h:CreateTexture(nil, "ARTWORK", nil, 3)
	m.sheet = sh
	m:SetTexture(W.GLOW.ART .. sh.file)
	call(m, "SetBlendMode", "BLEND")
	m:SetSize(GL.OTHERS_MEGA_PX, GL.OTHERS_MEGA_PX)
	m:SetPoint("CENTER", h, "CENTER", 0, 0)
	local mb = h:CreateTexture(nil, "ARTWORK", nil, 4)
	mb.sheet = sh
	mb:SetTexture(W.GLOW.ART .. sh.file)
	call(mb, "SetBlendMode", "ADD")
	mb:SetAlpha(GL.OTHERS_STAR_BRIGHT[4])
	mb:SetAllPoints(m)
	GL.frame(m, sh.still)
	GL.frame(mb, sh.still)
	m:Hide()
	mb:Hide()
	h.mega, h.megaBright = m, mb
	return m
end

function GL.clearStarShots(h)
	for i = #h.shot, 1, -1 do
		if h.shot[i].kind == "star" then table.remove(h.shot, i) end
	end
	for i in pairs(h.busyStar) do h.busyStar[i] = nil end
end

function GL.finishCollapse(h)
	h.collapse, h.wantCollapse = nil, nil
	GL.clearStarShots(h)
	GL.setStarsShown(h, false)
	local m = GL.ensureMega(h)
	local px = GL.megaPx(h)
	m:ClearAllPoints()
	m:SetPoint("CENTER", h, "CENTER", 0, 0)
	m:SetSize(px, px)
	m:SetAlpha(1)
	h.megaBright:SetAlpha(GL.OTHERS_STAR_BRIGHT[4])
	GL.megaFrame(h, GL.SHEETS.nova.still)
	GL.setMegaShown(h, true)
	h.megaPx, h.posed = px, "mega"
	if h.halo and #h.ins == 0 then h.halo:SetAlpha(h.halo.base) end
end

function GL.stepCollapse(h, t)
	local c = h.collapse
	if not c then return false end
	local u = (t - c.at) / c.dur
	if u >= 1 then
		GL.finishCollapse(h)
		return false
	end
	if u < 0 then u = 0 end
	local hold = GL.OTHERS_COLLAPSE_HOLD
	local S, n = h.star or GL.starPx(false), #h.stars
	if u < hold then
		-- Phase 1: the five stars pull inward to center (x = 0) and intensify
		local r = u / hold
		local p = r * r
		local px = math.max(4, math.floor(S * (1 + 0.18 * math.sin(math.pi * r) - 0.35 * p) + 0.5))
		local ba = GL.OTHERS_STAR_BRIGHT[3] + (1 - GL.OTHERS_STAR_BRIGHT[3]) * p
		for i = 1, n do
			local s = h.stars[i]
			local x0 = (i - (n + 1) / 2) * (S + GL.STAR_GAP)
			s:ClearAllPoints()
			s:SetPoint("CENTER", h, "CENTER", x0 * (1 - p), 0)
			s.y = nil -- (not in its place: GL.starMotion sets it again)
			if s.px ~= px then s.px = px s:SetSize(px, px) end
			s:SetAlpha(1)
			h.bright[i]:SetAlpha(ba)
		end
		if h.mega and h.mega:IsShown() then GL.setMegaShown(h, false) end
		if h.halo and #h.ins == 0 then
			h.halo:SetAlpha(math.min(1, h.halo.base * (0.85 + 0.45 * p)))
		end
	else
		-- Phase 2: hide the five stars and pop open the single mega star (capped <= OTHERS_MAX_MEGA)
		if h.stars[1]:IsShown() then GL.setStarsShown(h, false) end
		local q = (u - hold) / (1 - hold)
		local ease = 1 - (1 - q) * (1 - q)
		local base = GL.megaPx(h)
		local px = math.min(GL.OTHERS_MAX_MEGA, math.floor(base * (0.55 + 0.45 * ease + 0.12 * math.sin(math.pi * q)) + 0.5))
		local m = GL.ensureMega(h)
		if not m:IsShown() then
			m:ClearAllPoints()
			m:SetPoint("CENTER", h, "CENTER", 0, 0)
			GL.setMegaShown(h, true)
		end
		if h.megaPx ~= px then h.megaPx = px m:SetSize(px, px) end
		GL.megaFrame(h, math.floor(t * GL.SHEETS.nova.fps) % GL.SHEETS.nova.n)
		if h.halo and #h.ins == 0 then
			h.halo:SetAlpha(math.min(1, h.halo.base * (1.28 - 0.28 * ease)))
		end
	end
	return true
end

function GL.startCollapse(h, t0)
	GL.clearStarShots(h)
	GL.ensureMega(h)
	GL.setMegaShown(h, false)
	GL.setStarsShown(h, true)
	local sh = GL.SHEETS.shimmer
	for i = 1, #h.stars do
		GL.starFrame(h, i, sh, sh.still)
		h.stars[i]:SetAlpha(1)
		h.bright[i]:SetAlpha(GL.OTHERS_STAR_BRIGHT[3])
	end
	h.collapse = { at = t0, dur = GL.OTHERS_COLLAPSE_SECS }
	h.wantCollapse = nil
	h.posed = "collapse"
	GL.stepCollapse(h, t0)
	GL.wake(h)
end

-- one frame of a texture's sheet (only when it changed; frac: the share of the frame drawn from its top, GL.put: the halo's; a sheet with
-- a box draws that part of the cell)
function GL.frame(t, i)
	if t.fi == i then return end
	t.fi = i
	local sh = t.sheet
	local l, r, top, foot = GL.cell(sh, i)
	local b = sh.box
	if b then
		local x, y = (r - l) / sh.cw, (foot - top) / sh.ch
		t:SetTexCoord(l + b[1] * x, l + b[2] * x, top + b[3] * y, top + b[4] * y)
		return
	end
	t:SetTexCoord(l, r, top, top + (foot - top) * (t.frac or 1))
end

-- a texture of the backdrop showing a sheet (hidden; GL.layout gives its place and size)
function GL.sheetTex(parent, layer, sub, name, a, blend)
	local sh = GL.SHEETS[name]
	local t = parent:CreateTexture(nil, layer, nil, sub)
	t:SetTexture(W.GLOW.ART .. sh.file)
	call(t, "SetBlendMode", blend or "ADD")
	t:SetVertexColor(1, 1, 1, 1)
	t.sheet, t.base = sh, a or 1
	t:SetAlpha(t.base)
	t:SetSize(2, 2)
	GL.frame(t, sh.still)
	t:Hide()
	return t
end

-- a white sheet tinted (col: one of GL.GOLD, WARM, AMBER, VIOLET, WHITE)
function GL.tint(t, col)
	if t and col then t:SetVertexColor(col[1], col[2], col[3], 1) end
end

-- star i shows frame f of sheet sh (its brighter copy too)
function GL.starFrame(h, i, sh, f)
	local s, b = h.stars[i], h.bright[i]
	if s.sheet ~= sh then
		s.sheet, b.sheet, s.fi, b.fi = sh, sh, nil, nil
		local path = W.GLOW.ART .. sh.file
		s:SetTexture(path)
		b:SetTexture(path)
	end
	GL.frame(s, f)
	GL.frame(b, f)
end
function GL.starSheet(tier) return (tonumber(tier) or 0) >= 4 and GL.SHEETS.nova or GL.SHEETS.shimmer end

-- a looping group on a texture or frame (kind "loop": played only while the holder moves; "once": a one-shot)
function GL.group(h, t, kind, tier)
	local g = t:CreateAnimationGroup()
	g:SetLooping(kind == "once" and "NONE" or "REPEAT")
	g.kind, g.tier = kind, tier
	if kind ~= "once" then
		local list = h.groups
		list[#list + 1] = g
	end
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
	h.stars, h.bright, h.busyStar = {}, {}, {}
	local sh = GL.SHEETS.shimmer
	for i = 1, GL.stars() do
		local s = h:CreateTexture(nil, "ARTWORK", nil, 1)
		s.sheet = sh
		s:SetTexture(W.GLOW.ART .. sh.file)
		call(s, "SetBlendMode", "BLEND")
		s:SetSize(GL.STAR, GL.STAR)
		local b = h:CreateTexture(nil, "ARTWORK", nil, 2) -- the brighter copy: the same frame added over it
		b.sheet = sh
		b:SetTexture(W.GLOW.ART .. sh.file)
		call(b, "SetBlendMode", "ADD")
		b:SetAlpha(GL.BRIGHT)
		b:SetAllPoints(s)
		h.stars[i], h.bright[i] = s, b
		GL.frame(s, sh.still)
		GL.frame(b, sh.still)
	end
	local back = CreateFrame("Frame", nil, UIParent)
	call(back, "EnableMouse", false)
	call(back, "SetFrameStrata", "BACKGROUND")
	back:SetSize(2, 2)
	h.back, h.groups, h.loops, h.built, h.shot, h.ins = back, {}, {}, 1, {}, {}
	h.halo = GL.sheetTex(back, GL.PART.halo.layer, GL.PART.halo.sub, "halo", GL.PART.halo.a)
	h:Hide()
	back:Hide()
	return h
end

local function loopPart(h, t, phase)
	t.phase = phase
	h.loops[#h.loops + 1] = t
	return t
end

-- the parts a tier needs, built once per holder (the halo is there from the start; other players never build body/floor parts)
function GL.build(h, tier)
	if not h.isSelf then
		if (tonumber(tier) or 0) >= 4 then GL.ensureMega(h) end
		return
	end
	local list = GL.TIER_PARTS[tier]
	if not list then return end
	for _, name in ipairs(list) do
		if not h[name] then
			local pd = GL.PART[name]
			local t = GL.sheetTex(h.back, pd.layer, pd.sub, name, pd.a)
			h[name] = t
			if GL.SHEETS[name].n > 1 then loopPart(h, t, pd.phase or 0) end
		end
	end
end

-- the parts each tier shows (the ones that come in after a tier-up)
function GL.tierParts(h, tier)
	local out = {}
	for _, name in ipairs(GL.partsFor(h, tier) or {}) do
		if h[name] then out[#out + 1] = h[name] end
	end
	return out
end

-- the effect layers drawn now (shown, not see-through): never more than W.GLOW.MAX_LAYERS (the tests count them)
function GL.layers(h)
	local n = 0
	local function count(t)
		if t and t:IsShown() and (tonumber(t:GetAlpha()) or 0) > 0.001 then n = n + 1 end
	end
	for name in pairs(GL.PART) do count(h[name]) end
	count(h.burstTex)
	count(h.shockTex)
	if h.pop and h.pop:IsPlaying() then n = n + 1 end -- (the core flash, while it plays)
	return n
end

-- (the burst parts, built the first time a burst plays on this holder; other players never build burst, shock or flash)
function GL.buildBurst(h)
	if h.isSelf then
		if h.burstTex then return end
	elseif h.burstGroups then
		return
	end
	local b = h.back
	if h.isSelf then
		h.burstTex = GL.sheetTex(b, "BORDER", 3, "burst", 0.85) -- (in front: the chest's rings and lances)
		h.shockTex = GL.sheetTex(b, "BACKGROUND", 3, "shock", 0.8) -- (behind: the floor's shockwave)
		-- the core flash: grows 1x to 4.5x while fading in, then shrinks to 0.2x while fading out, 0.65 s (one frame group,
		-- after OmniCC's shine, MIT)
		local pf = CreateFrame("Frame", nil, b)
		call(pf, "EnableMouse", false)
		pf:SetSize(2, 2)
		pf:SetAlpha(0)
		pf.tex = pf:CreateTexture(nil, "OVERLAY")
		pf.tex:SetAllPoints(pf)
		pf.tex:SetTexture(W.GLOW.ART .. GL.SHEETS.flash.file)
		call(pf.tex, "SetBlendMode", "ADD")
		h.popF = pf
		local g = GL.group(h, pf, "once", 1)
		local k0, k1 = 1 / GL.FLASH_MAX, GL.FLASH_END / GL.FLASH_MAX
		local a = GL.anim(g, "Alpha", GL.FLASH_IN, 1, 0, "OUT")
		a:SetFromAlpha(0) a:SetToAlpha(1)
		local s = GL.anim(g, "Scale", GL.FLASH_IN, 1, 0, "OUT")
		s:SetScaleFrom(k0, k0) s:SetScaleTo(1, 1)
		a = GL.anim(g, "Alpha", GL.FLASH_OUT, 2, 0, "IN")
		a:SetFromAlpha(1) a:SetToAlpha(0)
		s = GL.anim(g, "Scale", GL.FLASH_OUT, 2, 0, "IN")
		s:SetScaleFrom(1, 1) s:SetScaleTo(k1, k1)
		g:SetToFinalAlpha(true)
		h.pop = g
	end
	-- the stars bloom and settle (the holder: a frame with no text; from its bottom, so nothing dips)
	local g = GL.group(h, h, "once", 1)
	local s = GL.anim(g, "Scale", 0.12, 1, 0, "OUT")
	s:SetScaleFrom(1, 1) s:SetScaleTo(1.2, 1.2) s:SetOrigin("BOTTOM", 0, 0)
	s = GL.anim(g, "Scale", 0.2, 2, 0, "IN_OUT")
	s:SetScaleFrom(1.2, 1.2) s:SetScaleTo(1, 1) s:SetOrigin("BOTTOM", 0, 0)
	h.bloom = g
	-- the calm tier-up: a 0.6 s fade of the NEW parts only (GL.calmGroup, one per part); the stars' frame fades only when
	-- the stars themselves are new (a head that just lit)
	h.calmIn = {}
	h.calmStars = GL.calmGroup(h, h, 1)
	h.burstGroups = h.pop and { h.pop, h.bloom, h.calmStars } or { h.bloom, h.calmStars }
	h.laidTier = nil -- (GL.layout places the new parts: without this its early return leaves them unplaced on the first burst)
end

-- a part's (or the stars' frame's) calm fade-in: GL.CALM s from see-through to its own alpha (made once, kept in
-- h.burstGroups so a release stops it)
function GL.calmGroup(h, r, to)
	local g = GL.group(h, r, "once", 1)
	local a = GL.anim(g, "Alpha", GL.CALM, 1)
	a:SetFromAlpha(0) a:SetToAlpha(to)
	if h.burstGroups then h.burstGroups[#h.burstGroups + 1] = g end
	return g
end

-- the calm tier-up: the parts that just came (h.fresh, from GL.setTier) fade in; what stays is left as it is
function GL.calmIn(h)
	local now = GetTime()
	local fresh = (h.freshAt and now - h.freshAt < 1) and h.fresh or {}
	if h.freshStars then h.calmStars:Play() end
	for _, name in ipairs(fresh) do
		local t = h[name]
		if t and t:IsShown() then
			local g = h.calmIn[name]
			if not g then
				g = GL.calmGroup(h, t, t.base)
				h.calmIn[name] = g
			end
			g:Play()
		end
	end
	h.fresh, h.freshAt, h.freshStars = nil, nil, nil
end

-- places a backdrop texture centred cy px over the stars' centre, w x hh; on a plate, the part under the plate's top
-- (GL.GAP) is cut off: the texture gets shorter from below and shows the top share of its frame (t.frac)
function GL.put(h, t, cy, w, hh)
	local frac, core = 1, h.coreY
	if core then
		local bottom = core + cy - hh / 2
		if bottom < GL.GAP then
			local cut = math.min(hh * 0.95, GL.GAP - bottom)
			frac = 1 - cut / hh
			cy, hh = cy + cut / 2, hh - cut
		end
	end
	t:ClearAllPoints()
	t:SetPoint("CENTER", h.back, "CENTER", 0, cy)
	t:SetSize(w, hh)
	if t.frac ~= frac then
		t.frac = frac
		local fi = t.fi
		t.fi = nil
		GL.frame(t, fi or t.sheet.still)
	end
end

-- a BLAZING or SUPERNOVA part: centred cy px over the BODY's middle (h.bodyY under the stars' centre), whole: it reaches
-- down past the plate's top on purpose, drawn behind the plate and its name (the backdrop is a level under them). w x hh is the whole
-- cell; of a sheet with a box only that part is drawn, where it stands in the cell
function GL.low(h, t, cy, w, hh)
	hh = hh or w
	local cx, sh = 0, t.sheet
	local b = sh and sh.box
	if b then
		local x, y = w / sh.cw, hh / sh.ch
		cx, cy = (b[1] + b[2]) / 2 * x - w / 2, cy + hh / 2 - (b[3] + b[4]) / 2 * y
		w, hh = (b[2] - b[1]) * x, (b[4] - b[3]) * y
	end
	t:ClearAllPoints()
	t:SetPoint("CENTER", h.back, "CENTER", cx, (h.bodyY or 0) + cy)
	t:SetSize(w, hh)
	if t.frac and t.frac ~= 1 then
		t.frac = 1
		local fi = t.fi
		t.fi = nil
		if t.sheet then GL.frame(t, fi or t.sheet.still) end
	end
end

-- a turning (or growing) round part: whole, lifted until its bottom clears the plate's top
function GL.spin(h, t, size)
	local core = h.coreY
	local cy = core and math.max(0, size / 2 + GL.GAP - core) or 0
	t:ClearAllPoints()
	t:SetPoint("CENTER", h.back, "CENTER", 0, cy)
	t:SetSize(size, size)
end

-- the five stars in a row, still (each star its own px; front and back draw layers reset)
function GL.row(h)
	local S, n = h.star or GL.starPx(false), #h.stars
	for i = 1, n do
		local s = h.stars[i]
		s:ClearAllPoints()
		s:SetPoint("CENTER", h, "CENTER", (i - (n + 1) / 2) * (S + GL.STAR_GAP), 0)
		s:SetSize(S, S)
		s:SetAlpha(1)
		s.px, s.y, s.front = S, 0, nil
		s:SetDrawLayer("ARTWORK", 1)
		h.bright[i]:SetDrawLayer("ARTWORK", 2)
	end
	h.posed = "row"
end

-- a body part's box for a tier as Google's pack says (GL.PLACE), grown by GL.SCALE[tier]: its centre's height over the
-- body's middle, its width and height. The pack: centre UP x CHAR_H over the feet, S x CHAR_H big; a ground part grows
-- from the feet (its centre k x UP x CHAR_H over them), the others round their centre.
function GL.bodyBox(pl, tier)
	local H, k = GL.CHAR_H, GL.SCALE[tonumber(tier) or 0] or 1
	local w, hh
	if pl.w then w, hh = pl.w * H, pl.h * H
	elseif pl.tall then hh = pl.s * H w = hh / 2
	else w = pl.s * H hh = w end
	w, hh = math.floor(w * k + 0.5), math.floor(hh * k + 0.5)
	local up = pl.ring and pl.ring * hh or pl.up * H * (pl.feet and k or 1) -- (RING: the painted ring's centre on the feet)
	return up - H / 2, w, hh
end
function GL.body(h, t, pl)
	local cy, w, hh = GL.bodyBox(pl, h.tier)
	GL.low(h, t, cy, w, hh)
end

-- where the parts sit, for star size S (the backdrop's centre is the stars' centre, h.coreY px over the plate's top)
function GL.layout(h, S)
	local rx, ry, rw, rh = GL.holderDims(h, S, h.tier)
	if h.star == S and h.laidTier == h.tier and h.laidCore == h.coreY and h.laidBody == h.bodyY and h.laidRh == rh then return end
	h.star, h.laidTier, h.laidCore, h.laidBody, h.laidRh = S, h.tier, h.coreY, h.bodyY, rh
	h.rx, h.ry, h.rw, h.rh = rx, ry, rw, rh
	h:SetSize(rw, rh)
	if not h.isSelf and h.plate and h.lift and h.placedRh ~= rh then
		h.coreY = h.lift + rh / 2
		h.laidCore = h.coreY
		h.back:ClearAllPoints()
		h.back:SetPoint("CENTER", h.plate, "TOP", 0, h.coreY)
		h.placedRh = rh
	end
	if h.isSelf then
		GL.row(h)
	elseif (h.tier or 0) >= 4 then
		if not h.collapse and not h.wantCollapse then GL.finishCollapse(h) end
	else
		GL.row(h)
	end
	local hs = GL.haloSize(h, rw, h.tier or 1)
	-- (behind the stars. On a plate it ends over the name, and it is as flat as that takes: a round one was cut through its light by a
	-- straight line. What GL.put cuts off now is the empty edge of the picture)
	local tall = (h.isSelf or not h.coreY) and hs or math.min(hs, math.floor(2 * (h.coreY - GL.GAP) / GL.HALO_LIT))
	GL.put(h, h.halo, 0, hs, tall)
	if not h.isSelf then
		if h.moving then GL.wake(h) end
		return
	end
	for name, pl in pairs(GL.PLACE) do
		local t = (name == "flash" and h.popF) or (name == "burst" and h.burstTex) or (name == "shock" and h.shockTex)
			or (GL.PART[name] and h[name]) or nil
		if t then GL.body(h, t, pl) end
	end
	if h.moving then GL.wake(h) end
end

-- SUPERNOVA's colour, t s into the cycle: gold, white-hot, violet-prism and back (GL.NOVA_CYCLE s); a still: gold
-- (into: a table to fill instead of a new one)
function GL.novaColour(t, into)
	local k = ((tonumber(t) or 0) / GL.NOVA_CYCLE) % 1 * 3
	local i = math.floor(k)
	local f = k - i
	local a = (i == 0 and GL.GOLD) or (i == 1 and GL.HOT) or GL.VIOLET
	local b = (i == 0 and GL.HOT) or (i == 1 and GL.VIOLET) or GL.GOLD
	into = into or {}
	into[1], into[2], into[3] = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
	return into
end

-- SUPERNOVA's three parts turn: only when the colour has moved by GL.HUE_STEP since the last time (h.hue: what they wear; GL.tints forgets it)
function GL.turnHue(h, t)
	local c, was = GL.novaColour(t, h.hueNext), h.hue
	h.hueNext = c
	if was and math.abs(c[1] - was[1]) < GL.HUE_STEP and math.abs(c[2] - was[2]) < GL.HUE_STEP and math.abs(c[3] - was[3]) < GL.HUE_STEP then return end
	h.hue, h.hueNext = c, was
	GL.tint(h.snova, c)
	GL.tint(h.vortex, c)
	GL.tint(h.flares, c)
end

-- the tints a tier gives its white sheets (SUPERNOVA's turn while it moves: GL.turnHue)
function GL.tints(h, tier)
	if not h.isSelf then
		local t = math.max(1, math.min(4, tonumber(tier) or 1))
		local hcol = (t == 2 and GL.WARM) or (t == 3 and GL.AMBER) or GL.GOLD
		GL.tint(h.halo, hcol)
		local sc = GL.OTHERS_STAR_TINT[t] or GL.WHITE
		for i = 1, #h.stars do
			h.stars[i]:SetVertexColor(sc[1], sc[2], sc[3], 1)
		end
		return
	end
	GL.tint(h.halo, GL.GOLD)
	GL.tint(h.beam, tier >= 3 and GL.AMBER or GL.WARM)
	GL.tint(h.aura, GL.AMBER)
	GL.tint(h.embers, GL.AMBER)
	GL.tint(h.snova, GL.GOLD)
	GL.tint(h.vortex, GL.GOLD)
	GL.tint(h.flares, GL.GOLD)
	h.hue = nil
end

-- shows the parts of a tier (no burst): GL.partsFor(h, tier), every other part hidden
function GL.setTier(h, tier)
	tier = math.max(1, math.min(4, tonumber(tier) or 1))
	GL.build(h, tier)
	-- the parts this tier brings that the holder's tier before did not show (a calm tier-up fades only these in:
	-- GL.calmIn). From the tier, not from the textures' IsShown: a release hides the holder and its backdrop only, so a
	-- pooled holder (or your own after GL.hideSelf) still has its last driver's parts marked shown; h.tier is nil then,
	-- and every part of the new tier is fresh
	local was = h.tier or 0
	local before, fresh = {}, {}
	for _, name in ipairs(GL.partsFor(h, was) or {}) do before[name] = true end
	for _, name in ipairs(GL.partsFor(h, tier) or {}) do
		if not before[name] then fresh[#fresh + 1] = name end
	end
	h.fresh, h.freshAt, h.freshStars = fresh, GetTime(), was < 1 or nil
	h.tier = tier
	if h.isSelf then
		local sh = GL.starSheet(tier)
		for i = 1, #h.stars do
			if not h.busyStar[i] then GL.starFrame(h, i, sh, sh.still) end
		end
	else
		h.halo.base = GL.OTHERS_HALO_ALPHA[tier]
		if #h.ins == 0 then h.halo:SetAlpha(h.halo.base) end
		if tier >= 4 then
			GL.ensureMega(h)
			if was >= 1 and was < 4 and not GL.calm() then
				if h.moving then GL.startCollapse(h, clock()) else h.wantCollapse = true end
			elseif not h.collapse then
				GL.finishCollapse(h)
			end
		else
			h.collapse, h.wantCollapse = nil, nil
			if h.mega then h.mega:Hide() h.megaBright:Hide() end
			GL.setStarsShown(h, true)
			local sh = GL.SHEETS.shimmer
			local ba = GL.OTHERS_STAR_BRIGHT[tier]
			for i = 1, #h.stars do
				h.bright[i]:SetAlpha(ba)
				if not h.busyStar[i] then GL.starFrame(h, i, sh, sh.still) end
			end
		end
	end
	local want = {}
	for _, name in ipairs(GL.partsFor(h, tier) or {}) do want[name] = true end
	for name in pairs(GL.PART) do
		local t = h[name]
		if t then
			if want[name] then t:Show() else t:Hide() end
		end
	end
	if h.isSelf then -- (the sheets that turn their frames at this tier: GL.animate goes through these alone)
		local live = {}
		for _, name in ipairs(GL.TIER_PARTS[tier]) do
			if h[name] and GL.SHEETS[name].n > 1 then live[#live + 1] = h[name] end
		end
		h.live = live
	end
	GL.tints(h, tier)
	h.laidTier = nil
	if h.star then GL.layout(h, h.star) end
	GL.motion(h, h.moving == true)
end

---------------------------------------------------------------------------
-- The shared driver: one OnUpdate for every moving holder and every one-shot, only while there is one
---------------------------------------------------------------------------

function GL.sleep()
	if GL.driver then GL.driver:SetScript("OnUpdate", nil) end
end

function GL.onUpdate(_, dt)
	GL.acc = GL.acc + (tonumber(dt) or 0)
	if GL.acc < 1 / GL.FPS then return end
	GL.acc = 0
	local ok, err = pcall(GL.step)
	if not ok then
		W.Error("glow step", err)
		for h in pairs(GL.active) do GL.active[h] = nil end
		GL.sleep()
	end
end

function GL.wake(h)
	GL.active[h] = true
	local d = GL.driver
	if not d then
		d = CreateFrame("Frame", nil, UIParent)
		call(d, "EnableMouse", false)
		d:SetSize(1, 1)
		d:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		GL.driver = d
	end
	d:Show()
	if not d:GetScript("OnUpdate") then GL.acc = 1 d:SetScript("OnUpdate", GL.onUpdate) end
end

function GL.step(t)
	t = t or clock()
	local any = false
	for h in pairs(GL.active) do
		if h:IsShown() and GL.animate(h, t) then any = true else GL.active[h] = nil end
	end
	if not any then GL.sleep() end
	return any
end

-- a one-shot: kind "star" (star i plays the sheet, then back to its tier's), or "tex" (the texture shows while it plays)
function GL.play(h, kind, name, delay, what)
	local list = h.shot
	list[#list + 1] = { kind = kind, sheet = GL.SHEETS[name], at = clock() + (delay or 0), what = what }
	if kind == "star" then h.busyStar[what] = true end
	GL.wake(h)
end

function GL.shotDone(h, s)
	if s.kind == "star" then
		h.busyStar[s.what] = nil
		local sh = GL.starSheet(h.tier)
		GL.starFrame(h, s.what, sh, sh.still)
	else
		s.what:Hide()
	end
end

function GL.runShots(h, t)
	local list = h.shot
	for i = #list, 1, -1 do
		local s = list[i]
		local f = math.floor((t - s.at) * s.sheet.fps)
		if f >= s.sheet.n then
			table.remove(list, i)
			GL.shotDone(h, s)
		elseif f >= 0 then
			if s.kind == "star" then GL.starFrame(h, s.what, s.sheet, f)
			else
				if not s.on then s.on = true s.what:Show() end
				GL.frame(s.what, f)
			end
		end
	end
	local ins = h.ins
	for i = #ins, 1, -1 do
		local e = ins[i]
		local k = (t - e.at) / GL.IN_SECS
		if k >= 1 then
			e.t:SetAlpha(e.t.base)
			table.remove(ins, i)
		else
			e.t:SetAlpha(e.t.base * math.max(0, k))
		end
	end
	return #list > 0 or #ins > 0
end

-- the stars' motion for the tier: still row (LIT), pulse (GLOWING), slow wave (BLAZING), fast wave (SUPERNOVA on self)
function GL.starMotion(h, t)
	local tier = h.tier or 0
	if not h.isSelf and tier >= 4 then return end
	local S, n = h.star or GL.starPx(false), #h.stars
	if tier <= 2 then
		if h.posed ~= "row" then GL.row(h) end
		if tier < 2 then return end
		for i = 1, n do
			local k = 1 + GL.PULSE * 0.5 * (1 - math.cos(2 * math.pi * (t / GL.PULSE_SECS - (i - 1) * 0.12)))
			local px = math.min(math.floor(S * k + 0.5), S + GL.STAR_GAP) -- (never wider than its place: no star on another)
			local s = h.stars[i]
			if s.px ~= px then s.px = px s:SetSize(px, px) end
		end
		return
	end
	-- BLAZING / SUPERNOVA: a wave runs along the row (slow / fast). Each star keeps its own place in the row and only
	-- rises, falls and swells a little: never on top of another. (An orbit on a flat ellipse, seen side on, put two
	-- stars at the same place twice a turn and left gaps elsewhere.)
	-- (a star has the one CENTER anchor: SetPoint moves it, and only when it has moved far enough to be seen)
	h.posed = "wave"
	local move = GL.STAR_MOVE
	local base = 2 * math.pi * t / (tier >= 4 and GL.ORBIT_FAST or GL.ORBIT_SLOW)
	for i = 1, n do
		local a = base + 2 * math.pi * (i - 1) / n
		local sn = math.sin(a)
		local s = h.stars[i]
		local y = math.floor(h.ry * sn / move + 0.5) * move
		if s.y ~= y then
			s.y = y
			s:SetPoint("CENTER", h, "CENTER", (i - (n + 1) / 2) * (S + GL.STAR_GAP), y) -- (lower on the screen = in front)
		end
		local px = math.min(math.floor(S * (1 - GL.DEPTH * sn) + 0.5), S + GL.STAR_GAP)
		if s.px ~= px then s.px = px s:SetSize(px, px) end
		local front = sn < 0
		if s.front ~= front then
			s.front = front
			s:SetDrawLayer("ARTWORK", front and 3 or 1)
			h.bright[i]:SetDrawLayer("ARTWORK", front and 4 or 2)
			s:SetAlpha(front and 1 or (h.isSelf and 0.8 or 0.9))
		end
	end
end

function GL.animate(h, t)
	local busy = GL.runShots(h, t)
	if not h.moving then return busy end
	if h.isSelf and h.lastA == 0 then return true end -- (first person: nothing of it is seen, so nothing of it moves; GL.placeSelf looks again)
	local tier = math.max(1, math.min(4, h.tier or 1))
	if not h.isSelf and tier >= 4 then
		if h.collapse then
			GL.stepCollapse(h, t)
		else
			local nsh = GL.SHEETS.nova
			GL.megaFrame(h, math.floor(t * nsh.fps) % nsh.n)
			local base = GL.megaPx(h)
			local px = math.min(GL.OTHERS_MAX_MEGA, math.floor(base * (1 + 0.06 * math.sin(2 * math.pi * t / GL.OTHERS_HALO_PULSE_SECS[4])) + 0.5))
			if h.mega and h.megaPx ~= px then h.megaPx = px h.mega:SetSize(px, px) end
		end
		if h.halo and h.halo:IsShown() and #h.ins == 0 and not h.collapse then
			local amp, per = GL.OTHERS_HALO_PULSE_AMP[4], GL.OTHERS_HALO_PULSE_SECS[4]
			h.halo:SetAlpha(math.min(1, h.halo.base * (1 + amp * math.sin(2 * math.pi * t / per))))
		end
		return true
	end
	local sh = GL.starSheet(h.isSelf and h.tier or 1)
	local rate = h.isSelf and 1 or GL.OTHERS_SHIMMER_RATE[tier]
	local f0 = t * sh.fps * rate
	for i = 1, #h.stars do
		if not h.busyStar[i] then GL.starFrame(h, i, sh, math.floor(f0 + i * 1.7) % sh.n) end
	end
	if h.isSelf then
		for _, p in ipairs(h.live) do GL.frame(p, math.floor(t * p.sheet.fps + p.phase) % p.sheet.n) end
		if tier >= 4 then GL.turnHue(h, t) end -- (SUPERNOVA: gold, white-hot, violet-prism)
	end
	if not (h.isSelf and tier >= 3) and h.halo and h.halo:IsShown() and #h.ins == 0 then -- (your own BLAZING and SUPERNOVA have no halo)
		if h.isSelf then
			h.halo:SetAlpha(h.halo.base * (0.85 + 0.15 * math.sin(2 * math.pi * t / GL.HALO_PULSE)))
		else
			local amp, per = GL.OTHERS_HALO_PULSE_AMP[tier], GL.OTHERS_HALO_PULSE_SECS[tier]
			h.halo:SetAlpha(math.min(1, h.halo.base * (1 + amp * math.sin(2 * math.pi * t / per))))
		end
	end
	GL.starMotion(h, t)
	if (h.tier or 0) < 4 and t >= (h.glintAt or 0) then -- a rare glint: one gold star lights up again
		h.glintAt = t + GL.GLINT_MIN + math.random() * (GL.GLINT_MAX - GL.GLINT_MIN)
		local i = math.random(1, #h.stars)
		if not h.busyStar[i] then GL.play(h, "star", "lightup", 0, i) end
	end
	return true
end

-- moving or still: the turning groups of the parts shown play, or stop; a still shows every sheet's still frame and
-- the stars in a row (or the single still mega star on other players at tier 4)
function GL.motion(h, on)
	h.moving = on
	local tier = h.tier or 0
	for _, g in ipairs(h.groups) do
		if on and g.tier <= tier then g:Play() else g:Stop() end
	end
	if on then
		local t = clock()
		h.glintAt = h.glintAt or (t + GL.GLINT_MIN)
		GL.wake(h)
	else
		GL.still(h)
	end
end

function GL.still(h)
	if not h.isSelf and (h.tier or 0) >= 4 then
		if h.collapse or GL.calm() then
			GL.finishCollapse(h)
		else
			local m = GL.ensureMega(h)
			local px = GL.megaPx(h)
			m:SetSize(px, px)
			h.megaPx = px
			GL.megaFrame(h, GL.SHEETS.nova.still)
			GL.setMegaShown(h, true)
			GL.setStarsShown(h, false)
		end
		GL.tints(h, h.tier or 4)
		if h.halo and #h.ins == 0 then h.halo:SetAlpha(h.halo.base) end
		return
	end
	local sh = GL.starSheet(h.isSelf and h.tier or 1)
	for i = 1, #h.stars do
		if not h.busyStar[i] then GL.starFrame(h, i, sh, sh.still) end
	end
	for _, p in ipairs(h.loops) do GL.frame(p, p.sheet.still) end
	GL.tints(h, h.tier or 1) -- (SUPERNOVA still: gold, no turn)
	if h.halo and #h.ins == 0 then h.halo:SetAlpha(h.halo.base) end
	GL.row(h)
end

-- the tier-up (all done by GL.BURST_DONE s; calm: one GL.CALM s fade); baller: a white pop instead of a gold one (self only)
function GL.burst(h, baller)
	if not (h and h:IsShown()) or W.InCombat() then return false end
	GL.buildBurst(h)
	GL.layout(h, h.star or GL.starPx(false))
	for _, g in ipairs(h.burstGroups) do g:Stop() end
	if GL.calm() then
		if not h.isSelf and (h.tier or 0) >= 4 then GL.finishCollapse(h) end
		GL.calmIn(h)
		h.burstAt, h.burstCalm = GetTime(), true
		return true
	end
	local t0 = clock()
	if not h.isSelf then
		for i = #h.ins, 1, -1 do h.ins[i] = nil end
		if h.freshStars and h.halo then
			h.halo:SetAlpha(0)
			h.ins[1] = { t = h.halo, at = t0 }
		end
		if (h.tier or 0) >= 4 then
			if h.moving and (h.collapse or h.wantCollapse) then
				if not h.collapse then GL.startCollapse(h, t0) end
				h.wantCollapse = nil
			else
				h.wantCollapse = nil
				GL.finishCollapse(h)
			end
		else
			for i = 1, #h.stars do GL.play(h, "star", "lightup", (i - 1) * GL.STAR_STEP, i) end
			h.bloom:Play()
			GL.runShots(h, t0)
		end
		h.fresh, h.freshAt, h.freshStars = nil, nil, nil
		GL.wake(h)
		h.burstAt, h.burstCalm = GetTime(), false
		return true
	end
	for i = 1, #h.stars do GL.play(h, "star", "lightup", (i - 1) * GL.STAR_STEP, i) end
	local col = baller and GL.WHITE or GL.GOLD
	GL.tint(h.burstTex, col) -- (the white sheets: gold, white for a BALLER tip)
	GL.tint(h.shockTex, col)
	GL.play(h, "tex", "burst", 0, h.burstTex)
	GL.play(h, "tex", "shock", 0, h.shockTex)
	h.popF.tex:SetVertexColor(col[1], col[2], col[3], 1)
	h.pop:Play()
	h.bloom:Play()
	for i = #h.ins, 1, -1 do h.ins[i] = nil end -- (an earlier tier-up's parts: they come in with this one's)
	for i, p in ipairs(GL.tierParts(h, h.tier or 0)) do
		p:SetAlpha(0)
		h.ins[#h.ins + 1] = { t = p, at = t0 + (i == 1 and GL.IN_FIRST or GL.IN_AFTER + (i - 2) * GL.IN_STEP) }
	end
	h.fresh, h.freshAt, h.freshStars = nil, nil, nil
	GL.runShots(h, t0) -- (the burst's first frames now: no step with neither the old tier's parts nor the burst)
	GL.wake(h)
	h.burstAt, h.burstCalm = GetTime(), false
	return true
end

-- SUPERNOVA burned out over this head: the stars dim and come back gold (nothing under Reduce motion)
function GL.cool(h)
	if not (h and h:IsShown()) or W.InCombat() or GL.calm() then return false end
	for i = 1, #h.stars do GL.play(h, "star", "fade", (i - 1) * GL.STAR_STEP, i) end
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
	if h.burstGroups then for _, g in ipairs(h.burstGroups) do g:Stop() end end
	GL.active[h] = nil
	if next(GL.active) == nil then GL.sleep() end
	for i = #h.shot, 1, -1 do
		local s = h.shot[i]
		h.shot[i] = nil
		if s.kind == "tex" then s.what:Hide() end
	end
	for i = #h.ins, 1, -1 do
		h.ins[i].t:SetAlpha(h.ins[i].t.base)
		h.ins[i] = nil
	end
	for i in pairs(h.busyStar) do h.busyStar[i] = nil end
	if h.mega then h.mega:Hide() h.megaBright:Hide() end
	GL.setStarsShown(h, true)
	for i = 1, #h.stars do h.stars[i]:SetVertexColor(1, 1, 1, 1) end
	for i = 1, #h.bright do h.bright[i]:SetAlpha(GL.BRIGHT) end
	if h.halo then h.halo.base = GL.PART.halo.a h.halo:SetAlpha(GL.PART.halo.a) end
	h:ClearAllPoints()
	h.back:ClearAllPoints()
	if not W.InCombat() then
		pcall(h.SetParent, h, UIParent)
		pcall(h.back.SetParent, h.back, UIParent)
	end
	h.unit, h.plate, h.key, h.tier, h.moving, h.lift, h.star, h.coreY = nil, nil, nil, nil, nil, nil, nil, nil
	h.laidTier, h.laidCore, h.laidBody, h.laidRh, h.placedRh, h.bodyY, h.glintAt, h.posed = nil, nil, nil, nil, nil, nil, nil, nil
	h.fresh, h.freshAt, h.freshStars, h.collapse, h.wantCollapse, h.megaPx, h.small = nil, nil, nil, nil, nil, nil, nil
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
P.GlowDrop = GL.drop

-- (re)anchors a plate holder at its key's place in the stack
function GL.place(h, plate, key)
	local up = plateLift(plate)
	local lift = P.StackBottom(key, "glow") + up
	h.plateUp = up
	local small = markTop(key) > 0 and GL.shadesOn(key)
	h.small = small
	local S = GL.starPx(small)
	local _, _, _, rh = GL.holderDims(h, S, h.tier or 0)
	local core = lift + rh / 2
	h.bodyY = nil -- (other players never place body/floor parts)
	if h.lift ~= lift or h.plate ~= plate or h.star ~= S or h.placedRh ~= rh then
		h:ClearAllPoints()
		h:SetPoint("BOTTOM", plate, "TOP", 0, lift)
		h.back:ClearAllPoints()
		h.back:SetPoint("CENTER", plate, "TOP", 0, core)
		h.lift, h.placedRh = lift, rh
	end
	h.coreY = core
	GL.layout(h, S)
end

-- (quiet: who asks plays the burst for it)
function GL.try(unit, quiet)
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
	GL.place(h, plate, key)
	GL.setTier(h, tier)
	h:Show()
	h.back:Show()
	GL.byUnit[unit] = h
	GL.count = GL.count + 1
	GL.rest(ballerByUnit[unit], tier >= 3)
	-- a driver heard before at a lower tier who just rose (0 to LIT makes the holder): the burst, as for a held head
	local rose = Worn.rose(key)
	if rose and W.Now() - rose < 5 and GL.played[key] ~= rose then
		GL.played[key] = rose
		if not quiet then GL.burst(h, false) end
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

-- GL.raceK(unit) -> the unit's race height against a medium race (GL.RACE_H; 1 when unknown)
function GL.raceK(unit)
	if not unit then return 1 end
	local _, file = api(UnitRace, unit)
	return tonumber(file and GL.RACE_H[file]) or 1
end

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
	if h.lastA ~= a then
		h.lastA = a
		h:SetAlpha(a)
		h.back:SetAlpha(a)
		h.back:SetShown(a > 0) -- (the big see-through sheets: not drawn at all while nobody can see them)
	end
	local k = zoom and zoom > 0 and math.max(0.35, math.min(2.5, SELF_REF_ZOOM / zoom)) or 1
	local sh = P.BallerSelf()
	local up = sh and ((W.Num(sh.lastUp) or P.SelfShadesUp()) + BALLER_SIZE + STACK_GAP) or P.SelfShadesUp()
	local small = sh ~= nil and selfCrown ~= nil and selfCrown:IsShown()
	local S = GL.starPx(small)
	local _, _, _, rh = GL.dims(S)
	if h.lastK ~= k or h.lastUp ~= up or h.star ~= S then
		h.lastK, h.lastUp = k, up
		call(h, "SetScale", k)
		call(h.back, "SetScale", k)
		h:ClearAllPoints()
		h:SetPoint("BOTTOM", UIParent, "CENTER", 0, up)
		h.back:ClearAllPoints()
		h.back:SetPoint("CENTER", UIParent, "CENTER", 0, up + rh / 2)
	end
	h.coreY = nil -- (no name under your own: nothing is cut or lifted)
	local half = GL.CHAR_H / 2
	h.bodyY = (GL.SELF_BODY - half) * GL.raceK("player") + half + (api(IsMounted) == true and 22 or 0) - (up + rh / 2)
	GL.layout(h, S)
end

function GL.hideSelf()
	local h = GL.self
	if h and (h:IsShown() or GL.active[h]) then
		GL.release(h)
		GL.rest(ballerSelf, false)
	end
	if GL.selfTicker then
		GL.selfTicker:Cancel()
		GL.selfTicker = nil
	end
end

-- shows, updates or hides your own; burst: play the tier-up (baller: the white pop). Returns the holder or nil.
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
		h.lastK, h.lastUp, h.lastA, h.star, h.tier, h.moving = nil, nil, nil, nil, nil, false
		-- on the lowest level of the strata, where hardly any other frame is: a frame on the UI parent lands on level 1 with those of every
		-- other addon, and an older client is known to build a whole level's pictures again when one of them changes (a precaution: not
		-- measured in this client). The stars stay over the sheets by their draw layer
		call(h.back, "SetFrameLevel", 0)
		call(h, "SetFrameLevel", 0)
		h:Show()
		h.back:Show()
	end
	local was = h.tier
	if h.tier ~= tier then GL.setTier(h, tier) end
	GL.placeSelf()
	GL.rest(ballerSelf, tier >= 3)
	if not GL.selfTicker then GL.selfTicker = W.Every(0.2, GL.placeSelf) end -- placement only (the camera's zoom), as your shades
	GL.budget()
	if burst then GL.burst(h, baller)
	elseif was and was >= 4 and tier < was then GL.cool(h) end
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
					if restack or plateLift(h.plate) ~= h.plateUp then GL.place(h, h.plate, key)
					elseif h.laidTier ~= h.tier then GL.layout(h, h.star or GL.starPx(false)) end
					GL.rest(ballerByUnit[unit], tier >= 3)
					if tier > was and was >= 1 then
						GL.burst(h, false)
						GL.played[key] = Worn.rose(key)
					elseif was >= 4 and tier < was then
						GL.cool(h) -- (SUPERNOVA burned out)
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
	if not key or tier < 1 or driverFor(key) == nil then return end
	for i = 1, 40 do
		local unit = GL.UNITS[i]
		if playerKey(unit) == key then
			local h = GL.byUnit[unit]
			if h then
				if (h.tier or 0) < tier then GL.setTier(h, tier) end
				GL.place(h, h.plate, key)
			else
				h = GL.try(unit, true)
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
	for k in pairs(GL.played) do
		if driverFor(k) == nil then GL.played[k] = nil end
	end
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
---------------------------------------------------------------------------
-- 2.9.0 Christmas hat: Santa hat over every Wuber player's head on 24 & 25 Dec (or /wuber xmas),
-- replacing all other over-head emblems/badges/crowns/GLOW UP except BALLER shades (shown together).
-- (2.9.7) Never over the player's own: the game gives an own character no plate, so that hat stood at a fixed place on the screen.
---------------------------------------------------------------------------

local XM = {
	SIZE = 46,
	SHADES_OFFSET = 24, -- sits directly above BALLER shades' aviator brow bar (~0.55 * BALLER_SIZE)
	MAX = 10,
	byUnit = {},
	free = {},
	count = 0,
}

function XM.isWuber(key)
	if not key then return false end
	if W.IsCreator(key) then return true end
	if pioneerOf(key) then return true end
	if type(W.IsVig) == "function" and W.IsVig(key) == true then return true end
	if driverFor(key) ~= nil then return true end
	if Worn.marked(key) == true then return true end
	if W.modules and W.modules["Net.Base"] then
		local nb = W.Mod("Net.Base")
		if type(nb) == "table" and type(nb.fb) == "table" and type(nb.fb.chanHeard) == "table" and nb.fb.chanHeard[key] ~= nil then
			return true
		end
	end
	return false
end

function XM.new()
	local h = CreateFrame("Frame", nil, UIParent)
	call(h, "EnableMouse", false)
	call(h, "SetFrameStrata", "BACKGROUND")
	h.art = h:CreateTexture(nil, "ARTWORK")
	h.art:SetTexture(W.XMAS_HAT_TEX or "Interface\\AddOns\\Wuber\\Media\\fx\\xmas_hat")
	h.art:SetAllPoints(h)
	h:SetSize(XM.SIZE, XM.SIZE)
	h.plateKind = "xmas"
	h:Hide()
	return h
end

function XM.release(h)
	if not h then return end
	h:Hide()
	h:ClearAllPoints()
	if not W.InCombat() then pcall(h.SetParent, h, UIParent) end
	h.unit, h.plate, h.key, h.lift = nil, nil, nil, nil
	XM.free[#XM.free + 1] = h
end

function XM.drop(unit)
	local h = unit and XM.byUnit[unit]
	if h then
		XM.byUnit[unit] = nil
		XM.count = XM.count - 1
		XM.release(h)
	end
end

function XM.liftFor(key)
	if othersWanted() and Worn.marked(key) == true then
		return P.StackBottom(key, "shades") + XM.SHADES_OFFSET
	end
	return CROWN_GAP + (mooHere() and MOO_LIFT or 0)
end

function XM.place(h, plate, key)
	local lift = XM.liftFor(key) + (plateLift(plate))
	if h.lift == lift and h.plate == plate then return false end
	h:SetSize(XM.SIZE, XM.SIZE)
	h:SetPoint("BOTTOM", plate, "TOP", 0, lift)
	h.lift = lift
	return true
end

function XM.try(unit)
	if not unit or XM.byUnit[unit] or XM.count >= XM.MAX then return false end
	if not xmasOn() or W.InInstance() or W.InCombat() then return false end
	if api(UnitIsUnit, unit, "player") == true then return false end
	local key = playerKey(unit)
	if not key or not XM.isWuber(key) then return false end
	local plate = getPlate(unit)
	if not plate then return false end
	local h = table.remove(XM.free) or XM.new()
	h:ClearAllPoints()
	if not pcall(h.SetParent, h, plate) then pcall(h.SetParent, h, UIParent) end
	call(h, "SetFrameStrata", "BACKGROUND")
	call(h, "SetScale", 1)
	h.lift, h.plate = nil, nil
	XM.place(h, plate, key)
	h.unit, h.plate, h.key = unit, plate, key
	h:Show()
	XM.byUnit[unit] = h
	XM.count = XM.count + 1
	return true
end

function P.XmasReleaseAll()
	for unit in pairs(XM.byUnit) do XM.drop(unit) end
end

function P.XmasSweep()
	if W.InCombat() then return end
	if not xmasOn() or W.InInstance() then
		if XM.count > 0 then P.XmasReleaseAll() end
		return
	end
	for unit, h in pairs(XM.byUnit) do
		local key = playerKey(unit)
		if not key or key ~= h.key or not XM.isWuber(key) or getPlate(unit) ~= h.plate then
			XM.drop(unit)
		else
			XM.place(h, h.plate, key)
		end
	end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if not XM.byUnit[unit] and api(UnitExists, unit) == true then XM.try(unit) end
	end
end

function P.XmasHolder(unit)
	local h = unit and XM.byUnit[unit]
	return (h and h:IsShown()) and h or nil
end

function P.XmasCount() return XM.count end

W.On("PLAYER_REGEN_DISABLED", function()
	for _, h in pairs(byUnit) do if h.plateKind == "toprank" and h:IsShown() then h:Hide() end end
	if cast.holder and cast.holder:IsShown() then cast.holder:Hide() cast.unit = nil end -- our own frame only
	if beamP.holder and beamP.holder:IsShown() then beamP.holder:Hide() beamP.run = nil end -- (released after combat)
	for _, h in pairs(ballerByUnit) do if h:IsShown() then h:Hide() end end
	hideSelfShades() -- (the ticker stops too; PLAYER_REGEN_ENABLED looks again: gone or switched off meanwhile = not back)
	ballerSparkleStop()
	for _, h in pairs(GL.byUnit) do h:Hide() h.back:Hide() end -- (2.9.0) GLOW UP: hidden at once, nothing moved
	if GL.self and GL.self:IsShown() then GL.self:Hide() GL.self.back:Hide() end
	for _, h in pairs(XM.byUnit) do if h:IsShown() then h:Hide() end end
end)
W.On("PLAYER_REGEN_ENABLED", function()
	for _, h in pairs(byUnit) do
		if h.plateKind == "toprank" then h:SetShown(wanted() and not W.InInstance()) end
	end
	W.Safe("plates sweep", P.Sweep)
	if cast.key then W.Safe("cast portal", P.CastPortalUpdate) end
	if beamP.holder and not beamP.run and beamP.unit then beamRelease() end
	local myK = myKeyNow()
	for _, h in pairs(ballerByUnit) do
		if h.key and Worn.marked(h.key) and othersWanted() and not W.InInstance() and not (not ownWanted() and myK and h.key == myK) then h:Show() end
	end
	W.Safe("baller sweep", P.BallerSweep)
	W.Safe("baller self", P.BallerEnsureSelf)
	if ballerAny() then ballerSparkleStart() end
	for _, h in pairs(GL.byUnit) do
		h:Show()
		h.back:Show()
		GL.motion(h, false) -- (the fight stopped them where they stood: the sweep sets them going again, the same as before)
		GL.wake(h)
	end
	if GL.self then GL.self.tier = nil GL.hideSelf() end -- (the sweep shows it again, where it belongs now)
	W.Safe("glow sweep", P.GlowSweep)
	for _, h in pairs(XM.byUnit) do
		if h.key and xmasOn() and not W.InInstance() and XM.isWuber(h.key) then h:Show() end
	end
	W.Safe("xmas sweep", P.XmasSweep)
end)

W.On("NAME_PLATE_UNIT_ADDED", function(unit)
	P.OnPlateAdded(unit)
	ballerTryUnit(unit)
	if GL.anyLit() and GL.othersOk() then GL.try(W.Str(unit) or "") GL.budget() end
	XM.try(W.Str(unit))
	if cast.key then W.Safe("cast portal", P.CastPortalUpdate) end
end)
W.On("NAME_PLATE_UNIT_REMOVED", function(unit)
	P.OnPlateRemoved(unit)
	ballerDrop(unit)
	GL.drop(W.Str(unit) or "")
	XM.drop(W.Str(unit))
	if cast.unit == unit then castRelease() end
	if beamP.unit == unit then beamRelease() end
end)
W.On("PLAYER_ENTERING_WORLD", function()
	-- a new zone rebuilds the plates
	P.ReleaseAll()
	P.BallerReleaseAll()
	P.GlowReleaseAll()
	P.XmasReleaseAll()
	GL.hideSelf()
	P.glowRestack = true
	if ballerSelf and ballerSelf:IsShown() then hideSelfShades() end -- (an instance hides them; the sweep below brings them back)
	emblem("ReleaseAll")
	W.After(1, function()
		P.Sweep()
		P.BallerSweep()
		P.EnsureSelf()
		P.GlowSweep()
		P.XmasSweep()
	end)
end)

W.Listen("SETTINGS", function(key)
	if key == nil or key == "plates" or key == "emblems" or key == "xmasHat" then P.Refresh() P.BallerSweep() P.BallerEnsureSelf() P.XmasSweep()
	elseif key == "ballerShades" or key == "ballerOthers" then P.BallerSweep() P.BallerEnsureSelf() P.XmasSweep() end
	if key == nil or key == "fx" or key == "reduceMotion" then
		if ballerAny() then ballerSparkleStart() end
	end
	if cast.key and (key == nil or key == "fx" or key == "reduceMotion") then W.Safe("cast portal", P.CastPortalUpdate) end
	-- (2.9.0) GLOW UP: its own two settings, the stack under it, and stills under Reduce motion / effects Light or Off
	if key == nil or key == "plates" or key == "emblems" or key == "glowMine" or key == "glowOthers" or key == "ballerShades"
		or key == "ballerOthers" or key == "xmasHat" or key == "fx" or key == "reduceMotion" then
		GL.dirty, P.glowRestack = true, true
		if not GL.othersOk() then P.GlowReleaseAll() end
		W.Safe("glow sweep", P.GlowSweep)
	end
end)
-- a beacon brought a badge or took one away: the sweep sorts it out. (3.0.3) In a crowd it asks the game about every plate, so on a busy
-- evening, with several beacons a second, the first is followed at once and the others together, a second after the last look.
do
	local EVERY, last, due = 1, nil, false
	local function look()
		due, last = false, clock()
		if wanted() then P.Sweep() end
		if xmasOn() then P.XmasSweep() end
	end
	W.Listen("DRIVERS", function()
		if due then return end
		local t = clock()
		if not last or t < last or t - last >= EVERY then return look() end
		due = true
		W.After(EVERY - (t - last), look)
	end)
end

-- the theme or the look changed: the colours again, and what is over heads now in them (what waits in a pool takes them when it is
-- used, or here)
function Tint.paint()
	local T = W.Theme
	for name, from in pairs({ gold = "primary.fill", warm = "primary.hover" }) do P.Shine(T.Look(from), Tint[name]) end
	P.Shine("amber", Tint.amber)
	P.Shine("accent", Tint.word)
	for i = 1, 3 do Tint.word[i] = Tint.word[i] + (1 - Tint.word[i]) * 0.34 end
	for _, list in ipairs({ byUnit, free.toprank }) do
		for _, h in pairs(list) do if h.Paint then h:Paint() end end
	end
	local g = Tint.gold
	local function sparkle(h) if h and h.sparkle then h.sparkle:SetVertexColor(g[1], g[2], g[3], 0.35) end end
	for _, h in pairs(ballerByUnit) do sparkle(h) end
	for _, h in ipairs(ballerFree) do sparkle(h) end
	sparkle(ballerSelf)
	for _, h in pairs(GL.byUnit) do GL.tints(h, h.tier or 1) end
	if GL.self and GL.self.tier then GL.tints(GL.self, GL.self.tier) end
	local book = cast.holder and cast.holder.book
	if book then
		book.texSet = false
		if book.Refresh then book:Refresh() end
	end
	if beamP.run then
		local c = beamP.run.gold and g or Tint.violet
		beamP.holder.art:SetVertexColor(c[1], c[2], c[3], 1)
	end
	emblem("Paint")
end
W.OnLogin(function()
	W.Theme.OnTheme(Tint, Tint.paint)
	W.Safe("plates colours", Tint.paint)
	hookTooltip()
	W.Every(2, function() P.Sweep() P.BallerSweep() P.GlowSweep() P.XmasSweep() end)
	P.EnsureSelf()
end)

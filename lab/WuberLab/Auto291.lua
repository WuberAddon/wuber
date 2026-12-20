-- Wuber Lab (developer only, never ship): Auto291.lua, the 2.9.1 WUBER HOUR, Glass, GLOW UP, and What's new
-- checks inside the Lab's Auto check. One click runs every row hands-off on one account, writing one pass/fail
-- line to WuberLabDB.look291[character] and the Auto check results, plus one screenshot per row.
--
-- Safety contract:
--   * Each row that needs a specific realm time wraps global GetGameTime for the row and restores it after.
--   * Never calls SendChatMessage or sends any public chat or addon message (the photo tour's quiet stubs stay on).
--   * Never touches secure buttons or summons; only clicks Wuber's own insecure local buttons (X.press).
--   * Every piece of player state (W.Char().glow, WUBER HOUR opt-in flags, theme, Glass, Reduce motion, FX,
--     selling stubs, advert timers, GetGameTime / GetServerTime) is restored right after each row's screenshot
--     and via L.AutoLayoutKit.undo if the run stops early.
--   * Hooks to parallel 2.9.1 modules (e.g. standalone WUBER HOUR pop-up) are nil-safe and skip cleanly if absent.
--
-- New file: restart the game once.

local _, L = ...

local str, num, plain = L.str, L.num, L.plain
local K, P, X = L.PhotoKit, L.PhotoShotKit, L.AutoKit
local KIT = L.AutoLayoutKit

local function W_() return L.W() end
local function mod(W, key) return type(W) == "table" and type(W[key]) == "table" and W[key] or nil end
local function has(t, k) return type(t) == "table" and type(t[k]) == "function" end
local function wmod(W, name)
	if not (type(W) == "table" and type(W.Mod) == "function") then return nil end
	if type(W.modules) == "table" and not W.modules[name] then return nil end
	local ok, m = pcall(W.Mod, name)
	return ok and type(m) == "table" and m or nil
end

---------------------------------------------------------------------------
-- Blocked actions and taintLog
---------------------------------------------------------------------------

local blocked, blockedWho = 0, nil
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	L.On(event, function(addon, call)
		blocked = blocked + 1
		blockedWho = tostring(plain(addon)) .. ": " .. tostring(plain(call))
	end)
end

local function taintLog()
	local cvar = rawget(_G, "C_CVar")
	local get = type(cvar) == "table" and cvar.GetCVar or rawget(_G, "GetCVar")
	return str(L.call(get, "taintLog")) or "?"
end

---------------------------------------------------------------------------
-- Verdicts: WuberLabDB.look291[character], AutoCheck verify rows, Lab log
---------------------------------------------------------------------------

local function record(name, status, value)
	local db = L.db
	if type(db) ~= "table" or not L.me then return end
	if type(db.look291) ~= "table" then db.look291 = {} end
	local mine = db.look291[L.me]
	if type(mine) ~= "table" then
		mine = {}
		db.look291[L.me] = mine
	end
	local W = W_()
	mine[name] = {
		status = status,
		value = tostring(value or ""):sub(1, 400),
		at = L.Epoch and L.Epoch() or 0,
		wuber = W and str(W.VERSION),
		taintLog = taintLog(),
		blocked = blocked,
	}
end

local function verdict(out, name, status, value)
	record(name, status, value)
	if L.Log then
		L.Log("auto", ("2.9.1 %s %s: %s"):format(tostring(status):upper(), tostring(name), tostring(value or ""):sub(1, 220)))
	end
	out[#out + 1] = { name = name, status = status == "fail" and "look" or status, detail = value }
	return out
end

---------------------------------------------------------------------------
-- State snapshot / restore helpers (always restored after shot or on PhotoReset)
---------------------------------------------------------------------------

local undos = {}
local function restore()
	for i = #undos, 1, -1 do pcall(undos[i]) end
	undos = {}
end
local function undo(f) undos[#undos + 1] = f end

local function patch(t, k, v)
	if type(t) ~= "table" then return end
	local old = rawget(t, k)
	rawset(t, k, v)
	undo(function() rawset(t, k, old) end)
end

-- Stub a field on W / DR / W.UI / W.FX through PhotoShots' shotStub (so tour.saved always keeps
-- the true pre-tour original and never leaks a temporary test stub into unstubAll).
local function tempStub(tbl, k, v)
	if type(tbl) ~= "table" then return end
	if P and type(P.shotStub) == "function" and K and type(K.tour) == "function" and K.tour() then
		P.shotStub(tbl, k, v)
	else
		patch(tbl, k, v)
	end
end

local function deep(v, seen)
	if type(v) ~= "table" then return v end
	seen = seen or {}
	if seen[v] then return seen[v] end
	local out = {}
	seen[v] = out
	for k, x in pairs(v) do out[k] = deep(x, seen) end
	return out
end

local function keep(tbl, key)
	if type(tbl) ~= "table" then return end
	local old = deep(tbl[key])
	undo(function() tbl[key] = old end)
end

-- Wrap global GetGameTime for a row and restore it automatically on restore().
local function wrapClock(h, m)
	local origGT = rawget(_G, "GetGameTime")
	local curH, curM = h, m
	rawset(_G, "GetGameTime", function() return curH, curM end)
	undo(function() rawset(_G, "GetGameTime", origGT) end)
	return function(nh, nm) curH, curM = nh, nm end
end

-- Wrap global GetServerTime with a fixed day offset so tests that fire once-per-day nudges
-- never suppress the player's real nudge later today and stay repeatable within one session.
local nudgeSalt = 0
local function wrapServerShift(days)
	local origST = rawget(_G, "GetServerTime")
	local base = type(origST) == "function" and num(L.call(origST)) or 1797783600
	local shifted = base + (days or 0) * 86400
	rawset(_G, "GetServerTime", function() return shifted end)
	undo(function() rawset(_G, "GetServerTime", origST) end)
	return shifted
end

---------------------------------------------------------------------------
-- Frame / label / text inspection helpers
---------------------------------------------------------------------------

local function callm(o, name, ...)
	if type(o) ~= "table" or type(o[name]) ~= "function" then return nil end
	local r = { pcall(o[name], o, ...) }
	if not r[1] then return nil end
	return unpack(r, 2)
end

local function isShown(f) return type(f) == "table" and callm(f, "IsShown") == true end
local function isVisible(f)
	if type(f) ~= "table" then return false end
	if has(f, "IsVisible") then return callm(f, "IsVisible") == true end
	return callm(f, "IsShown") == true
end
local function isPlaying(ag) return type(ag) == "table" and callm(ag, "IsPlaying") == true end
local function trim(s)
	if type(s) ~= "string" then return "" end
	local t = X and X.plain and X.plain(s) or s
	return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function textOf(obj)
	if type(obj) ~= "table" then return "" end
	if type(obj.label) == "table" and type(obj.label.GetText) == "function" then
		return trim(callm(obj.label, "GetText"))
	end
	if type(obj.text) == "table" and type(obj.text.GetText) == "function" then
		return trim(callm(obj.text, "GetText"))
	end
	if type(obj.GetText) == "function" then
		return trim(callm(obj, "GetText"))
	end
	return ""
end

local function describeObj(obj, parent)
	local name = str(callm(obj, "GetName"))
	if name then return name end
	if type(parent) == "table" then
		for k, v in pairs(parent) do
			if v == obj and type(k) == "string" then return k end
		end
	end
	local w, h = num(callm(obj, "GetWidth")) or 0, num(callm(obj, "GetHeight")) or 0
	return ("button(%.0fx%.0f)"):format(w, h)
end

-- Walk a frame tree and report any shown labeled button whose visible label is empty (catches blank button labels).
local function blankLabels(root, depth, out, parent)
	out = out or {}
	depth = depth or 0
	if type(root) ~= "table" or depth > 20 or not isShown(root) then return out end
	local otype = callm(root, "GetObjectType")
	if otype == "Button" then
		local lbl = type(root.label) == "table" and root.label
			or (type(root.text) == "table" and root.text)
			or callm(root, "GetFontString")
		if type(lbl) == "table" and isShown(lbl) then
			if trim(callm(lbl, "GetText")) == "" then
				out[#out + 1] = describeObj(root, parent)
			end
		elseif lbl == nil and has(root, "GetText") and callm(root, "GetText") ~= nil then
			if trim(callm(root, "GetText")) == "" then
				out[#out + 1] = describeObj(root, parent)
			end
		end
	end
	local kids = { callm(root, "GetChildren") }
	for _, c in ipairs(kids) do blankLabels(c, depth + 1, out, root) end
	return out
end

local function collectTexts(root, depth, out)
	out = out or {}
	depth = depth or 0
	if type(root) ~= "table" or depth > 20 or not isShown(root) then return out end
	local regs = { callm(root, "GetRegions") }
	for _, r in ipairs(regs) do
		if type(r) == "table" and callm(r, "GetObjectType") == "FontString" and isShown(r) then
			local t = trim(callm(r, "GetText"))
			if t ~= "" then out[#out + 1] = t end
		end
	end
	local kids = { callm(root, "GetChildren") }
	for _, c in ipairs(kids) do collectTexts(c, depth + 1, out) end
	return out
end

local function listHas(list, needle)
	if type(needle) ~= "string" or needle == "" then return false end
	local low = needle:lower()
	for _, t in ipairs(list or {}) do
		if tostring(t):lower():find(low, 1, true) then return true end
	end
	return false
end

local function uvSig(tex)
	if type(tex) ~= "table" or type(tex.GetTexCoord) ~= "function" then return nil end
	local r = { pcall(tex.GetTexCoord, tex) }
	if not r[1] then return nil end
	local parts = {}
	for i = 2, #r do
		local n = num(r[i])
		parts[#parts + 1] = n and ("%.4f"):format(n) or tostring(r[i])
	end
	return table.concat(parts, ",")
end

---------------------------------------------------------------------------
-- Nil-safe discovery of a standalone WUBER HOUR pop-up (parallel Part C/D/E)
---------------------------------------------------------------------------

local POPUP_MODS = { "UI.WuberHour", "UI.WuberHourPop", "UI.WuberHourPrompt", "UI.WuberHourPopup", "UI.Driver.WuberHour" }
local POPUP_GLOBALS = { "WuberHourCard", "WuberWuberHourCard", "WuberHourPopup", "WuberHourPrompt", "WuberHourPop" }

local function findPopupMod(W)
	-- Part C final API lives directly on W.Driver (ShowWuberHourPop / HideWuberHourPop / WuberHourPopCard).
	if type(W) == "table" and type(W.Driver) == "table"
		and (has(W.Driver, "ShowWuberHourPop") or has(W.Driver, "CheckWuberHourPop") or has(W.Driver, "WuberHourPopCard")) then
		return {
			Card = W.Driver.WuberHourPopCard,
			Shown = W.Driver.WuberHourPopShown,
			Check = W.Driver.CheckWuberHourPop,
			Show = function()
				if has(W.Driver, "CheckWuberHourPop") then
					local ok, r = pcall(W.Driver.CheckWuberHourPop)
					if ok and r == true then return true end
				end
				if has(W.Driver, "ShowWuberHourPop") then return W.Driver.ShowWuberHourPop(true) end
				return false
			end,
			Hide = W.Driver.HideWuberHourPop,
		}, "W.Driver.ShowWuberHourPop"
	end
	for _, name in ipairs(POPUP_MODS) do
		local m = wmod(W, name)
		if m then return m, name end
	end
	if type(W) == "table" and type(W.UI) == "table" then
		for _, k in ipairs({ "WuberHour", "WuberHourPop", "WuberHourPrompt", "WuberHourPopup" }) do
			if type(W.UI[k]) == "table" then return W.UI[k], "W.UI." .. k end
		end
	end
	if type(W) == "table" and type(W.Driver) == "table" then
		for _, k in ipairs({ "WuberHour", "WuberHourPop", "WuberHourPrompt", "WuberHourPopup" }) do
			if type(W.Driver[k]) == "table" then return W.Driver[k], "W.Driver." .. k end
		end
	end
	return nil, nil
end

local function popupFrame(W, pm)
	if type(pm) == "table" then
		for _, fnName in ipairs({ "Card", "Frame", "GetFrame", "Popup" }) do
			if has(pm, fnName) then
				local ok, f = pcall(pm[fnName])
				if ok and type(f) == "table" then return f end
			end
		end
		for _, k in ipairs({ "card", "frame", "popup" }) do
			if type(pm[k]) == "table" then return pm[k] end
		end
	end
	for _, gname in ipairs(POPUP_GLOBALS) do
		local f = rawget(_G, gname)
		if type(f) == "table" then return f end
	end
	return nil
end

local function hidePopup(W, pm)
	if type(pm) == "table" then
		for _, fnName in ipairs({ "Hide", "Close", "Dismiss" }) do
			if has(pm, fnName) then pcall(pm[fnName]) end
		end
	end
	local f = popupFrame(W, pm)
	if isShown(f) then pcall(f.Hide, f) end
end

local function triggerPopup(W, pm)
	if type(pm) ~= "table" then return false end
	for _, fnName in ipairs({ "Show", "ShowNow", "MaybeShow", "Check", "Open" }) do
		if has(pm, fnName) then
			local ok, res = pcall(pm[fnName])
			local f = popupFrame(W, pm)
			if ok and (res == true or isShown(f)) then return true end
		end
	end
	return isShown(popupFrame(W, pm))
end

---------------------------------------------------------------------------
-- Screen registration helper (inserted right before pay_part, like Auto270.lua)
---------------------------------------------------------------------------

local SCREENS = L.AUTO_SCREENS
local function insert(s)
	for i, other in ipairs(SCREENS) do
		if other.id == "pay_part" then
			table.insert(SCREENS, i, s)
			return
		end
	end
	SCREENS[#SCREENS + 1] = s
end

local function check(def)
	local st
	insert({
		id = def.id,
		title = def.title,
		side = def.side or "rider",
		auto = true,
		alwaysShot = def.shot ~= false,
		wait = def.wait,
		maxWait = def.maxWait or 6,
		run = function(W)
			W = W or W_()
			restore()
			st = { blocked = blocked }
			if KIT and KIT.undo then KIT.undo(restore) end
			local ok, r = pcall(def.run, W, st)
			if not ok then st.broke = tostring(plain(r)) return true end
			if r ~= true then st.skip = tostring(r) end
			return true
		end,
		ready = function(W)
			W = W or W_()
			if not st or st.skip or st.broke or not def.step then return true end
			local ok, r = pcall(def.step, W, st)
			if not ok then st.broke = tostring(plain(r)) return true end
			return r == true
		end,
		verify = function(W)
			W = W or W_()
			local out = {}
			if not st then return "skip", "the check never ran" end
			if st.skip then
				verdict(out, def.id, "skip", st.skip)
			elseif st.broke then
				verdict(out, def.id, "fail", "the check broke: " .. st.broke)
			else
				local ok, err = pcall(def.judge, W, st, out)
				if not ok then verdict(out, def.id, "fail", "the check broke: " .. tostring(plain(err))) end
			end
			if blocked > st.blocked then
				verdict(out, def.id .. "_taint", "fail",
					("blocked action during this check: %s (taintLog %s)"):format(tostring(blockedWho), taintLog()))
			end
			-- Keep the row's visual state up for Screenshot() (taken 0.35 s after verify);
			-- afterShot and KIT.undo(restore) put everything back right after the shot.
			return out
		end,
		afterShot = function()
			restore()
		end,
	})
end

---------------------------------------------------------------------------
-- Shared driver / WUBER HOUR setup helpers
---------------------------------------------------------------------------

local function hasWH(W)
	local DR = mod(W, "Drive")
	if not (has(W, "WuberHourWindow") and DR and has(DR, "WuberHourActive") and has(DR, "EffectivePrice")) then
		return nil, "WUBER HOUR is not in this Wuber"
	end
	if not (has(W, "Char") and type(W.Char()) == "table") then
		return nil, "Wuber character data is not loaded"
	end
	return DR
end

local function saveWHChar(W)
	local ch = W.Char()
	for _, k in ipairs({ "price", "dest", "wizard", "frontDoor", "wuberHourAuto", "wuberHourJoinDay", "wuberHourSkipDay", "wuberHourAdvertDay" }) do
		keep(ch, k)
	end
	keep(W.db, "coach")
	keep(W.db, "reduceMotion")
	keep(W.db, "holdTip")
	return ch
end

local function stubSelling(W, DR, open)
	tempStub(DR, "on", true)
	tempStub(DR, "Role", function() return "driver" end)
	tempStub(DR, "Mode", function() return "sell" end)
	tempStub(DR, "IsCaptain", function() return true end)
	tempStub(DR, "IsLeader", function() return true end)
	tempStub(DR, "IsPaused", function() return false end)
	tempStub(DR, "Selling", function() return open == true end)
	tempStub(DR, "IsOpen", function() return open == true end)
	tempStub(DR, "Lock", function() return nil end)
	tempStub(DR, "CrewStops", function() return false end)
	tempStub(DR, "Shards", function() return 12 end)
end

local function openDriverConsole(W, opts, sellOpen)
	local r = P.openConsole(W, opts or { open = true, queue = {} })
	if r ~= true then return nil, tostring(r) end
	if sellOpen ~= nil then stubSelling(W, W.Drive, sellOpen) end
	local D = mod(W, "Driver")
	if has(D, "RefreshNow") then D.RefreshNow() elseif has(D, "Refresh") then D.Refresh(true) end
	local v = D and type(D.ui) == "table" and D.ui.console or nil
	if not v then return nil, "driver console frame is missing" end
	return v, D
end

local function quietFakeRider(W)
	if has(W, "AskFlight") then tempStub(W, "AskFlight", function() return false end) end
end

local function fakeWHDrivers(W)
	local t0 = has(W, "Now") and W.Now() or L.Now()
	local list = {
		{
			key = "zara dusk", name = "Zara Dusk", short = "Zara Dusk", service = "Zara Dusk",
			dest = "Undercity", mapID = 1458, x = 0.5, y = 0.5, price = 6700,
			state = "open", team = 3, seats = 4, queue = 0, ver = str(W.VERSION) or "2.9.1",
			wuberHour = true, at = t0, seen = t0,
		},
		{
			key = "bob stone", name = "Bob Stone", short = "Bob Stone", service = "Bob Stone",
			dest = "Orgrimmar", mapID = 1454, x = 0.5, y = 0.5, price = 5000,
			state = "open", team = 3, seats = 4, queue = 0, ver = str(W.VERSION) or "2.9.1",
			wuberHour = nil, at = t0, seen = t0,
		},
		{
			key = "mia runner", name = "Mia Runner", short = "Mia Runner", service = "Mia Runner",
			dest = "Undercity", mapID = 1458, x = 0.5, y = 0.5, price = 5000,
			state = "open", team = 3, seats = 4, queue = 0, ver = str(W.VERSION) or "2.9.1",
			wuberHour = nil, at = t0, seen = t0,
		},
	}
	local byKey = {}
	for _, d in ipairs(list) do byKey[d.key] = d end
	return byKey
end

---------------------------------------------------------------------------
-- Row 1a: 16:16 standalone WUBER HOUR pop-up (nil-safe hook for Part C/D/E)
---------------------------------------------------------------------------

check({
	id = "a291_wh_popup",
	side = "rider",
	title = "2.9.1 Row 1a: 16:16 standalone WUBER HOUR pop-up (Join today / Not today / Every day, non-empty labels, never both)",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		local pm, modName = findPopupMod(W)
		if not pm then return "standalone WUBER HOUR pop-up module is not in this Wuber yet" end
		st.DR, st.pm, st.modName = DR, pm, modName
		wrapClock(16, 16)
		local ch = saveWHChar(W)
		ch.wuberHourAuto = false
		ch.wuberHourJoinDay = 0
		ch.wuberHourSkipDay = 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		undo(function() hidePopup(W, pm) end)
		quietFakeRider(W)
		P.homeBase(W, fakeWHDrivers(W))
		P.rider(W, "home")
		st.opened = triggerPopup(W, pm)
		return true
	end,
	judge = function(W, st, out)
		local f = popupFrame(W, st.pm)
		local shown = isShown(f)
		local texts = shown and collectTexts(f) or {}
		local blanks = shown and blankLabels(f) or {}
		local wantJoin = P.say(W, "Join today")
		local wantSkip = P.say(W, "Not today")
		local wantAuto = P.say(W, "Every day")
		local hasJoin = listHas(texts, wantJoin) or listHas(texts, "Join today")
		local hasSkip = listHas(texts, wantSkip) or listHas(texts, "Not today")
		local hasAuto = listHas(texts, wantAuto) or listHas(texts, "Every day")
		local D = mod(W, "Driver")
		local card = D and type(D.ui) == "table" and D.ui.console and D.ui.console.wuberHourCard
		local both = isVisible(f) and isVisible(card)
		local okAll = shown and hasJoin and hasSkip and hasAuto and #blanks == 0 and not both
		verdict(out, "wh_popup", okAll and "pass" or "fail",
			("mod=%s shown=%s join=%s skip=%s everyDay=%s blanks=%d both=%s"):format(
				tostring(st.modName), tostring(shown), tostring(hasJoin), tostring(hasSkip),
				tostring(hasAuto), #blanks, tostring(both)))
	end,
})

---------------------------------------------------------------------------
-- Row 1b: 16:16 in-console WUBER HOUR card when driving (never both with pop-up)
---------------------------------------------------------------------------

check({
	id = "a291_wh_console_card",
	side = "driver",
	title = "2.9.1 Row 1b: 16:16 Drive console WUBER HOUR card (Join today / Not today, non-empty labels, never both with pop-up)",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		wrapClock(16, 16)
		local ch = saveWHChar(W)
		ch.price = 10000
		ch.wuberHourAuto = false
		ch.wuberHourJoinDay = 0
		ch.wuberHourSkipDay = 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		local pm = findPopupMod(W)
		if pm then undo(function() hidePopup(W, pm) end) end
		local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
		if not v then return D end
		st.DR, st.D, st.v, st.pm = DR, D, v, pm
		return true
	end,
	judge = function(W, st, out)
		local card = st.v.wuberHourCard
		local shown = isShown(card)
		local pop = st.pm and popupFrame(W, st.pm) or nil
		local popShown = isVisible(pop)
		local headTxt = shown and textOf(card.text) or ""
		local joinTxt = shown and textOf(card.joinBtn) or ""
		local skipTxt = shown and textOf(card.skipBtn) or ""
		local blanks = shown and blankLabels(card) or {}
		local okCard = shown and headTxt ~= "" and joinTxt ~= "" and skipTxt ~= "" and #blanks == 0
		verdict(out, "wh_console_card", okCard and "pass" or "fail",
			("shown=%s text=%q join=%q skip=%q blanks=%d"):format(
				tostring(shown), headTxt, joinTxt, skipTxt, #blanks))
		local neverBoth = not (isVisible(card) and popShown)
		verdict(out, "wh_never_both", neverBoth and "pass" or "fail",
			("consoleCard=%s popup=%s"):format(tostring(shown), tostring(popShown)))
	end,
})

---------------------------------------------------------------------------
-- Row 2: Join today -> state saved for today; card gone
---------------------------------------------------------------------------

check({
	id = "a291_wh_join_today",
	side = "driver",
	title = "2.9.1 Row 2: Join today saves state for today and hides the card",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		wrapClock(16, 16)
		local ch = saveWHChar(W)
		ch.price = 10000
		ch.wuberHourAuto = false
		ch.wuberHourJoinDay = 0
		ch.wuberHourSkipDay = 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
		if not v then return D end
		st.DR, st.D, st.v = DR, D, v
		return true
	end,
	judge = function(W, st, out)
		local card = st.v.wuberHourCard
		local shownBefore = isShown(card)
		local pressed, pressWhy = false, "card not shown"
		if shownBefore and card.joinBtn then
			pressed, pressWhy = X.press(card.joinBtn)
		end
		if has(st.D, "RefreshNow") then st.D.RefreshNow() elseif has(st.D, "Refresh") then st.D.Refresh(true) end
		local day = has(W, "RealmDay") and W.RealmDay() or nil
		local ch = W.Char()
		local savedToday = day ~= nil and ch.wuberHourJoinDay == day and st.DR.WuberHourOptedIn() == true
		local goneAfter = not isShown(card)
		local okJoin = shownBefore and pressed and savedToday and goneAfter
		verdict(out, "wh_join_today", okJoin and "pass" or "fail",
			("before=%s pressed=%s(%s) joinDay=%s/%s optedIn=%s goneAfter=%s"):format(
				tostring(shownBefore), tostring(pressed), tostring(pressWhy or "ok"),
				tostring(ch.wuberHourJoinDay), tostring(day), tostring(st.DR.WuberHourOptedIn()), tostring(goneAfter)))
	end,
})

---------------------------------------------------------------------------
-- Row 3: 16:21 Open -> 67s + WUBER HOUR tag without reopening window;
-- Advertise flashes gold (still under Reduce motion); toast shows; shot
---------------------------------------------------------------------------

check({
	id = "a291_wh_active",
	side = "driver",
	title = "2.9.1 Row 3: 16:21 Open shows 67s + WUBER HOUR without reopening, Advertise gold flash + Reduce motion, toast",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		nudgeSalt = nudgeSalt + 1
		wrapServerShift(30 + nudgeSalt)
		st.setClock = wrapClock(16, 19)
		local ch = saveWHChar(W)
		ch.price = 10000
		ch.dest = "Undercity"
		ch.wuberHourAuto = false
		ch.wuberHourSkipDay = 0
		ch.wuberHourAdvertDay = 0
		ch.wuberHourJoinDay = has(W, "RealmDay") and W.RealmDay() or 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		W.db.reduceMotion = false
		if has(W, "Sound") then tempStub(W, "Sound", function() end) end
		local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
		if not v then return D end
		st.fareBefore = v.fare and v.fare.text and trim(callm(v.fare.text, "GetText")) or ""
		st.winWasShown = has(W.UI, "IsShown") and W.UI.IsShown() == true
		st.DR, st.D, st.v = DR, D, v

		-- Capture toast via real DR.Alert -> DRIVE_ALERT -> W.UI.Toast (keeping toast visible for shot, dismissed on undo)
		local realAlert = KIT and KIT.realOf and KIT.realOf(DR, "Alert") or K.real(DR, "Alert")
		local realToast = KIT and KIT.realOf and KIT.realOf(W.UI, "Toast") or K.real(W.UI, "Toast")
		st.toasts = {}
		local madeToasts = {}
		if type(realAlert) == "function" then
			tempStub(DR, "Alert", function(...) return realAlert(...) end)
		end
		tempStub(W.UI, "Toast", function(text, kind, onClick, direct, button, still)
			st.toasts[#st.toasts + 1] = tostring(text or "")
			if type(realToast) == "function" then
				local okT, tf = pcall(realToast, text, kind, onClick, direct, button, still)
				if okT and type(tf) == "table" then madeToasts[#madeToasts + 1] = tf end
				return okT and tf or nil
			end
			return nil
		end)
		undo(function()
			for _, tf in ipairs(madeToasts) do
				tf.onClick = function() end
				if not X.press(tf) then pcall(tf.Hide, tf) end
			end
		end)

		-- Advance clock from 16:19 -> 16:21 WITHOUT closing or reopening the window
		st.setClock(16, 21)
		if has(DR, "CheckWuberHourNudge") then
			st.nudgeFired = DR.CheckWuberHourNudge() == true
		end
		if has(D, "RefreshNow") then D.RefreshNow() elseif has(D, "Refresh") then D.Refresh(true) end
		return true
	end,
	judge = function(W, st, out)
		local v, D = st.v, st.D
		local winStillOpen = st.winWasShown and has(W.UI, "IsShown") and W.UI.IsShown() == true
		local fareNow = v.fare and v.fare.text and trim(callm(v.fare.text, "GetText")) or ""
		local money67 = has(W, "Money") and W.Money(W.WUBER_HOUR_PRICE or 6700) or "67s"
		local whTag = P.say(W, "WUBER HOUR")
		local has67 = fareNow:find(money67, 1, true) ~= nil or fareNow:find("67s", 1, true) ~= nil
		local hasTag = fareNow:find(whTag, 1, true) ~= nil or fareNow:find("WUBER HOUR", 1, true) ~= nil
		local baseKept = W.Char().price == 10000
		local okStatus = winStillOpen and has67 and hasTag and baseKept
		verdict(out, "wh_active_status", okStatus and "pass" or "fail",
			("before=%q now=%q winOpen=%s basePrice=%s"):format(st.fareBefore, fareNow, tostring(winStillOpen), tostring(W.Char().price)))

		local adv = v.advert
		local flashOn = adv and isShown(adv.whFlash) and adv.whFlashAg and callm(adv.whFlashAg, "IsPlaying") == true
		-- Toggle Reduce motion ON -> still gold highlight, animation stopped
		W.db.reduceMotion = true
		if has(D, "RefreshNow") then D.RefreshNow() elseif has(D, "Refresh") then D.Refresh(true) end
		local rmStill = adv and isShown(adv.whFlash) and (num(callm(adv.whFlash, "GetAlpha")) or 0) > 0
			and not (adv.whFlashAg and callm(adv.whFlashAg, "IsPlaying") == true)
		-- Back to Reduce motion OFF so screenshot shows the live flashing state
		W.db.reduceMotion = false
		if has(D, "RefreshNow") then D.RefreshNow() elseif has(D, "Refresh") then D.Refresh(true) end
		verdict(out, "wh_active_advert_flash", (flashOn and rmStill) and "pass" or "fail",
			("flashPlaying=%s reduceMotionStill=%s"):format(tostring(flashOn), tostring(rmStill)))

		local toastHit = false
		for _, t in ipairs(st.toasts or {}) do
			if t:find("WUBER HOUR", 1, true) or t:find(whTag, 1, true) then toastHit = true break end
		end
		verdict(out, "wh_active_toast", (st.nudgeFired and toastHit) and "pass" or "fail",
			("nudge=%s toasts=%d first=%q"):format(tostring(st.nudgeFired), #(st.toasts or {}), tostring((st.toasts or {})[1] or "")))
	end,
})

---------------------------------------------------------------------------
-- Row 4: ADVERT composer (exact English line even on non-English locale)
-- and W.ADVERT_GAP cooldown check via W.AdvertWait; never SendChatMessage
---------------------------------------------------------------------------

check({
	id = "a291_wh_advert",
	side = "driver",
	title = "2.9.1 Row 4: WUBER HOUR advert composer (exact English line) and W.ADVERT_GAP hold (no chat sent)",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		if not (has(DR, "AdvertText") and has(W, "AdvertWait") and has(W, "AdvertPosted")) then
			return "advert composer or W.AdvertWait is missing"
		end
		wrapClock(16, 21)
		local ch = saveWHChar(W)
		ch.price = 10000
		ch.dest = "Undercity"
		ch.wuberHourAuto = false
		ch.wuberHourSkipDay = 0
		ch.wuberHourAdvertDay = 0
		ch.wuberHourJoinDay = has(W, "RealmDay") and W.RealmDay() or 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		keep(W.db, "advertAt")
		if type(W.net) == "table" then
			keep(W.net, "advertNow")
			keep(W.net, "advertsPosted")
		end
		keep(DR, "adPosted")
		if type(DR.db) == "table" then
			keep(DR.db, "templates")
			if type(DR.db.templates) ~= "table" then DR.db.templates = {} end
			-- Prove WUBER HOUR overrides even a custom driver advert template.
			DR.db.templates.advert = "Custom non-WH advert"
		end
		W.db.advertAt = nil
		if type(W.net) == "table" then W.net.advertNow = nil end
		local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
		if not v then return D end
		st.DR, st.D, st.v, st.place = DR, D, v, "Undercity"
		return true
	end,
	judge = function(W, st, out)
		local DR = st.DR
		local dueBefore = has(DR, "WuberHourAdvertDue") and DR.WuberHourAdvertDue() == true or nil
		local line = DR.AdvertText()
		local want = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to " .. st.place .. " 67s"
		if L.Log then L.Log("auto", "2.9.1 ADVERT line: " .. tostring(line)) end
		local ownOk = not has(W, "AdvertOwnText") or W.AdvertOwnText(line) ~= nil
		local exactOk = line == want and ownOk and dueBefore ~= false
		verdict(out, "wh_advert_text", exactOk and "pass" or "fail",
			("got=%q want=%q ownOk=%s dueBefore=%s"):format(tostring(line), want, tostring(ownOk), tostring(dueBefore)))

		local waitBefore = W.AdvertWait()
		-- Simulate posting locally (never calls SendChatMessage; updates advertAt/advertNow only)
		W.AdvertPosted({ channel = "Trade - City", text = line })
		local waitAfter = W.AdvertWait()
		local gap = tonumber(W.ADVERT_GAP) or 900
		local planAfter, planWhy = has(W, "AdvertPlan") and W.AdvertPlan(st.place, 6700, { text = line }) or nil, "wait"
		if has(st.D, "RefreshNow") then st.D.RefreshNow() elseif has(st.D, "Refresh") then st.D.Refresh(true) end
		local gapOk = waitBefore == 0 and waitAfter > 0 and waitAfter <= gap and waitAfter >= gap - 10
			and planAfter == nil and planWhy == "wait"
		verdict(out, "wh_advert_gap", gapOk and "pass" or "fail",
			("before=%ds after=%ds gap=%ds planWhy=%s"):format(waitBefore, waitAfter, gap, tostring(planWhy)))
	end,
})

---------------------------------------------------------------------------
-- Row 5: Driver beacon & CFG carry WUBER HOUR state and 67s, resent once at change
---------------------------------------------------------------------------

check({
	id = "a291_wh_beacon_cfg",
	side = "driver",
	title = "2.9.1 Row 5: Beacon (D field 33 + 67s) and CFG (field 17, base price intact) resent once at change",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		if not (has(DR, "NetBeacon") and has(DR, "NetCheck") and has(DR, "NetAttach")) then
			return "Drive.Net beacon builder is missing"
		end
		st.setClock = wrapClock(16, 19)
		local ch = saveWHChar(W)
		ch.price = 10000
		ch.dest = "Undercity"
		ch.wuberHourAuto = false
		ch.wuberHourSkipDay = 0
		ch.wuberHourAdvertDay = 0
		ch.wuberHourJoinDay = has(W, "RealmDay") and W.RealmDay() or 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
		if not v then return D end
		st.DR, st.D, st.v = DR, D, v
		return true
	end,
	judge = function(W, st, out)
		local DR = st.DR
		local beaconsSent = 0
		local cfgCaptured = {}
		local wasEngine = W.engine
		local realOn = K.real(DR, "on")
		local realSelling = K.real(DR, "Selling")
		local realActive = K.real(DR, "Active")
		local realProvider = K.real(W, "provider")
		tempStub(DR, "Active", function() return true end)
		tempStub(W, "provider", nil)
		tempStub(W, "SendBeacon", function() beaconsSent = beaconsSent + 1 return true end)
		tempStub(DR, "Send", function(kind, ...)
			if kind == "CFG" then cfgCaptured[#cfgCaptured + 1] = { ... } end
			return true
		end)
		local realSendConfig = KIT and KIT.realOf and KIT.realOf(DR, "SendConfig") or K.real(DR, "SendConfig")
		-- Ensure NET.attached and W.engine are restored cleanly in undo() while W.SendBeacon is still quiet
		undo(function()
			tempStub(DR, "on", realOn)
			tempStub(DR, "Selling", realSelling)
			tempStub(DR, "Active", realActive)
			tempStub(W, "provider", realProvider)
			if has(DR, "NetAttach") then pcall(DR.NetAttach) end
			if has(W, "SetEngine") and W.engine ~= wasEngine then pcall(W.SetEngine, wasEngine) end
		end)

		-- Attach at 16:19 (baseline)
		DR.NetAttach()
		local bOff = DR.NetBeacon()
		beaconsSent = 0
		DR.NetCheck()
		local sentSteadyOff = beaconsSent
		if type(realSendConfig) == "function" then realSendConfig() end
		local cfgOff = cfgCaptured[#cfgCaptured]

		-- Transition 16:19 -> 16:21: beacon carries 67s + wuberHour=true, field 33="1", resent ONCE
		st.setClock(16, 21)
		local bOn = DR.NetBeacon()
		DR.NetCheck()
		local sentOn1 = beaconsSent
		DR.NetCheck()
		local sentOn2 = beaconsSent

		local BeaconsMod = wmod(W, "Net.Beacons")
		local wirePrice, wire33
		if BeaconsMod and has(BeaconsMod, "beaconArgs") and type(bOn) == "table" then
			local args = { BeaconsMod.beaconArgs(bOn) }
			wirePrice, wire33 = args[5], args[33]
		end

		if type(realSendConfig) == "function" then realSendConfig() end
		local cfgOn = cfgCaptured[#cfgCaptured]

		-- Transition 16:21 -> 18:00: beacon clears wuberHour, restores 10000, resent ONCE
		st.setClock(18, 0)
		local bEnd = DR.NetBeacon()
		DR.NetCheck()
		local sentEnd1 = beaconsSent
		DR.NetCheck()
		local sentEnd2 = beaconsSent
		if type(realSendConfig) == "function" then realSendConfig() end
		local cfgEnd = cfgCaptured[#cfgCaptured]

		-- Leave 16:21 active for the screenshot
		st.setClock(16, 21)
		if has(st.D, "RefreshNow") then st.D.RefreshNow() elseif has(st.D, "Refresh") then st.D.Refresh(true) end

		local beaconOk = type(bOff) == "table" and bOff.price == 10000 and bOff.wuberHour == nil
			and type(bOn) == "table" and bOn.price == 6700 and bOn.wuberHour == true
			and (not BeaconsMod or (wirePrice == 6700 and wire33 == "1"))
			and type(bEnd) == "table" and bEnd.price == 10000 and bEnd.wuberHour == nil
			and sentSteadyOff == 0 and sentOn1 == 1 and sentOn2 == 1 and sentEnd1 == 2 and sentEnd2 == 2
		verdict(out, "wh_beacon", beaconOk and "pass" or "fail",
			("off=%s/%s on=%s/%s(wire=%s,%s) end=%s/%s sends=%d,%d,%d,%d,%d"):format(
				tostring(bOff and bOff.price), tostring(bOff and bOff.wuberHour),
				tostring(bOn and bOn.price), tostring(bOn and bOn.wuberHour),
				tostring(wirePrice), tostring(wire33),
				tostring(bEnd and bEnd.price), tostring(bEnd and bEnd.wuberHour),
				sentSteadyOff, sentOn1, sentOn2, sentEnd1, sentEnd2))

		local cfgOk = type(cfgOff) == "table" and cfgOff[2] == 10000 and (cfgOff[17] == nil or cfgOff[17] == "")
			and type(cfgOn) == "table" and cfgOn[2] == 10000 and cfgOn[17] == "1"
			and type(cfgEnd) == "table" and cfgEnd[2] == 10000 and (cfgEnd[17] == nil or cfgEnd[17] == "")
		verdict(out, "wh_cfg", cfgOk and "pass" or "fail",
			("off=(p=%s,f17=%s) on=(p=%s,f17=%s) end=(p=%s,f17=%s)"):format(
				tostring(cfgOff and cfgOff[2]), tostring(cfgOff and cfgOff[17]),
				tostring(cfgOn and cfgOn[2]), tostring(cfgOn and cfgOn[17]),
				tostring(cfgEnd and cfgEnd[2]), tostring(cfgEnd and cfgEnd[17])))
	end,
})

---------------------------------------------------------------------------
-- Row 6a: Rider list — fake WUBER HOUR driver at top with WUBER HOUR chip
---------------------------------------------------------------------------

check({
	id = "a291_wh_rider_list",
	side = "rider",
	title = "2.9.1 Row 6a: Rider list puts fake WUBER HOUR driver at top with WUBER HOUR chip",
	run = function(W, st)
		local _, why = hasWH(W)
		if why then return why end
		wrapClock(16, 21)
		quietFakeRider(W)
		P.homeBase(W, fakeWHDrivers(W))
		local r = P.rider(W, "home")
		if r ~= true then return r end
		if type(W.UI.state) == "table" then W.UI.state.homeList = true end
		P.refresh(W)
		return true
	end,
	judge = function(W, st, out)
		local list = has(W.UI, "Drivers") and W.UI.Drivers() or {}
		local top = list[1]
		local topOk = type(top) == "table" and top.name == "Zara Dusk" and top.wuberHour == true and top.price == 6700
		local ui = type(W.UI.state) == "table" and W.UI.state or nil
		local home = ui and type(ui.screens) == "table" and ui.screens.home or nil
		local cards = ui and type(ui.cards) == "table" and ui.cards or {}
		local row = cards["zara dusk"]
		local normRow = cards["bob stone"] or cards["mia runner"]
		local visualTopOk = true
		if isShown(row) and isShown(normRow) then
			local whTop, normTop = num(callm(row, "GetTop")), num(callm(normRow, "GetTop"))
			if whTop and normTop and whTop < normTop - 0.5 then visualTopOk = false end
		end
		local chipShown = isShown(row) and isShown(row.whChip)
		local chipText = chipShown and textOf(row.whChip) or ""
		local blanks = home and blankLabels(home) or {}
		local okList = topOk and visualTopOk and chipShown and chipText ~= "" and #blanks == 0
		verdict(out, "wh_rider_list", okList and "pass" or "fail",
			("top=%s(wh=%s,price=%s,visualTop=%s) chip=%s(%q) blanks=%d"):format(
				tostring(top and top.name), tostring(top and top.wuberHour), tostring(top and top.price),
				tostring(visualTopOk), tostring(chipShown), chipText, #blanks))
	end,
})

---------------------------------------------------------------------------
-- Row 6b: Rider Confirm card for fake WUBER HOUR driver
---------------------------------------------------------------------------

check({
	id = "a291_wh_rider_confirm",
	side = "rider",
	title = "2.9.1 Row 6b: Rider Confirm card shows WUBER HOUR banner for fake WUBER HOUR driver",
	run = function(W, st)
		local _, why = hasWH(W)
		if why then return why end
		wrapClock(16, 21)
		quietFakeRider(W)
		P.homeBase(W, fakeWHDrivers(W))
		if type(W.UI.state) == "table" then W.UI.state.confirmKey = "zara dusk" end
		local r = P.rider(W, "confirm", "zara dusk")
		if r ~= true then return r end
		P.refresh(W)
		return true
	end,
	judge = function(W, st, out)
		local s = type(W.UI.state) == "table" and type(W.UI.state.screens) == "table" and W.UI.state.screens.confirm or nil
		local wb = s and s.whBanner
		local shown = isShown(wb)
		local badgeTxt = shown and textOf(wb.badge) or ""
		local bodyTxt = shown and textOf(wb.text) or ""
		local blanks = s and blankLabels(s) or {}
		local okConf = shown and badgeTxt ~= "" and bodyTxt ~= "" and #blanks == 0
		verdict(out, "wh_rider_confirm", okConf and "pass" or "fail",
			("banner=%s badge=%q text=%q blanks=%d"):format(tostring(shown), badgeTxt, bodyTxt, #blanks))
	end,
})

---------------------------------------------------------------------------
-- Row 6c: Rider BALLER button showing 5g struck through, 2g 50s, flashing
-- (and still under Reduce motion)
---------------------------------------------------------------------------

check({
	id = "a291_wh_rider_baller",
	side = "rider",
	title = "2.9.1 Row 6c: BALLER button shows 5g struck through -> 2g 50s, flashes gold, still under Reduce motion",
	run = function(W, st)
		local _, why = hasWH(W)
		if why then return why end
		wrapClock(16, 21)
		keep(W.db, "reduceMotion")
		W.db.reduceMotion = false
		quietFakeRider(W)
		P.homeBase(W, fakeWHDrivers(W))
		tempStub(W, "InGroup", function() return true end)
		local t0 = has(W, "Now") and W.Now() or L.Now()
		local ride = {
			id = "wh291r", driver = "Zara Dusk", addr = "Zara Dusk", driverKey = "zara dusk",
			service = "Zara Dusk", dest = "Undercity", price = 6700, state = "arrived",
			wuberHour = true, at = t0 - 20, acceptedAt = t0 - 15, arrivedAt = t0 - 2,
		}
		P.shotStub(W, "ride", ride)
		if has(W, "Fire") then pcall(W.Fire, "RIDE", ride) end
		local r = P.rider(W, "found")
		if r ~= true then return r end
		P.refresh(W)
		return true
	end,
	judge = function(W, st, out)
		local s = type(W.UI.state) == "table" and type(W.UI.state.screens) == "table" and W.UI.state.screens.found or nil
		local b = s and s.ballerBtn
		local shown = isShown(b)
		local whFlag = shown and b.wuberHour == true
		local oldTxt = shown and textOf(b.whOld) or ""
		local newTxt = shown and textOf(b.whNew) or ""
		local strikeOn = shown and isShown(b.whStrike)
		local flashOn = shown and isShown(b.whFlash) and isPlaying(b.whFlashAg)
		local wantOld = has(W, "Money") and W.Money(W.BALLER_TIP or 50000) or "5g"
		local wantNew = has(W, "Money") and W.Money(W.BALLER_HOUR_TIP or 25000) or "2g 50s"

		-- Toggle Reduce motion ON: animation stops (flash hidden or static non-animated highlight) while 5g -> 2g 50s stays shown
		W.db.reduceMotion = true
		P.refresh(W)
		local rmAnimOff = shown and not isPlaying(b.whFlashAg)
		local rmFlashStill = shown and (not isShown(b.whFlash) or (num(callm(b.whFlash, "GetAlpha")) or 0) > 0)
		local rmPricesKept = shown and isShown(b.whOld) and isShown(b.whStrike) and isShown(b.whNew)

		-- Restore Reduce motion OFF so screenshot captures the live flashing BALLER button
		W.db.reduceMotion = false
		P.refresh(W)

		local okBaller = shown and whFlag and oldTxt == wantOld and strikeOn and newTxt == wantNew
			and flashOn and rmAnimOff and rmFlashStill and rmPricesKept
		verdict(out, "wh_rider_baller", okBaller and "pass" or "fail",
			("shown=%s wh=%s old=%q strike=%s new=%q flash=%s rmStill=%s rmKept=%s"):format(
				tostring(shown), tostring(whFlag), oldTxt, tostring(strikeOn), newTxt, tostring(flashOn),
				tostring(rmAnimOff and rmFlashStill), tostring(rmPricesKept)))
	end,
})

---------------------------------------------------------------------------
-- Row 7: 18:00 -> everything WUBER HOUR is gone, price back, no flash; shot
---------------------------------------------------------------------------

check({
	id = "a291_wh_ended",
	side = "driver",
	title = "2.9.1 Row 7: 18:00 everything WUBER HOUR is gone, price back to base, no flash",
	run = function(W, st)
		local DR, why = hasWH(W)
		if not DR then return why end
		wrapClock(18, 0)
		local ch = saveWHChar(W)
		ch.price = 10000
		ch.dest = "Undercity"
		ch.wuberHourAuto = true
		ch.wuberHourSkipDay = 0
		ch.wuberHourAdvertDay = 0
		ch.wuberHourJoinDay = has(W, "RealmDay") and W.RealmDay() or 0
		ch.wizard, ch.frontDoor = true, true
		W.db.coach = true
		W.db.reduceMotion = false
		local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
		if not v then return D end
		st.DR, st.D, st.v = DR, D, v
		return true
	end,
	judge = function(W, st, out)
		local DR, v = st.DR, st.v
		local winNil = W.WuberHourWindow() == nil
		local notActive = DR.WuberHourActive() == false
		local priceBack = DR.EffectivePrice() == 10000
		local fareTxt = v.fare and v.fare.text and trim(callm(v.fare.text, "GetText")) or ""
		local money1g = has(W, "Money") and W.Money(10000) or "1g"
		local whTag = P.say(W, "WUBER HOUR")
		local fareOk = (fareTxt:find(money1g, 1, true) ~= nil or fareTxt:find("1g", 1, true) ~= nil)
			and fareTxt:find(whTag, 1, true) == nil and fareTxt:find("WUBER HOUR", 1, true) == nil
		local cardGone = not isShown(v.wuberHourCard)
		local flashGone = not (v.advert and (isShown(v.advert.whFlash) or isPlaying(v.advert.whFlashAg)))
		local b = has(DR, "NetBeacon") and DR.NetBeacon() or nil
		local beaconClean = not b or (b.wuberHour == nil and b.price == 10000)
		local pm = findPopupMod(W)
		local popGone = not (pm and isShown(popupFrame(W, pm)))
		local okEnd = winNil and notActive and priceBack and fareOk and cardGone and flashGone and beaconClean and popGone
		verdict(out, "wh_ended_1800", okEnd and "pass" or "fail",
			("win=%s active=%s price=%s fare=%q cardGone=%s flashGone=%s beacon=%s popGone=%s"):format(
				tostring(W.WuberHourWindow()), tostring(DR.WuberHourActive()), tostring(DR.EffectivePrice()),
				fareTxt, tostring(cardGone), tostring(flashGone), tostring(beaconClean), tostring(popGone)))
	end,
})

---------------------------------------------------------------------------
-- Row 8: Glass — each living skin at Glass 0 / 20 / 40: moving layers
-- visible behind the cards, every label non-empty; shot per skin x level
---------------------------------------------------------------------------

local LIVING_SKINS = {
	"arcane_plasma", "fel_fire", "liquid_gold", "molten",
	"frost", "shadow", "midnight_neon", "daylight_deluxe", "colorblind_safe",
}
local GLASS_LEVELS = { 0, 20, 40 }

function L.Auto291LivingSkins(W)
	W = W or W_()
	local TH = mod(W, "Theme")
	local sk = TH and mod(TH, "Skins")
	if sk and has(sk, "Order") then
		local ok, list = pcall(sk.Order)
		if ok and type(list) == "table" and #list > 0 then return list end
	end
	return LIVING_SKINS
end

for _, skinId in ipairs(LIVING_SKINS) do
	for _, pct in ipairs(GLASS_LEVELS) do
		check({
			id = "a291_glass_" .. skinId .. "_" .. pct,
			side = "rider",
			wait = 0.25,
			maxWait = 4,
			title = ("2.9.1 Row 8: Living skin %s at Glass %d%% (layers behind cards, labels non-empty)"):format(skinId, pct),
			run = function(W, st)
				local TH = mod(W, "Theme")
				local sk = TH and mod(TH, "Skins")
				if not (TH and has(TH, "SetTheme") and has(TH, "SetGlass") and has(TH, "GlassPercent") and sk and has(sk, "Get")) then
					return "Living skins or Glass is not in this Wuber"
				end
				if not sk.Get(skinId) then return "skin " .. skinId .. " is not registered" end
				local oldTheme = has(TH, "ThemeId") and TH.ThemeId() or (W.db and W.db.theme) or "classic"
				local oldGlass = has(TH, "GlassSetting") and TH.GlassSetting() or (W.db and W.db.glass) or 20
				keep(W.db, "theme")
				keep(W.db, "glass")
				keep(W.db, "fx")
				keep(W.db, "reduceMotion")
				keep(W.db, "particleIntensity")
				undo(function()
					if has(TH, "SetGlass") then pcall(TH.SetGlass, oldGlass) end
					if has(TH, "SetTheme") then pcall(TH.SetTheme, oldTheme) end
					if type(W.FX) == "table" and type(W.FX.Motion) == "table" and has(W.FX.Motion, "Refresh") then
						pcall(W.FX.Motion.Refresh)
					end
				end)
				W.db.fx = "full"
				W.db.reduceMotion = false
				W.db.particleIntensity = "medium"
				if has(W, "Fire") then
					pcall(W.Fire, "SETTINGS", "fx")
					pcall(W.Fire, "SETTINGS", "reduceMotion")
					pcall(W.Fire, "SETTINGS", "particleIntensity")
				end
				quietFakeRider(W)
				P.homeBase(W, fakeWHDrivers(W))
				local r = P.rider(W, "home")
				if r ~= true then return r end
				TH.SetGlass(pct)
				TH.SetTheme(skinId)
				if type(W.FX) == "table" and type(W.FX.Motion) == "table" and has(W.FX.Motion, "Refresh") then
					pcall(W.FX.Motion.Refresh)
				end
				P.refresh(W)
				local win = type(W.UI.state) == "table" and W.UI.state.win or nil
				local art = (win and win.wuberPhoneArt) or (type(W.UI.state) == "table" and type(W.UI.state.phone) == "table" and W.UI.state.phone.art) or nil
				st.win, st.art, st.uv0 = win, art, {}
				if art and type(art.glassLayers) == "table" then
					for k, lt in ipairs(art.glassLayers) do st.uv0[k] = uvSig(lt) end
				end
				return true
			end,
			judge = function(W, st, out)
				local TH = W.Theme
				local win, art = st.win, st.art
				local gp = TH.GlassPercent(skinId)
				local wantK = 1 - pct / 100
				local kOk = math.abs((num(TH.glassK) or 1) - wantK) < 0.005
				local gf = art and art.glassFrame
				local layersShown, repeatCount, movedCount = 0, 0, 0
				local behindOk = true
				local glassOnOk = true
				if pct > 0 then
					glassOnOk = art ~= nil and art.glassOn == true
					local ui = type(W.UI.state) == "table" and W.UI.state or nil
					local cardLayer = (ui and type(ui.screens) == "table" and ui.screens.home) or (ui and ui.pages) or nil
					local winLvl = num(callm(win, "GetFrameLevel")) or 0
					local gfLvl = num(callm(gf, "GetFrameLevel")) or 0
					local cardLvl = cardLayer and num(callm(cardLayer, "GetFrameLevel")) or nil
					behindOk = isShown(gf) and gfLvl > winLvl and (cardLvl == nil or gfLvl < cardLvl)
					for k, lt in ipairs(art and art.glassLayers or {}) do
						if isShown(lt) then layersShown = layersShown + 1 end
						if lt.wuberWrap == "REPEAT" then repeatCount = repeatCount + 1 end
						local cur = uvSig(lt)
						if cur and st.uv0[k] and cur ~= st.uv0[k] then movedCount = movedCount + 1 end
					end
				else
					glassOnOk = not (art and art.glassOn == true)
					behindOk = not isShown(gf)
				end
				local blanks = win and blankLabels(win) or {}
				local okGlass = gp == pct and kOk and glassOnOk and behindOk and #blanks == 0
					and (pct == 0 or (layersShown >= 3 and repeatCount >= 3))
				verdict(out, "glass_" .. skinId .. "_" .. pct, okGlass and "pass" or "fail",
					("pct=%s k=%.2f on=%s behind=%s layers=%d repeat=%d moved=%d blanks=%d"):format(
						tostring(gp), num(TH.glassK) or -1, tostring(glassOnOk), tostring(behindOk),
						layersShown, repeatCount, movedCount, #blanks))
			end,
		})
	end
end

---------------------------------------------------------------------------
-- Row 9: GLOW UP own glow while selling after 1, 3, and SUPERNOVA stacks
-- Fires the same DRIVE_PAID events as Drive.Glow tests; restores W.Char().glow
---------------------------------------------------------------------------

local GLOW_CASES = {
	{ id = "a291_glow_1", tag = "glow_1", count = 1, wantTier = 1, wantBars = 1, name = "LIT", label = "1 stack (LIT)" },
	{ id = "a291_glow_3", tag = "glow_3", count = 3, wantTier = 2, wantBars = 3, name = "GLOWING", label = "3 stacks (GLOWING)" },
	{ id = "a291_glow_supernova", tag = "glow_supernova", count = 10, wantTier = 4, wantBars = 10, name = "SUPERNOVA", label = "SUPERNOVA (10 stacks)" },
}

for _, gc in ipairs(GLOW_CASES) do
	check({
		id = gc.id,
		side = "driver",
		title = "2.9.1 Row 9: GLOW UP own glow while selling — " .. gc.label,
		run = function(W, st)
			local DR = mod(W, "Drive")
			local PL = mod(W, "Plates")
			if not (DR and has(DR, "GlowTierNow") and has(DR, "GlowInfo") and PL and has(PL, "GlowSweep") and has(PL, "GlowSelf")) then
				return "GLOW UP (Drive.Glow / FX.Nameplates) is not in this Wuber"
			end
			if not (has(W, "Char") and type(W.Char()) == "table") then return "Wuber character data is not loaded" end
			local ch = W.Char()
			local GlowMod = wmod(W, "Drive.Glow")
			local usedKeys = {}
			-- Register cleanup FIRST so LIFO restore() puts ch.glow and W.db back BEFORE GlowSweep runs.
			undo(function()
				if GlowMod and type(GlowMod.rides) == "table" then
					for _, k in ipairs(usedKeys) do GlowMod.rides[k] = nil end
				end
				if type(DR.customers) == "table" then
					for _, k in ipairs(usedKeys) do DR.customers[k] = nil end
				end
				if has(PL, "GlowSweep") then pcall(PL.GlowSweep) end
			end)
			-- Also re-sweep in PhotoReset after shotUnstub() restores DR.Selling (covers single-row runs).
			if KIT and KIT.undo then
				KIT.undo(function()
					if has(PL, "GlowSweep") then pcall(PL.GlowSweep) end
				end)
			end
			keep(ch, "glow")
			keep(W.db, "glowMine")
			keep(W.db, "plates")
			keep(W.db, "fx")
			keep(W.db, "reduceMotion")
			keep(W.db, "xmasHat")
			if has(W, "Sound") then tempStub(W, "Sound", function() end) end
			if type(W.FX) == "table" and has(W.FX, "Play") then tempStub(W.FX, "Play", function() end) end
			W.db.glowMine = true
			W.db.plates = true
			W.db.fx = "full"
			W.db.reduceMotion = false
			W.db.xmasHat = false

			local v, D = openDriverConsole(W, { open = true, queue = {} }, true)
			if not v then return D end
			ch.glow = nil
			for i = 1, gc.count do
				local riderName = ("Labglow %s %d"):format(gc.tag, i)
				local rk = has(W, "Key") and W.Key(riderName) or riderName:lower()
				usedKeys[#usedKeys + 1] = rk
				if GlowMod and type(GlowMod.rides) == "table" then GlowMod.rides[rk] = nil end
				W.Fire("DRIVE_PAID", riderName, 10000, 5000, W.myKey, true, "t", 5000)
			end
			PL.GlowSweep()
			if has(D, "RefreshNow") then D.RefreshNow() elseif has(D, "Refresh") then D.Refresh(true) end
			st.DR, st.PL, st.D, st.v = DR, PL, D, v
			return true
		end,
		judge = function(W, st, out)
			local tier, bars = st.DR.GlowTierNow()
			local g = W.Char().glow
			local countOk = tier == gc.wantTier and bars == gc.wantBars
				and (gc.wantTier < 4 or (type(g) == "table" and g.nova ~= nil))
			local inCombat = (L.InCombat and L.InCombat() == true) or (has(W, "InCombat") and W.InCombat() == true)
			local inInst = has(W, "InInstance") and W.InInstance() == true
			local xmas = has(W, "XmasHatOn") and W.XmasHatOn() == true
			local selfHolder = st.PL.GlowSelf()
			local selfShown = isShown(selfHolder) and selfHolder.tier == gc.wantTier
			local chip = st.v and st.v.glowChip
			local chipShown = isShown(chip)
			local chipTxt = chipShown and textOf(chip) or ""
			if inCombat or inInst or xmas then
				local whySkip = inCombat and "in combat" or (inInst and "in instance" or "xmas hat active")
				verdict(out, gc.tag, countOk and "skip" or "fail",
					("tier=%s/%d bars=%s/%d selfGlow skipped (%s) chip=%s(%q)"):format(
						tostring(tier), gc.wantTier, tostring(bars), gc.wantBars,
						whySkip, tostring(chipShown), chipTxt))
				return
			end
			local okGlow = countOk and selfShown and chipShown and chipTxt ~= ""
			verdict(out, gc.tag, okGlow and "pass" or "fail",
				("tier=%s/%d bars=%s/%d nova=%s self=%s(t=%s) chip=%s(%q)"):format(
					tostring(tier), gc.wantTier, tostring(bars), gc.wantBars,
					tostring(type(g) == "table" and g.nova ~= nil),
					tostring(selfShown), tostring(selfHolder and selfHolder.tier),
					tostring(chipShown), chipTxt))
		end,
	})
end

---------------------------------------------------------------------------
-- Row 10: What's new 2.9.1 card: every label non-empty; shot
---------------------------------------------------------------------------

check({
	id = "a291_whatsnew",
	side = "rider",
	title = "2.9.1 Row 10: What's new 2.9.1 card — every label non-empty",
	run = function(W, st)
		local WN = wmod(W, "UI.WhatsNew")
		if not (WN and has(WN, "Show") and has(WN, "Hide") and has(WN, "Card") and type(WN.NOTES) == "table") then
			return "UI.WhatsNew is not in this Wuber"
		end
		if type(WN.NOTES["2.9.1"]) ~= "table" then
			return "UI.WhatsNew has no 2.9.1 entry"
		end
		keep(W.db, "newsSeen")
		keep(W.db, "newsCard")
		keep(W.db, "coach")
		W.db.coach = true
		local Coach = wmod(W, "UI.Coach")
		if Coach and has(Coach, "stopCoachForNow") then pcall(Coach.stopCoachForNow) end
		undo(function() pcall(WN.Hide) end)
		quietFakeRider(W)
		P.homeBase(W, fakeWHDrivers(W))
		local r = P.rider(W, "home")
		if r ~= true then return r end
		local F = W.UI and W.UI.Fold
		if type(F) == "table" and has(F, "Apply") then pcall(F.Apply, true) end
		-- Check compact card first, then expand to full 2.9.1 card for visual screenshot
		st.compactOk = WN.Show("2.9.1", false) == true
		local c1 = WN.Card()
		st.compactBlanks = isShown(c1) and blankLabels(c1) or { "compact card not shown" }
		local notNowOk = not isShown(c1 and c1.notNow) or textOf(c1.notNow) ~= ""
		st.compactTextsOk = isShown(c1) and textOf(c1.title) ~= "" and textOf(c1.saved) ~= ""
			and textOf(c1.news) ~= "" and textOf(c1.got) ~= "" and notNowOk
		st.expandedOk = WN.Show("2.9.1", true) == true
		st.WN = WN
		return true
	end,
	judge = function(W, st, out)
		local note = st.WN.NOTES["2.9.1"]
		local noteOk = type(note) == "table" and trim(note.title) ~= "" and #note >= 1
		if noteOk then
			for _, ln in ipairs(note) do
				if trim(ln) == "" then noteOk = false break end
			end
		end
		local card = st.WN.Card()
		local shown = isShown(card)
		local texts = shown and collectTexts(card) or {}
		local blanks = shown and blankLabels(card) or {}
		local titleTxt = shown and textOf(card.title) or ""
		local bodyTxt = shown and textOf(card.text) or ""
		local gotTxt = shown and textOf(card.got) or ""
		local has291 = listHas(texts, "2.9.1")
		local hasWH = listHas(texts, "WUBER HOUR") or listHas(texts, P.say(W, "WUBER HOUR"))
		local okWN = noteOk and st.compactOk and st.compactTextsOk and #(st.compactBlanks or {}) == 0
			and st.expandedOk and shown and #blanks == 0
			and titleTxt ~= "" and bodyTxt ~= "" and gotTxt ~= "" and has291 and hasWH
		verdict(out, "whatsnew_291", okWN and "pass" or "fail",
			("noteOk=%s compact=%s(%s,%d blanks) expanded=%s shown=%s title=%q got=%q texts=%d blanks=%d has291=%s hasWH=%s"):format(
				tostring(noteOk), tostring(st.compactOk), tostring(st.compactTextsOk), #(st.compactBlanks or {}),
				tostring(st.expandedOk), tostring(shown), titleTxt, gotTxt, #texts, #blanks,
				tostring(has291), tostring(hasWH)))
	end,
})

-- Wuber Lab (developer only, never ship): Auto291.lua, the 2.9.1 test done by the Lab itself, hands off, on ONE account.
-- The maintainer (20 Dec, testing the 2.9.1 RC alone): "I can't press the Advertise button to test that bit. We need an auto
-- test for that ... Just put it in the auto test." So every 2.9.1 change a single account can see is a row of the Auto check:
--   WUBER HOUR (16:20-17:19 realm time): the 4:15 pop-up and the Drive tab's card (never both), Join today, the 4:20 switch
--   while selling (the Drive status's 67s and WUBER HOUR tag without reopening the window, the Advertise flash, the toast),
--   the advert line exactly as Advertise builds it and the 15-minute gap, the beacon and CFG, the rider's side (a SAMPLE
--   driver at the top of the Ride list with the chip, the Confirm banner, the BALLER button's 5g struck through and 2g 50s),
--   and 18:00 (all of it gone); Glass on each living skin at 0, 20 and 40 percent; the driver's own GLOW UP after 1, 3 and
--   SUPERNOVA; the What's new 2.9.1 card's words; and a last row that proves everything was put back.
-- Each row writes its pass / look lines into the Auto check's report and takes its own screenshot (s.alwaysShot).
--
-- How the clock is faked: Wuber reads the realm clock for WUBER HOUR only in W.RealmClock (GetGameTime); the row wraps that
-- (a tour shot stub, put back by L.PhotoReset before the next row and at the end), never the game's global, so 16:16, 16:21
-- and 18:00 are real to it without tainting Blizzard UI. What a row changes besides the shot stubs goes back through KIT.undo
-- (and postUndo after shotUnstub); WuberDB as a whole is put back exactly by the tour at the end (Photo.lua snapshot).
-- Nothing is sent: the tour has every sender stubbed, and the rows that need to see a sender count its calls with a stub of
-- their own (W.SendBeacon, DR.SendConfig, DR.Send) that sends nothing. Advertise is a secure button: it is never pressed; its
-- line is built by the same function it posts (D.AdvertPlan). No summon, no trade, no invite, no public chat. Sample names
-- only ("Sunny Sample", "Sample Rider ..."), never a real player's.
-- A Wuber without a part (an older build, a fix not merged yet) leaves that row out with "this Wuber has no ...", never an error.
-- Needs a full game restart (new file).

local _, L = ...

local KIT = L.AutoLayoutKit
if not KIT then return end -- (AutoLayout.lua comes first in the TOC)

local P, X = L.PhotoShotKit, L.AutoKit
local mod, shotStub = P.mod, P.shotStub
local runOf, haveTour, gate, undo, realOf = KIT.runOf, KIT.haveTour, KIT.gate, KIT.undo, KIT.realOf
local str, num, plain = L.str, L.num, L.plain

local SAMPLE_KEY, SAMPLE_NAME, SAMPLE_SERVICE = "sunny sample", "Sunny Sample", "Sunny's Portals"
local WH_PRICE, BALLER_OLD, BALLER_NEW = 6700, 50000, 25000

---------------------------------------------------------------------------
-- Blocked-action watch (zero OnUpdate; flags any taint during a 2.9.1 row)
---------------------------------------------------------------------------

local blocked, blockedWho = 0, nil
if type(L.On) == "function" then
	for _, ev in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
		L.On(ev, function(addon, fnName)
			blocked = blocked + 1
			blockedWho = tostring(plain and plain(addon) or addon) .. ": " .. tostring(plain and plain(fnName) or fnName)
		end)
	end
end

-- Runs after L.PhotoReset's shotUnstub (so GlowSweep sees the real DR.Selling again after single-row runs).
local POST_UNDO = {}
local function postUndo(f) POST_UNDO[#POST_UNDO + 1] = f end
do
	local base = L.PhotoReset
	L.PhotoReset = function(W, ...)
		local res = base and { pcall(base, W, ...) } or nil
		local list = POST_UNDO
		POST_UNDO = {}
		for i = #list, 1, -1 do pcall(list[i], W) end
		if res then return unpack(res, 2, table.maxn(res)) end
	end
end

---------------------------------------------------------------------------
-- Rows: before pay_part (it leaves a ride under way and stays last), in this file's order; each with its own picture
---------------------------------------------------------------------------

local SCREENS = L.AUTO_SCREENS
local IDS = {}
L.AUTO291_IDS = IDS
local function add(s, before)
	s.auto = true
	s.alwaysShot = true
	s.declares = s.declares or {}
	s.declares[#s.declares + 1] = "this Wuber has no"
	local baseRun, baseVerify = s.run, s.verify
	local blockedAt = 0
	if type(baseRun) == "function" then
		s.run = function(W, view)
			blockedAt = blocked
			return baseRun(W, view)
		end
	end
	if type(baseVerify) == "function" then
		s.verify = function(W, view)
			local out = baseVerify(W, view)
			if type(out) == "table" and blocked > blockedAt then
				out[#out + 1] = { name = s.id .. " taint", status = "look",
					detail = "blocked action during this row: " .. tostring(blockedWho) }
			end
			return out
		end
	end
	IDS[#IDS + 1] = s.id
	for i, other in ipairs(SCREENS) do
		if other.id == (before or "pay_part") then
			table.insert(SCREENS, i, s)
			return s
		end
	end
	SCREENS[#SCREENS + 1] = s
	return s
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function fn(t, k) return type(t) == "table" and type(t[k]) == "function" end
local function DRof(W) return type(W) == "table" and type(W.Drive) == "table" and W.Drive or nil end
local function Dof(W) return type(W) == "table" and type(W.Driver) == "table" and W.Driver or nil end
local function char(W)
	local c = fn(W, "Char") and W.Char() or nil
	return type(c) == "table" and c or nil
end
local function motionMod(W)
	return (type(W) == "table" and type(W.FX) == "table" and type(W.FX.Motion) == "table" and W.FX.Motion) or mod(W, "FX.Living.Motion")
end
local function news(W) return mod(W, "UI.WhatsNew") end
local function money(W, c) return fn(W, "Money") and W.Money(c) or tostring(c) end
local function call(f, ...)
	if type(f) ~= "function" then return nil end
	local r = { pcall(f, ...) }
	if not r[1] or table.maxn(r) < 2 then return nil end
	return unpack(r, 2, table.maxn(r))
end
local function short(s, n) s = tostring(s or "") n = n or 120 return #s > n and (s:sub(1, n) .. "...") or s end
local function wlabel(W, key) return (type(W.L) == "table" and W.L[key]) or key end

-- The realm clock the row wants: clock.h, clock.m (a row may move it, as the hands of a clock), plus optional dayShift
-- so once-per-realm-day nudges stay repeatable within one session and never consume the player's real nudge later today.
-- Wuber reads GetGameTime in one place for WUBER HOUR, W.RealmClock; the row wraps THAT (a Wuber function), never the
-- game's own global (replacing GetGameTime / GetServerTime taints Blizzard code).
local clock = { h = 16, m = 16, dayShift = 0 }
local function fakeClock(h, m, dayShift)
	clock.h, clock.m, clock.dayShift = h, m, dayShift or 0
	local W = (type(L.W) == "function" and L.W()) or rawget(_G, "Wuber")
	if type(W) ~= "table" or type(W.RealmClock) ~= "function" then return false end
	local real = KIT.realOf and KIT.realOf(W, "RealmClock") or W.RealmClock
	return shotStub(W, "RealmClock", function()
		local _, day, sec = real()
		if type(day) == "number" and clock.dayShift ~= 0 then day = day + clock.dayShift end
		return clock.h * 60 + clock.m, day, sec
	end) ~= false
end

local function shown(f)
	return type(f) == "table" and type(f.IsVisible) == "function" and f:IsVisible() == true
end

-- every shown FontString under f (f itself may be one): { fs, text }
local function collect(f, out, depth)
	out = out or {}
	depth = depth or 0
	if type(f) ~= "table" or depth > 40 then return out end
	local okT, kind = pcall(function() return f:GetObjectType() end)
	if okT and kind == "FontString" then
		if shown(f) then out[#out + 1] = { fs = f, text = str(call(f.GetText, f)) or "" } end
		return out
	end
	if not shown(f) then return out end
	if fn(f, "GetRegions") then
		for _, r in ipairs({ f:GetRegions() }) do
			local okR, rk = pcall(function() return r:GetObjectType() end)
			if okR and rk == "FontString" and shown(r) then out[#out + 1] = { fs = r, text = str(call(r.GetText, r)) or "" } end
		end
	end
	if fn(f, "GetChildren") then
		for _, c in ipairs({ f:GetChildren() }) do collect(c, out, depth + 1) end
	end
	return out
end
local function textOf(f)
	local parts = {}
	for _, e in ipairs(collect(f)) do if e.text ~= "" then parts[#parts + 1] = e.text end end
	return table.concat(parts, " ")
end
-- the first shown FontString under root whose text holds the plain words, or nil
local function findText(root, words)
	if type(words) ~= "string" or words == "" then return nil end
	for _, e in ipairs(collect(root)) do
		if e.text:find(words, 1, true) then return e.fs, e.text end
	end
	return nil
end
local function winOf(W)
	local ui = type(W.UI) == "table" and W.UI or nil
	return ui and type(ui.state) == "table" and ui.state.win or nil
end

-- shown buttons (a click handler) under root whose own label (T.Pill's .label, or .text / .Text) shows with no words: the
-- blank-label bug of the What's new card's Read more (job 5815). A button that has no label of its own (an icon) is not judged.
local function blankButtons(root)
	local bad = {}
	local function walk(f, depth)
		if depth > 40 or not shown(f) then return end
		local okC, click = pcall(function() return f:GetScript("OnClick") end)
		if okC and type(click) == "function" then
			local lab = f.label or f.text or f.Text
			local okL, kind = pcall(function() return lab:GetObjectType() end)
			if okL and kind == "FontString" and shown(lab) and (str(call(lab.GetText, lab)) or ""):gsub("%s", "") == "" then
				local okN, name = pcall(function() return f:GetName() end)
				bad[#bad + 1] = (okN and name) or "a button with an empty label"
			end
		end
		if fn(f, "GetChildren") then
			for _, c in ipairs({ f:GetChildren() }) do walk(c, depth + 1) end
		end
	end
	walk(root, 0)
	return bad
end

local function refresh(W)
	if type(W.UI) == "table" then
		if fn(W.UI, "RefreshNow") then pcall(W.UI.RefreshNow) elseif fn(W.UI, "Refresh") then pcall(W.UI.Refresh, true) end
	end
	local D = Dof(W)
	if D then
		if fn(D, "Refresh") then pcall(D.Refresh, true) end
		if fn(D, "RefreshNow") then pcall(D.RefreshNow) end
	end
end

local function console(W) local D = Dof(W) return D and type(D.ui) == "table" and D.ui.console or nil end

-- Show a real preview toast for the row's screenshot and dismiss it on L.PhotoReset so it never bleeds into the next row.
local function showPreviewToast(W, text, kind)
	local toast = realOf(W.UI, "Toast")
	if type(toast) ~= "function" or not text then return nil end
	local okT, tf = pcall(toast, text, kind or "info")
	if okT and type(tf) == "table" then
		undo(function()
			tf.onClick = function() end
			if not (X and X.press and X.press(tf)) then pcall(tf.Hide, tf) end
		end)
		return tf
	end
	return nil
end

-- Unified standalone 4:15 WUBER HOUR pop-up adapter: supports both UI.WhatsNew.Hour* and W.Driver.*WuberHourPop*.
local function popupApi(W)
	local N = news(W)
	if N and fn(N, "HourShow") and fn(N, "HourWanted") and fn(N, "HourShown") and fn(N, "HourCard") then
		return {
			kind = "UI.WhatsNew",
			card = N.HourCard,
			shown = N.HourShown,
			wanted = N.HourWanted,
			block = N.HourBlock,
			tick = N.HourTick,
			show = N.HourShow,
			hide = N.HourHide,
			mute = function()
				shotStub(N, "HourWanted", function() return false, "lab" end)
				if fn(N, "HourHide") then pcall(N.HourHide) end
			end,
			parts = function(c)
				return {
					title = c and c.title,
					line = c and (c.line or c.text),
					["Join today"] = c and (c.join or c.joinBtn),
					["Not today"] = c and (c.skip or c.skipBtn),
					["Every day"] = c and (c.every or c.everyDayBtn),
				}
			end,
		}
	end
	local D = Dof(W)
	if D and fn(D, "ShowWuberHourPop") and fn(D, "WuberHourPopCard") and fn(D, "WuberHourPopShown") then
		return {
			kind = "W.Driver",
			card = D.WuberHourPopCard,
			shown = D.WuberHourPopShown,
			wanted = function()
				if fn(D, "CanShowWuberHourPop") then
					local okW = D.CanShowWuberHourPop() == true
					return okW, okW and nil or "ineligible"
				end
				return true, nil
			end,
			block = D.WuberHourPopBlock,
			tick = D.CheckWuberHourPop,
			show = function() return D.ShowWuberHourPop(true) end,
			hide = D.HideWuberHourPop,
			mute = function()
				if fn(D, "CanShowWuberHourPop") then shotStub(D, "CanShowWuberHourPop", function() return false end) end
				if fn(D, "HideWuberHourPop") then pcall(D.HideWuberHourPop) end
			end,
			parts = function(c)
				return {
					title = c and c.title,
					line = c and (c.line or c.text),
					["Join today"] = c and (c.join or c.joinBtn),
					["Not today"] = c and (c.skip or c.skipBtn),
					["Every day"] = c and (c.every or c.everyDayBtn or c.autoBtn),
				}
			end,
		}
	end
	return nil
end

-- the player's own WUBER HOUR answers for today wiped for the row (Join today: joined): shot stubs, put back after it
local WH_KEYS = { "wuberHourAuto", "wuberHourJoinDay", "wuberHourSkipDay", "wuberHourPopDay", "wuberHourAdvertDay" }
local function freshDay(W, joined)
	local ch = char(W)
	if not ch then return false end
	for _, k in ipairs(WH_KEYS) do shotStub(ch, k, nil) end
	ch.wuberHourAuto = false
	if joined then ch.wuberHourJoinDay = call(W.RealmDay) end
	return true
end

-- selling as the Lab's own Selling stub did (/run Wuber.Drive.Selling=function() return true end), with what the beacon and
-- the 4:20 nudge read for a driver on the road: the captain's own window, unpaused, not locked, on the network
local function selling(W)
	local DR = DRof(W)
	if not DR then return false end
	local yes, no = function() return true end, function() return false end
	shotStub(DR, "Selling", yes)
	shotStub(DR, "IsPaused", no)
	shotStub(DR, "IsLeader", yes)
	shotStub(DR, "IsCaptain", yes)
	shotStub(DR, "Role", function() return "driver" end)
	shotStub(DR, "Mode", function() return "sell" end)
	shotStub(DR, "Lock", function() return nil end)
	shotStub(DR, "Active", yes)
	shotStub(DR, "NetDriver", yes)
	shotStub(DR, "CrewStops", no)
	if fn(W, "IsWarlock") and not W.IsWarlock() then
		shotStub(DR, "Summoners", function() return { W.myKey or "me" } end)
	end
	-- a saved price under 67s stays as it is in WUBER HOUR (the cap only lowers): the row sells at 1g, so the cap shows
	local ch = char(W)
	if ch and (num(ch.price) or 0) <= WH_PRICE then shotStub(ch, "price", 10000) end
	return true
end

-- the 4:15 pop-up kept out of a row that is not about it (its own check would show it over the picture)
local function noPopup(W)
	local pop = popupApi(W)
	if pop and type(pop.mute) == "function" then pop.mute() end
end

-- what this row changed in the player's real state, taken before the first row (the last row compares)
local start
local function snapshotStart(W)
	if start then return end
	local T, ch = W.Theme, char(W)
	local db = type(W.db) == "table" and W.db or {}
	start = {
		gt = rawget(_G, "GetGameTime"),
		st = rawget(_G, "GetServerTime"),
		rc = W.RealmClock,
		selling = DRof(W) and DRof(W).Selling,
		theme = fn(T, "ThemeId") and T.ThemeId() or nil,
		glass = db.glass,
		fx = db.fx,
		particleIntensity = db.particleIntensity,
		reduce = db.reduceMotion,
		glowMine = db.glowMine,
		plates = db.plates,
		xmasHat = db.xmasHat,
		advertAt = db.advertAt,
		glow = ch and L.PhotoSnapshot and L.PhotoSnapshot(ch.glow) or nil,
		glowRaw = ch and ch.glow,
		wh = {},
	}
	for _, k in ipairs(WH_KEYS) do start.wh[k] = ch and ch[k] end
end

local function verdicts()
	local out = {}
	local function v(name, ok, detail, status)
		out[#out + 1] = { name = name, status = status or (ok and "pass" or "look"), detail = tostring(detail or "") }
	end
	return out, v
end

---------------------------------------------------------------------------
-- 1. 16:16, every day off, not answered: the WUBER HOUR pop-up (Join today / Not today / Every day); never with the card
---------------------------------------------------------------------------

do
	local st = {}
	add({ id = "a291_hour_popup", side = "rider",
		title = "WUBER HOUR at 4:15 (realm clock 16:16, every day off, not answered today): the pop-up with Join today, Not today and Every day",
		need = gate("WUBER HOUR pop-up (UI.WhatsNew.HourShow or Driver.ShowWuberHourPop) and the tour's home", function(W)
			return popupApi(W) ~= nil and haveTour("home")
		end),
		run = function(W, view)
			snapshotStart(W)
			local r = runOf("home")(W, view)
			if r ~= true then return r end
			st = {}
			if not fakeClock(16, 16) then return "no shot stub (L.PhotoKit)" end
			if not freshDay(W) then return "no character data (W.Char)" end
			if fn(W, "IsWarlock") and not W.IsWarlock() then
				st.notLock = true
				shotStub(W, "IsWarlock", function() return true end) -- (the pop-up is for Warlocks: this row plays one)
			end
			local pop = popupApi(W)
			st.pop = pop
			undo(function() if pop and fn(pop, "hide") then pcall(pop.hide) end end)
			if fn(pop, "tick") then call(pop.tick) end
			st.byTick = pop.shown() == true
			if not st.byTick then
				st.wanted, st.why = call(pop.wanted)
				st.block = fn(pop, "block") and call(pop.block) or nil
				call(pop.show)
			end
			return true
		end,
		ready = function(W) local pop = st.pop or popupApi(W) return pop and pop.shown() == true end,
		verify = function(W)
			local out, v = verdicts()
			local pop, D = st.pop or popupApi(W), Dof(W)
			local c = pop and pop.card() or nil
			v("hour popup shows", pop and pop.shown() == true, st.byTick and ("shown by its own check at 16:16 (" .. tostring(pop.kind) .. ")")
				or ("shown by the Lab (" .. tostring(pop and pop.kind) .. "; its own check held it back: wanted " .. tostring(st.wanted)
				.. " " .. tostring(st.why or "") .. ", held by " .. tostring(st.block or "nothing") .. ")"))
			local parts = pop and pop.parts(c) or {}
			local empty, said = {}, {}
			for _, k in ipairs({ "title", "line", "Join today", "Not today", "Every day" }) do
				local t = textOf(parts[k])
				if t == "" then empty[#empty + 1] = k else said[#said + 1] = k .. " = \"" .. short(t, 40) .. "\"" end
			end
			v("hour popup labels", #empty == 0, #empty == 0 and table.concat(said, "; ") or ("empty: " .. table.concat(empty, ", ")))
			local blank = c and blankButtons(c) or {}
			v("hour popup buttons", #blank == 0, #blank == 0 and "every button has words" or ("buttons with no words: " .. table.concat(blank, ", ")))
			if D and fn(D, "ShowWuberHourCard") then
				local card = D.ShowWuberHourCard()
				v("hour popup never both", card == false, card == false and "the Drive tab's card says no while the pop-up shows"
					or "the Drive tab's card would show beside the pop-up")
			end
			if st.notLock then v("hour popup class", true, "this character is no Warlock: the row played one", "info") end
			return out
		end,
		afterShot = function(W) local pop = popupApi(W or L.W()) if pop and fn(pop, "hide") then pcall(pop.hide) end end })
end

---------------------------------------------------------------------------
-- 1b. the same minute on the Drive tab: the console's own card, and the pop-up holds back (never both)
---------------------------------------------------------------------------

local function cardOf(W)
	local v = console(W)
	local D = Dof(W)
	return (v and v.wuberHourCard) or (D and D.wuberHourCardFrame) or nil
end

local function consoleAt(W, view, h, m, joined, sell, quiet, dayShift)
	local r = runOf("console_open")(W, view)
	if r ~= true then return r end
	if not fakeClock(h, m, dayShift) then return "no shot stub (L.PhotoKit)" end
	if not freshDay(W, joined) then return "no character data (W.Char)" end
	if sell and not selling(W) then return "no Drive module" end
	if quiet then noPopup(W) end
	local pop = popupApi(W)
	if pop and fn(pop, "hide") then pcall(pop.hide) undo(function() pcall(pop.hide) end) end
	refresh(W)
	local v = console(W)
	local cs = v and v.scroll
	if cs and fn(cs, "ScrollTo") then pcall(cs.ScrollTo, cs, 0, true) end
	return true
end

add({ id = "a291_hour_console", side = "driver",
	title = "WUBER HOUR at 4:15 on the Drive tab (16:16): the console's Join today / Not today card, and no pop-up beside it",
	need = gate("WUBER HOUR card (Driver.ShowWuberHourCard) and the tour's console_open", function(W)
		return fn(Dof(W), "ShowWuberHourCard") and haveTour("console_open")
	end),
	run = function(W, view)
		snapshotStart(W)
		return consoleAt(W, view, 16, 16, false, false)
	end,
	ready = function(W) return shown(cardOf(W)) end,
	verify = function(W)
		local out, v = verdicts()
		local card = cardOf(W)
		v("hour card shows", shown(card), shown(card) and "the card is on the Drive tab" or "no WUBER HOUR card on the Drive tab")
		if card then
			local t, j, s = textOf(card.text), textOf(card.joinBtn), textOf(card.skipBtn)
			local blank = blankButtons(card)
			v("hour card labels", t ~= "" and j ~= "" and s ~= "" and #blank == 0,
				("text \"%s\", Join \"%s\", Not today \"%s\", blank buttons %d"):format(short(t, 40), j, s, #blank))
		end
		local pop = popupApi(W)
		if pop and fn(pop, "tick") then
			call(pop.tick)
			local both = pop.shown() == true
			v("hour card never both", not both, both and "the pop-up showed beside the Drive tab's card"
				or ("the pop-up holds back (" .. tostring((fn(pop, "block") and call(pop.block)) or "not wanted") .. ")"))
			if both and fn(pop, "hide") then pcall(pop.hide) end
		else
			v("hour card never both", true, "this Wuber has no pop-up yet: only the card", "skip")
		end
		return out
	end })

---------------------------------------------------------------------------
-- 2. Join today: saved for today, the card goes
---------------------------------------------------------------------------

do
	local st = {}
	add({ id = "a291_hour_join", side = "driver",
		title = "WUBER HOUR: Join today pressed on the Drive tab's card (16:16): saved for today, the card gone",
		need = gate("WUBER HOUR card (Driver.ShowWuberHourCard, Drive.WuberHourOptedIn) and the tour's console_open", function(W)
			return fn(Dof(W), "ShowWuberHourCard") and fn(DRof(W), "WuberHourOptedIn") and haveTour("console_open")
		end),
		run = function(W, view)
			snapshotStart(W)
			local r = consoleAt(W, view, 16, 16, false, false)
			if r ~= true then return r end
			st = {}
			local card = cardOf(W)
			if not (card and card.joinBtn) then return "the Drive tab shows no WUBER HOUR card to press" end
			st.pressed, st.why = X.press(card.joinBtn)
			refresh(W)
			return true
		end,
		verify = function(W)
			local out, v = verdicts()
			local ch, day = char(W), call(W.RealmDay)
			v("hour join pressed", st.pressed, st.pressed and "Join today pressed (its own click)" or ("not pressed: " .. tostring(st.why)))
			v("hour join saved", ch and day ~= nil and ch.wuberHourJoinDay == day,
				("joined day %s, today %s, skip day %s"):format(tostring(ch and ch.wuberHourJoinDay), tostring(day), tostring(ch and ch.wuberHourSkipDay)))
			v("hour join opted in", DRof(W).WuberHourOptedIn() == true, "Drive.WuberHourOptedIn() = " .. tostring(DRof(W).WuberHourOptedIn()))
			local card = cardOf(W)
			v("hour join card gone", not shown(card), shown(card) and "the card is still on the Drive tab" or "the card is gone")
			local pop = popupApi(W)
			if pop and fn(pop, "wanted") then
				local want, why = pop.wanted()
				v("hour join no popup", want == false, "the pop-up: wanted " .. tostring(want) .. " (" .. tostring(why) .. ")")
			end
			return out
		end })
end

---------------------------------------------------------------------------
-- 3. 16:21 while selling: the status's 67s and tag without reopening, the Advertise flash (still under Reduce motion), the toast
---------------------------------------------------------------------------

local function fareText(W)
	local v = console(W)
	return v and v.fare and str(call(v.fare.text and v.fare.text.GetText, v.fare.text)) or textOf(v and v.fare) or ""
end
local function hasHourTag(W, t) return t:find(wlabel(W, "WUBER HOUR"), 1, true) ~= nil and t:find(money(W, WH_PRICE), 1, true) ~= nil end
local function noColour(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function playing(ag) return ag ~= nil and call(ag.IsPlaying, ag) == true end

do
	local st, nudgeSalt = {}, 0
	add({ id = "a291_hour_open", side = "driver", wait = 1, maxWait = 80,
		title = "WUBER HOUR at 4:20 while selling: the Drive status turns to 67s and WUBER HOUR by itself, Advertise flashes gold, the toast",
		need = gate("WUBER HOUR (Drive.WuberHourActive, Drive.CheckWuberHourNudge) and the tour's console_open", function(W)
			return fn(DRof(W), "WuberHourActive") and fn(DRof(W), "CheckWuberHourNudge") and haveTour("console_open")
		end),
		run = function(W, view)
			snapshotStart(W)
			nudgeSalt = nudgeSalt + 1
			st = { alerts = {}, t0 = L.Now(), flipped = false }
			local r = consoleAt(W, view, 16, 19, true, true, true, 30 + nudgeSalt)
			if r ~= true then return r end
			if type(W.db) == "table" then
				local wasRM = W.db.reduceMotion
				undo(function() W.db.reduceMotion = wasRM end)
				W.db.reduceMotion = false
				refresh(W)
			end
			if fn(W, "Sound") then shotStub(W, "Sound", function() end) end
			-- the 4:20 nudge's toast (DR.Alert: the tour holds it back) is noted here and shown for the picture
			shotStub(DRof(W), "Alert", function(text) st.alerts[#st.alerts + 1] = tostring(text) end)
			st.before = fareText(W)
			st.basePrice = char(W) and char(W).price or nil
			st.winWasShown = fn(W.UI, "IsShown") and W.UI.IsShown() == true
			return true
		end,
		ready = function(W)
			-- Let Wuber's 1 s clock see 16:19 ("pre") first so the transition works even if real realm time is 16:20-17:19.
			if not st.flipped then
				if (L.Now() - st.t0) < 1.0 then return false end
				clock.m = 21 -- 4:21: nothing redrawn by the Lab from here, the window stays open
				st.flipped = true
				st.flipAt = L.Now()
				return false
			end
			if hasHourTag(W, fareText(W)) then
				st.alone = st.alone or (L.Now() - st.flipAt)
				return true
			end
			return false
		end,
		verify = function(W)
			local out, v = verdicts()
			local DR = DRof(W)
			v("hour open active", DR.WuberHourActive() == true, "Drive.WuberHourActive() at 16:21, joined, selling: " .. tostring(DR.WuberHourActive()))
			local winStill = st.winWasShown and fn(W.UI, "IsShown") and W.UI.IsShown() == true
			v("hour open refresh", st.alone ~= nil and winStill, st.alone and ("the status said 67s and WUBER HOUR %.0f s after 4:20, window stayed open: %s"):format(st.alone, tostring(winStill))
				or ("the status did not change by itself in 75 s (before: \"%s\", now: \"%s\")"):format(short(noColour(st.before), 60), short(noColour(fareText(W)), 60)))
			if not st.alone then refresh(W) end
			local t = fareText(W)
			v("hour open status", hasHourTag(W, t), "Drive status: \"" .. short(noColour(t), 80) .. "\"")
			local ch = char(W)
			v("hour open price", (call(DR.EffectivePrice) or 0) == WH_PRICE and (ch and ch.price == st.basePrice),
				("Drive.EffectivePrice() = %s, saved base price = %s (was %s)"):format(tostring(call(DR.EffectivePrice)), tostring(ch and ch.price), tostring(st.basePrice)))
			local b = console(W) and console(W).advert
			local fl = b and b.whFlash
			v("hour open advert flash", shown(fl) and playing(b.whFlashAg), b and ("Advertise: gold layer %s, pulsing %s"):format(tostring(shown(fl)), tostring(playing(b.whFlashAg)))
				or "no Advertise pill")
			-- Reduce motion: a still gold highlight, no pulse
			if type(W.db) == "table" then
				W.db.reduceMotion = true
				refresh(W)
				fl = b and b.whFlash
				local a = fl and num(call(fl.GetAlpha, fl)) or 0
				v("hour open advert still", shown(fl) and not playing(b and b.whFlashAg) and a > 0.1,
					("Reduce motion on: gold layer %s, alpha %.2f, pulsing %s"):format(tostring(shown(fl)), a, tostring(playing(b and b.whFlashAg))))
				W.db.reduceMotion = false
				refresh(W)
			end
			-- the toast: the 4:20 nudge (shifted realm day keeps this repeatable in one session without consuming today's real nudge)
			if #st.alerts == 0 then call(DR.CheckWuberHourNudge) end
			local said = st.alerts[1]
			v("hour open toast", said ~= nil and said:find("WUBER HOUR", 1, true) ~= nil and said:find(money(W, WH_PRICE), 1, true) ~= nil,
				said and ("toast: \"" .. short(said, 120) .. "\"") or "no 4:20 toast fired")
			if said then showPreviewToast(W, said, "advert") end
			return out
		end })
end

---------------------------------------------------------------------------
-- 4. The advert line, built as Advertise builds it (never sent), and the 15-minute gap
---------------------------------------------------------------------------

do
	local st = {}
	add({ id = "a291_hour_advert", side = "driver",
		title = "WUBER HOUR advert: the line Advertise would post (English on every client) and the second press held by the 15-minute gap",
		need = gate("the advert (Driver.AdvertPlan, W.AdvertWait, W.ADVERT_GAP) and the tour's console_open", function(W)
			return fn(Dof(W), "AdvertPlan") and fn(W, "AdvertWait") and fn(W, "AdvertText") and num(W.ADVERT_GAP) and haveTour("console_open")
		end),
		run = function(W, view)
			snapshotStart(W)
			st = {}
			local r = consoleAt(W, view, 16, 21, true, true, true)
			if r ~= true then return r end
			local DR, D = DRof(W), Dof(W)
			-- the gap as it is (a real advert in the last 15 minutes holds this one too): taken away for the first press
			if type(W.db) == "table" then shotStub(W.db, "advertAt", nil) end
			if type(W.net) == "table" then shotStub(W.net, "advertNow", nil) end
			-- prove WUBER HOUR overrides even a custom driver advert template (restored by shotStub)
			if type(DR.db) == "table" then
				if type(DR.db.templates) == "table" then
					shotStub(DR.db.templates, "advert", "Custom non-WH advert")
				else
					shotStub(DR.db, "templates", { advert = "Custom non-WH advert" })
				end
			end
			st.dueBefore = fn(DR, "WuberHourAdvertDue") and (DR.WuberHourAdvertDue() == true) or nil
			local plan, why, wait = call(D.AdvertPlan)
			st.plan, st.why, st.wait = plan, why, wait
			st.text = type(plan) == "table" and plan.text or nil
			if not st.text then st.text, st.via = call(DR.AdvertText), "Drive.AdvertText (no channel to post in: " .. tostring(why) .. ")" end
			st.ownOk = not fn(W, "AdvertOwnText") or (type(st.text) == "string" and W.AdvertOwnText(st.text) ~= nil)
			-- the place as W.AdvertText names it
			local dest = call(DR.Dest) or ""
			if dest == "" and fn(W, "DestHere") then dest = call(W.DestHere) or "" end
			local d = fn(W, "CleanDest") and call(W.CleanDest, dest) or dest
			local p = fn(W, "ExactPlace") and call(W.ExactPlace, d) or nil
			if type(p) == "table" and p.name then d = p.name end
			st.place = d
			if d ~= "" and d ~= "Unknown" then
				st.want = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to " .. d .. " 67s"
			else
				st.want = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons 67s"
			end
			-- the second press: as if that line had just gone out (never calls SendChatMessage)
			W.db.advertAt = num(call(rawget(_G, "time")))
			st.wait2 = call(W.AdvertWait)
			local plan2, why2 = call(D.AdvertPlan)
			st.plan2, st.why2 = plan2, why2
			L.Log("auto", "WUBER HOUR advert (" .. tostring(call(rawget(_G, "GetLocale")) or "?") .. "): " .. tostring(st.text))
			showPreviewToast(W, st.text, "info") -- (the line, on screen for the picture, dismissed on PhotoReset)
			return true
		end,
		verify = function(W)
			local out, v = verdicts()
			v("hour advert line", st.text == st.want and st.ownOk and st.dueBefore ~= false,
				("built: \"%s\"%s; expected: \"%s\" (own=%s, due=%s)"):format(tostring(st.text), st.via and (" via " .. st.via) or "", st.want, tostring(st.ownOk), tostring(st.dueBefore)))
			v("hour advert english", type(st.text) == "string" and st.text:find("WUBER HOUR", 1, true) ~= nil and st.text:find("[\128-\255]") == nil,
				"locale " .. tostring(call(rawget(_G, "GetLocale")) or "?") .. ": the line is plain English")
			v("hour advert gap", W.ADVERT_GAP == 900, "W.ADVERT_GAP = " .. tostring(W.ADVERT_GAP))
			v("hour advert second press", st.plan2 == nil and st.why2 == "wait" and (num(st.wait2) or 0) > 0 and (num(st.wait2) or 0) <= W.ADVERT_GAP,
				("second press: plan %s, why %s, W.AdvertWait() = %s s"):format(st.plan2 and "given" or "none", tostring(st.why2), tostring(st.wait2)))
			return out
		end })
end

---------------------------------------------------------------------------
-- 5. The beacon and CFG carry WUBER HOUR and 67s, resent once at the change
---------------------------------------------------------------------------

do
	local st = {}
	add({ id = "a291_hour_beacon", side = "driver",
		title = "WUBER HOUR on the wire: Join today at 16:21 sends one beacon (field 33, 67s) and one CFG (field 17), nothing more",
		need = gate("WUBER HOUR on the wire (Drive.NetCheck, W.BeaconFor, Net.Beacons.beaconArgs, Drive.SendConfig) and the tour's console_open", function(W)
			local B = mod(W, "Net.Beacons")
			return fn(DRof(W), "NetCheck") and fn(W, "BeaconFor") and B and fn(B, "beaconArgs") and fn(DRof(W), "WuberHourJoinToday") and haveTour("console_open")
		end),
		run = function(W, view)
			snapshotStart(W)
			st = { beacons = 0, cfgs = 0, sent = {} }
			local r = consoleAt(W, view, 16, 21, false, true, true)
			if r ~= true then return r end
			local DR = DRof(W)
			local realCfg = realOf(DR, "SendConfig")
			-- counters in place of the senders the tour already holds back: nothing leaves
			local B = mod(W, "Net.Beacons")
			local function sigNow()
				local b = call(W.BeaconFor, nil)
				if type(b) ~= "table" then return "off" end
				return fn(B, "signature") and tostring(call(B.signature, b)) or tostring(b.wuberHour) .. ":" .. tostring(b.price)
			end
			-- (W.SendBeacon sends one D per change: a second call with the same signature inside its 5 s gap is held and dropped)
			shotStub(W, "SendBeacon", function()
				st.calls = (st.calls or 0) + 1
				local sig = sigNow()
				if sig ~= st.lastSig then st.beacons, st.lastSig = st.beacons + 1, sig end
				return true
			end)
			shotStub(DR, "SendConfig", function() st.cfgs = st.cfgs + 1 end)
			shotStub(DR, "Send", function(kind, ...) st.sent[#st.sent + 1] = { kind = kind, n = select("#", ...), ... } end)
			call(DR.NetCheck) -- (the selling stub's own change is heard first)
			st.beacons, st.cfgs, st.calls, st.lastSig = 0, 0, 0, sigNow()
			call(DR.WuberHourJoinToday)
			call(DR.NetCheck)
			call(DR.NetCheck)
			st.b = call(W.BeaconFor, nil)
			if type(st.b) == "table" then st.args = { call(mod(W, "Net.Beacons").beaconArgs, st.b) } end
			if type(realCfg) == "function" then
				st.sent = {}
				pcall(realCfg)
				for _, e in ipairs(st.sent) do if e.kind == "CFG" then st.cfg = e end end
			end
			refresh(W)
			return true
		end,
		verify = function(W)
			local out, v = verdicts()
			v("hour beacon once", st.beacons == 1, ("beacons with a new signature after Join today and two more checks: %d (W.SendBeacon asked %d times)"):format(st.beacons, st.calls or 0))
			v("hour cfg once", st.cfgs == 1, ("CFG sent at the change: %d"):format(st.cfgs))
			local b, a = st.b, st.args or {}
			v("hour beacon fields", type(b) == "table" and b.wuberHour == true and num(b.price) == WH_PRICE and a[33] == "1" and tostring(a[5]) == tostring(WH_PRICE),
				type(b) == "table" and ("beacon: wuberHour %s, price %s; D field 5 \"%s\", field 33 \"%s\""):format(tostring(b.wuberHour), tostring(b.price),
					tostring(a[5]), tostring(a[33])) or "no beacon (not selling to the network)")
			local cfg = st.cfg
			local ch = char(W)
			v("hour cfg fields", cfg ~= nil and cfg[17] == "1" and tostring(cfg[2]) == tostring(ch and ch.price),
				cfg and ("CFG field 17 \"%s\", field 2 (the saved price, never 67s) \"%s\""):format(tostring(cfg[17]), tostring(cfg[2])) or "no CFG built")
			return out
		end })
end

---------------------------------------------------------------------------
-- 6. The rider's side on the same account: a SAMPLE driver in WUBER HOUR
---------------------------------------------------------------------------

local function sample(W, base)
	local t0 = base and num(base.heard) or L.Now()
	return { name = SAMPLE_NAME, key = SAMPLE_KEY, dest = "Undercity", price = WH_PRICE, state = "open", team = 3, seats = 4, queue = 0,
		service = SAMPLE_SERVICE, heard = t0, ver = str(W.VERSION), badge = "star", wuberHour = true }
end
local function addSample(W)
	local ds = W.drivers
	if type(ds) ~= "table" then return false end
	local any
	for _, d in pairs(ds) do any = d break end
	shotStub(ds, SAMPLE_KEY, sample(W, any))
	return true
end
-- the top of a driver's row: the first shown text with their service (or name)
local function rowTop(W, d)
	for _, words in ipairs({ d.service, d.name }) do
		local fs = words and findText(winOf(W), words)
		if fs then return num(call(fs.GetTop, fs)) end
	end
	return nil
end

do
	add({ id = "a291_hour_ride_list", side = "rider",
		title = "WUBER HOUR on the Ride tab (16:21): a sample WUBER HOUR driver at the top of the list with the WUBER HOUR chip",
		need = gate("WUBER HOUR riders' rows (W.WuberHourWindow) and the tour's home", function(W) return fn(W, "WuberHourWindow") and haveTour("home") end),
		run = function(W, view)
			snapshotStart(W)
			local r = runOf("home")(W, view)
			if r ~= true then return r end
			if not fakeClock(16, 21) then return "no shot stub (L.PhotoKit)" end
			noPopup(W)
			if not addSample(W) then return "no driver list (W.drivers)" end
			if type(W.UI) == "table" and fn(W.UI, "Show") then pcall(W.UI.Show, "home") end
			refresh(W)
			return true
		end,
		verify = function(W)
			local out, v = verdicts()
			local mine = rowTop(W, W.drivers[SAMPLE_KEY])
			local higher = {}
			for k, d in pairs(W.drivers) do
				if k ~= SAMPLE_KEY and type(d) == "table" then
					local t = rowTop(W, d)
					if t and mine and t > mine + 1 then higher[#higher + 1] = tostring(d.service or d.name) end
				end
			end
			v("hour list top", mine ~= nil and #higher == 0, mine and (#higher == 0 and "the sample WUBER HOUR driver is the first row"
				or ("above it: " .. table.concat(higher, ", "))) or "the sample driver's row is not on screen")
			local chip = findText(winOf(W), wlabel(W, "WUBER HOUR"))
			v("hour list chip", chip ~= nil, chip and ("chip \"" .. tostring(call(chip.GetText, chip)) .. "\" on screen") or "no WUBER HOUR chip on the list")
			local blank = blankButtons(winOf(W))
			v("hour list buttons", #blank == 0, #blank == 0 and "every button on the Ride list has words" or ("buttons with no words: " .. table.concat(blank, ", ")))
			return out
		end })
end

add({ id = "a291_hour_confirm", side = "rider",
	title = "WUBER HOUR on the booking card (16:21): the sample driver's Confirm card with the WUBER HOUR banner",
	need = gate("WUBER HOUR booking banner and the tour's confirm (P.rider)", function(W) return fn(P, "rider") and haveTour("confirm") end),
	run = function(W, view)
		snapshotStart(W)
		local r = runOf("confirm")(W, view)
		if r ~= true then return r end
		if not fakeClock(16, 21) then return "no shot stub (L.PhotoKit)" end
		noPopup(W)
		if not addSample(W) then return "no driver list (W.drivers)" end
		return P.rider(W, "confirm", SAMPLE_KEY)
	end,
	verify = function(W)
		local out, v = verdicts()
		local banner = findText(winOf(W), wlabel(W, "67s cap · 2g 50s BALLER"))
		local badge = findText(winOf(W), wlabel(W, "WUBER HOUR"))
		v("hour confirm banner", banner ~= nil and badge ~= nil, banner and ("banner \"" .. tostring(call(banner.GetText, banner)) .. "\" with the chip")
			or "no WUBER HOUR banner on the Confirm card")
		local blank = blankButtons(winOf(W))
		v("hour confirm buttons", #blank == 0, #blank == 0 and "every button on Confirm has words" or ("buttons with no words: " .. table.concat(blank, ", ")))
		return out
	end })

do
	local function ballerBtn(W)
		local ss = type(W.UI) == "table" and type(W.UI.state) == "table" and W.UI.state.screens or {}
		for _, s in pairs(type(ss) == "table" and ss or {}) do
			if type(s) == "table" and type(s.ballerBtn) == "table" then return s.ballerBtn end
		end
		return nil
	end
	add({ id = "a291_hour_baller", side = "rider",
		title = "WUBER HOUR at the Pay card (16:21): BALLER MODE shows 5g struck through and 2g 50s, and flashes",
		need = gate("WUBER HOUR BALLER (W.BALLER_HOUR_TIP) and the tour's pay", function(W) return num(W.BALLER_HOUR_TIP) and haveTour("pay") end),
		run = function(W, view)
			snapshotStart(W)
			local r = runOf("pay")(W, view)
			if r ~= true then return r end
			if not fakeClock(16, 21) then return "no shot stub (L.PhotoKit)" end
			noPopup(W)
			if type(W.ride) ~= "table" then return "the tour's pay has no ride" end
			if type(W.db) == "table" then
				local wasRM = W.db.reduceMotion
				undo(function() W.db.reduceMotion = wasRM end)
				W.db.reduceMotion = false
			end
			shotStub(W.ride, "wuberHour", true)
			shotStub(W.ride, "price", WH_PRICE)
			refresh(W)
			return true
		end,
		ready = function(W) return shown(ballerBtn(W)) end,
		verify = function(W)
			local out, v = verdicts()
			local b = ballerBtn(W)
			if not shown(b) then
				v("hour baller", false, "no BALLER MODE button on the Pay card")
				return out
			end
			local old, new = textOf(b.whOld), textOf(b.whNew)
			v("hour baller prices", old == money(W, BALLER_OLD) and new == money(W, BALLER_NEW) and shown(b.whStrike),
				("old \"%s\" (struck through: %s), new \"%s\""):format(old, tostring(shown(b.whStrike)), new))
			v("hour baller flash", shown(b.whFlash) and playing(b.whFlashAg), ("gold layer %s, pulsing %s"):format(tostring(shown(b.whFlash)), tostring(playing(b.whFlashAg))))
			if type(W.db) == "table" and fn(b, "Paint") then
				W.db.reduceMotion = true
				pcall(b.Paint, b, b.on, true)
				local a = b.whFlash and num(call(b.whFlash.GetAlpha, b.whFlash)) or 0
				local animOff = not playing(b.whFlashAg)
				local flashStill = shown(b.whFlash) and a > 0.1
				local pricesKept = shown(b.whOld) and shown(b.whStrike) and shown(b.whNew)
				v("hour baller still", animOff and flashStill and pricesKept,
					("Reduce motion on: pulsing %s, gold layer %s (alpha %.2f), prices kept %s"):format(tostring(playing(b.whFlashAg)), tostring(shown(b.whFlash)), a, tostring(pricesKept)))
				W.db.reduceMotion = false
				pcall(b.Paint, b, b.on, true)
			end
			return out
		end })
end

---------------------------------------------------------------------------
-- 7. 18:00: everything WUBER HOUR is gone
---------------------------------------------------------------------------

add({ id = "a291_hour_after", side = "driver",
	title = "After WUBER HOUR (18:00, joined today, selling): no tag, the saved price back, no flash, no card, no pop-up",
	need = gate("WUBER HOUR (Drive.WuberHourActive) and the tour's console_open", function(W) return fn(DRof(W), "WuberHourActive") and haveTour("console_open") end),
	run = function(W, view)
		snapshotStart(W)
		return consoleAt(W, view, 18, 0, true, true, false)
	end,
	verify = function(W)
		local out, v = verdicts()
		local DR = DRof(W)
		local t = fareText(W)
		local ch = char(W)
		local base = math.max(num(W.MIN_PRICE) or 5000, num(ch and ch.price) or 0)
		v("hour after off", DR.WuberHourActive() == false and call(W.WuberHourWindow) == nil, "WuberHourActive " .. tostring(DR.WuberHourActive()) .. ", window " .. tostring(call(W.WuberHourWindow)))
		v("hour after status", not t:find(wlabel(W, "WUBER HOUR"), 1, true), "Drive status: \"" .. short(noColour(t), 80) .. "\"")
		v("hour after price", (call(DR.EffectivePrice) or 0) == base, ("Drive.EffectivePrice() %s, saved price %s"):format(tostring(call(DR.EffectivePrice)), tostring(base)))
		local b = console(W) and console(W).advert
		v("hour after flash", not shown(b and b.whFlash) and not playing(b and b.whFlashAg),
			("Advertise gold layer: %s, pulsing: %s"):format(tostring(shown(b and b.whFlash)), tostring(playing(b and b.whFlashAg))))
		v("hour after card", not shown(cardOf(W)), "the Drive tab's card: " .. tostring(shown(cardOf(W))))
		local pop = popupApi(W)
		if pop and fn(pop, "wanted") then
			local want, why = pop.wanted()
			v("hour after popup", want == false and not pop.shown(), "the pop-up: wanted " .. tostring(want) .. " (" .. tostring(why) .. "), shown " .. tostring(pop.shown()))
		end
		local beacon = call(W.BeaconFor, nil)
		v("hour after beacon", type(beacon) ~= "table" or (beacon.wuberHour ~= true and num(beacon.price) == base),
			"beacon wuberHour: " .. tostring(type(beacon) == "table" and beacon.wuberHour) .. ", price: " .. tostring(type(beacon) == "table" and beacon.price))
		return out
	end })

---------------------------------------------------------------------------
-- 8. Glass: each living skin at 0, 20 and 40 percent: the moving layers behind the cards, every label with words
---------------------------------------------------------------------------

do
	local function skins()
		local Wd = rawget(_G, "Wuber")
		local T = type(Wd) == "table" and Wd.Theme
		local S = type(T) == "table" and T.Skins
		local out = {}
		if type(S) == "table" and fn(S, "List") then
			local ok, list = pcall(S.List)
			for _, d in ipairs(ok and type(list) == "table" and list or {}) do
				if type(d) == "table" and type(d.id) == "string" then out[#out + 1] = d.id end
			end
		end
		return out
	end
	local saved
	local function putBack(W)
		if not saved or type(W) ~= "table" or type(W.Theme) ~= "table" then return end
		local s = saved
		saved = nil
		if type(W.db) == "table" then
			W.db.fx = s.fx
			W.db.reduceMotion = s.reduceMotion
			W.db.particleIntensity = s.particleIntensity
			if fn(W, "Fire") then
				pcall(W.Fire, "SETTINGS", "fx")
				pcall(W.Fire, "SETTINGS", "reduceMotion")
				pcall(W.Fire, "SETTINGS", "particleIntensity")
			end
		end
		if fn(W.Theme, "SetTheme") then pcall(W.Theme.SetTheme, s.theme) end
		if fn(W.Theme, "SetGlass") then pcall(W.Theme.SetGlass, s.glass) end
		if type(W.db) == "table" then W.db.glass = s.raw end
		local M = motionMod(W)
		if M and fn(M, "Refresh") then pcall(M.Refresh) end
	end
	local made = false
	local function make()
	if made then return end
	made = true
	local list = skins()
	if #list == 0 then list = { "?" } end -- (Wuber's skins not there: one row that says so)
	for _, id in ipairs(list) do
		for _, pct in ipairs({ 0, 20, 40 }) do
			add({ id = ("a291_glass_%s_%d"):format(id, pct), side = "rider", wait = 0.6,
				title = ("Glass %d%% under the living skin %s: the Ride tab's cards over the moving art, every label with words"):format(pct, id),
				need = gate("living skins with Glass (Theme.SetGlass, FX.Living.Motion) and the tour's home", function(W)
					return id ~= "?" and type(W.Theme) == "table" and fn(W.Theme, "SetTheme") and fn(W.Theme, "SetGlass") and motionMod(W) and haveTour("home")
				end),
				run = function(W, view)
					snapshotStart(W)
					local r = runOf("home")(W, view)
					if r ~= true then return r end
					local T = W.Theme
					if not saved then
						saved = {
							theme = fn(T, "ThemeId") and T.ThemeId() or "classic",
							glass = fn(T, "GlassSetting") and T.GlassSetting() or 20,
							raw = type(W.db) == "table" and W.db.glass or nil,
							fx = type(W.db) == "table" and W.db.fx or nil,
							reduceMotion = type(W.db) == "table" and W.db.reduceMotion or nil,
							particleIntensity = type(W.db) == "table" and W.db.particleIntensity or nil,
						}
					end
					undo(putBack)
					if type(W.db) == "table" then
						W.db.fx = "full"
						W.db.reduceMotion = false
						W.db.particleIntensity = "medium"
						if fn(W, "Fire") then
							pcall(W.Fire, "SETTINGS", "fx")
							pcall(W.Fire, "SETTINGS", "reduceMotion")
							pcall(W.Fire, "SETTINGS", "particleIntensity")
						end
					end
					T.SetGlass(pct)
					T.SetTheme(id)
					local M = motionMod(W)
					if M and fn(M, "Refresh") then pcall(M.Refresh) end
					refresh(W)
					return true
				end,
				verify = function(W)
					local out, v = verdicts()
					local T, M = W.Theme, motionMod(W)
					v("glass living", fn(T, "IsLiving") and T.IsLiving(id) == true, "skin " .. id .. " is a living skin: " .. tostring(fn(T, "IsLiving") and T.IsLiving(id)))
					local win = winOf(W)
					local hd = (M and M.phoneArt) or (win and win.wuberPhoneArt)
					local layers, on, rep = 0, 0, 0
					for _, lt in ipairs(type(hd) == "table" and type(hd.glassLayers) == "table" and hd.glassLayers or {}) do
						layers = layers + 1
						if shown(lt) then on = on + 1 end
						if lt.wuberWrap == "REPEAT" then rep = rep + 1 end
					end
					-- (version 3: the window itself is glass, and the moving layers are its own: Wuber's M.LivingGlass)
					local lg = fn(T, "GlassWindow") and T.GlassWindow() == true and win and win.wuberLivingGlass or nil
					if lg then
						local seen = 0
						for _, ps in ipairs(type(lg.pieces) == "table" and lg.pieces or {}) do
							local lt = ps[1]
							layers = layers + 1
							if shown(lt) and (num(call(lt.GetAlpha, lt)) or 0) > 0 then seen = seen + 1 end
						end
						v("glass backdrop", lg.on == true and layers > 0 and seen == layers and not (type(hd) == "table" and hd.glassOn),
							("%d%%: %d of %d moving layers shown in the glass window, the older backdrop %s"):format(pct, seen, layers,
								tostring(type(hd) == "table" and hd.glassOn)))
						local ui = type(W.UI) == "table" and type(W.UI.state) == "table" and W.UI.state or nil
						local card = (ui and type(ui.screens) == "table" and ui.screens.home) or (ui and ui.pages) or nil
						local under, over = num(call(win.GetFrameLevel, win)) or 0, card and num(call(card.GetFrameLevel, card)) or nil
						local range = fn(T, "LookRange") and T.LookRange("glass") or nil
						local want = range and math.max(range.from, math.min(range.to, pct)) or pct
						local gp = fn(T, "GlassPercent") and T.GlassPercent(id) or pct
						v("glass behind cards", (over == nil or under < over) and math.abs(gp - want) <= (range and range.step or 1)
							and math.abs((num(T.glassK) or 1) - (1 - gp / 100)) < 0.005,
							("asked %d%%, is %s%%, k=%.2f, the window's level %d, the cards' %s"):format(pct, tostring(gp), num(T.glassK) or -1, under, tostring(over)))
					elseif pct == 0 then
						v("glass backdrop", not (type(hd) == "table" and hd.glassOn) and not (type(hd) == "table" and shown(hd.glassFrame)),
							"0%: the moving layers are off (" .. on .. " of " .. layers .. " shown)")
					else
						v("glass backdrop", type(hd) == "table" and hd.glassOn == true and shown(hd.glassFrame) and on > 0,
							("%d%%: Glass on %s, the backdrop %s, %d of %d moving layers shown"):format(pct, tostring(type(hd) == "table" and hd.glassOn),
								tostring(type(hd) == "table" and shown(hd.glassFrame)), on, layers))
						-- Supports both Part B implementations: sheet glassBeds OR translucent cards over glassFrame between win and cards.
						local beds = M and M.glassBeds
						if type(beds) == "table" and #beds > 0 then
							local seen, lit = 0, 0
							for _, bd in ipairs(beds) do
								if shown(bd.host) then
									seen = seen + 1
									for _, lt in ipairs(type(bd.layers) == "table" and bd.layers or {}) do
										if shown(lt) and (num(call(lt.GetAlpha, lt)) or 0) > 0 then lit = lit + 1 break end
									end
								end
							end
							v("glass behind cards", seen > 0 and lit == seen, ("%d sheets on screen, %d with the moving layers under their cards"):format(seen, lit))
						else
							local win = winOf(W)
							local ui = type(W.UI) == "table" and type(W.UI.state) == "table" and W.UI.state or nil
							local cardLayer = (ui and type(ui.screens) == "table" and ui.screens.home) or (ui and ui.pages) or nil
							local winLvl = num(call(win and win.GetFrameLevel, win)) or 0
							local gfLvl = num(call(hd and hd.glassFrame and hd.glassFrame.GetFrameLevel, hd and hd.glassFrame)) or 0
							local cardLvl = cardLayer and num(call(cardLayer.GetFrameLevel, cardLayer)) or nil
							local gp = fn(T, "GlassPercent") and T.GlassPercent(id) or pct
							local wantK = 1 - pct / 100
							local kOk = math.abs((num(T.glassK) or 1) - wantK) < 0.005
							local behindOk = gp == pct and kOk and gfLvl > winLvl and (cardLvl == nil or gfLvl < cardLvl) and on >= 3 and rep >= 3
							v("glass behind cards", behindOk, ("pct=%s k=%.2f lvl=%d(win=%d,cards=%s) shown=%d repeat=%d"):format(
								tostring(gp), num(T.glassK) or -1, gfLvl, winLvl, tostring(cardLvl), on, rep))
						end
					end
					local blank = blankButtons(winOf(W))
					v("glass labels", #blank == 0, #blank == 0 and "every button on the Ride tab has words" or ("buttons with no words: " .. table.concat(blank, ", ")))
					return out
				end,
				afterShot = function() putBack(L.W()) end }, "a291_glow_1")
		end
	end
	end
	-- (the skin registry is complete once Wuber has logged in; the Auto check reads its rows when it starts)
	if L.OnLogin then L.OnLogin(make) end
	L.Auto291Glass = make
end

---------------------------------------------------------------------------
-- 9. GLOW UP: your own glow while selling after 1, 3 and SUPERNOVA (the DRIVE_PAID events of the earlier /run test)
---------------------------------------------------------------------------

do
	local st = {}
	local function glowMod(W) return mod(W, "Drive.Glow") end
	local function repaint(W)
		local DR = DRof(W)
		local tier = DR and call(DR.GlowTierNow) or 0
		if fn(W, "Fire") then pcall(W.Fire, "DRIVE_GLOW", tier or 0, st.fake or 0, "setting") end
		local Pl = type(W.Plates) == "table" and W.Plates
		if Pl and fn(Pl, "GlowSweep") then pcall(Pl.GlowSweep) end
	end
	for _, v0 in ipairs({ { "1", 1, 1, 1 }, { "3", 3, 2, 3 }, { "supernova", 10, 4, 10 } }) do
		local tag, rides, wantTier, wantBars = v0[1], v0[2], v0[3], v0[4]
		add({ id = "a291_glow_" .. tag, side = "driver", wait = 0.6,
			title = ("GLOW UP while selling: your own glow after %s"):format(tag == "supernova" and "SUPERNOVA (10 tipped rides)" or (tag .. " tipped ride" .. (rides > 1 and "s" or ""))),
			need = gate("GLOW UP (Drive.GlowInfo, Drive.Glow) and the tour's console_open", function(W)
				return fn(DRof(W), "GlowInfo") and glowMod(W) and haveTour("console_open")
			end),
			run = function(W, view)
				snapshotStart(W)
				local r = runOf("console_open")(W, view)
				if r ~= true then return r end
				if not selling(W) then return "no Drive module" end
				local ch = char(W)
				if not ch then return "no character data (W.Char)" end
				local DR, G = DRof(W), glowMod(W)
				local before = L.PhotoSnapshot and L.PhotoSnapshot(ch.glow) or nil
				local raw = ch.glow
				local savedDb = type(W.db) == "table" and {
					glowMine = W.db.glowMine, plates = W.db.plates, fx = W.db.fx,
					reduceMotion = W.db.reduceMotion, xmasHat = W.db.xmasHat,
				} or nil
				if fn(W, "Sound") then shotStub(W, "Sound", function() end) end
				if type(W.FX) == "table" and fn(W.FX, "Play") then shotStub(W.FX, "Play", function() end) end
				st = {}
				undo(function()
					ch.glow = raw
					if before and L.PhotoRestore then pcall(L.PhotoRestore, before) end
					if savedDb and type(W.db) == "table" then
						for k, val in pairs(savedDb) do W.db[k] = val end
					end
					if type(G.rides) == "table" then for i = 1, 10 do G.rides["sample rider " .. i] = nil end end
					if DR and type(DR.customers) == "table" then for i = 1, 10 do DR.customers["sample rider " .. i] = nil end end
				end)
				-- Sweep AFTER PhotoReset's shotUnstub restores DR.Selling, so GlowSelf hides cleanly even on a single-row run.
				postUndo(function(Wn) repaint(Wn or L.W()) end)
				if type(W.db) == "table" then
					W.db.glowMine = true
					W.db.plates = true
					W.db.fx = "full"
					W.db.reduceMotion = false
					W.db.xmasHat = false
				end
				ch.glow = nil
				if type(G.rides) == "table" then for i = 1, 10 do G.rides["sample rider " .. i] = nil end end
				for i = 1, rides do
					-- name, copper, tip, cashierKey, mine, how, price: a traded 67s fare with a 20s tip, not this window's own trade
					W.Fire("DRIVE_PAID", "Sample Rider " .. i, 8700, 2000, nil, false, "t", WH_PRICE)
				end
				st.fake = wantTier
				local Pl = type(W.Plates) == "table" and W.Plates
				if Pl and fn(Pl, "GlowSweep") then pcall(Pl.GlowSweep) end
				refresh(W)
				return true
			end,
			verify = function(W)
				local out, v = verdicts()
				local info = DRof(W).GlowInfo() or {}
				local okT = (tonumber(info.tier) or 0) == wantTier and (wantTier == 4 and info.nova == true or (tonumber(info.bars) or 0) == wantBars)
				v("glow " .. tag, okT, ("after %d tipped rides: tier %s, bars %s%s"):format(rides, tostring(info.tier), tostring(info.bars), info.nova and ", SUPERNOVA" or ""))
				local Pl = type(W.Plates) == "table" and W.Plates
				if Pl and fn(Pl, "GlowSelf") then
					local self = Pl.GlowSelf()
					v("glow " .. tag .. " over your head", self ~= nil and (self.tier == wantTier or self.tier == nil),
						self and ("your own glow shows over your head (tier " .. tostring(self.tier) .. ")")
						or "no glow over your head (camera, an instance or the setting can hide it)",
						self and "pass" or "info")
				end
				local chip = console(W) and console(W).glowChip
				if shown(chip) then
					local ct = textOf(chip)
					v("glow " .. tag .. " chip", ct ~= "", "glow chip: \"" .. short(ct, 40) .. "\"")
				end
				return out
			end })
	end
end

---------------------------------------------------------------------------
-- 10. What's new 2.9.1: every label with words (job 5815's blank Read more)
---------------------------------------------------------------------------

for _, v0 in ipairs({ { "a291_whatsnew_card", false, "What's new 2.9.1: the small update card, every label with words (Read more)" },
	{ "a291_whatsnew_list", true, "What's new 2.9.1 opened: the lines and Got it, every label with words" } }) do
	local id, expanded, title = v0[1], v0[2], v0[3]
	add({ id = id, side = "rider", title = title,
		need = gate("the What's new card for 2.9.1 (UI.WhatsNew.NOTES)", function(W)
			local N = news(W)
			return N and fn(N, "Show") and type(N.NOTES) == "table" and N.NOTES["2.9.1"] ~= nil and haveTour("home")
		end),
		run = function(W, view)
			snapshotStart(W)
			local r = runOf("home")(W, view)
			if r ~= true then return r end
			local N = news(W)
			if type(W.db) == "table" then
				shotStub(W.db, "newsSeen", W.db.newsSeen)
				shotStub(W.db, "newsCard", W.db.newsCard)
			end
			local Coach = mod(W, "UI.Coach")
			if Coach and fn(Coach, "stopCoachForNow") then pcall(Coach.stopCoachForNow) end
			undo(function() pcall(N.Hide) end)
			if not N.Show("2.9.1", expanded) then return "the What's new card did not show (no room beside the window)" end
			return true
		end,
		ready = function() return shown(rawget(_G, "WuberNewsCard")) end,
		verify = function(W)
			local out, v = verdicts()
			local N = news(W)
			local note = N and type(N.NOTES) == "table" and N.NOTES["2.9.1"]
			local noteOk = type(note) == "table" and (str(note.title) or ""):gsub("%s", "") ~= "" and #note >= 1
			if noteOk then
				for _, ln in ipairs(note) do
					if (str(ln) or ""):gsub("%s", "") == "" then noteOk = false break end
				end
			end
			local c = rawget(_G, "WuberNewsCard")
			if not shown(c) then
				v("whatsnew shows", false, "the card is not on screen")
				return out
			end
			local list = collect(c)
			local words = {}
			for _, e in ipairs(list) do if e.text ~= "" then words[#words + 1] = short(e.text, 40) end end
			local blank = blankButtons(c)
			v("whatsnew buttons", #blank == 0, #blank == 0 and "every button has words" or ("buttons with no words: " .. table.concat(blank, ", ")))
			local want = 3 -- (the title, the words, the button: Read more, or Got it when opened)
			local extraOk = true
			if expanded then
				local all = textOf(c)
				extraOk = noteOk and all:find("2.9.1", 1, true) ~= nil and (all:find("WUBER HOUR", 1, true) ~= nil or all:find(wlabel(W, "WUBER HOUR"), 1, true) ~= nil)
			end
			v("whatsnew words", #words >= want and extraOk,
				#words .. " labels with words (noteOk=" .. tostring(noteOk) .. "): " .. table.concat(words, " | "))
			return out
		end,
		afterShot = function(W) local N = news(W or L.W()) if N then pcall(N.Hide) end end })
end

---------------------------------------------------------------------------
-- 10b. (2.9.3) Request overlay stays on top after WuberFrame:Raise() in FULLSCREEN_DIALOG
---------------------------------------------------------------------------

do
	local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
	local st = {}
	local function above(a, b)
		if not (a and b and shown(a) and shown(b)) then return false end
		local ra = STRATA[str(call(a.GetFrameStrata, a)) or ""] or 0
		local rb = STRATA[str(call(b.GetFrameStrata, b)) or ""] or 0
		if ra ~= rb then return ra > rb end
		return (num(call(a.GetFrameLevel, a)) or 0) > (num(call(b.GetFrameLevel, b)) or 0)
	end
	add({ id = "a293_request_raised", side = "rider",
		title = "Request overlay stays clickable after WuberFrame:Raise() in FULLSCREEN_DIALOG (hands-off, sender stubbed)",
		need = gate("UI.RequestButtonState, UI.Raise, WuberRequestButton, and the tour's confirm (P.rider)", function(W)
			return fn(P, "rider") and haveTour("confirm") and fn(W.UI, "RequestButtonState") and fn(W.UI, "Raise")
		end),
		run = function(W, view)
			snapshotStart(W)
			st = { toasts = {} }
			local r = runOf("confirm")(W, view)
			if r ~= true then return r end
			noPopup(W)
			if not addSample(W) then return "no driver list (W.drivers)" end
			local rc = P.rider(W, "confirm", SAMPLE_KEY)
			if rc ~= true then return rc end
			local ui = type(W.UI) == "table" and type(W.UI.state) == "table" and W.UI.state or nil
			local win = ui and ui.win or nil
			if not win then return "no WuberFrame" end
			local wasOver, wasMiss = ui.overOptions, ui.requestMiss
			undo(function()
				ui.overOptions = wasOver
				ui.requestMiss = wasMiss
				if fn(W.UI, "Raise") then pcall(W.UI.Raise) end
			end)
			-- Capture toasts and stub every sender so nothing leaves the game
			local realToast = realOf(W.UI, "Toast")
			shotStub(W.UI, "Toast", function(t, ...)
				st.toasts[#st.toasts + 1] = tostring(t)
				if type(realToast) == "function" then return realToast(t, ...) end
			end)
			shotStub(W, "RequestRide", function() st.rideCalled = true return nil end)
			shotStub(W, "RequestMacro", function() return nil end)
			local wm = rawget(_G, "WorldMapFrame")
			local function checkPhase(label, mapOpen)
				if wm and type(wm.IsShown) == "function" then
					shotStub(wm, "IsShown", function() return mapOpen end)
				end
				ui.overOptions = mapOpen and true or nil
				call(W.UI.Raise)
				if fn(win, "Raise") then pcall(win.Raise, win) end
				if fn(W.UI, "SyncSecure") then pcall(W.UI.SyncSecure) end
				local b = rawget(_G, "WuberRequestButton")
				local scr = ui.screens and ui.screens.confirm or nil
				local pill = scr and scr.request or nil
				local pState, pWhy = call(W.UI.RequestButtonState)
				local pAbovePill = above(b, pill)
				local pAboveWin = above(b, win)
				if not pAbovePill and pill and X and X.press then
					X.press(pill) -- reproduces "One moment - click Request again" if covered
				elseif b then
					-- Hands-off overlay click path (no real macrotext / whisper, zero taint)
					local pre = call(b.GetScript, b, "PreClick")
					local post = call(b.GetScript, b, "PostClick")
					if type(pre) == "function" then pcall(pre, b, "LeftButton", false) end
					pcall(b.SetAttribute, b, "macrotext", "")
					if type(post) == "function" then pcall(post, b, "LeftButton", false) end
				end
				return {
					label = label,
					state = pState,
					why = pWhy,
					abovePill = pAbovePill,
					aboveWin = pAboveWin,
					line = fn(W.UI, "RequestButtonLine") and call(W.UI.RequestButtonLine) or "",
					bStrata = b and str(call(b.GetFrameStrata, b)) or "?",
					bLevel = b and num(call(b.GetFrameLevel, b)) or -1,
					wStrata = str(call(win.GetFrameStrata, win)) or "?",
					wLevel = num(call(win.GetFrameLevel, win)) or -1,
				}
			end
			st.closed = checkPhase("map closed", false)
			st.open = checkPhase("map open", true)
			st.state, st.why = st.open.state, st.open.why
			st.abovePill = st.open.abovePill and st.closed.abovePill
			st.aboveWin = st.open.aboveWin and st.closed.aboveWin
			st.line = st.open.line
			st.bStrata, st.bLevel = st.open.bStrata, st.open.bLevel
			st.wStrata, st.wLevel = st.open.wStrata, st.open.wLevel
			return true
		end,
		verify = function(W)
			local out, v = verdicts()
			local again = wlabel(W, "One moment - click Request again")
			local sawAgain = false
			for _, t in ipairs(st.toasts or {}) do
				if t == again then sawAgain = true end
			end
			local closedReady = st.closed and st.closed.state == "ready"
			local openReady = st.open and st.open.state == "ready"
			v("request state ready (map open & closed)", closedReady and openReady,
				("closed=%s(%s) open=%s(%s); line: %s"):format(
					tostring(st.closed and st.closed.state), tostring(st.closed and st.closed.why),
					tostring(st.open and st.open.state), tostring(st.open and st.open.why),
					tostring(st.line)))
			v("request overlay above window", st.abovePill and st.aboveWin, ("WuberRequestButton %s/%d vs WuberFrame %s/%d"):format(tostring(st.bStrata), st.bLevel or -1, tostring(st.wStrata), st.wLevel or -1))
			v("request no retry toast", not sawAgain, sawAgain and ("saw \"" .. again .. "\"") or ("no retry toast (" .. table.concat(st.toasts or {}, " | ") .. ")"))
			return out
		end })
end

---------------------------------------------------------------------------
-- 11. Last: everything is back (the clock, selling, the theme, Glass, Reduce motion, the advert clock, GLOW UP, the answers)
---------------------------------------------------------------------------

add({ id = "a291_zz_put_back", side = "rider",
	title = "After the 2.9.1 rows: the realm clock, selling, the theme, Glass, Reduce motion, the advert clock, GLOW UP and the WUBER HOUR answers are your own again",
	need = gate("the tour's home", function() return haveTour("home") end),
	run = function(W, view) return runOf("home")(W, view) end,
	verify = function(W)
		local out, v = verdicts()
		if not start then
			v("put back", true, "no 2.9.1 row ran before this one", "skip")
			return out
		end
		local T, ch = W.Theme, char(W)
		local bad = {}
		if rawget(_G, "GetGameTime") ~= start.gt then bad[#bad + 1] = "GetGameTime" end
		if rawget(_G, "GetServerTime") ~= start.st then bad[#bad + 1] = "GetServerTime" end
		if W.RealmClock ~= start.rc then bad[#bad + 1] = "Wuber's realm clock (W.RealmClock)" end
		if DRof(W) and DRof(W).Selling ~= start.selling then bad[#bad + 1] = "Drive.Selling" end
		if fn(T, "ThemeId") and T.ThemeId() ~= start.theme then bad[#bad + 1] = "theme " .. tostring(T.ThemeId()) .. " (was " .. tostring(start.theme) .. ")" end
		if type(W.db) == "table" then
			if W.db.glass ~= start.glass then bad[#bad + 1] = "Glass " .. tostring(W.db.glass) .. " (was " .. tostring(start.glass) .. ")" end
			if W.db.fx ~= start.fx then bad[#bad + 1] = "fx" end
			if W.db.particleIntensity ~= start.particleIntensity then bad[#bad + 1] = "particleIntensity" end
			if W.db.reduceMotion ~= start.reduce then bad[#bad + 1] = "Reduce motion" end
			if W.db.glowMine ~= start.glowMine then bad[#bad + 1] = "glowMine" end
			if W.db.plates ~= start.plates then bad[#bad + 1] = "plates" end
			if W.db.xmasHat ~= start.xmasHat then bad[#bad + 1] = "xmasHat" end
			if W.db.advertAt ~= start.advertAt then bad[#bad + 1] = "the advert clock" end
		end
		if ch then
			if ch.glow ~= start.glowRaw then bad[#bad + 1] = "GLOW UP (another table)" end
			for _, k in ipairs(WH_KEYS) do if ch[k] ~= start.wh[k] then bad[#bad + 1] = k end end
		end
		v("put back", #bad == 0, #bad == 0 and "all your own again (WuberDB as a whole is put back by the tour at the very end too)" or ("not back: " .. table.concat(bad, ", ")))
		start = nil
		return out
	end })

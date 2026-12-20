-- 2.9.1 WUBER HOUR refresh: when the realm clock crosses 16:15, 16:20 or 17:20 with no other action, every surface
-- that shows the hour updates within one tick (the price did not change until Settings was opened and closed), and the
-- driver's beacon goes out once per change, never a flood. A /reload during the hour starts in the right state.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local SRV = 1797783600 -- 16:20 UTC on 20 Dec 2026

local function setClock(c, h, m)
	local srv = SRV + ((h * 60 + m) - 980) * 60
	c.env.GetGameTime = function() return h, m end
	c.env.GetServerTime = function() return srv end
end

local function makeDriver(w, name)
	local d = T.driver(w, name, { price = 10000, dest = "Undercity" })
	T.settle(w)
	d.W.Char().price = 10000
	d.W.Char().dest = "Undercity"
	if d.W.Driver and d.W.Driver.SetOnline then d.W.Driver.SetOnline(true) end
	w:advance(1)
	return d
end

local function openDrive(w, d)
	local W = d.W
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(0.5)
	return W.Driver.ui and W.Driver.ui.console
end

local function fareText(v) return (v and v.fare and v.fare.text and v.fare.text:GetText()) or "" end
local function shown(f) return f ~= nil and f:IsShown() == true end

test("wuberhour refresh: crossing 16:15, 16:20 and 17:20 updates the Drive tab within one tick, beacon once per change", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Tick Lock")
	local W, DR = d.W, d.W.Drive
	setClock(d, 16, 10)
	local v = openDrive(w, d)
	ok(v ~= nil and v.fare ~= nil, "driver console with its fare pill")
	w:advance(2)

	local fired = {}
	W.Listen("WUBER_HOUR_CHANGED", function(old, new) fired[#fired + 1] = tostring(old) .. ">" .. tostring(new) end)

	-- 16:15, nothing else done: the 4:15 card shows by itself
	setClock(d, 16, 15)
	w:advance(1.5)
	eq(table.concat(fired, ","), "nil>pre", "one WUBER_HOUR_CHANGED nil -> pre")
	ok(shown(v.wuberHourCard), "the 4:15 card shows within one tick, with no other action")
	ok(fareText(v):find("1g", 1, true) ~= nil, "16:15 fare still 1g: " .. fareText(v))

	DR.WuberHourJoinToday()
	w:advance(6) -- let the join's own redraw and beacon settle

	-- count the D messages that really go out (W.SendBeacon may be called more than once and hold a send)
	local sent = 0
	-- stub: real W.SendChannel(kind, ...) queues the message on the Wuber channel and returns nothing useful here; this wrapper
	-- only counts the D messages and passes every call through, since the fake game keeps no per-kind count of channel sends
	local send = W.SendChannel
	W.SendChannel = function(kind, ...)
		if kind == "D" then sent = sent + 1 end
		return send(kind, ...)
	end
	local cfgs = 0
	local sendCfg = DR.SendConfig
	DR.SendConfig = function(...) cfgs = cfgs + 1; return sendCfg(...) end

	-- 16:20, nothing else done: 67s + WUBER HOUR tag and one beacon
	setClock(d, 16, 20)
	w:advance(1.5)
	eq(fired[#fired], "pre>active", "WUBER_HOUR_CHANGED pre -> active")
	local txt = fareText(v)
	ok(txt:find("67s", 1, true) ~= nil, "16:20 fare shows 67s within one tick: " .. txt)
	ok(txt:find("WUBER HOUR", 1, true) ~= nil, "16:20 fare shows the WUBER HOUR tag: " .. txt)
	eq(sent, 1, "one D goes out at once at 16:20")
	eq(W.DriverBeacon().wuberHour, true, "the beacon says WUBER HOUR")
	eq(W.DriverBeacon().price, 6700, "the beacon carries 67s")
	w:advance(4)
	eq(sent, 1, "one beacon for the change, not a flood")
	ok(cfgs <= 1, "at most one CFG for the change, got " .. cfgs)

	-- 17:20, nothing else done: back to 1g, tag gone, one beacon
	sent, cfgs = 0, 0
	setClock(d, 17, 20)
	w:advance(1.5)
	eq(fired[#fired], "active>nil", "WUBER_HOUR_CHANGED active -> nil")
	txt = fareText(v)
	ok(txt:find("1g", 1, true) ~= nil, "17:20 fare back to 1g within one tick: " .. txt)
	eq(txt:find("WUBER HOUR", 1, true) ~= nil, false, "17:20 fare has no WUBER HOUR tag")
	eq(sent, 1, "one D goes out at once at 17:20")
	eq(W.DriverBeacon().wuberHour, nil, "the beacon no longer says WUBER HOUR")
	w:advance(4)
	eq(sent, 1, "one beacon for the end, not a flood")
	ok(cfgs <= 1, "at most one CFG for the end, got " .. cfgs)
	eq(#fired, 3, "exactly three changes fired: " .. table.concat(fired, ","))

	-- no change, no event: a quiet minute fires nothing
	w:advance(60)
	eq(#fired, 3, "no WUBER_HOUR_CHANGED while the window stays the same")

	W.SendChannel, DR.SendConfig = send, sendCfg
	T.clean(w)
end)

test("wuberhour refresh: the rider window redraws by itself when the hour starts and ends", function()
	local w = T.newWorld()
	local r = T.rider(w, "Tick Rider")
	T.settle(w)
	setClock(r, 16, 19)
	r.W.UI.Toggle(true)
	w:advance(2)
	local UI = r.W.UI
	local refreshes = 0
	local refresh = UI.Refresh
	-- stub: real UI.Refresh(soon) marks the window dirty and returns nothing; this wrapper only counts the asks and passes
	-- them through, since a redraw that finds nothing new leaves no trace the fake game can read
	UI.Refresh = function(...) refreshes = refreshes + 1; return refresh(...) end
	setClock(r, 16, 20)
	w:advance(1.5)
	ok(refreshes >= 1, "the rider window was asked to redraw at 16:20")
	refreshes = 0
	setClock(r, 17, 20)
	w:advance(1.5)
	ok(refreshes >= 1, "the rider window was asked to redraw at 17:20")
	UI.Refresh = refresh
	T.clean(w)
end)

test("wuberhour refresh: the 4:15 pop-up comes at once when the clock crosses 16:15", function()
	local w = T.newWorld()
	local ver = dofile(T.dir .. "/lib/srctext.lua").release()
	local d = T.driver(w, "Pop Lock", { saved = { Wuber = { coach = true, newsSeen = ver, sizeAsked = true } } })
	T.settle(w)
	local ch = d.W.Char()
	ch.wuberHourAuto, ch.wuberHourJoinDay, ch.wuberHourSkipDay, ch.wuberHourPopDay = false, 0, 0, 0
	local Mod = d.W.Mod("UI.WhatsNew")
	setClock(d, 16, 10)
	w:advance(12)
	ok(not Mod.HourShown(), "no pop-up before 4:15pm")
	setClock(d, 16, 15)
	w:advance(1.5)
	ok(Mod.HourShown(), "the pop-up shows within one tick of 4:15pm, not at the next 5 s poll")
	T.clean(w)
end)

test("wuberhour refresh: a /reload during the hour starts in the right state", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Reload Lock")
	d.W.Drive.WuberHourSetAuto(true)
	setClock(d, 16, 30)
	w:advance(2)
	local d2 = w:reload(d)
	setClock(d2, 16, 31)
	T.settle(w)
	w:advance(2)
	local v = openDrive(w, d2)
	local txt = fareText(v)
	ok(txt:find("67s", 1, true) ~= nil, "after /reload in the hour the fare shows 67s: " .. txt)
	ok(txt:find("WUBER HOUR", 1, true) ~= nil, "after /reload the WUBER HOUR tag shows: " .. txt)
	eq(d2.W.DriverBeacon().wuberHour, true, "after /reload the beacon says WUBER HOUR")
	eq(d2.W.DriverBeacon().price, 6700, "after /reload the beacon carries 67s")
	T.clean(w)
end)

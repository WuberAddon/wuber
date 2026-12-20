-- 2.9.1 WUBER HOUR pop-up (UI.WhatsNew, the "WUBER HOUR card" section): at 4:15pm realm time a small card on screen,
-- with the Wuber window closed, for a Warlock who can drive and has not answered today; never a Mage, a helper, raid mode or
-- "every day"; it waits in combat and shows after; Join today / Not today / Every day / the x each answer once; once a day;
-- never together with the Drive console's own card; every label visible (text, a font, alpha, contrast).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local SRC = dofile(T.dir .. "/lib/srctext.lua")
local VER = SRC.release()

local SRV = 1797783300 -- 2026-12-20 16:15:00 UTC
local function clock(c, h, m, srv)
	c.env.GetGameTime = function() return h, m end
	c.env.GetServerTime = function() return srv or SRV end
end

local function saved() return { Wuber = { coach = true, newsSeen = VER, sizeAsked = true } } end

local function lock(w, opts)
	opts = opts or {}
	local d = T.driver(w, opts.name or "Hour Lock", { saved = opts.saved or saved() })
	T.settle(w)
	local ch = d.W.Char()
	ch.wuberHourAuto, ch.wuberHourJoinDay, ch.wuberHourSkipDay, ch.wuberHourPopDay = false, 0, 0, 0
	return d, d.W.Mod("UI.WhatsNew")
end

local function up(Mod)
	local c = Mod.HourShown() and Mod.HourCard() or nil
	return c and H.visible(c) and c or nil
end

local function lum(r, g, b)
	local function ch(v) v = tonumber(v) or 0 return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)
end
local function contrast(a, b)
	local la, lb = lum(a[1], a[2], a[3]), lum(b[1], b[2], b[3])
	if la < lb then la, lb = lb, la end
	return (la + 0.05) / (lb + 0.05)
end

-- a label is really there: shown, words, a font, not see-through, readable on what is behind it
local function readable(W, fs, want, bgToken, what)
	ok(H.visible(fs), what .. ": shown")
	eq(fs:GetText(), want, what .. ": its words")
	local font, size = fs:GetFont()
	ok(type(font) == "string" and font ~= "" and (tonumber(size) or 0) > 0, what .. ": has a font (" .. tostring(font) .. ", " .. tostring(size) .. ")")
	ok((tonumber(fs:GetAlpha()) or 0) > 0.5, what .. ": not faded out")
	local r, g, b, a = fs:GetTextColor()
	ok((tonumber(a) or 1) > 0.5, what .. ": its colour is not see-through")
	local cr = contrast({ r, g, b }, { W.Theme.RGB(bgToken) })
	ok(cr >= 3, what .. (": contrast %.2f to 1 against %s"):format(cr, bgToken))
end

test("wuberhour popup: shows at 16:15 for a Warlock with the window closed, every label readable", function()
	local w = T.newWorld()
	local d, Mod = lock(w)
	local W = d.W
	clock(d, 15, 50)
	w:advance(12)
	ok(not up(Mod), "not before 4:15pm")
	clock(d, 16, 15)
	w:advance(6)
	local c = up(Mod)
	ok(c, "the pop-up shows within a few seconds of 4:15pm")
	if not c then T.clean(w) return end
	ok(not (W.UI.IsShown and W.UI.IsShown()), "the Wuber window stays closed")
	eq(c:GetParent(), d.env.UIParent, "a card of its own on the screen, not inside the window")
	readable(W, c.title, "WUBER HOUR at 4:20", "panel", "the title")
	readable(W, c.line, "67s summons for an hour, and riders see you first.", "panel", "the line")
	readable(W, c.join.label, "Join today", W.Theme.PILL_STYLES[c.join.style].bg, "Join today")
	readable(W, c.skip.label, "Not today", "panel", "Not today")
	readable(W, c.every.label, "Every day", "panel", "Every day")
	ok(H.visible(c.close), "the x")
	eq(W.Char().wuberHourPopDay, W.RealmDay(), "today's showing is saved")
	T.clean(w)
end)

test("wuberhour popup: also when first seen during the hour, never after 17:20", function()
	local w = T.newWorld()
	local d, Mod = lock(w)
	clock(d, 16, 45, SRV + 1800)
	w:advance(12)
	ok(up(Mod), "16:45, not answered: it shows")
	clock(d, 17, 20, SRV + 3900)
	w:advance(6)
	ok(not up(Mod), "17:20: gone")
	T.clean(w)
end)

test("wuberhour popup: never for a Mage, a helper, raid mode, every day on or an answered day", function()
	local w = T.newWorld()
	local m = T.rider(w, "Hour Mage", { class = "MAGE", saved = saved() })
	T.settle(w)
	clock(m, 16, 15)
	w:advance(12)
	ok(not up(m.W.Mod("UI.WhatsNew")), "never a Mage")
	T.clean(w)

	local cases = {
		-- stub: real DR.Role() says "helper" for a non-Warlock in a Warlock's crew; this world's Warlock is always a "driver", so the role is forced
		{ "a helper", function(W) W.Drive.Role = function() return "helper" end end },
		{ "raid mode", function(W) W.Drive.SetMode("raid") end },
		{ "every day on", function(W) W.Char().wuberHourAuto = true end },
		{ "joined today", function(W) W.Char().wuberHourJoinDay = W.RealmDay() end },
		{ "skipped today", function(W) W.Char().wuberHourSkipDay = W.RealmDay() end },
	}
	for _, k in ipairs(cases) do
		local w2 = T.newWorld()
		local d, Mod = lock(w2)
		clock(d, 16, 15)
		k[2](d.W)
		w2:advance(12)
		ok(not up(Mod), "never for " .. k[1])
		T.clean(w2)
	end
end)

test("wuberhour popup: waits in combat and shows after; hidden by a fight it comes back", function()
	local w = T.newWorld()
	local d, Mod = lock(w)
	w:enterCombat(d)
	clock(d, 16, 15)
	w:advance(12)
	ok(not up(Mod), "not in combat")
	w:leaveCombat(d)
	w:advance(6)
	ok(up(Mod), "shows once the fight is over")
	w:enterCombat(d)
	w:advance(1)
	ok(not up(Mod), "a fight hides it")
	w:advance(10)
	ok(not up(Mod), "and it stays away during the fight")
	w:leaveCombat(d)
	w:advance(6)
	ok(up(Mod), "back after the fight (not answered)")
	T.clean(w)
end)

local function counting(W, name)
	local n = { 0 }
	local orig = W.Drive[name]
	-- stub: a counting wrapper around the real DR function (it still runs); the fake game has no call counter of its own
	W.Drive[name] = function(...) n[1] = n[1] + 1 return orig(...) end
	return n
end

test("wuberhour popup: Join today, Not today, Every day and the x each answer once", function()
	local function run(press, fnName, check)
		local w = T.newWorld()
		local d, Mod = lock(w)
		local W = d.W
		local n = counting(W, fnName)
		clock(d, 16, 15)
		w:advance(12)
		local c = up(Mod)
		ok(c, press .. ": the pop-up is up")
		if not c then T.clean(w) return end
		local btn = ({ join = c.join, skip = c.skip, every = c.every, x = c.close })[press]
		d:clickOn(btn)
		w:advance(1)
		ok(not up(Mod), press .. ": the card goes")
		eq(n[1], 1, press .. ": " .. fnName .. " once")
		check(W)
		ok(not (W.UI.IsShown and W.UI.IsShown()), press .. ": the Wuber window does not open")
		eq(W.Drive.Selling(), false, press .. ": does not go Open")
		w:advance(60)
		ok(not up(Mod), press .. ": not again today")
		eq(n[1], 1, press .. ": still once")
		T.clean(w)
	end
	run("join", "WuberHourJoinToday", function(W) eq(W.Char().wuberHourJoinDay, W.RealmDay(), "joined today") end)
	run("skip", "WuberHourSkipToday", function(W) eq(W.Char().wuberHourSkipDay, W.RealmDay(), "Not today saved") end)
	run("every", "WuberHourSetAuto", function(W) eq(W.Char().wuberHourAuto, true, "every day on") end)
	run("x", "WuberHourSkipToday", function(W) eq(W.Char().wuberHourSkipDay, W.RealmDay(), "the x counts as Not today") end)
end)

test("wuberhour popup: never twice a day (a /reload without an answer), again the next day", function()
	local w = T.newWorld()
	local d, Mod = lock(w)
	clock(d, 16, 15)
	w:advance(12)
	ok(up(Mod), "shows")
	local d2 = w:reload(d)
	clock(d2, 16, 16, SRV + 60)
	w:advance(20)
	ok(not up(d2.W.Mod("UI.WhatsNew")), "not again the same day")
	clock(d2, 16, 15, SRV + 86400)
	w:advance(12)
	ok(up(d2.W.Mod("UI.WhatsNew")), "the next day it comes again")
	T.clean(w)
end)

test("wuberhour popup: never together with the Drive console's card; answering one hides the other", function()
	local w = T.newWorld()
	local d, Mod = lock(w)
	local W = d.W
	W.Char().wizard = true
	clock(d, 16, 15)
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	W.Driver.Refresh(true)
	w:advance(12)
	local f = W.Driver.wuberHourCardFrame
	ok(f and f:IsVisible(), "the console shows its own card")
	ok(not up(Mod), "so the pop-up waits")
	W.UI.Toggle(false)
	w:advance(6)
	ok(up(Mod), "the window closed: the pop-up comes")
	eq(W.Driver.ShowWuberHourCard(), false, "the console card stays away while the pop-up shows")
	d:clickOn(Mod.HourCard().join)
	w:advance(1)
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	W.Driver.Refresh(true)
	w:advance(2)
	ok(not (f and f:IsVisible()), "answered on the pop-up: the console card is gone too")
	T.clean(w)
end)

test("wuberhour popup: answering on the console hides the pop-up; Reduce motion opens it still", function()
	local w = T.newWorld()
	local d, Mod = lock(w)
	local W = d.W
	W.db.reduceMotion = true
	clock(d, 16, 15)
	w:advance(5.05)
	local c = Mod.HourCard()
	if c and c:IsShown() then
		local _, _, _, _, y = c.sheet.card:GetPoint(1)
		eq(tonumber(y) or 0, 0, "Reduce motion: no rise")
	end
	w:advance(6)
	ok(up(Mod), "shows")
	W.Drive.WuberHourJoinToday()
	w:advance(6)
	ok(not up(Mod), "joined elsewhere: the pop-up goes")
	T.clean(w)
end)

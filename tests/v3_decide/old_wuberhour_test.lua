-- Cases taken out of tests/wuberhour/wuberhour_test.lua when version 3 was split up: they look at the screens of the part "decide" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setRealmClock(c, h, m, srvTime, pcTime)
	c.env.GetGameTime = function() return h, m end
	if srvTime ~= nil then c.env.GetServerTime = function() return srvTime end end
	if pcTime ~= nil then c.env.time = function() return pcTime end end
end

-- (3.0.0) The pop-up of 4:15 is gone: its question is a row on the Drive page with the same three answers. These are its cases, for the row.
local up = assert(loadfile(T.dir .. "/lib/by_itself.lua"))(T)

-- contrast helpers
local function whSrgbLin(c)
	c = math.max(0, math.min(1, tonumber(c) or 0))
	if c <= 0.03928 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end
local function whRelLum(rgb)
	return 0.2126 * whSrgbLin(rgb[1]) + 0.7152 * whSrgbLin(rgb[2]) + 0.0722 * whSrgbLin(rgb[3])
end
local function whContrast(fg, bg)
	local l1, l2 = whRelLum(fg), whRelLum(bg)
	if l1 < l2 then l1, l2 = l2, l1 end
	return (l1 + 0.05) / (l2 + 0.05)
end
local function whBlendOver(fg, bg)
	local a = fg[4] == nil and 1 or fg[4]
	return { fg[1] * a + bg[1] * (1 - a), fg[2] * a + bg[2] * (1 - a), fg[3] * a + bg[3] * (1 - a), 1 }
end
local function whPillBg(btn, panelRgb)
	local fill = btn and btn.fill
	if type(fill) == "table" and type(fill.parts) == "table" then
		local _, part = next(fill.parts)
		if part and part.GetVertexColor then
			local r, g, b, a = part:GetVertexColor()
			if r then return whBlendOver({ r, g, b, a or 1 }, panelRgb) end
		end
	end
	return panelRgb
end

local SRV = 1797783300 -- 16:15 UTC
local function driver(w, name)
	local d = T.driver(w, name, { price = 10000, dest = "Undercity" })
	T.settle(w)
	d.W.db.coach = true
	local ch = d.W.Char()
	ch.wizard, ch.wuberHourAuto, ch.wuberHourJoinDay, ch.wuberHourSkipDay = true, false, 0, 0
	d.W.UI.Toggle(false)
	return d
end
-- the row on the open Drive page, or nil
local function row(w, d)
	d.W.UI.Toggle(true)
	w:advance(1)
	d.W.UI.SelectTab("Drive")
	w:advance(1)
	local v = d.W.Driver.ui and d.W.Driver.ui.console
	local r = v and v.wuberHourCard
	return r and r:IsShown() and r or nil
end

test("wuberhour question: asked of a driver from 16:15 to 17:19; never of a Mage, a helper, another's crew, in raid summons, with every day on, or once answered", function()
	local w = T.newWorld()
	local d = driver(w, "Pop Lock")
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	setRealmClock(d, 16, 14, SRV - 60, SRV - 60)
	eq(D.ShowWuberHourCard(), false, "not at 16:14")
	setRealmClock(d, 16, 15, SRV, SRV)
	eq(D.ShowWuberHourCard(), true, "at 16:15")
	setRealmClock(d, 17, 19, SRV + 3840, SRV + 3840)
	eq(D.ShowWuberHourCard(), true, "still at 17:19, while nobody answered")
	setRealmClock(d, 17, 20, SRV + 3900, SRV + 3900)
	eq(D.ShowWuberHourCard(), false, "over at 17:20")
	eq(W.Char().wuberHourJoinDay, 0, "and nothing was answered: not joined")
	eq(W.Char().wuberHourSkipDay, 0, "nor skipped")

	setRealmClock(d, 16, 15, SRV, SRV)
	DR.SetMode("raid")
	eq(D.ShowWuberHourCard(), false, "raid summons")
	DR.SetMode("sell")
	W.Char().captain = "Other Captain"
	eq(D.ShowWuberHourCard(), false, "a Warlock in somebody else's crew")
	W.Char().captain = ""
	W.Char().wuberHourAuto = true
	eq(D.ShowWuberHourCard(), false, "every day is on")
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = W.RealmDay()
	eq(D.ShowWuberHourCard(), false, "joined today")
	W.Char().wuberHourJoinDay, W.Char().wuberHourSkipDay = 0, W.RealmDay()
	eq(D.ShowWuberHourCard(), false, "not today")
	W.Char().wuberHourSkipDay = 0

	local m = T.rider(w, "Pop Mage", { class = "MAGE" })
	local h = T.rider(w, "Pop Helper", { class = "ROGUE" })
	T.settle(w)
	h.W.Char().captain = "Pop Lock"
	setRealmClock(m, 16, 15, SRV, SRV)
	setRealmClock(h, 16, 15, SRV, SRV)
	eq(h.W.Driver.Role(), "helper", "control: a helper")
	eq(h.W.Driver.ShowWuberHourCard(), false, "a helper is not asked")
	eq(row(w, m), nil, "a Mage sees no such row")
	T.clean(w)
end)

test("wuberhour question: with the window shut nothing opens the whole hour, open or closed, and nobody's price changes without a click", function()
	local done = up.begin()
	for _, open in ipairs({ false, true }) do
		local w = T.newWorld()
		local d = driver(w, "Quiet Lock")
		local W, DR = d.W, d.W.Drive
		DR.SetOpen(open)
		setRealmClock(d, 16, 14, SRV - 60, SRV - 60)
		w:advance(10)
		local seen = up.watch(d)
		for m = 15, 80, 5 do
			setRealmClock(d, 16 + math.floor(m / 60), m % 60, SRV + (m - 15) * 60, SRV + (m - 15) * 60)
			seen.advance(w, 12)
			eq(DR.EffectivePrice(10000), 10000, "the driver's own price at 16:" .. m)
			eq(DR.WuberHourActive(), false, "not in the hour")
		end
		eq(seen.new(), "", "nothing came up by itself")
		eq(W.UI.IsShown(), false, "the window stays shut")
		eq(DR.IsOpen(), open, "open or closed, as it was")
		eq(W.Char().wuberHourJoinDay, 0) eq(W.Char().wuberHourSkipDay, 0, "nothing was answered")
		T.clean(w)
	end
	done()
end)

test("wuberhour question: Join today, Not today and Every day are on the Drive page and each act once; it stays until one is pressed, also after a reload", function()
	local ANSWERS = {
		{ btn = "joinBtn", label = "Join today", act = "WuberHourJoinToday", joined = true },
		{ btn = "skipBtn", label = "Not today", act = "WuberHourSkipToday", joined = false },
		{ btn = "everyBtn", label = "Every day", act = "WuberHourSetAuto", joined = true },
	}
	for _, a in ipairs(ANSWERS) do
		local w = T.newWorld()
		local d = driver(w, "Act Lock")
		setRealmClock(d, 16, 25, SRV + 600, SRV + 600)
		ok(row(w, d), "the row is there")
		d.W.UI.Toggle(false)
		w:advance(5)
		ok(row(w, d), "and still when the page opens again")
		d = w:reload(d)
		setRealmClock(d, 16, 26, SRV + 660, SRV + 660)
		T.settle(w)
		local r = row(w, d)
		ok(r, "and after a reload")
		local DR = d.W.Drive
		eq(DR.EffectivePrice(10000), 10000, "unanswered: the driver's own price")
		local calls, real = 0, DR[a.act]
		DR[a.act] = function(...)
			calls = calls + 1
			return real(...)
		end
		local b = r[a.btn]
		eq(b.label:GetText(), a.label)
		d:scrollIntoView(b)
		d:clickOn(b)
		DR[a.act] = real
		w:advance(1)
		eq(calls, 1, a.label .. " runs once")
		eq(b:IsVisible(), false, "and takes no second click: it is gone")
		eq(r:IsShown(), false, "the row goes")
		eq(DR.WuberHourActive(), a.joined, "in the hour, or not")
		eq(DR.EffectivePrice(10000), a.joined and 6700 or 10000, "and the price is what the answer says")
		eq(DR.Selling(), false, "it opens no shift")
		eq(d.W.Char().wuberHourAuto == true, a.btn == "everyBtn", "every day only by its own button")
		d.W.UI.Toggle(false)
		eq(row(w, d), nil, "answered for today")
		d = w:reload(d)
		setRealmClock(d, 16, 40, SRV + 1500, SRV + 1500)
		T.settle(w)
		eq(row(w, d), nil, "also after a reload")
		setRealmClock(d, 16, 15, SRV + 86400, SRV + 86400)
		w:advance(6)
		eq(row(w, d) ~= nil, a.btn ~= "everyBtn", "the next day it asks again, unless it is every day")
		T.clean(w)
	end
end)

test("wuberhour question: every label has text, font, and >= 4.5:1 contrast across all 11 looks", function()
	local w = T.newWorld()
	local d = driver(w, "Look Lock")
	local W = d.W
	local TH = W.Theme
	local looks = {
		"classic", "daylight",
		"arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost",
		"shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
	}
	setRealmClock(d, 16, 15, SRV, SRV)
	local card = row(w, d)
	ok(card, "the row is up for the look sweep")
	for _, look in ipairs(looks) do
		TH.SetTheme(look)
		w:advance(0.1)
		local panelRgb = { TH.C.panel[1], TH.C.panel[2], TH.C.panel[3], 1 }
		local items = {
			{ name = "title", fs = card.text, bg = panelRgb },
			{ name = "Join today", fs = card.joinBtn.label, bg = whPillBg(card.joinBtn, panelRgb) },
			{ name = "Not today", fs = card.skipBtn.label, bg = whPillBg(card.skipBtn, panelRgb) },
			{ name = "Every day", fs = card.everyBtn.label, bg = whPillBg(card.everyBtn, panelRgb) },
		}
		for _, it in ipairs(items) do
			local txt = it.fs:GetText()
			ok(type(txt) == "string" and #txt > 0, look .. " " .. it.name .. " has non-empty text")
			local fp, fsz = it.fs:GetFont()
			ok(type(fp) == "string" and #fp > 0 and (tonumber(fsz) or 0) > 0, look .. " " .. it.name .. " has font")
			ok(it.fs:IsVisible() == true, look .. " " .. it.name .. " is visible")
			local r, g, b, a = it.fs:GetTextColor()
			local fg = whBlendOver({ r, g, b, a or 1 }, it.bg)
			local cr = whContrast(fg, it.bg)
			ok(cr >= 4.5, string.format("%s %s contrast %.2f >= 4.5", look, it.name, cr))
		end
	end
	T.clean(w)
end)

-- Tests of UI.Driver.Build (round 13, agent B: a reviewer's in-game screenshot findings). Loaded by
-- tests/run.lua with its helper table T. The console's footer (no second Settings) and the raid
-- controls' summoner picker (its label fits its pill).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function count(a, text)
	local n = 0
	for _, t in ipairs(a:visibleTexts()) do if plain(t) == text then n = n + 1 end end
	return n
end

local function console(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.Sorted = function() return {} end
	if o.wide then
		a.wide = true
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI and W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	if o.raid then
		DR.SetMode("raid")
		w:advance(1)
	end
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR
end

---------------------------------------------------------------------------
-- I20: Settings is the top bar's gear; the driver footer no longer repeats it
---------------------------------------------------------------------------

test("ui.driver.build: I20 the console footer has no Settings (the top bar's gear opens it); its links share the room", function()
	for _, wide in ipairs({ false, true }) do
		local w, a, W = console({ wide = wide })
		local v = W.Driver.ui.console
		local what = wide and "unfolded" or "folded"
		eq(v.links.settings, nil, what .. ": no Settings link")
		eq(count(a, "Settings"), 0, what .. ": no 'Settings' label on the page")
		local names = {}
		for _, l in ipairs(v.links) do names[#names + 1] = l.what end
		eq(table.concat(names, " "), "places crew messages blocked earnings customers", what .. ": the six links")
		for _, l in ipairs(v.links) do
			ok(l:GetWidth() >= 68, what .. ": " .. l.what .. " is " .. l:GetWidth() .. " wide")
			ok(l:IsVisible(), what .. ": " .. l.what .. " shows")
		end
		T.clean(w)
	end
end)

test("ui.driver.build: I20 from the Drive tab the top bar's gear opens Settings at Driving", function()
	local w, a, W = console()
	local UI = W.UI
	local asked = "none"
	UI.OpenSettings = function(section) asked = tostring(section) end
	UI.CloseSettings = function() end
	a:clickOn(UI.state.gear or error("no gear"))
	eq(asked, "drive", "Driving opens")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- I17: the raid's summoner picker reads whole in its pill (it was "Summone...")
---------------------------------------------------------------------------

test("ui.driver.build: I17 raid controls - the summoner picker's label fits its pill at full size, folded and unfolded", function()
	for _, wide in ipairs({ false, true }) do
		local w, a, W = console({ wide = wide, raid = true })
		local v = W.Driver.ui.console
		local T2 = W.Theme
		local what = wide and "unfolded" or "folded"
		ok(v.pick:IsVisible(), what .. ": the picker shows")
		local l = v.pick.label
		local text = l.wuberText or ""
		local room = v.pick:GetWidth() - v.pick:GetHeight()
		local need = T2.MeasureText(text, l.wuberBase or l.wuberPx, l.wuberWeight)
		ok(need <= room, what .. ": '" .. text .. "' needs " .. need .. " of " .. room)
		eq(l.wuberPx, l.wuberBase, what .. ": not shrunk")
		ok(not text:find("...", 1, true), what .. ": no ...")
		for _, p in ipairs({ v.open, v.pause }) do
			local need2 = T2.MeasureText(p.label.wuberText or "", p.label.wuberBase or p.label.wuberPx, p.label.wuberWeight)
			ok(need2 <= p:GetWidth() - p:GetHeight(), what .. ": '" .. tostring(p.label.wuberText) .. "' fits")
		end
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- E1-12: status strip gold ("4g 60s 55c") never runs under long fare pill ("50s to Thunder Bluff")
---------------------------------------------------------------------------

test("ui.driver.build: E1-12 status strip gold and fare pill stay clear in folded raid->sell transition", function()
	local w, a, W, DR = console({ wide = false, raid = true })
	W.Drive.Shards = function() return 10 end
	local copper = 46055
	W.Drive.Today = function() return 16, copper end
	if W.Driver then W.Driver.Today = W.Drive.Today end
	W.Drive.Dest = function() return "Thunder Bluff" end
	DR.SetMode("sell")
	if DR.SetOpen then DR.SetOpen(false) end
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	local v = W.Driver.ui.console
	local s = v.status
	ok(v.fare:IsShown(), "fare pill is shown")
	-- (3.0.0) beside so long a fare the day's take leaves the line, whole (it stands in Earnings and in the side pane): one row, nothing on top of another
	eq(s.gold:IsShown(), s.rides:IsShown(), "the take's gold and its rides come and go together")
	for _, p in ipairs({ { s.gold, "gold" }, { s.rides, "rides" } }) do
		if p[1]:IsShown() then ok(v.fare:GetRight() <= p[1]:GetLeft(), ("fare right (%.1f) <= %s left (%.1f)"):format(v.fare:GetRight(), p[2], p[1]:GetLeft())) end
	end
	ok(v.fare:GetRight() <= s:GetRight() + 0.5 and v.fare:GetTop() <= s:GetTop() + 0.5 and v.fare:GetBottom() >= s:GetBottom() - 0.5, "the fare is on the line, inside it")
	ok(not v.fare.text:IsTruncated(), "fare text is not truncated")
	ok(not s.gold:IsTruncated(), "gold text is not truncated")
	ok(not s.rides:IsTruncated(), "rides text is not truncated")
	-- a short take beside a short fare: both on the line, side by side
	-- (2.9.1) the Part-time clock is on this line now and takes its room: beside the long Thunder Bluff fare the short take
	-- may stay stacked, so the fare is a shorter one here
	copper = 5000
	W.Drive.Dest = function() return "Orgrimmar" end
	W.Driver.RefreshNow()
	w:advance(1)
	ok(s.gold:IsShown() and s.rides:IsShown(), "the short take is back")
	ok(v.fare:GetRight() <= s.gold:GetLeft(), ("fare right (%.1f) <= gold left (%.1f)"):format(v.fare:GetRight(), s.gold:GetLeft()))
	ok(s.gold:GetRight() <= s.rides:GetLeft(), ("unstaked gold right (%.1f) <= rides left (%.1f)"):format(s.gold:GetRight(), s.rides:GetLeft()))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- E3b-03: the Close tooltip says Wuber asks first when riders are still with you
---------------------------------------------------------------------------

test("ui.driver.build: E3b-03 Close tooltip does not promise riders their summon; says Wuber asks first", function()
	local w, a, W, DR = console()
	if not DR.IsOpen() then
		W.Driver.SetOnline(true)
		w:advance(1)
	end
	ok(DR.IsOpen(), "driver is open")
	local v = W.Driver.ui.console
	local tip = v.open.wuberTip
	ok(tip, "Open/Close button has a tooltip")
	local title = type(tip.title) == "function" and tip.title(v.open) or tip.title -- (3.0.0: a button's tooltip is asked with the button)
	local body = type(tip.text) == "function" and tip.text(v.open) or tip.text
	eq(title, "Stop driving", "the tooltip starts with the button's word")
	ok(body:find("Stop taking riders.", 1, true), "keeps 'Stop taking riders.': " .. tostring(body))
	ok(body:find("If riders are still with you, Wuber asks first.", 1, true), "says Wuber asks first: " .. tostring(body))
	ok(body:lower():find("you vanish from the map.", 1, true), "keeps 'you vanish from the map.': " .. tostring(body))
	ok(not body:find("still get their summon", 1, true), "no false summon promise: " .. tostring(body))
	v.open:GetScript("OnEnter")(v.open)
	v.open:GetScript("OnLeave")(v.open)
	eq(#w.errors, 0, "no Lua errors on hover")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (2.8.2) the one-time "hold a name" tip in German: longer than its slot even at its smallest size, so it wraps
-- onto two lines and the first rider row starts under the second line
---------------------------------------------------------------------------

test("ui.driver.build 2.8.2: the German hold-a-name tip wraps whole onto two lines and the first rider row starts under it", function()
	local old = T.H.textMetrics
	T.H.textMetrics = dofile("tools/preview/textlayout.lua") -- (words wrap as in the game)
	local H = T.H
	local w = T.newWorld()
	local c = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK", money = 100000, shards = 12,
		saved = { Wuber = { coach = true } }, locale = "deDE", languageOn = true })
	T.settle(w)
	local W, DR = c.W, c.W.Drive
	local dan = { name = "Dan Rider", key = "dan rider", state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	DR.Shards = function() return 12 end
	DR.Sorted = function() return { dan } end
	DR.LeftEarlyList = function() return {} end
	DR.customers = { [dan.key] = dan }
	DR.IsOpen = function() return true end
	W.db.holdTip = nil
	W.UI.WindowWide(false)
	T.openDrive(c)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	local v = W.Driver.ui.console
	local tip = v.coach
	local german = "Tipp: Halte einen Namen gedrückt (oder klicke auf seinen Knopf Optionen) für mehr."
	eq(tip.wuberText, german, "the German tip")
	ok(tip:IsVisible(), "the tip shows (db.holdTip unset)")
	local need = W.Theme.MeasureText(german, tip.wuberPx, tip.wuberWeight)
	ok(need > tip:GetWidth(), "the German tip is longer than one line of its slot: " .. need .. " vs " .. tip:GetWidth())
	ok(tip.wuberWrapped, "the tip wraps rather than shrinking to the floor and being cut (px " .. tostring(tip.wuberPx) .. ")")
	ok(not H.truncation(tip), "the whole tip fits its two lines")
	ok(not tip:IsTruncated(), "the game does not cut the tip")
	local row = v.rows[1]
	ok(row and row:IsShown(), "the first rider row shows")
	local tr, rr = H.rect(tip), H.rect(row)
	local tipBottom = tr.b
	local rowTop = rr.b + rr.h
	ok(rowTop <= tipBottom + 0.5, "the first row's top (" .. rowTop .. ") is below the tip's second line (" .. tipBottom .. ")")
	eq(#w.errors, 0, "no Lua errors")
	T.H.textMetrics = old
	T.clean(w)
end)

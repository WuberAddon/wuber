-- Tests of UI.Window. Loaded by tests/run.lua with its helper table T.
-- (BRIEF20 B1, tour #1-17, #89) the nav Ride | Trips | Drive lights the tab that is open, in the
-- game's terms: on the Ride tab the game drew Ride clear and Drive as a solid white pill with pale words.
-- (design 2, C) the tabs are in the bar at the bottom: the open one has a violet glyph and word, the others grey,
-- no pill at all; still no alpha changes after the build.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

-- In the game a texture of these pills kept the alpha it had (the tour changed the tab while the window
-- was shut, and a later SetVertexColor changed the colour, not the alpha). Here every alpha change after
-- the build is not drawn, as in the game, and one on a texture that shows is noted.
local function asGame(buttons)
	local changed = {}
	for _, b in ipairs(buttons) do
		for _, r in ipairs({ b:GetRegions() }) do
			if r:GetObjectType() == "Texture" then
				local orig = r.SetVertexColor
				r.SetVertexColor = function(self, cr, cg, cb, ca)
					local _, _, _, a0 = self:GetVertexColor()
					if self:IsShown() and math.abs((ca or 1) - (a0 or 1)) > 0.01 then changed[#changed + 1] = ("%s %.2f -> %.2f"):format(tostring(b.tabName), a0 or 1, ca or 1) end
					return orig(self, cr, cg, cb, a0)
				end
			end
		end
	end
	return changed
end

local function near(r, g, b, c, Th)
	local cr, cg, cb = Th.RGB(c)
	return math.abs(r - cr) + math.abs(g - cg) + math.abs(b - cb) < 0.03
end

-- the tabs that are lit as the game draws them: a violet glyph, drawn solid
local function lit(ui, Th)
	local out = {}
	for _, tab in ipairs(ui.tabs) do
		local r, g, b, al = tab.button.glyph:GetVertexColor()
		if tab.button.glyph:IsVisible() and (al or 1) > 0.3 and near(r, g, b, "accent", Th) then out[#out + 1] = tab.name end
	end
	return table.concat(out, ",")
end

-- the label of a tab is violet (the open one), the quiet grey, or white under the mouse
local function words(ui, name, Th)
	for _, tab in ipairs(ui.tabs) do
		if tab.name == name then
			local r, g, b = tab.button.label:GetTextColor()
			for _, c in ipairs({ "accent", "offText", "white" }) do
				if near(r, g, b, c, Th) then return c end
			end
			return ("%.2f,%.2f,%.2f"):format(r, g, b)
		end
	end
end

local function whiteFill(ui)
	local out = {}
	for _, tab in ipairs(ui.tabs) do
		for _, r in ipairs({ tab.button:GetRegions() }) do
			if r:GetObjectType() == "Texture" and r:IsVisible() then
				local cr, cg, cb, al = r:GetVertexColor()
				if r ~= tab.button.glyph and (al or 1) > 0.3 and cr > 0.9 and cg > 0.9 and cb > 0.9 then out[#out + 1] = tab.name break end
			end
		end
	end
	return table.concat(out, ",")
end

test("ui.window: B1 the nav lights the open tab as the game draws it (tour: Drive, shut, Ride; tabs; hover; reopen)", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	a.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	w:advance(15)
	local W = a.W
	W.db.coach = true
	T.openDrive(a)
	local UI = W.UI
	local ui = UI.state
	eq(ui.tab, "Drive", "on the Drive tab")
	local changed = asGame((function() local t = {} for _, tab in ipairs(ui.tabs) do t[#t + 1] = tab.button end return t end)())
	local function check(want, when)
		eq(ui.tab, want, when .. ": the open tab")
		eq(lit(ui, W.Theme), want, when .. ": the lit pill, as the game draws it")
		eq(whiteFill(ui), "", when .. ": no solid white pill")
		for _, tab in ipairs(ui.tabs) do
			eq(words(ui, tab.name, W.Theme), tab.name == want and "accent" or "offText", when .. ": " .. tab.name .. "'s words")
		end
	end
	check("Drive", "Drive open")
	-- the photo tour: the window shut, the Ride tab chosen, the window opened again (#1)
	UI.Toggle(false)
	w:advance(1)
	UI.SelectTab("Ride")
	UI.Toggle(true)
	w:advance(3)
	check("Ride", "reopened on Ride")
	-- a click on Trips, then Drive, then Ride
	for _, name in ipairs({ "Trips", "Drive", "Ride" }) do
		for _, tab in ipairs(ui.tabs) do if tab.name == name then a:clickOn(tab.button) end end
		w:advance(1)
		check(name, "a click on " .. name)
	end
	-- hover over Drive and away: its words go white, then grey; no pill
	local drive
	for _, tab in ipairs(ui.tabs) do if tab.name == "Drive" then drive = tab.button end end
	drive:GetScript("OnEnter")(drive)
	eq(lit(ui, W.Theme), "Ride", "hovering Drive lights no other pill")
	eq(words(ui, "Drive", W.Theme), "white", "hovered Drive: white words")
	drive:GetScript("OnLeave")(drive)
	check("Ride", "after a hover")
	-- the chosen pill under the mouse and away
	local ride = ui.tabs[1].button
	ride:GetScript("OnEnter")(ride)
	eq(lit(ui, W.Theme), "Ride", "hovered Ride still lit")
	ride:GetScript("OnLeave")(ride)
	check("Ride", "after a hover on Ride")
	eq(#changed, 0, "no alpha change after the tabs are made (the game keeps the first): " .. table.concat(changed, ", "))
	T.clean(w)
end)

test("ui.kit: shared window height getter, SetWinH RESIZE event and no-op branches", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.coach = true
	local K = W.Mod("UI.Kit")
	local UI = W.UI

	-- Defaults and backwards-compatible constants
	eq(K.WinH(), 600, "default WinH is 600")
	eq(K.BodyH(), 544, "default BodyH is 544")
	eq(K.PhoneH(), 657, "default PhoneH is 657")
	eq(UI.PHONE.h, 657, "default UI.PHONE.h is 657")
	eq(K.WIN_H, 600, "WIN_H constant stays 600")
	eq(K.TOP_H, 56, "TOP_H constant stays 56")
	eq(K.BODY_H, 544, "BODY_H constant stays 544")
	eq(K.PHONE_H, 657, "PHONE_H constant stays 657")

	local events = {}
	W.Listen("RESIZE", function(newH, oldH)
		events[#events + 1] = {
			newH = newH, oldH = oldH,
			winH = K.WinH(), bodyH = K.BodyH(), phoneH = K.PhoneH(), phoneField = UI.PHONE.h,
		}
	end)

	-- Invalid / below-minimum / unchanged calls are no-ops
	eq(K.SetWinH(nil), false, "SetWinH(nil) is a no-op")
	eq(K.SetWinH("bad"), false, "SetWinH(string) is a no-op")
	eq(K.SetWinH(599), false, "SetWinH(599) below minimum is a no-op")
	eq(K.SetWinH(600), false, "SetWinH(600) unchanged is a no-op")
	eq(#events, 0, "no RESIZE fired for invalid or unchanged heights")
	eq(K.WinH(), 600, "WinH unchanged after no-ops")

	-- Changing height updates getters + UI.PHONE.h BEFORE firing RESIZE
	eq(K.SetWinH(720), true, "SetWinH(720) returns true")
	eq(#events, 1, "RESIZE fired once on height change")
	eq(events[1].newH, 720, "RESIZE reports new height")
	eq(events[1].oldH, 600, "RESIZE reports previous height")
	eq(events[1].winH, 720, "WinH already updated when RESIZE fires")
	eq(events[1].bodyH, 664, "BodyH already updated when RESIZE fires")
	eq(events[1].phoneH, 777, "PhoneH already updated when RESIZE fires")
	eq(events[1].phoneField, 777, "UI.PHONE.h already updated when RESIZE fires")
	eq(K.WIN_H, 600, "WIN_H constant unchanged after resize")
	eq(K.BODY_H, 544, "BODY_H constant unchanged after resize")

	-- Same height again is a no-op
	eq(K.SetWinH(720), false, "SetWinH(720) again is a no-op")
	eq(#events, 1, "no RESIZE fired when setting same height")

	-- Restoring to 600 fires RESIZE again and resets all getters
	eq(K.SetWinH(600), true, "SetWinH(600) back to normal returns true")
	eq(#events, 2, "RESIZE fired on return to 600")
	eq(events[2].newH, 600, "RESIZE reports 600")
	eq(events[2].oldH, 720, "RESIZE reports previous 720")
	eq(K.WinH(), 600, "WinH back to 600")
	eq(K.BodyH(), 544, "BodyH back to 544")
	eq(K.PhoneH(), 657, "PhoneH back to 657")
	eq(UI.PHONE.h, 657, "UI.PHONE.h back to 657")

	-- Updated UI modules read the shared height source cleanly at 600
	UI.Toggle(true)
	w:advance(1)
	local win = UI.state.win
	ok(win, "window built")
	eq(win:GetHeight(), 600, "window height matches K.WinH()")
	local rideBody = UI.GetTab("Ride")
	ok(rideBody, "Ride tab body built")
	eq(rideBody:GetHeight(), 544, "Ride tab body height matches K.BodyH()")
	local pane = UI.Fold and UI.Fold.Pane and UI.Fold.Pane()
	if pane then eq(pane:GetHeight(), 544, "Fold side pane height matches K.BodyH()") end
	UI.SelectTab("Trips")
	w:advance(1)
	UI.OpenSettings("window")
	w:advance(1)
	local rowsSt = W.Mod("UI.Settings.Rows").st
	ok(rowsSt and rowsSt.clip, "Settings clip built")
	eq(rowsSt.clip:GetHeight(), 544 - 48 - 6, "Settings clip height matches K.BodyH() - 48 - 6")
	UI.CloseSettings()
	T.openDrive(a)
	w:advance(1)
	eq(UI.state.tab, "Drive", "Drive tab opened cleanly")
	T.clean(w)
end)

test("ui.phone: 3x3 sliced screen art and bezel grow cleanly at Tall without corner smearing", function()
	local w = T.newWorld()
	local r = T.rider(w)
	r.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	w:advance(15)
	local W = r.W
	W.db.coach = true
	local K = W.Mod("UI.Kit")
	local UI = W.UI
	UI.Toggle(true)
	w:advance(2)
	local wf = UI.state.win
	local ph = UI.state.phone
	local sl = wf.slices
	ok(sl and sl.top and sl.middle and sl.bottom, "3x3 slices table has top, middle, bottom bands")
	local tl, tm, tr = sl.top[1], sl.top[2], sl.top[3]
	local ml, mm, mr = sl.middle[1], sl.middle[2], sl.middle[3]
	local bl, bm, br = sl.bottom[1], sl.bottom[2], sl.bottom[3]
	local all9 = { tl, tm, tr, ml, mm, mr, bl, bm, br }
	local function vtc(t) local tc = H.state[t].texCoord return tc[3], tc[4] end
	local function nearVal(a, b, what) ok(math.abs(a - b) < 1e-5, what .. ": got " .. tostring(a) .. ", want " .. tostring(b)) end

	-- At Normal (600): exact 1:1 vertical texel density, zero vertical gaps
	eq(wf:GetHeight(), 600, "Normal window height 600")
	nearVal(ph:GetHeight(), 657, "Normal phone height 657")
	nearVal(tl:GetHeight(), 126, "Normal top cap 126")
	nearVal(bl:GetHeight(), 126, "Normal bottom cap 126")
	nearVal(ml:GetHeight(), 641 - 252, "Normal middle band 389")
	nearVal(tl:GetBottom(), ml:GetTop(), "Normal no gap top->mid")
	nearVal(ml:GetBottom(), bl:GetTop(), "Normal no gap mid->bot")
	local kv = (898 / 1024) / 641
	for _, t in ipairs({ tl, ml, bl }) do
		local v0, v1 = vtc(t)
		ok(math.abs((v1 - v0) / t:GetHeight() - kv) < 1e-9, "Normal same vertical texels per unit")
	end
	local tv0, tv1 = vtc(tl)
	local bv0, bv1 = vtc(bl)

	-- At Tall (820): top and bottom caps keep their 126px height and texcoords; middle stretches by +220
	eq(K.SetWinH(820), true, "SetWinH(820) succeeds")
	eq(wf:GetHeight(), 820, "Tall window height 820")
	nearVal(ph:GetHeight(), 877, "Tall phone height 877")
	nearVal(ph.bezel:GetHeight(), 877, "Tall bezel height 877")
	nearVal(tl:GetHeight(), 126, "Tall top cap stays 126 (no corner smear)")
	nearVal(bl:GetHeight(), 126, "Tall bottom cap stays 126 (no corner smear)")
	nearVal(ml:GetHeight(), 641 - 252 + 220, "Tall middle band stretched by +220")
	nearVal(mm:GetHeight(), 641 - 252 + 220, "Tall center piece stretched by +220")
	nearVal(tl:GetBottom(), ml:GetTop(), "Tall no gap top->mid")
	nearVal(ml:GetBottom(), bl:GetTop(), "Tall no gap mid->bot")
	local tv0b, tv1b = vtc(tl)
	local bv0b, bv1b = vtc(bl)
	nearVal(tv0b, tv0, "top cap v0 unchanged")
	nearVal(tv1b, tv1, "top cap v1 unchanged")
	nearVal(bv0b, bv0, "bottom cap v0 unchanged")
	nearVal(bv1b, bv1, "bottom cap v1 unchanged")

	-- Theme switch hides/shows all 9 slice textures
	if type(W.Theme.Set) == "function" then
		W.Theme.Set("daylight")
		for i, t in ipairs(all9) do ok(not t:IsShown(), "daylight hides slice " .. i) end
		W.Theme.Set(W.Theme.DEFAULT_THEME)
		for i, t in ipairs(all9) do ok(t:IsShown(), "classic restores slice " .. i) end
	end

	-- Returning to Normal (600) restores heights
	eq(K.SetWinH(600), true, "SetWinH(600) restores Normal")
	eq(wf:GetHeight(), 600, "restored window height 600")
	nearVal(ml:GetHeight(), 641 - 252, "restored middle band 389")
	T.clean(w)
end)

test("ui.tall: scroll lists show more rows at Tall (820) than Normal (600) and never cut last visible row", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.coach = true
	W.db.advanced = true
	local K = W.Mod("UI.Kit")
	local UI = W.UI
	local D = W.Driver

	-- 1. Rider Home: populate 10 open drivers
	W.drivers = W.drivers or {}
	local tNow = w.time or 100
	for i = 1, 10 do
		local nm = ("Lock%02d"):format(i)
		local key = W.Key(nm)
		W.drivers[key] = {
			name = nm, key = key, dest = "Undercity", price = (i * 10000),
			state = "open", seen = tNow, clicks = 2, need = 2,
		}
	end
	UI.Toggle(true)
	UI.SelectTab("Ride")
	UI.Refresh(true)
	w:advance(1)
	local home = UI.state.screens.home
	ok(home and home.clip, "Home screen and clip built")
	local function wholeHomeCards()
		local top, bot = home.clip:GetTop(), home.clip:GetBottom()
		local n = 0
		for _, c in pairs(UI.state.cards or {}) do
			if c:IsShown() then
				local ct, cb = c:GetTop(), c:GetBottom()
				if ct and cb and ct <= top + 0.5 and cb >= bot - 0.5 then n = n + 1 end
			end
		end
		return n
	end
	local homeClip600 = home.clip:GetHeight()
	local homeMax600 = UI.state.scrollMax
	local homeWhole600 = wholeHomeCards()
	eq(K.SetWinH(820), true, "Home: resize to 820")
	w:advance(0.2)
	ok(math.abs(home.clip:GetHeight() - (homeClip600 + 220)) < 1, "Home clip grew by +220")
	ok(UI.state.scrollMax < homeMax600, "Home scrollMax decreased at Tall")
	ok(wholeHomeCards() > homeWhole600, "Home shows more whole driver rows at Tall (" .. wholeHomeCards() .. " vs " .. homeWhole600 .. ")")
	K.SetWinH(600)
	w:advance(0.2)
	ok(math.abs(home.clip:GetHeight() - homeClip600) < 1, "Home clip restored to Normal")

	-- 2. Rider Trips: populate 15 history trips (simple mode puts history rows directly in view)
	W.db.advanced = false
	W.db.rides = {}
	for i = 1, 15 do
		W.db.rides[i] = { dest = "Undercity", driver = ("Lock%02d"):format(i), price = 50000, at = tNow - i * 3600, saved = 240, stars = 5 }
	end
	UI.SelectTab("Trips")
	UI.UpdateTrips()
	w:advance(1)
	local tr = UI.trips
	ok(tr and tr.view, "Trips state and clip built")
	local function shownTripRows()
		local n, lastRow = 0, nil
		for _, r in ipairs(tr.rows or {}) do
			if r:IsShown() and r:GetBottom() >= tr.view:GetBottom() - 0.5 then n = n + 1; lastRow = r end
		end
		return n, lastRow
	end
	local trClip600 = tr.view:GetHeight()
	local trMax600 = tr.column.scroll.max
	local trRows600 = shownTripRows()
	eq(K.SetWinH(820), true, "Trips: resize to 820")
	w:advance(0.2)
	ok(tr.view:GetHeight() > trClip600 + 180, "Trips clip grew at Tall")
	ok(tr.column.scroll.max < trMax600, "Trips scrolls less at Tall")
	local trRows820, lastTripRow = shownTripRows()
	ok(trRows820 > trRows600, "Trips shows more whole rows at Tall (" .. trRows820 .. " vs " .. trRows600 .. ")")
	if lastTripRow then
		ok(lastTripRow:GetBottom() >= tr.view:GetBottom() - 0.5, "Trips last visible row is not cut by clip")
		if tr.cue and tr.cue:IsShown() then
			ok(lastTripRow:GetBottom() >= tr.cue:GetTop() - 0.5, "Trips last visible row is not covered by scroll cue")
		end
	end
	K.SetWinH(600)
	W.db.advanced = true
	w:advance(0.2)

	-- 3. Settings: open Driving section (long list)
	UI.OpenSettings("driving")
	w:advance(0.5)
	local rowsSt = W.Mod("UI.Settings.Rows").st
	ok(rowsSt and rowsSt.clip, "Settings clip built")
	local setClip600 = rowsSt.clip:GetHeight()
	local setMax600 = rowsSt.scrollMax
	eq(K.SetWinH(820), true, "Settings: resize to 820")
	w:advance(0.2)
	ok(rowsSt.clip:GetHeight() > setClip600, "Settings clip grew at Tall")
	ok(rowsSt.scrollMax < setMax600, "Settings scrollMax decreased at Tall")
	K.SetWinH(600)
	w:advance(0.2)
	UI.CloseSettings()

	-- 4. Driver Queue: open Drive console with 10 queued riders
	T.openDrive(a)
	w:advance(0.5)
	local DR = W.Drive
	if DR and type(DR.Open) == "function" then pcall(DR.Open, "Undercity", 50000) end
	if DR and type(DR.queue) == "table" then
		for i = 1, 10 do
			local nm = ("Rider%02d"):format(i)
			local key = W.Key(nm)
			DR.queue[key] = { key = key, name = nm, dest = "Undercity", price = 50000, state = "waiting", at = tNow + i }
		end
	end
	D.Refresh(true)
	w:advance(0.5)
	local con = D.ui and D.ui.console
	local qsc = con and con.scroll
	ok(qsc and qsc.clip, "Driver console snap scroll built")
	local function wholeQueueRows(sc)
		local list = sc:Rows() or {}
		local h = sc.clip:GetHeight()
		local n, lastBot = 0, 0
		for _, r in ipairs(list) do
			if r.bottom <= h + 0.5 then n = n + 1; lastBot = r.bottom end
		end
		return n, lastBot, h
	end
	local qH600 = qsc:GetHeight()
	local qMax600 = qsc.max
	local qRows600 = wholeQueueRows(qsc)
	eq(K.SetWinH(820), true, "Driver console: resize to 820")
	w:advance(0.2)
	ok(math.abs(qsc:GetHeight() - (qH600 + 220)) < 1, "Driver queue scroll grew by +220")
	ok(qsc.max < qMax600, "Driver queue scrollMax decreased at Tall")
	local qRows820, qLastBot, qClipH820 = wholeQueueRows(qsc)
	ok(qRows820 > qRows600, "Driver queue shows more whole rows at Tall (" .. qRows820 .. " vs " .. qRows600 .. ")")
	if qLastBot > 0 then
		ok(qLastBot <= qClipH820 + 0.5, "Driver queue last visible row is not cut by snap clip")
	end

	-- 5. Driver Customers: open Customers screen with 12 customers
	if DR and type(DR.SetNote) == "function" then
		for i = 1, 12 do DR.SetNote(("Cust%02d"):format(i), "Regular") end
	end
	K.SetWinH(600)
	D.ShowScreen("customers")
	w:advance(0.5)
	local custSub = D.ui and D.ui.subs and D.ui.subs.customers
	ok(custSub and custSub.scroll, "Customers scroll built")
	local cH600 = custSub.scroll:GetHeight()
	local cMax600 = custSub.scroll.max
	ok(cMax600 > 0, "Customers scrolls at Normal 600")
	eq(K.SetWinH(820), true, "Customers: resize to 820")
	w:advance(0.2)
	ok(math.abs(custSub.scroll:GetHeight() - (cH600 + 220)) < 1, "Customers scroll grew by +220")
	ok(custSub.scroll.max < cMax600, "Customers scrollMax decreased at Tall")

	-- 6. Driver Messages & Earnings: scroll viewports follow Tall height
	K.SetWinH(600)
	D.ShowScreen("messages")
	w:advance(0.3)
	local msgSub = D.ui and D.ui.subs and D.ui.subs.messages
	ok(msgSub and msgSub.scroll, "Messages scroll built")
	local mH600 = msgSub.scroll:GetHeight()
	eq(K.SetWinH(820), true, "Messages: resize to 820")
	w:advance(0.2)
	ok(math.abs(msgSub.scroll:GetHeight() - (mH600 + 220)) < 1, "Messages scroll grew by +220")

	K.SetWinH(600)
	D.ShowScreen("earnings")
	w:advance(0.3)
	local earnSub = D.ui and D.ui.subs and D.ui.subs.earnings
	ok(earnSub and earnSub.scroll, "Earnings scroll built")
	local eH600 = earnSub.scroll:GetHeight()
	eq(K.SetWinH(820), true, "Earnings: resize to 820")
	w:advance(0.2)
	ok(earnSub.scroll:GetHeight() >= eH600 + 219, "Earnings scroll grew by at least +220 at Tall")

	-- 7. Fold side pane follows Tall height
	local pane = UI.Fold and UI.Fold.Pane and UI.Fold.Pane()
	if pane then eq(pane:GetHeight(), 764, "Fold side pane height is 764 at Tall") end
	K.SetWinH(600)
	if pane then eq(pane:GetHeight(), 544, "Fold side pane height restored to 544 at Normal") end

	T.clean(w)
end)


test("ui.tall.settings: default Normal, Tall capped by screen/scale, small-screen fallback, combat deferral, restore Normal", function()
	local w = T.newWorld({ screenW = 1920, screenH = 1080 })
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.coach = true
	local K = W.Mod("UI.Kit")
	local UI = W.UI

	-- Default is Normal (600)
	eq(K.WinH(), 600, "default window height is 600")
	ok(type(UI.WantedHeight) == "function", "UI.WantedHeight exists")
	local h0, fb0 = UI.WantedHeight()
	eq(h0, 600, "WantedHeight default is 600")
	eq(fb0, false, "WantedHeight default did not fall back")

	-- Pure height math: Tall capped by screenH / scale - chrome (57)
	local hTall, fbTall = UI.WantedHeight("tall", 1080, 1.15)
	eq(hTall, 820, "Tall on 1080 @ 1.15 is 820")
	eq(fbTall, false, "Tall on 1080 @ 1.15 did not fall back")
	local hMid, fbMid = UI.WantedHeight("tall", 900, 1.15)
	eq(hMid, math.floor((900 - 8) / 1.15 - 57), "Tall on 900 @ 1.15 is capped by screenH/scale")
	eq(fbMid, false, "Tall on 900 @ 1.15 did not fall back")
	local hSmall, fbSmall = UI.WantedHeight("tall", 700, 1.15)
	eq(hSmall, 600, "Tall on 700 @ 1.15 falls back to 600")
	eq(fbSmall, true, "Tall on 700 @ 1.15 reports fallback")

	-- Open Settings > Window and click Tall segment
	UI.OpenSettings("window")
	w:advance(0.5)
	local rowsSt = W.Mod("UI.Settings.Rows").st
	local seg = rowsSt and rowsSt.controls and rowsSt.controls.winHeight
	ok(seg and seg.buttons and #seg.buttons == 2, "Settings > Window has Window height segmented control (Normal / Tall)")
	eq(seg.value, "normal", "Window height segmented control starts on normal")

	-- Click Tall out of combat -> saves beside W.db.scale and raises height to 820
	a:clickOn(seg.buttons[2])
	w:advance(0.1)
	eq(W.db.winHeight, "tall", "clicking Tall saves W.db.winHeight = 'tall'")
	eq(K.WinH(), 820, "clicking Tall out of combat raises WinH to 820")
	eq(UI.state.win:GetHeight(), 820, "WuberFrame height is 820")

	-- Scale change re-checks Tall height without shrinking scale unnecessarily
	W.db.scale = 1.4
	W.Fire("SETTINGS", "scale")
	eq(K.WinH(), math.floor((1080 - 8) / 1.4 - 57), "scale 1.4 clamps Tall to fit without shrinking scale")
	ok(math.abs(UI.state.win:GetScale() - 1.4) < 0.001, "scale stays 1.4 when Tall clamps")
	W.db.scale = nil
	W.Fire("SETTINGS", "scale")
	eq(K.WinH(), 820, "clearing scale restores Tall 820")

	-- Display size shrink re-checks height (clamps then falls back to 600 on small screen)
	-- (2.9.0) at a saved 1.15 (the default is 1.0 now, and Tall fits 900 at that)
	W.db.scale = 1.15
	a.env.UIParent:SetSize(1600, 900)
	a:fire("DISPLAY_SIZE_CHANGED")
	eq(K.WinH(), math.floor((900 - 8) / 1.15 - 57), "DISPLAY_SIZE_CHANGED clamps Tall to 900 @ 1.15")
	W.db.scale = nil

	a.env.UIParent:SetSize(1280, 560) -- (#838) 700 high has room for Tall at the size such a screen draws; 560 has none
	a:fire("UI_SCALE_CHANGED")
	eq(K.WinH(), 600, "UI_SCALE_CHANGED falls back to 600 on small screen")

	-- Restore screen size -> Tall returns to 820
	a.env.UIParent:SetSize(1920, 1080)
	a:fire("DISPLAY_SIZE_CHANGED")
	eq(K.WinH(), 820, "DISPLAY_SIZE_CHANGED restores Tall 820 when room returns")

	-- Switch back to Normal out of combat -> restores 600
	a:clickOn(seg.buttons[1])
	w:advance(0.1)
	eq(W.db.winHeight, "normal", "clicking Normal saves W.db.winHeight = 'normal'")
	eq(K.WinH(), 600, "clicking Normal out of combat restores 600")

	-- Combat deferral branch 1: Normal -> Tall during combat defers until PLAYER_REGEN_ENABLED
	local toasts = {}
	local origToast = UI.Toast
	UI.Toast = function(msg, kind) toasts[#toasts + 1] = tostring(msg); if origToast then return origToast(msg, kind) end end
	w:enterCombat(a)
	a:clickOn(seg.buttons[2])
	w:advance(0.1)
	eq(W.db.winHeight, "tall", "Tall choice saved even in combat")
	eq(K.WinH(), 600, "window height does NOT change during combat (Normal -> Tall)")
	eq(toasts[#toasts], "Window height changes after combat", "combat deferral shows combat toast")
	w:leaveCombat(a)
	w:advance(0.5)
	eq(K.WinH(), 820, "deferred Tall applies after PLAYER_REGEN_ENABLED")

	-- Combat deferral branch 2: Tall -> Normal during combat defers until PLAYER_REGEN_ENABLED
	w:enterCombat(a)
	a:clickOn(seg.buttons[1])
	w:advance(0.1)
	eq(W.db.winHeight, "normal", "Normal choice saved even in combat")
	eq(K.WinH(), 820, "window height does NOT change during combat (Tall -> Normal)")
	w:leaveCombat(a)
	w:advance(0.5)
	eq(K.WinH(), 600, "deferred Normal applies after PLAYER_REGEN_ENABLED")

	-- Small-screen user click falls back to 600 and toasts
	a.env.UIParent:SetSize(1280, 560)
	a:clickOn(seg.buttons[2])
	w:advance(0.1)
	eq(W.db.winHeight, "tall", "Tall saved even when screen is currently too small")
	eq(K.WinH(), 600, "clicking Tall on small screen stays at 600")
	eq(toasts[#toasts], "Not enough room for Tall.", "small-screen Tall shows fallback toast")
	UI.Toast = origToast

	-- Settings home summary reflects Tall in Simple mode and stays unchanged at Normal
	local FindMod = W.Mod("UI.Settings.Find")
	local defS = Fit.defaultScale(a)
	local defPct = math.floor(defS * 100 + 0.5)
	W.db.advanced = false
	W.db.scale = defS
	W.db.winHeight = "normal"
	eq(FindMod.summary("window"), ("Size %d%%"):format(defPct), "Settings home summary unchanged at Normal")
	W.db.winHeight = "tall"
	eq(FindMod.summary("window"), ("Size %d%% · tall"):format(defPct), "Settings home summary shows tall when Tall is on")

	-- UI.UpdateSettings syncs segmented control from W.db.winHeight
	W.db.winHeight = "normal"
	UI.UpdateSettings()
	eq(seg.value, "normal", "UpdateSettings syncs segmented control to normal")
	W.db.winHeight = "tall"
	UI.UpdateSettings()
	eq(seg.value, "tall", "UpdateSettings syncs segmented control to tall")

	T.clean(w)
end)

test("ui.tall.settings: saved Tall choice restores on login", function()
	local w = T.newWorld({ screenW = 1920, screenH = 1080 })
	local a = T.driver(w, T.ANITA, { spot = "Undercity", saved = { Wuber = { winHeight = "tall", coach = true } } })
	w:advance(15)
	local W = a.W
	local K = W.Mod("UI.Kit")
	eq(W.db.winHeight, "tall", "saved W.db.winHeight loaded")
	eq(K.WinH(), 820, "saved Tall height applied at login")
	eq(W.UI.state.win:GetHeight(), 820, "WuberFrame height is 820 at login")
	T.clean(w)
end)

test("ui.window: the minimap button and /wuber while the window is closing open it again", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local UI = r.W.UI
	local ui = UI.state
	for _, way in ipairs({ "minimap", "slash" }) do
		local function again()
			if way == "minimap" then r:clickOn(ui.minimap) else r:slash("/wuber") end
		end
		if not UI.IsShown() then UI.Toggle(true) end
		w:advance(2)
		ok(UI.IsShown() and not ui.closing, way .. ": the window is open")
		r:clickOn(ui.close)
		w:advance(0.05)
		eq(ui.closing, true, way .. ": it is closing")
		again()
		w:advance(1)
		ok(UI.IsShown(), way .. ": it is open again")
		ok(not ui.closing, way .. ": and no longer closing")
		again()
		w:advance(1)
		eq(UI.IsShown(), false, way .. ": the next click closes it as ever")
		again()
		w:advance(1)
		ok(UI.IsShown(), way .. ": and the one after opens it")
	end
	T.clean(w)
end)

test("ui.window: login keeps secure frames and minimap active while deferring window interior and living FX", function()
	local w = T.newWorld({ screenW = 1920, screenH = 1080 })
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local W = r.W
	local UI, ui = W.UI, W.UI.state
	-- 1. Secure frames and minimap exist at login; window interior is deferred
	for _, name in ipairs({ "WuberRequestButton", "WuberCancelButton", "WuberGoButton", "WuberAdvertButton", "WuberEatsAdvertButton", "WuberShareButton", "WuberHeardButton" }) do
		ok(type(r.env[name]) == "table", "secure frame built at PLAYER_LOGIN: " .. name)
	end
	ok(ui.minimap ~= nil, "minimap icon built at PLAYER_LOGIN")
	ok(ui.win ~= nil and r.env.WuberFrame == ui.win, "WuberFrame shell exists at PLAYER_LOGIN")
	eq(ui.win:IsShown(), false, "window starts hidden")
	ok(not ui.winBuilt, "window interior deferred at PLAYER_LOGIN")
	eq(#ui.tabs, 0, "no tabs constructed at PLAYER_LOGIN")
	eq(rawget(ui.screens, "home"), nil, "Home screen deferred at PLAYER_LOGIN")
	-- 2. Living skins and FX stay lazy on default classic theme
	local S = W.Theme and W.Theme.Skins
	eq(next(S.MAP), nil, "no living skin palette built on classic login")
	eq(#S.PENDING, 9, "9 lazy skin entries pending")
	local mStats = W.FX.Motion.Stats()
	eq(mStats.registered, 0, "FX.Motion has 0 registered handles at login")
	eq(mStats.driverShown, false, "FX.Motion driver hidden at login")
	local lpStats = W.LivingParticles.Stats()
	eq(lpStats.layers, 0, "FX.Particles has 0 layers at login")
	eq(lpStats.pooled, 0, "FX.Particles has 0 pooled textures at login")
	eq(lpStats.driverRunning, false, "FX.Particles driver stopped at login")
	-- 3. UI.* and WuberAPI.* calls before first open are nil-safe and do not build the window
	eq(UI.IsShown(), false, "UI.IsShown false before open")
	UI.Toggle(false)
	UI.Refresh(true)
	UI.RefreshNow()
	UI.SetSearch("Orgrimmar")
	UI.ApplyScale()
	ok(type(UI.HeadRoom()) == "number", "UI.HeadRoom nil-safe before open")
	UI.HeadLayout()
	UI.HeadPush()
	UI.PaintGear(false)
	UI.SyncClose()
	eq(UI.GetTab("Ride"), nil, "UI.GetTab nil before open")
	eq(UI.TabsHidden(), false, "UI.TabsHidden nil-safe before open")
	ok(type(r.env.WuberAPI.Drivers()) == "table", "WuberAPI.Drivers works before open")
	ok(type(r.env.WuberAPI.IsOnNetwork()) == "boolean", "WuberAPI.IsOnNetwork works before open")
	eq(r.env.WuberAPI.Driving(), nil, "WuberAPI.Driving works before open")
	W.db.advanced = false
	eq(UI.Show("drive"), false, "Show('drive') returns false in Simple mode without building interior")
	ok(not ui.winBuilt, "nil-safe calls before first open did not build window interior")
	-- 4. First UI.Toggle(true) builds the window cleanly and opens on Home
	UI.Toggle(true)
	w:advance(1)
	ok(ui.winBuilt, "first open builds window interior")
	eq(UI.IsShown(), true, "window is shown")
	ok(rawget(ui.screens, "home") ~= nil, "Home screen built on open")
	eq(#w.errors, 0, "zero Lua errors on deferred login + first open")
	T.clean(w)
end)

test("ui.window: direct UI.OpenSettings and UI.OpenHelp before first open build the window on demand", function()
	local w = T.newWorld({ screenW = 1920, screenH = 1080 })
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	local UI = r.W.UI
	ok(not UI.state.winBuilt, "deferred at login")
	ok(UI.OpenSettings() ~= false, "UI.OpenSettings succeeds before first open")
	ok(UI.state.winBuilt and UI.SettingsShown(), "Settings built and shown")
	UI.CloseSettings(true)
	UI.Toggle(false)
	w:advance(1)
	T.clean(w)

	local w2 = T.newWorld({ screenW = 1920, screenH = 1080 })
	local r2 = T.rider(w2, T.TESTCHAR)
	w2:advance(15)
	local UI2 = r2.W.UI
	ok(not UI2.state.winBuilt, "deferred at login (help)")
	ok(UI2.OpenHelp() ~= false, "UI.OpenHelp succeeds before first open")
	ok(UI2.state.winBuilt and UI2.HelpShown(), "Help built and shown")
	eq(#w2.errors, 0, "zero Lua errors")
	T.clean(w2)
end)

test("ui.window: first open via minimap click, /wuber slash, or OpenSettings builds the window interior cleanly", function()
	for _, way in ipairs({ "minimap", "slash", "settings" }) do
		local w = T.newWorld({ screenW = 1920, screenH = 1080 })
		local r = T.rider(w, T.TESTCHAR)
		w:advance(15)
		local UI = r.W.UI
		local ui = UI.state
		ok(not ui.winBuilt, way .. ": window interior deferred at login")
		eq(UI.GetTab("Ride"), nil, way .. ": no Ride tab at login")
		eq(UI.IsShown(), false, way .. ": not shown at login")
		eq(#w.errors, 0, way .. ": no Lua error at login")
		if way == "minimap" then r:clickOn(ui.minimap)
		elseif way == "slash" then r:slash("/wuber")
		else ok(UI.OpenSettings("window"), "settings: OpenSettings opens before first open") end
		w:advance(2)
		ok(ui.winBuilt and ui.win ~= nil and r.env.WuberFrame == ui.win, way .. ": first open builds window interior")
		ok(UI.IsShown(), way .. ": window is shown")
		ok(UI.GetTab("Ride") ~= nil, way .. ": Ride tab exists")
		eq(#w.errors, 0, way .. ": no Lua error on first open (" .. tostring(w.errors[1]) .. ")")
		T.clean(w)
	end
end)

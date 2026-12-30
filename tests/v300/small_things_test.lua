-- Small things on the screens: an arrow under the pointer, a tapped hour with a long line, a name typed at a busy moment, a refused taxi
-- name, a setting found before the window was unfolded, a note's box, a crown that stands still, a card at a loading screen.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local inRealWords = dofile(T.dir .. "/v3_riderparts/realwords.lua")

test("v300 small: Wrapped's arrow goes when the last page has come under the pointer", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, now = r.W, r.env.date("*t")
	local y, m = now.year, now.month - 1
	if m < 1 then y, m = y - 1, 12 end
	local base = r.env.time({ year = y, month = m, day = 15, hour = 12, min = 0, sec = 0 })
	W.db.rides = {}
	for i = 1, 3 do W.db.rides[i] = { dest = "Ratchet", from = "Crossroads", driver = "Mia Runner", price = 5000, at = base + i * 3600, saved = 180, stars = 5 } end
	W.UI.Toggle(true) W.UI.EndSplash() W.UI.SelectTab("Trips") w:advance(1)
	local Mod = W.Mod("UI.Rider.Wrapped")
	ok(Mod.Open(y, m), "control: it opens") w:advance(1)
	local st = Mod.Story()
	st.right:GetScript("OnEnter")(st.right)
	ok(st.right.arrow:GetAlpha() > 0.5, "control: the arrow is there")
	for _ = 1, #st.slides do if st.slides[st.index + 1] then Mod.Next() w:advance(0.5) end end
	eq(st.slides[st.index + 1], nil, "control: the last page")
	eq(st.right.arrow:GetAlpha(), 0, "no arrow to nowhere")
	Mod.Prev() w:advance(0.5)
	ok(st.right.arrow:GetAlpha() > 0.5, "one back: there is a next page again")
	st.right:GetScript("OnLeave")(st.right)
	eq(st.right.arrow:GetAlpha(), 0, "the pointer is gone")
	T.clean(w)
end)

test("v300 small: a tapped hour with a long line makes the map in the side pane taller at once", function() inRealWords(T, function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	local W, D, Theme = d.W, d.W.Driver, d.W.Theme
	W.Drive.Heatmap = function() return { { wday = 3, hour = 20, copper = 29000, rides = 5, open = 60, asks = 6 } } end
	local c = Theme.Column(d.env.CreateFrame("Frame", nil, d.env.UIParent), { pad = 0 })
	c:GetParent():SetSize(240, 600) c:GetParent():SetPoint("CENTER") c:SetAllPoints(c:GetParent())
	local hm = D.BuildHeatmap(c.body or c, 240)
	c:Add(hm)
	D.PaintHeatmap(hm, 7, "me")
	c:Layout() w:advance(0.5)
	local was, said = hm:GetHeight(), 0
	hm.onResize = function() said = said + 1 end
	local Mod = W.Mod("UI.Driver.Earnings")
	local data = Mod.HeatData
	Mod.HeatData = function(...) local out = data(...) out.info = ("Tuesday at eight in the evening is a very good hour "):rep(4) return out end
	local pick for _, b in pairs(hm.byId) do pick = pick or b end
	hm.onPick(pick.id, pick)
	Mod.HeatData = data
	ok(hm.info:GetText():find("very good hour", 1, true), "control: the long line")
	ok(hm:GetHeight() > was + 10, "taller: " .. was .. " -> " .. hm:GetHeight())
	eq(said, 1, "and its page is told")
	T.clean(w)
end) end)

test("v300 small: a name typed while the crew's rows are moving stays in its box", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.openDrive(d) w:advance(1)
	d.W.Driver.ShowScreen("crew") w:advance(1)
	local v = d.W.Mod("UI.Driver.Crew").view
	d:scrollIntoView(v.adder.add) w:advance(0.5)
	d:type(v.adder.field.edit, "Eve Mo", false)
	v.still:Moved()
	d:clickOn(v.adder.add)
	eq(v.adder.field:Text(), "Eve Mo", "not asked yet: the words stay")
	w:advance(1)
	d:clickOn(v.adder.add)
	eq(v.adder.field:Text(), "", "asked")
	w:advance(1)
	T.clean(w)
end)

test("v300 small: a taxi name that is refused leaves the price and the place as they were", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = d.W
	W.SetAdvanced(true)
	local c = W.Char()
	c.price, c.dest, c.service = 20000, "Undercity", ""
	W.CleanService = function() return nil, "spam" end
	local Mod = W.Mod("UI.Driver.Sheets")
	local done, why = W.UI.Act(Mod, "savePrice", { price = "3g", mode = "choose", place = "Orgrimmar", also = "", name = "Some Name" })
	eq(done, false) eq(why, "name")
	eq(W.Char().price, 20000, "the price") eq(W.Char().dest, "Undercity", "the place")
	T.clean(w)
end)

test("v300 small: a setting found before the window was unfolded is scrolled to where it stands now", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	T.settle(w)
	r.W.db.fold = { v = 1, pages = {}, narrow = true }
	r.W.UI.Toggle(true) w:advance(2)
	r.W.UI.OpenSettings() w:advance(1)
	local P, F = r.W.Mod("UI.Settings.Panel"), r.W.Mod("UI.Settings.Find")
	P.search("sounds") w:advance(0.3)
	local m
	for _, hit in ipairs(F.match("sounds")) do if hit.label == "Sounds" then m = hit end end
	ok(m, "control: found")
	m.y = m.y + 150 -- (what it was in the other width)
	P.openResult(m) w:advance(0.5)
	local real
	for _, x in ipairs(F.searchable()) do if x.rec == m.rec then real = x.y end end
	local st = r.W.UI.settings
	ok(math.abs(st.scrollTarget - math.max(0, real - 4)) < 1, "scrolled to " .. tostring(st.scrollTarget) .. ", it stands at " .. real)
	T.clean(w)
end)

test("v300 small: other words in a note's box stand at its top, however far the ones before were scrolled", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local f = r.W.Theme.Field(r.env.UIParent, 200, 60, { multi = true, placeholder = "A note" })
	f:SetPoint("CENTER")
	f.edit:GetScript("OnCursorChanged")(f.edit, 0, -200, 1, 14)
	ok(f.scrolled > 0, "control: scrolled")
	f:SetText("")
	eq(f.scrolled, 0)
	local y
	for i = 1, f.edit:GetNumPoints() do local at, _, _, _, dy = f.edit:GetPoint(i) if at == "TOPLEFT" then y = dy end end
	eq(y, -8, "the box shows its first line")
	T.clean(w)
end)

test("v300 small: a crown that is held still has no glint and no mote standing on it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.db.fx, W.db.reduceMotion = nil, false
	W.FX.Refresh()
	local f = W.FX.Crown(r.env.UIParent, 64)
	f:SetPoint("CENTER") f:Show()
	w:advance(1)
	ok(f.motes and f.motes[1]:IsShown(), "control: motes go round it")
	f:SetStill(true)
	w:advance(0.5)
	ok(not f.motes[1]:IsShown(), "no mote") ok(not f.glintShown, "no glint")
	T.clean(w)
end)

test("v300 small: a GLOW UP card does not come along through a loading screen", function()
	local w = T.newWorld()
	local c = T.rider(w, "Pat Rider")
	c.W.db.fx, c.W.db.reduceMotion = "full", false
	c.W.Fire("SETTINGS", "fx")
	w:advance(30)
	c.W.FX.OnGlow({ side = "rider", tier = 3, up = true }, "Bob")
	local M = c.W.Mod("FX.Moments")
	w:advance(0.5)
	ok(M.GlowRun(), "control: it plays")
	c:fire("PLAYER_LEAVING_WORLD") c:fire("PLAYER_ENTERING_WORLD", false, false)
	ok(not M.GlowRun(), "over")
	T.clean(w)
end)

test("v300 small: a button let go beside it is not lit as if the pointer were on it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.fx, r.W.db.reduceMotion = "full", false
	local b = r.env.CreateFrame("Button", nil, r.env.UIParent)
	b:SetSize(120, 32) b:SetPoint("CENTER")
	local h = r.W.FX.Motion.AttachLiquid(b)
	h:ShowHover() h:HideFill()
	b.IsMouseOver = function() return false end
	b:GetScript("OnMouseUp")(b, "LeftButton")
	eq(h.target, 0, "nothing under the pointer")
	b.IsMouseOver = function() return true end
	b:GetScript("OnMouseUp")(b, "LeftButton")
	ok(h.target > 0, "control: let go on it")
	T.clean(w)
end)

test("v300 small: no card comes up over the sheet with the text for the website", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	w:advance(30)
	d.W.UI.Toggle(true) w:advance(2)
	d.W.UI.Bug.OpenClaim() w:advance(1)
	ok(d.W.UI.Bug.ClaimShown(), "control: open")
	local can, why, by = d.W.UI.MayOpen("tip")
	eq(can, false) eq(why, "other") eq(by, "bug", "the sheet is what it waits for")
	T.clean(w)
end)

test("v300 small: the dots on the map's line stand still in a fight", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.fx, r.W.db.reduceMotion = "full", false
	local f = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	f:SetSize(400, 200) f:SetPoint("CENTER")
	local h = r.W.Map.RouteOnPanel(f, { x = 0.1, y = 0.5 }, { x = 0.9, y = 0.5 })
	local dots = h.frame:GetChildren()
	local ag = dots:GetAnimationGroups()
	ok(ag:IsPlaying(), "control: they run")
	r.W.InCombat = function() return true end
	r.W.Map.RouteOnPanel(f, { x = 0.1, y = 0.5 }, { x = 0.9, y = 0.5 })
	ok(not ag:IsPlaying(), "still")
	T.clean(w)
end)

test("v300 small: over to raid summons and back: the setup page does not come again", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.openDrive(d) w:advance(1)
	local D = d.W.Driver
	D.settingUp = true
	d.W.Drive.SetMode("raid") D.RefreshNow() w:advance(1)
	eq(d.W.Drive.Mode(), "raid", "control")
	ok(not D.settingUp, "through with the setup")
	T.clean(w)
end)

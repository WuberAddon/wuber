-- Version 3, UI.Driver.Decide: the two cards as they are drawn from Mod.Data.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)

local function words(c)
	local out = {}
	local function add(fs) if H.visible(fs) then out[#out + 1] = fs:GetText() end end
	add(c.count) add(c.line) add(c.note)
	for _, b in ipairs(c.answers) do add(b.label) end
	for _, fs in ipairs(c.sums) do add(fs) end
	add(c.where)
	for _, b in ipairs({ c.start, c.skip, c.back, c.finish }) do add(b.label) end
	return table.concat(out, "|")
end
local function said(d)
	local out = {}
	local function add(s) if s then out[#out + 1] = type(s) == "table" and s.label or s end end
	add(d.step) add(d.line) add(d.note)
	for _, a in ipairs(d.answers) do add(a) end
	for _, s in ipairs(d.sums) do add(s) end
	add(d.where) add(d.start) add(d.skip) add(d.back) add(d.go)
	return table.concat(out, "|")
end

test("v3 decide draw: every page shows what the data says, whatever page was up before", function()
	local p = C.driver()
	local M = p.Mod
	for _, from in ipairs({ 1, 6, 11 }) do
		for _, id in ipairs(C.PAGES) do
			M.tourShow(from == 1 and 0 or C.PAGES[from])
			M.tourShow(id == "start" and 0 or id)
			p.w:advance(0.5)
			local c, d = M.card(), M.Data(M.Kept.setup)
			eq(words(c), said(d), C.PAGES[from] .. " -> " .. id)
			eq(H.visible(c.sample), id == "window", id .. ": the grip")
			eq(H.visible(c.art), true, id .. ": the picture")
			for _, b in ipairs(c.answers) do
				if H.visible(b) then eq(b.style == "violet", b.chosen, id .. ": violet is the choice of now") end
			end
		end
	end
	M.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: a setting changed elsewhere shows at once", function()
	local p = C.driver()
	local M = p.Mod
	M.tourShow("reply")
	p.w:advance(1)
	eq(M.card().answers[1].style, "violet")
	p.DR.SetOpt("autoReply", false)
	p.W.Fire("SETTINGS", "drive.autoReply")
	eq(M.card().answers[1].style, "dark") eq(M.card().answers[2].style, "violet")
	eq(M.card().count:GetText(), "1 of 9")
	M.tourShow("ready")
	p.DR.SetOpt("clickersOffline", true)
	p.W.Fire("SETTINGS", "drive.clickersOffline")
	eq(M.card().sums[5]:GetText(), "Clickers offline: Keep driving")
	M.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: a screen check gets the page it asks for, also the one that is not asked now", function()
	local p = C.driver()
	p.DR.SetOpt("autoReply", false)
	p.Mod.tourShow("portals")
	eq(p.D.SetupPage(), "portals")
	eq(p.Mod.card().answers[2].label:GetText(), "No, only summon requests")
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: every button has a tooltip, and the same page drawn again changes nothing", function()
	local p = C.driver()
	local M = p.Mod
	for _, id in ipairs(C.PAGES) do
		M.tourShow(id == "start" and 0 or id)
		p.w:advance(0.5)
		local c = M.card()
		for _, b in ipairs({ c.x, c.start, c.skip, c.back, c.finish, unpack(c.answers) }) do
			if H.visible(b) then
				p.a:hoverOn(b)
				ok(b.wuberTipShown, id .. ": a tooltip on " .. tostring(b.label and b.label:GetText() or "the x"))
			end
		end
		local set = 0
		local real = c.line.SetText
		c.line.SetText = function(...) set = set + 1 return real(...) end
		M.layout()
		c.line.SetText = real
		eq(set, 0, id)
	end
	M.tourHide()
	T.clean(p.w)
end)

local function box(f) local r = H.rect(f) return { l = r.l, r = r.l + r.w, b = r.b, t = r.b + r.h } end
local function apart(x, y) return x.r <= y.l + 0.5 or x.l >= y.r - 0.5 or x.t <= y.b + 0.5 or x.b >= y.t - 0.5 end

test("v3 decide draw: beside the window where there is room, whole over the phone's screen where there is none", function()
	local p = C.driver()
	T.openDrive(p.a)
	p.D.ShowSetup("again")
	p.w:advance(1)
	ok(apart(box(p.Mod.card()), box(p.a.env.WuberFrame)), "1920x1080: beside it")
	T.clean(p.w)
	p = C.driver({ screen = { 1024, 768 } })
	T.openDrive(p.a)
	for _, id in ipairs(C.PAGES) do
		p.Mod.tourShow(id == "start" and 0 or id)
		p.w:advance(1)
		local c, s = box(p.Mod.card()), box(p.a.env.WuberFrame)
		ok(apart(c, s) or (c.l >= s.l and c.r <= s.r and c.b >= s.b and c.t <= s.t), "1024x768, " .. id .. ": whole over the screen, or beside it")
	end
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: dragged, it stays there from page to page; the next time it is back in its place", function()
	local p = C.driver()
	p.D.ShowSetup("again")
	p.w:advance(1)
	local c = p.Mod.card()
	local home = box(c)
	p.a:drag(c, -300, -120)
	p.w:advance(1)
	local at = box(c)
	ok(math.abs(at.l - home.l + 300) < 1 and math.abs(at.t - home.t + 120) < 1, "it went along")
	p.a:clickOn(c.start)
	p.a:moveMouse(1, 1)
	p.w:advance(2)
	local now = box(c)
	ok(math.abs(now.l - at.l) < 1, "the next page: the same place (" .. now.l .. ", " .. at.l .. ")")
	p.a:clickOn(c.x)
	p.w:advance(1)
	p.D.ShowSetup("again")
	p.w:advance(1)
	ok(math.abs(box(c).l - home.l) < 1, "opened again: beside the window")
	p.D.SetupDone()
	T.clean(p.w)
end)

-- through every page with real clicks, the mouse taken off the card after each; each(page, box) is told where it stands
local function walk(p, each)
	local c = p.Mod.card()
	for _, id in ipairs(C.PAGES) do
		p.a:moveMouse(1, 1)
		p.w:advance(2.5)
		eq(tostring(p.D.SetupPage()), id == "start" and "0" or id)
		each(id, box(c))
		if id ~= "ready" then p.a:clickOn(H.visible(c.start) and c.start or H.visible(c.answers[1]) and c.answers[1] or c.finish) end
	end
end

test("v3 decide draw: left and top stay the same on every page, also with another card up and on a small display", function() C.realWidths(function()
	for _, screen in ipairs({ { 1920, 1080 }, { 2560, 1440 }, { 1366, 768 }, { 1024, 768 } }) do
		for _, other in ipairs({ true, false }) do
			local p = C.driver({ screen = screen })
			T.openDrive(p.a)
			p.W.UI.MaybeSize()
			p.w:advance(1)
			local size = rawget(p.a.env, "WuberSizeCard")
			if screen[1] == 1920 then ok(size and H.visible(size), "the size card is up") end
			if not other and size then size:Hide() end
			p.D.SetOnline(true)
			local first
			walk(p, function(id, b)
				first = first or b
				local name = ("%dx%d %s %s"):format(screen[1], screen[2], tostring(other), id)
				ok(math.abs(b.l - first.l) < 1 and math.abs(b.t - first.t) < 1,
					("%s: at %.0f, %.0f and not %.0f, %.0f"):format(name, b.l, b.t, first.l, first.t))
				ok(b.b >= 0 and b.t <= screen[2] and b.l >= 0 and b.r <= screen[1], name .. ": whole on the screen")
			end)
			p.D.SetupDone()
			T.clean(p.w)
		end
	end
end) end)

test("v3 decide draw: dragged up or down, it keeps its left and top edge on every page, and is pushed back only where it would stick out", function() C.realWidths(function()
	for _, dy in ipairs({ 1, -90, -1000 }) do -- (up to the top of the screen, a little down, down to its foot)
		local p = C.driver()
		p.D.ShowSetup("again")
		p.w:advance(1)
		local c = p.Mod.card()
		local b0 = box(c)
		p.a:drag(c, -300, dy == 1 and 1078 - b0.t or math.max(dy, 2 - b0.b))
		local put = box(c)
		walk(p, function(id, b)
			ok(math.abs(b.l - put.l) < 1, id .. ": left " .. b.l .. ", put at " .. put.l)
			local want = math.max(put.t, b.t - b.b) -- (as low as it was put, but whole)
			ok(math.abs(b.t - want) < 1.5, ("%s, %d: top %.0f, and not %.0f"):format(id, dy, b.t, want))
			ok(b.b >= -1 and b.t <= 1081, id .. ": whole on the screen")
		end)
		p.D.SetupDone()
		T.clean(p.w)
	end
end) end)

test("v3 decide draw: it goes along with the window, and finds its place again when the window opens under it", function()
	local p = C.driver()
	T.openDrive(p.a)
	p.D.ShowSetup("again")
	p.w:advance(1)
	local c, win = p.Mod.card(), p.a.env.WuberFrame
	p.a:clickOn(c.start)
	p.a:moveMouse(1, 1)
	p.w:advance(2)
	local l, x = box(c).l, box(win).l
	p.W.Fire("WINDOW_DRAG", true)
	win:ClearAllPoints()
	win:SetPoint("BOTTOMLEFT", p.a.env.UIParent, "BOTTOMLEFT", x - 150, 200)
	ok(math.abs(box(c).l - (l - 150)) < 1, "while it is dragged: " .. box(c).l .. ", before " .. l)
	p.W.Fire("WINDOW_DRAG", false)
	p.w:advance(2)
	ok(apart(box(c), box(win)), "beside it after that")
	T.clean(p.w)
	for _, screen in ipairs({ { 1920, 1080 }, { 1024, 768 } }) do
		p = C.driver({ screen = screen })
		p.W.UI.Toggle(false)
		p.D.ShowSetup("again")
		p.w:advance(1)
		p.a:moveMouse(1, 1)
		T.openDrive(p.a)
		p.w:advance(3)
		local b, s = box(p.Mod.card()), box(p.a.env.WuberFrame)
		ok(apart(b, s) or (b.l >= s.l and b.r <= s.r and b.b >= s.b and b.t <= s.t), screen[1] .. ": whole over the screen, or beside it")
		T.clean(p.w)
	end
end)

test("v3 decide draw: a big button that comes under it after it opened gets its place back", function()
	local p = C.driver()
	p.W.UI.Toggle(false)
	p.D.ShowSetup("again")
	p.w:advance(1)
	local c = p.Mod.card()
	p.a:clickOn(c.start)
	p.a:moveMouse(1, 1)
	p.w:advance(1.5)
	local b, btn = box(c), p.a.env.WuberDriveButton
	btn:SetParent(p.a.env.UIParent)
	btn:ClearAllPoints()
	btn:SetPoint("BOTTOMLEFT", p.a.env.UIParent, "BOTTOMLEFT", b.l + 40, b.b + 40)
	btn:Show()
	ok(H.visible(btn) and not apart(box(btn), box(c)), "it lies under the setup")
	p.w:advance(2.5)
	ok(H.visible(btn) and apart(box(btn), box(c)), "the setup made room")
	p.D.SetupDone()
	T.clean(p.w)
end)

test("v3 decide draw: where there is room each answer stands on one line, and a setting's name on its own", function() C.realWidths(function()
	local p = C.driver()
	T.openDrive(p.a)
	for _, id in ipairs(C.PAGES) do
		p.Mod.tourShow(id == "start" and 0 or id)
		p.w:advance(0.5)
		local c = p.Mod.card()
		for _, b in ipairs(c.answers) do
			if H.visible(b) then eq(b.label:GetNumLines(), 1, id .. ": " .. b.label:GetText()) end
		end
		local where = p.Mod.Data(p.Mod.Kept.setup).where
		if where and where:find("Settings", 1, true) then ok(where:find(":\n%u"), id .. ": " .. where) end
	end
	p.Mod.tourHide()
	T.clean(p.w)
end) end)

test("v3 decide draw: the setup is opaque by its own fill, and the pop-up's gold line is as strong all round, in every theme", function()
	local p = C.driver({ char = { youDecide = 1 } })
	local TH = p.W.Theme
	p.Mod.tourShow(0)
	p.D.ShowWuberHourPop(true)
	local c, pop = p.Mod.card(), p.D.WuberHourPopCard()
	for _, id in ipairs({ "daylight", "contrast", TH.THEME_ORDER[1] }) do
		TH.SetTheme(id)
		p.w:advance(0.5)
		local fill, edge = c.card.surface.fill, pop.card.surface.edge
		eq(c.bg, fill, "no second panel, whose corners would show")
		eq(fill.alpha, 1, id)
		local r, g, b = TH.RGB(TH.Look("float.fill"))
		local r2, g2, b2 = TH.RGB(fill.colour)
		ok(math.abs(r - r2) + math.abs(g - g2) + math.abs(b - b2) < 0.001, id .. ": the theme's own colour")
		eq(edge.colour, "gold", id) eq(edge.low, edge.alpha, id .. ": no weaker at the foot")
	end
	p.Mod.tourHide()
	p.D.HideWuberHourPop()
	T.clean(p.w)
end)

test("v3 decide draw: real clicks: a fast double click on Start asks the first question and leaves it unanswered", function()
	local p = C.driver()
	p.D.ShowSetup("again")
	p.w:advance(1)
	local c = p.Mod.card()
	p.a:clickOn(c.start)
	p.a:clickOn(c.answers[1])
	eq(p.D.SetupPage(), "reply")
	p.w:advance(0.5)
	p.a:clickOn(c.answers[2])
	eq(p.D.SetupPage(), "invite") eq(p.DR.opts().autoReply, false)
	p.D.SetupDone()
	T.clean(p.w)
end)

test("v3 decide draw: the pop-up shows its data, in gold, and its x is there", function()
	local p = C.driver({ char = { youDecide = 1 } })
	p.D.ShowWuberHourPop(true)
	p.w:advance(1)
	local c, d = p.D.WuberHourPopCard(), p.Mod.Data(p.Mod.Kept.hour)
	eq(c.title:GetText(), d.title) eq(c.text:GetText(), d.text)
	eq(c.joinBtn.label:GetText(), d.join.label) eq(c.skipBtn.label:GetText(), d.skip.label) eq(c.everyDayBtn.label:GetText(), d.every.label)
	eq(c.joinBtn.style, "primary", "one main button") eq(c.skipBtn.style, "dark") eq(c.everyDayBtn.style, "ghost")
	ok(H.visible(c.logo) and H.visible(c.x))
	p.D.HideWuberHourPop()
	p.w:advance(1)
	ok(not H.visible(c), "gone") eq(p.Mod.Kept.hour.on, nil)
	T.clean(p.w)
end)

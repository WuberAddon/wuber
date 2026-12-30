-- Version 3, UI.Driver.Decide: the card as it is drawn from Mod.Data.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)

-- every word on the card, top to bottom, and the same from the data
local function words(c)
	local out = {}
	local function add(fs) if H.visible(fs) then out[#out + 1] = fs:GetText() end end
	add(c.title) add(c.intro)
	for _, r in ipairs(c.rows) do
		add(r.line)
		for _, b in ipairs(r.seg.buttons) do add(b.label) end
	end
	add(c.done.label)
	return table.concat(out, "|")
end
local function said(d)
	local out = { "You Drive, You Decide", d.intro }
	for _, r in ipairs(d.rows) do
		out[#out + 1] = r.line
		for _, a in ipairs(r.answers) do out[#out + 1] = a.label end
	end
	out[#out + 1] = d.done.label
	return table.concat(out, "|")
end
-- the values lit on the card, one of each row
local function lit(c)
	local out = {}
	for _, r in ipairs(c.rows) do
		for _, b in ipairs(r.seg.buttons) do if H.visible(b) and not b.chosen.hidden then out[#out + 1] = tostring(b.value) end end
	end
	return table.concat(out, " ")
end
local function values(d)
	local out = {}
	for i, r in ipairs(d.rows) do out[i] = tostring(r.value) end
	return table.concat(out, " ")
end

test("v3 decide draw: the page shows what the data says, all of it at once, with one lit answer in each row", function()
	local p = C.driver()
	local M = p.Mod
	for _, open in ipairs({ false, true }) do
		M.tourShow(0, open)
		p.w:advance(0.5)
		local c, d = M.card(), M.Data(M.Kept.setup)
		eq(words(c), said(d)) eq(lit(c), values(d))
		eq(#c.rows, 5)
		for _, r in ipairs(c.rows) do eq(H.visible(r.art), true, r.id .. ": the picture") end
		eq(c.column.scroll.max, 0, "nothing to scroll")
	end
	M.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: real clicks: every answer of every row is lit at once, and nothing on the page moves", function()
	local p = C.driver()
	local M = p.Mod
	p.D.ShowSetup("again")
	p.w:advance(1)
	local c = M.card()
	local function places()
		local out = {}
		for _, f in ipairs({ c, c.done, c.rows[1], c.rows[2], c.rows[3], c.rows[4], c.rows[5] }) do
			local r = H.rect(f)
			out[#out + 1] = ("%.1f %.1f %.1f %.1f"):format(r.l, r.b, r.w, r.h)
		end
		return table.concat(out, ", ")
	end
	local at = places()
	for i, row in ipairs(C.ROWS) do
		for k = #row.values, 1, -1 do
			p.a:clickOn(c.rows[i].seg.buttons[k])
			p.w:advance(0.1)
			eq(M.Data(M.Kept.setup).rows[i].value, row.values[k], row.id)
			eq(lit(c), values(M.Data(M.Kept.setup)), row.id)
			eq(places(), at, row.id .. ": all stands where it stood")
			for key, v in pairs(row.set(row.values[k])) do eq(p.DR.Opt(key), v, row.id .. ": " .. key) end
		end
	end
	p.D.SetupDone()
	T.clean(p.w)
end)

test("v3 decide draw: a setting changed elsewhere shows at once", function()
	local p = C.driver()
	local M = p.Mod
	M.tourShow(0)
	p.w:advance(1)
	eq(lit(M.card()), "true true true quiet false")
	for key, v in pairs({ autoReply = false, tellBlocked = true, clickersOffline = true }) do
		p.DR.SetOpt(key, v)
		p.W.Fire("SETTINGS", "drive." .. key)
	end
	eq(lit(M.card()), "false true true tell true")
	M.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: every button has a tooltip, and the page drawn again changes nothing", function()
	local p = C.driver()
	local M = p.Mod
	M.tourShow(0)
	p.w:advance(0.5)
	local c = M.card()
	local all = { c.x, c.done }
	for _, r in ipairs(c.rows) do for _, b in ipairs(r.seg.buttons) do all[#all + 1] = b end end
	eq(#all, 13)
	for _, b in ipairs(all) do
		p.a:hoverOn(b)
		ok(b.wuberTipShown, "a tooltip on " .. tostring(b.label and b.label:GetText() or "the x"))
	end
	local set = 0
	for _, r in ipairs(c.rows) do
		local real = r.line.SetText
		r.line.SetText = function(...) set = set + 1 return real(...) end
	end
	M.layout()
	eq(set, 0)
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
	p.Mod.tourShow(0)
	p.w:advance(1)
	local c, s = box(p.Mod.card()), box(p.a.env.WuberFrame)
	ok(apart(c, s) or (c.l >= s.l and c.r <= s.r and c.b >= s.b and c.t <= s.t), "1024x768: whole over the screen, or beside it")
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: dragged, it stays there while answers are clicked; the next time it is back in its place", function()
	local p = C.driver()
	p.D.ShowSetup("again")
	p.w:advance(1)
	local c = p.Mod.card()
	local home = box(c)
	p.a:drag(c, -300, -120)
	p.w:advance(1)
	local at = box(c)
	ok(math.abs(at.l - home.l + 300) < 1 and math.abs(at.t - home.t + 120) < 1, "it went along")
	p.a:clickOn(c.rows[1].seg.buttons[2])
	p.a:moveMouse(1, 1)
	p.w:advance(2)
	local now = box(c)
	ok(math.abs(now.l - at.l) < 1 and math.abs(now.t - at.t) < 1, "after an answer: the same place (" .. now.l .. ", " .. at.l .. ")")
	p.a:clickOn(c.x)
	p.w:advance(1)
	p.D.ShowSetup("again")
	p.w:advance(1)
	ok(math.abs(box(c).l - home.l) < 1, "opened again: beside the window")
	p.D.SetupDone()
	T.clean(p.w)
end)

-- an answer of every row with real clicks, the mouse taken off the card after each; each(what, box) is told where it stands
local function walk(p, each)
	local c = p.Mod.card()
	for i = 0, #c.rows do
		if i > 0 then p.a:clickOn(c.rows[i].seg.buttons[2]) end
		p.a:moveMouse(1, 1)
		p.w:advance(2.5)
		each("after row " .. i, box(c))
	end
end

test("v3 decide draw: left and top stay the same whatever is clicked, also with another card up and on a small display", function() C.realWidths(function()
	for _, screen in ipairs({ { 1920, 1080 }, { 2560, 1440 }, { 1366, 768 }, { 1024, 768 } }) do
		for _, other in ipairs({ true, false }) do
			local p = C.driver({ screen = screen })
			T.openDrive(p.a)
			local ch = p.W.Char()
			ch.rank, ch.pioneerClaimSeen, ch.firstFareSeen = { n = 10, seen = {}, cardRung = 2 }, true, true
			local card = other and p.W.UI.RankCard()
			p.w:advance(1)
			if other and screen[1] == 1920 then ok(card and H.visible(card), "the card of a new title is up") end
			p.D.ShowSetup("again") -- (3.0.0: only by a click, no longer before the first Open)
			local first
			walk(p, function(what, b)
				first = first or b
				local name = ("%dx%d %s %s"):format(screen[1], screen[2], tostring(other), what)
				ok(math.abs(b.l - first.l) < 1 and math.abs(b.t - first.t) < 1,
					("%s: at %.0f, %.0f and not %.0f, %.0f"):format(name, b.l, b.t, first.l, first.t))
				ok(b.b >= 0 and b.t <= screen[2] and b.l >= 0 and b.r <= screen[1], name .. ": whole on the screen")
				eq(p.Mod.card().column.scroll.max, 0, name .. ": nothing to scroll")
			end)
			p.D.SetupDone()
			T.clean(p.w)
		end
	end
end) end)

test("v3 decide draw: dragged up or down, it keeps its left and top edge, and is pushed back only where it would stick out", function() C.realWidths(function()
	for _, dy in ipairs({ 1, -90, -1000 }) do -- (up to the top of the screen, a little down, down to its foot)
		local p = C.driver()
		p.D.ShowSetup("again")
		p.w:advance(1)
		local c = p.Mod.card()
		local b0 = box(c)
		p.a:drag(c, -300, dy == 1 and 1078 - b0.t or math.max(dy, 2 - b0.b), { b0.l + 40, b0.t - 6 }) -- (by its head)
		local put = box(c)
		walk(p, function(what, b)
			ok(math.abs(b.l - put.l) < 1, what .. ": left " .. b.l .. ", put at " .. put.l)
			local want = math.max(put.t, b.t - b.b) -- (as low as it was put, but whole)
			ok(math.abs(b.t - want) < 1.5, ("%s, %d: top %.0f, and not %.0f"):format(what, dy, b.t, want))
			ok(b.b >= -1 and b.t <= 1081, what .. ": whole on the screen")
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
	p.a:clickOn(c.rows[1].seg.buttons[2])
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
	p.a:clickOn(c.rows[1].seg.buttons[2])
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

test("v3 decide draw: where there is room every line and every answer stands on one line, the answers side by side", function() C.realWidths(function()
	local p = C.driver()
	T.openDrive(p.a)
	p.Mod.tourShow(0)
	p.w:advance(0.5)
	local c = p.Mod.card()
	eq(c.wide, 440, "the wide card")
	eq(c.intro:GetNumLines(), 1)
	for _, r in ipairs(c.rows) do
		eq(r.line:GetNumLines(), 1, r.line:GetText())
		eq(r.seg.stacked, false, r.id)
		for _, b in ipairs(r.seg.buttons) do eq(b.label:GetNumLines(), 1, r.id .. ": " .. b.label:GetText()) end
	end
	p.Mod.tourHide()
	T.clean(p.w)
end) end)

test("v3 decide draw: the setup is opaque by its own fill in every theme", function()
	local p = C.driver({ char = { youDecide = 1 } })
	local TH = p.W.Theme
	p.Mod.tourShow(0)
	local c = p.Mod.card()
	for _, id in ipairs({ "daylight", "contrast", TH.THEME_ORDER[1] }) do
		TH.SetTheme(id)
		p.w:advance(0.5)
		local fill = c.card.surface.fill
		eq(c.bg, fill, "no second panel, whose corners would show")
		eq(fill.alpha, 1, id)
		local r, g, b = TH.RGB(TH.Look("float.fill"))
		local r2, g2, b2 = TH.RGB(fill.colour)
		ok(math.abs(r - r2) + math.abs(g - g2) + math.abs(b - b2) < 0.001, id .. ": the theme's own colour")
	end
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide draw: real clicks: a click that comes with the page is no answer, and the row shows what is set", function()
	local p = C.driver()
	p.D.ShowSetup("again")
	local c = p.Mod.card()
	p.a:clickOn(c.rows[1].seg.buttons[2])
	eq(p.DR.opts().autoReply ~= false, true, "nothing set") eq(lit(c), "true true true quiet false", "and it says so")
	p.w:advance(0.5)
	p.a:clickOn(c.rows[1].seg.buttons[2])
	eq(p.DR.opts().autoReply, false) eq(lit(c), "false true true quiet false")
	p.D.SetupDone()
	T.clean(p.w)
end)

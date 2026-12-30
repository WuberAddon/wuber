-- Tests of the stray checker (tests/layout/stray.lua): each rule finds its own made-up fault and is quiet on a good screen; and the walk
-- through the whole window (tests/layout/stray_walk.lua) finds nothing out of its place. The same for every declared screen: tools/stray.lua
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local S = H.state
local root = T.root or H.root
local E = assert(loadfile(root .. "/tests/layout/engine.lua"))(H)
local Stray = assert(loadfile(root .. "/tests/layout/stray.lua"))(H, E)
local Walk = assert(loadfile(root .. "/tests/layout/stray_walk.lua"))(H, E, Stray, root)

local function screen()
	local w = T.newWorld()
	local c = w:addClient("Lay Out", { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true, screenW = 1000, screenH = 800 })
	local env = c.env
	local function frame(parent, x, y, wd, ht, solid)
		local f = env.CreateFrame("Frame", nil, parent or env.UIParent)
		f:SetPoint("BOTTOMLEFT", parent or env.UIParent, "BOTTOMLEFT", x, y)
		f:SetSize(wd, ht)
		S[f].lcTag = "Wuber"
		if solid then
			local t = f:CreateTexture(nil, "BACKGROUND")
			t:SetAllPoints(f)
			t:SetColorTexture(0.1, 0.1, 0.1, 1)
		end
		return f
	end
	return w, c, frame
end
local function kinds(hits)
	local seen, out = {}, {}
	for _, h in ipairs(hits) do if not seen[h.kind] then seen[h.kind] = true out[#out + 1] = h.kind end end
	table.sort(out)
	return table.concat(out, " ")
end

test("stray: a piece past its window's edge is found, and not when the window cuts it off", function()
	local _, c, frame = screen()
	local win = frame(nil, 100, 100, 300, 400, true)
	local b = frame(win, 20, 20, 60, 30, true)
	eq(kinds(Stray.judge(c)), "", "all inside")
	b:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", -30, 20)
	eq(kinds(Stray.judge(c)), "edge", "30 past the left")
	win:SetClipsChildren(true)
	eq(kinds(Stray.judge(c)), "", "the window cuts it off")
end)

test("stray: a mark that stays when the row it hangs on is scrolled out of its list, or hidden", function()
	local _, c, frame = screen()
	local win = frame(nil, 100, 100, 300, 400, true)
	local view = frame(win, 20, 100, 200, 100)
	view:SetClipsChildren(true)
	local row = frame(view, 0, 20, 200, 30, true)
	local mark = frame(win, 0, 0, 16, 16, true)
	mark:ClearAllPoints()
	mark:SetPoint("CENTER", row, "CENTER", 0, 0)
	eq(kinds(Stray.judge(c)), "", "on its row")
	row:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, -60)
	eq(kinds(Stray.judge(c)), "loose", "the row is scrolled away, the mark is not")
	row:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 20)
	row:Hide()
	eq(kinds(Stray.judge(c)), "orphan", "the row is gone, the mark is not")
end)

test("stray: a thing half over another part's card, and one that runs out of its own card", function()
	local _, c, frame = screen()
	local win = frame(nil, 100, 100, 300, 400, true)
	frame(win, 20, 100, 200, 60, true)
	local holder = frame(win, 60, 200, 40, 40)
	local t = holder:CreateTexture(nil, "ARTWORK")
	t:SetAllPoints(holder)
	t:SetTexture("Interface\\AddOns\\Wuber\\Media\\ring")
	eq(kinds(Stray.judge(c)), "", "clear of it")
	holder:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 60, 140)
	eq(kinds(Stray.judge(c)), "across", "half over the card")
	holder:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 60, 110)
	eq(kinds(Stray.judge(c)), "", "whole on the card")
	holder:Hide()
	local card = frame(win, 20, 300, 100, 40, true)
	local sign = frame(card, 80, 10, 40, 20)
	local s = sign:CreateTexture(nil, "ARTWORK")
	s:SetAllPoints(sign)
	s:SetTexture("Interface\\AddOns\\Wuber\\Media\\ring")
	eq(kinds(Stray.judge(c)), "card", "20 past its own card")
end)

test("stray: a window in a higher layer than Wuber's, a leftover, and a leap on the way", function()
	local _, c, frame = screen()
	local win = frame(nil, 100, 100, 300, 400, true)
	win:SetFrameStrata("HIGH")
	local other = frame(nil, 600, 100, 60, 60, true)
	other:SetFrameStrata("MEDIUM")
	eq(kinds(Stray.judge(c)), "", "under it")
	other:SetFrameStrata("DIALOG")
	eq(kinds(Stray.judge(c)), "layer", "over it")
	other:Hide()
	local before = Stray.marks(c)
	local late = frame(win, 10, 10, 50, 50, true)
	eq(#Stray.left(before, Stray.marks(c)), 1, "what was not there before")
	local n = 0
	local function step() n = n + 1 late:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", ({ 60, 160, 90, 110 })[n], 10) end
	eq(kinds(Stray.way(c, step, 4)), "way", "it leaps past where it ends")
end)

test("stray: the allow list is short and every entry says why", function()
	local A = dofile(root .. "/tests/layout/stray_allow.lua")
	ok(#A.list <= 48, "not a list of excuses: " .. #A.list)
	for _, a in ipairs(A.list) do
		local why = a.reason or a.known
		ok(type(why) == "string" and #why > 15 and a.kind and a.key, "an entry without a reason: " .. tostring(a.key))
	end
end)

test("stray: nothing out of its place on a walk through every page, wide and narrow, there and back, as a rider, in a ride and as a driver", function()
	local A = dofile(root .. "/tests/layout/stray_allow.lua")
	local bad, had, looks = {}, {}, 0
	local wrong = Walk.run(function(where, hits)
		looks = looks + 1
		for _, h in ipairs(hits) do
			local k = h.kind .. ": " .. h.what .. " " .. h.detail
			if not A.why(h, where) and not had[k] then had[k] = true bad[#bad + 1] = k .. " (" .. where .. ")" end
		end
	end)
	eq(table.concat(wrong, "\n"), "", "every step of the walk ran")
	ok(looks > 80, "the walk was looked at: " .. looks)
	eq(table.concat(bad, "\n"), "", "nothing out of its place")
end)

-- the faults the checker was made for, put back: each must be found again
local function steps(name, only)
	local was = H.textMetrics
	local w, c, list = Walk.WALKS[name]()
	local out = {}
	for _, s in ipairs(list) do if only[s[1]] then out[#out + 1] = s end end
	return w, c, out, function() H.textMetrics = was end
end
test("stray: the faults it was made for are found when they are put back", function()
	local w, c, list, done = steps("rider", { opened = true, settings = true })
	local found = {}
	local function say(_, hits) for _, h in ipairs(hits) do found[h.kind .. " " .. h.what:match("^[%w%.]+")] = true end end
	Stray.walk(w, c, { list[1] }, say)
	ok(not found["layer WuberMinimapButton"], "the minimap icon lies under the window")
	c.env.WuberMinimapButton:SetFrameStrata("DIALOG")
	say(nil, Stray.judge(c))
	ok(found["layer WuberMinimapButton"], "the minimap icon over the window is found")
	c.env.WuberMinimapButton:SetFrameStrata("MEDIUM")
	-- the page that comes back from Settings, not cut off by the phone
	local ui = c.W.UI.state
	local gear, rest = ui.gear.bg, nil
	rest = table.concat({ gear:GetVertexColor() }, " ")
	found = {}
	local function wide() local out = 0 for _, d in ipairs(Stray.drawn(c)) do if E.nameOf(d.obj):find("^ListBar%.lua") then out = math.max(out, d.vis.r) end end return out end
	local reach = wide()
	Stray.walk(w, c, { list[2] }, say)
	ok(math.abs(wide() - reach) < 0.5, "after Settings the rows reach as far right as before")
	ok(not found["edge ListBar.lua"], "the page stays inside the phone")
	eq(table.concat({ gear:GetVertexColor() }, " "), rest, "after Settings the cog looks as it did before")
	ui.rooms:SetClipsChildren(false)
	Stray.walk(w, c, { list[2] }, say)
	ok(found["edge ListBar.lua"] or found["edge Cards.lua"], "the page outside the phone is found")
	done()
end)

test("a sheet's dim goes on over the phone's status line, comes and goes with it, and is as wide as the sheet", function()
	local w, c, list, done = steps("driver", { ["the Drive page"] = true })
	list[1][2]()
	w:advance(2)
	local ui = c.W.UI.state
	local function veil() return ui.phone.glass.veil end
	ok(not veil(), "nothing is made before the first sheet")
	c:slash("/wuber bug")
	w:advance(2)
	local sheet = c.env.WuberSheet1
	ok(sheet:IsVisible(), "the sheet is up")
	ok(veil() and veil():IsVisible(), "the status line is dimmed")
	eq(veil():GetAlpha(), sheet.dim:GetAlpha(), "as dark as the page")
	ok(math.abs(veil():GetBottom() - sheet:GetTop()) < 0.6, "no gap and no overlap between the two")
	ok(math.abs(veil():GetWidth() - sheet:GetWidth()) < 0.6, "as wide as the sheet")
	ok(veil():GetTop() >= ui.phone.glass.box:GetTop(), "up to the glass's top")
	ok(veil():GetFrameLevel() < ui.phone.status:GetFrameLevel(), "under the clock")
	sheet:Close()
	w:advance(0.12)
	ok(veil():GetAlpha() < 0.5 and math.abs(veil():GetAlpha() - sheet.dim:GetAlpha()) < 0.001, "it goes with the sheet")
	w:advance(1)
	ok(not veil():IsShown(), "and is gone")
	c:slash("/wuber bug")
	w:advance(1)
	c.W.UI.Toggle(false)
	w:advance(1)
	c.W.UI.Toggle(true)
	w:advance(1)
	eq(veil():IsVisible() and true or false, sheet:IsVisible() and true or false, "after the window was shut it is there only with its sheet")
	-- another theme while a sheet is up: the page and the status line keep one and the same dim
	local Th = c.W.Theme
	for _, theme in ipairs({ "daylight", "classic" }) do
		if not sheet:IsVisible() then c:slash("/wuber bug") w:advance(1) end
		Th.SetTheme(theme)
		w:advance(1)
		local d = Th.Look("sheet.dim")
		eq(d[4], Th.IsLight() and 0.5 or 1, theme .. ": how dark")
		local n = 0
		for _, o in ipairs(Stray.drawn(c)) do
			local f = o.frame
			while f and f ~= sheet.dim and f ~= veil() do f = S[f].parent end
			if f then
				n = n + 1
				local r, g, b, k = o.obj:GetVertexColor()
				ok(math.abs(r - d[1]) + math.abs(g - d[2]) + math.abs(b - d[3]) + math.abs((k or 1) - d[4]) < 0.01, theme .. ": the dim's own colour: " .. E.nameOf(o.obj))
			end
		end
		ok(n >= 4, theme .. ": both are drawn: " .. n)
	end
	eq(#(c.W.errorLog or {}), 0, "no error")
	done()
end)

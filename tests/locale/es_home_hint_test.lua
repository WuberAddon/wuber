-- Spanish Home, folded: the list hint line ("Los conductores fijan su propio precio y nota...") under the Sort and
-- Open now chips lay half under the bottom of the list's view when the heading "Conductores conectados" wrapped to
-- two lines (the language-rounds fix, group L 6) AND "Your usual" stood in the list: the view ends above the Ride
-- again button, and the line crossed its bottom edge by 7 px. English never wraps that heading: its numbers stay.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = assert(loadfile(H.root .. "/tests/layout/engine.lua"))(H)

-- the shipped fonts' real metrics (tools/preview), as the layout checker measures: the fake game's plain measure is
-- narrower and let the hint line stay on one line
local TL = dofile("tools/preview/textlayout.lua")
local function withMetrics(px, fn)
	local old, oldPX, s1, s2 = H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP
	TL.PX = (px or 768) / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	H.textMetrics = TL
	local good, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = old, oldPX, s1, s2
	if not good then error(err, 0) end
end

-- the folded Home of a client in the given language (nil: English), three open drivers and the rider's usual one
local function home1(loc)
	local untag = E.tag({ Wuber = H.ADDONS.Wuber })
	local w = T.newWorld()
	local opts = { spot = "Orgrimmar", class = "MAGE", money = 100000, shards = 20, screenW = 1920, screenH = 1080,
		allowMissing = not T.HAVE_UI, saved = { Wuber = { coach = true, listButtons = true } } } -- (2.8.1: the chips are off by default; this test is about them)
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { coach = true, languageTest = true, listButtons = true } }
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(T.TESTCHAR, opts)
	T.settle(w)
	local W, UI = c.W, c.W.UI
	if W.SetAdvanced then W.SetAdvanced(true) end
	W.drivers = W.drivers or {}
	for _, n in ipairs({ "Mia Runner", "Dan Porter", "Eve Gates" }) do
		local key = n .. "-Test"
		W.drivers[key] = { name = n, key = key, dest = "Undercity", price = 5000, state = "open", team = 3, service = n .. "'s Rides", heard = c.env.GetTime() }
	end
	W.Usual = function() return { dest = "Undercity", driverKey = "Mia Runner-Test", count = 3 } end
	UI.Toggle(true)
	w:advance(3)
	W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(2)
	UI.Show("home")
	w:advance(2)
	UI.Refresh(true)
	w:advance(1)
	untag()
	local s = dofile(T.dir .. "/v3_home/named.lua")(W) -- (the list's parts, before and after the new driver list is joined)
	local out = { c = c, w = w, s = s, cut = H.truncation(s.header), usual = s.main:IsVisible() and s.main.mode == "usual", line = s.listFoot.line,
		clipBottom = s.clip:GetBottom(), barBottom = s.listBar:GetBottom() } -- (3.0.0: the usual is the gold button under the list)
	out.problems = {}
	for _, p in ipairs(E.check(c) or {}) do
		local key = tostring(p.key or "") .. " " .. tostring(p.what or "") .. " " .. tostring(p.detail or "")
		if p.kind == "clipped" and key:find("ListBar.lua", 1, true) then out.problems[#out.problems + 1] = key end
	end
	return out
end

local function home(loc)
	local res
	withMetrics(1080, function() res = home1(loc) end)
	return res
end

test("es home hint: the list hint line lies fully inside the list's view on the folded Spanish Home", function()
	local es = home("esES")
	eq(es.cut, nil, "Spanish: the heading is whole")
	ok(es.usual, "Spanish: Your usual is there")
	ok(es.line and es.line:IsShown(), "Spanish: the list note shows in the list foot")
	ok(es.barBottom >= es.clipBottom - 0.5, ("the list bar ends %.1f px below the bottom of its view"):format(es.clipBottom - es.barBottom))
	eq(#es.problems, 0, "clipped list bar: " .. table.concat(es.problems, " | "))
	T.clean(es.w)
end)

test("es home hint: the heading stays clear of the list (the language-rounds fix keeps its room)", function()
	local es = home("esES")
	local top = es.s.header:GetTop()
	local headBottom, first = top - es.s.head:GetBottom() -- (the head: the heading, its line, the search and its chips)
	ok(es.s.header:GetBottom() >= es.s.search:GetTop() + 4, "Spanish: the search starts under the heading")
	for _, ch in ipairs({ es.s.content:GetChildren() }) do
		if ch:IsShown() and ch:GetTop() then
			local y = top - ch:GetTop()
			if not first or y < first then first = y end
		end
	end
	ok(first >= headBottom + 4, "Spanish: the list (" .. tostring(first) .. ") starts under the head (" .. headBottom .. ")")
	T.clean(es.w)
end)

test("es home hint: English Home is as before (one-line heading, no clipped hint line)", function()
	local en = home(nil)
	ok(en.s.header:GetStringHeight() < 1.6 * en.c.W.Theme.TextHeight(en.s.header, 1), "English: the heading stays on one line")
	eq(#en.problems, 0, "English: no clipped hint line")
	T.clean(en.w)
end)

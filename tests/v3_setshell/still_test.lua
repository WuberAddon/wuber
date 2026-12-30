-- (3.0.0) Settings in the wide window: the pages nobody sees get their width one card a frame after the section on show (UI.Settings.Panel fitPages).
-- Seen in the real game on 27 Dec: after each of these pages, and again after each that grew, the whole of Settings was laid out, also while Help
-- stood in its place: 69 times a second on a page at which nothing happened. It is laid out once when all have their width, and Settings
-- that nobody sees when it is seen again. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")
local Late = dofile(T.dir .. "/lib/late_sizes.lua")(H)

local function world(who)
	local w = Fit.freshWorld({ frameStep = 1 / 60 })
	local r = T[who](w, who == "rider" and T.TESTCHAR or T.ANA)
	w:advance(15)
	r.W.db.coach, r.W.db.advanced = true, true
	r.W.db.fold = { v = 1, pages = {}, narrow = false }
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(r.W.UI.settings.panel and #r.W.UI.settings.made > 6, "setup: Settings is made")
	return w, r, r.W.UI.settings, r.W.Mod("UI.Settings.Panel"), r.W.Mod("UI.Settings.Rows")
end
-- how often Settings is laid out in these seconds, frame by frame, with sizes told late as in the game
local function laid(w, r, seconds)
	local UI, n = r.W.UI, 0
	local was = UI.LayoutSettings
	UI.LayoutSettings = function(...) n = n + 1 return was(...) end
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		w:advance(1 / 60)
		Late.tell(r)
	end
	UI.LayoutSettings = was
	return n
end
-- every page of Settings stands right under the one before it, as tall as it is
local function stands(st, what)
	local top = 0
	for _, fr in ipairs(st.chain) do
		if fr:IsShown() then
			eq(st.frameTop[fr], top, what .. ": where a page begins")
			eq(fr:GetHeight(), fr.baseH, what .. ": as tall as its cards")
			top = top + fr.baseH
		end
	end
	eq(st.contentH, top, what .. ": the whole")
end
local function shut(w, r)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end

for _, who in ipairs({ "rider", "driver" }) do
	test("settings still: Help opened in the wide window, " .. who .. ": Settings behind it is not laid out again and again", function()
		local w, r, st = world(who)
		r.W.UI.OpenSettings()
		r.W.UI.OpenHelp("settings")
		ok(r.W.UI.HelpShown() and st.wide and st.fitDue, "setup: Help, wide, and pages that wait")
		laid(w, r, 0.05) -- (the redraw that follows each opening)
		ok(st.fitDue, "setup: they still wait")
		local n = laid(w, r, 1.5)
		eq(st.fitDue, nil, "setup: all have their width")
		eq(n, 0, "times Settings was laid out while nobody saw it")
		-- back from Help: Settings stands as it should
		r.W.UI.CloseHelp()
		ok(st.panel:IsVisible(), "setup: Settings is seen again")
		stands(st, "after Help")
		n = laid(w, r, 1)
		ok(n <= 2, n .. " times laid out after it came back")
		eq(laid(w, r, 1), 0, "and then never")
		stands(st, "at rest")
		shut(w, r)
	end)

	test("settings still: Settings opened in the wide window, " .. who .. ": laid out once when all its pages have their width", function()
		local w, r, st = world(who)
		r.W.UI.OpenSettings()
		ok(st.wide and st.fitDue, "setup: wide, and pages that wait")
		laid(w, r, 0.05) -- (the redraw that follows each opening)
		ok(st.fitDue, "setup: they still wait")
		local n = laid(w, r, 1.5)
		eq(st.fitDue, nil, "setup: all have their width")
		ok(n <= 2, n .. " times laid out while nothing happens")
		stands(st, "at rest")
		eq(laid(w, r, 1), 0, "and then never")
		shut(w, r)
	end)
end

test("settings still: folded again while pages wait: once, and every page stands where it should", function()
	local w, r, st = world("driver")
	r.W.UI.OpenSettings("riding")
	w:advance(0.05)
	ok(st.fitDue, "setup: pages wait")
	r.W.UI.Fold.Toggle()
	local n = laid(w, r, 2)
	ok(not st.wide and not st.fitDue, "setup: folded, none waits")
	ok(n <= 4, n .. " times laid out")
	stands(st, "folded")
	shut(w, r)
end)

test("settings still: a page that grows while Settings is seen moves what lies under it, once for all that grew in one frame", function()
	local w, r, st, _, Rows = world("driver")
	r.W.UI.OpenSettings("driving")
	laid(w, r, 1.5)
	local grown, tall = 0, {}
	for _, p in ipairs(st.made) do
		if p.frame.page == "driving" and p.order[1] and grown < 2 then
			grown = grown + 1
			tall[p] = p.frame.baseH
			local box = p.order[1]
			box.rows[1]:SetSub(("A line that is long enough to take another row of words. "):rep(6))
		end
	end
	ok(grown > 1, "setup: two pages of the section")
	local n = laid(w, r, 0.5)
	for p, was in pairs(tall) do ok(p.frame.baseH > was, "setup: it grew") end
	eq(n, 1, "times laid out")
	stands(st, "grown")
	shut(w, r)
end)

test("settings still: a page that grew while Settings was shut stands right at the next opening", function()
	local w, r, st = world("driver")
	r.W.UI.OpenSettings("sound")
	laid(w, r, 1.5)
	r.W.UI.Toggle(false)
	w:advance(1)
	ok(not st.panel:IsVisible(), "setup: shut")
	st.made[1].order[1].rows[1]:SetSub(("A line that is long enough to take another row of words. "):rep(6))
	eq(laid(w, r, 0.5), 0, "nobody sees it")
	r.W.UI.Toggle(true)
	w:advance(1)
	if not st.panel:IsVisible() then r.W.UI.OpenSettings("sound") w:advance(1) end
	stands(st, "opened again")
	shut(w, r)
end)

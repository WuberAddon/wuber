-- (3.0.0) Settings in the wide window: the section on show gets its width at once, the pages nobody sees one a frame after it (all at
-- once held the game's picture for up to a second and a half). Nothing may look or answer differently for it.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")

local function world()
	local w = Fit.freshWorld()
	local r = T.driver(w, T.ANA)
	w:advance(15)
	r.W.db.coach, r.W.db.advanced = true, true
	r.W.db.fold = { v = 1, pages = {}, narrow = false }
	r.W.UI.Toggle(true)
	w:advance(3)
	local st = r.W.UI.settings
	ok(st.panel and #st.made > 6, "setup: Settings is made")
	-- how often each card is laid out; n: those of the sections nobody sees
	local laid = {}
	for _, p in ipairs(st.made) do
		for _, box in pairs(p.boxes) do
			local was, asked, words = box.LayoutNow, box.Layout, false
			box.Layout = function(self) -- (asked for by a text refresh, which sets the words again after a slide: not counted)
				words = true
				local h = asked(self)
				words = false
				return h
			end
			box.LayoutNow = function(self)
				if words then return was(self) end
				laid[self], laid.n = (laid[self] or 0) + 1, (laid.n or 0) + (p.frame.page == st.sec and 0 or 1)
				return was(self)
			end
		end
	end
	return w, r, st, laid
end
-- a change while the pages wait: nothing of it is lost
test("settings smooth: a setting changed while its page waits shows its new state, in the new width", function()
	local w, r, st = world()
	r.W.UI.OpenSettings("driving")
	local page = r.W.Mod("UI.Settings.Rows").Shown("sound")
	ok(page.waits, "setup: Sound waits")
	r.W.Mod("UI.Settings.Rows").SyncPages()
	ok(page.waits, "a redraw leaves it for its turn")
	w:advance(1)
	ok(not page.waits, "its turn came")
	for _, box in ipairs(page.order) do
		eq(box:GetWidth(), page.width - 32, "a card's width")
		eq(box.dirty, nil, "laid out")
	end
	T.clean(w)
end)

local function wides(st)
	local out = {}
	for _, p in ipairs(st.made) do out[p.arg .. ":" .. p.frame.page] = p.width .. "x" .. math.floor((p.height or 0) + 0.5) end
	return out
end
local function same(a, b, what)
	for k, v in pairs(b) do eq(a[k], v, what .. ": " .. k) end
end

-- the pages that have the wide pane's width, by their section
local function widened(st, narrow)
	local out = {}
	for _, p in ipairs(st.made) do if p.width ~= narrow then out[p.frame.page] = true end end
	return out
end

test("settings smooth: unfolding fits the section on show, then one card a frame", function()
	local w, r, st, laid = world()
	local narrow = st.made[1].width
	r.W.UI.OpenSettings("driving")
	ok(st.wide and st.fitDue, "setup: the wide window, others wait")
	local wide = widened(st, narrow)
	ok(wide.driving, "the section on show has its width")
	for _, key in ipairs({ "riding", "map", "sound", "window" }) do ok(not wide[key], key .. " waits") end
	for _ = 1, 60 do
		laid.n = 0
		local waiting = st.fitDue
		w:advance(0.001)
		if waiting then ok(laid.n <= 2, "a card or two in one frame, not " .. laid.n) end
	end
	w:advance(1)
	eq(st.fitDue, nil, "all have it soon after")
	ok(widened(st, narrow).riding, "the others as well")
	T.clean(w)
end)

test("settings smooth: the first unfold without a section named fits the first one alone", function()
	local w, r, st = world()
	local narrow = st.made[1].width
	st.sec = nil
	r.W.UI.OpenSettings()
	ok(st.wide and st.fitDue, "setup: wide, the others wait")
	local wide = widened(st, narrow)
	ok(wide.riding and not wide.driving and not wide.sound, "Riding alone")
	T.clean(w)
end)

test("settings smooth: a card is laid out once for its new width", function()
	local w, r, st = world()
	local n = {}
	for _, p in ipairs(st.made) do
		for _, box in pairs(p.boxes) do
			local was = box.LayoutNow
			box.LayoutNow = function(self) n[self] = (n[self] or 0) + 1 return was(self) end
		end
	end
	for _, p in ipairs(st.made) do p:Fit(p.width + 40) end
	for _, p in ipairs(st.made) do
		for _, box in ipairs(p.order) do
			eq(n[box], 1, p.arg)
			for _, row in ipairs(box.rows) do if not row.off then eq(row:GetWidth(), p.width - 32, "a row of " .. p.arg) end end
		end
	end
	T.clean(w)
end)

test("settings smooth: the same widths, heights and places whether the pages wait or somebody needs them at once", function()
	local w, r, st = world()
	r.W.UI.OpenSettings("riding")
	w:advance(2)
	local calm, tops = wides(st), {}
	for _, e in ipairs(r.W.Mod("UI.Settings.Panel").sectionRanges()) do tops[e.key] = e.top .. "-" .. e.bottom end
	T.clean(w)
	w, r, st = world()
	local Panel = r.W.Mod("UI.Settings.Panel")
	r.W.UI.OpenSettings("riding")
	for _, e in ipairs(Panel.sectionRanges()) do if e.key ~= "riding" then Panel.selectSection(e.key) end end -- (all in one frame)
	same(wides(st), calm, "picked at once")
	local now = {}
	for _, e in ipairs(Panel.sectionRanges()) do now[e.key] = e.top .. "-" .. e.bottom end
	same(now, tops, "stands where it stood")
	T.clean(w)
end)

test("settings smooth: a search right after unfolding finds rows where they stand", function()
	local w, r, st = world()
	local Panel, Find = r.W.Mod("UI.Settings.Panel"), r.W.Mod("UI.Settings.Find")
	r.W.UI.OpenSettings("riding")
	Panel.search("sound")
	eq(st.fitDue, nil, "nothing waits any more")
	local at = {}
	for _, m in ipairs(Find.searchable()) do if m.rec then at[m.rec] = m.y end end
	w:advance(2)
	local n = 0
	for _, m in ipairs(Find.searchable()) do if m.rec and at[m.rec] then n = n + 1 eq(m.y, at[m.rec], "still there: " .. m.label) end end
	ok(n > 20, "setup: " .. n .. " rows")
	T.clean(w)
end)

test("settings smooth: the section being read does not move while the others get their width", function()
	local w, r, st = world()
	r.W.UI.OpenSettings("sound")
	local Panel = r.W.Mod("UI.Settings.Panel")
	for _ = 1, 30 do
		w:advance(0.02)
		local top
		for _, e in ipairs(Panel.sectionRanges()) do if e.key == "sound" then top = e.top end end
		eq(st.scroll - top, 0, "at its top")
	end
	T.clean(w)
end)

test("settings smooth: folded again before all have their width, every page is as narrow as it was", function()
	local w, r, st = world()
	local narrow = wides(st)
	r.W.UI.OpenSettings("riding")
	w:advance(0.02)
	r.W.UI.Fold.Toggle()
	w:advance(2)
	ok(not st.wide, "setup: folded")
	eq(st.fitDue, nil, "nothing waits")
	for k, v in pairs(wides(st)) do eq(v:match("^[%d.]+"), narrow[k]:match("^[%d.]+"), "the width of " .. k) end
	T.clean(w)
end)

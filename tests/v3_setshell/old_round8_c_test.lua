-- Cases taken out of tests/round8_c.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local Fit = dofile(T.dir .. "/lib/fit.lua")
local newWorld, clean = Fit.freshWorld, T.clean

local MIA = "Mia Runner"
local function R(f) return H.rect(f) end

---------------------------------------------------------------------------
-- Unfolded pages (2.9 page tests)
---------------------------------------------------------------------------

-- a rider on a wide screen (1920 x 1080), every page free to unfold; the pages' starting
-- choices can be given ("closed" keeps one folded until the button is clicked)
local function wideWorld(pages)
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	r.W.FlightCost = function() return 2300, 1 end
	r.W.TravelSaved = function() return 540 end
	-- past the first-open tips (the Fold keeps every page folded while they run)
	r.W.db.coach = true
	r.W.db.fold = { v = 1, pages = pages or {}, narrow = false }
	r.W.UI.Toggle(true)
	w:advance(3)
	-- (the window's first open starts the driver list afresh: Mia comes after it)
	r.W.drivers = r.W.drivers or {}
	r.W.drivers["mia runner"] = { name = MIA, key = "mia runner", dest = "Undercity", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	r.W.Fire("DRIVERS")
	w:advance(0.5)
	return w, r
end

-- screen units per window unit (the window's scale), and the side pane's left edge on screen
local function unit(r) return R(r.env.WuberFrame).w / r.env.WuberFrame:GetWidth() end
local function sideLeft(r) return R(r.env.WuberFrame).l + 360 * unit(r) end
local function errs(w, r)
	return " [errors: " .. table.concat(w.errors or {}, " / ") .. ((r and r.W.lastError) and (" / last: " .. r.W.lastError) or "") .. "]"
end

-- the left (primary) pane of the window: x from its left edge to 360
local function inLeft(r, f)
	local win = R(r.env.WuberFrame)
	local a = R(f)
	return a.l >= win.l - 0.5 and a.l + a.w <= sideLeft(r) + 0.5
end

local function toggleTwice(w, UI)
	UI.Fold.Toggle() w:advance(1)
	UI.Fold.Toggle() w:advance(1)
end

-- (round 9, C3: a reviewer's report was not a real bug - UI.Window builds Settings with the window, so
-- "settings" is registered with UI.Fold before Help can open; this test keeps it that way)
test("r8 c: round 9 C3 - Help opened before Settings while unfolded stays wide, its text inside the window", function()
	local w, r = wideWorld()
	local UI = r.W.UI
	UI.Toggle(true)
	w:advance(3)
	ok(UI.Fold.IsUnfolded(), "unfolded on Home")
	ok(not H.visible(UI.settings.panel), "Settings never opened")
	UI.OpenHelp("status")
	w:advance(1)
	eq(UI.Fold.Page(), "settings", "the settings page")
	ok(UI.Fold.IsUnfolded(), "still unfolded")
	local help = UI.settings.help
	ok(help.wide and not help.nav, "wide Help has no contents list")
	local win, clip = R(r.W.UI.state.win), R(help.clip)
	ok(clip.l + clip.w <= win.l + win.w + 0.5 and clip.l >= win.l - 0.5, "Help's text inside the window: " .. clip.l .. "+" .. clip.w .. " in " .. win.l .. "+" .. win.w)
	UI.CloseHelp(true)
	w:advance(1)
	-- Settings opened later still builds its section list
	UI.OpenSettings()
	w:advance(1)
	ok(UI.settings.nav and H.visible(UI.settings.nav), "the section list on the later Settings open")
	clean(w)
end)

test("r8 c: unfolded settings - sections left, the chosen one right; Help wide; PAGE on open, close and help", function()
	local w, r = wideWorld()
	local UI = r.W.UI
	local pages = 0
	r.W.Listen("PAGE", function() pages = pages + 1 end)
	UI.Toggle(true)
	w:advance(3)
	local before = pages
	UI.OpenSettings()
	w:advance(1)
	ok(pages > before, "Settings fired PAGE on open")
	eq(UI.Fold.Page(), "settings", "the settings page")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	local st = UI.settings
	ok(not st.panel.slices, "the window's glass behind the panel, no wall of its own (3.0.0; the painted handset keeps its three slices: d2 ta)")
	ok(H.visible(st.nav), "the section list")
	-- (round 9, S11: the list is a narrow column; the rows sit right of it, over the side pane)
	ok(st.clip:GetParent() == st.panel and R(st.clip).l >= R(st.nav.rows[1]).l + R(st.nav.rows[1]).w, "the rows right of the list")
	for _, label in ipairs({ "Riding", "Map", "Sound and effects", "Look and size", "Help: finding drivers" }) do
		ok(#r:findText("^" .. label .. "$") > 0, "list: " .. label)
	end
	eq(st.sec, "riding", "Riding first")
	-- pick Map: the scroll shows only its range
	for _, b in ipairs(st.nav.rows) do
		if b.key == "map" then b:Click() end
	end
	w:advance(1)
	eq(st.sec, "map", "Map chosen")
	local rng
	for _, x in ipairs(r.W.Mod("UI.Settings.Panel").sectionRanges()) do
		if x.key == "map" then rng = x end
	end
	ok(rng and st.scrollMin == rng.top, "scrolled to Map's top")
	ok(math.abs(st.clip:GetHeight() - math.min(rng.bottom - rng.top, 544 - 54)) < 0.5, "only Map's rows show: " .. st.clip:GetHeight() .. errs(w, r))
	ok(inLeft(r, st.nav.rows[1]), "the list on the left")
	-- Help: no contents list, reads as folded Help inside the window
	before = pages
	UI.OpenHelp("settings")
	w:advance(1)
	ok(pages > before, "PAGE on help")
	local help = st.help
	ok(help.wide and not help.nav, "wide Help has no contents list")
	ok(R(help.clip).l >= R(r.W.UI.state.win).l - 0.5, "Help's text inside the window")
	before = pages
	UI.CloseHelp(true)
	w:advance(1)
	ok(pages > before, "PAGE on closing help")
	-- folding: the long scroll as before
	UI.Fold.Toggle()
	w:advance(1)
	ok(not UI.Fold.IsUnfolded() and st.clip:GetParent() == st.panel, "the rows back in the panel")
	ok(not H.visible(st.nav), "no list folded")
	-- (round 9, G1: folded, the chosen section stays, with its back arrow to the Settings home)
	eq(st.title:GetText(), "Map", "Map's page folded")
	-- (3.0.0) folded, the pages above are narrower and so of another height: Map's place is asked again
	for _, x in ipairs(r.W.Mod("UI.Settings.Panel").sectionRanges()) do
		if x.key == "map" then rng = x end
	end
	eq(st.scrollMin, rng.top, "only Map's rows")
	toggleTwice(w, UI)
	local n = #r.widgets
	toggleTwice(w, UI)
	eq(#r.widgets, n, "no new frames the second time")
	before = pages
	UI.CloseSettings(true)
	w:advance(1)
	ok(pages > before, "PAGE on close")
	clean(w)
end)

-- (2.8.0 fix) "You Drive, You Decide" over the open Drive tab. The maintainer's in-game test (18 Dec): the setup's first page
-- opened over the phone's Drive console after Open, and the console's own parts (the big secure button docked in the tab at
-- FULLSCREEN_DIALOG, its "Closed" title, Open/Pause, "2 clickers to go") drew THROUGH and ON TOP of the card, which sat in the
-- DIALOG strata with a 97% background, half on the phone and half off it. The layout scenes drew the card alone (the window
-- and the button put away), so nothing judged it over the tab. These tests show it exactly as he saw it: Daylight UI on, the
-- Drive tab open behind it, the Open click; the smallest and the largest screen, all ten languages.
-- Promises: nothing of the Wuber window (or anything else) is drawn above the card where they meet, also after the window
-- is clicked (it is toplevel: the game raises it); the card's background is fully opaque; the card lies wholly over the
-- phone's screen or wholly beside the handset, never across its edge.
-- lua tests/run.lua "setup over the drive tab"
local T = ...
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local ANA = "Ana Smith"
local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local SMALL, LARGE = { 1024, 768 }, { 3840, 2160 }

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- a Warlock driver, setup due, Daylight UI on, the Drive tab open, Open clicked: the setup shows (o.locale, o.screen)
local function setup(o)
	o = o or {}
	local w = T.newWorld()
	local char = { captain = "", wizard = true, frontDoor = true }
	local opts = { spot = "Undercity", class = "WARLOCK", youDecide = true, saved = { Wuber = { chars = { [key(ANA)] = char } } } }
	if o.screen then opts.screenW, opts.screenH = o.screen[1], o.screen[2] end
	if o.locale then
		w:setLocale(o.locale)
		opts.locale = o.locale
		opts.saved.Wuber.languageTest = true
		opts.prepare = function(env) env.GetLocale = function() return o.locale end end
	end
	local a = w:addClient(ANA, opts)
	T.settle(w)
	Daylight.attach(H, w, a, { banners = true, unitFrames = true, flightTimer = false })
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	a.W.Driver.ShowSetup("open") -- (3.0.0: the Open click itself brings no setup any more; an Open that waits for one is still in it)
	w:advance(1)
	local card = rawget(a.env, "WuberYouDecide")
	ok(card ~= nil and H.visible(card), "the setup shows")
	return w, a, card
end

local function rect(f)
	local r = H.rect(f)
	return r and { l = r.l, r = r.l + r.w, b = r.b, t = r.b + r.h } or nil
end
local function meets(a, c) return a.l < c.r - 0.5 and a.r > c.l + 0.5 and a.b < c.t - 0.5 and a.t > c.b + 0.5 end
local function inside(a, c) return a.l >= c.l - 0.5 and a.r <= c.r + 0.5 and a.b >= c.b - 0.5 and a.t <= c.t + 0.5 end
local function str(a) return ("%.0f..%.0f x %.0f..%.0f"):format(a.l, a.r, a.b, a.t) end

local function under(f, root)
	while f do
		if f == root then return true end
		f = f:GetParent()
	end
	return false
end

-- every shown frame (not the card's own) that meets the card and is drawn at or above the card's own level
local function above(a, card)
	local cr = rect(card)
	local mine = H.STRATA_RANK(card:GetFrameStrata()) * 1e5 + card:GetFrameLevel()
	local found = {}
	for _, f in ipairs(a.frames) do
		if f ~= card and H.visible(f) and not under(f, card) and f ~= a.env.UIParent and (f:GetEffectiveAlpha() or 1) > 0.01 then
			local r = rect(f)
			if r and r.r - r.l > 0 and r.t - r.b > 0 and meets(r, cr) then
				local k = H.STRATA_RANK(f:GetFrameStrata()) * 1e5 + f:GetFrameLevel()
				if k >= mine then found[#found + 1] = (f:GetName() or f:GetObjectType()) .. " " .. f:GetFrameStrata() .. "/" .. f:GetFrameLevel() end
			end
		end
	end
	return found
end

-- the handset (screen plus bezel, status bar and home strip) and its screen, in the same units as H.rect
local function phone(a)
	local win = a.env.WuberFrame
	local ph = a.W.UI.PHONE
	local s = rect(win)
	local k = win:GetEffectiveScale()
	return { l = s.l - ph.bezel * k, r = s.r + ph.bezel * k, b = s.b - (ph.bezel + ph.home) * k, t = s.t + (ph.bezel + ph.status) * k }, s
end

local function judge(a, card, what)
	local over = above(a, card)
	ok(#over == 0, what .. ": nothing is drawn over the card (" .. table.concat(over, ", ") .. ")")
	local cr = rect(card)
	local hand, screen = phone(a)
	ok(inside(cr, screen) or not meets(cr, hand), what .. ": the card lies over the phone's screen or beside the handset, not across its edge (card "
		.. str(cr) .. ", screen " .. str(screen) .. ", handset " .. str(hand) .. ")")
	local sw, sh = a.env.UIParent:GetWidth() * a.env.UIParent:GetEffectiveScale(), a.env.UIParent:GetHeight() * a.env.UIParent:GetEffectiveScale()
	ok(cr.l >= -0.5 and cr.b >= -0.5 and cr.r <= sw + 0.5 and cr.t <= sh + 0.5, what .. ": the card is on the screen (" .. str(cr) .. ")")
end

-- as it came, and after an answer in every row
local function everyRow(w, a, card, what)
	judge(a, card, what .. " as it came")
	for i, r in ipairs(card.rows) do
		a:clickOn(r.seg.buttons[2])
		w:advance(0.5)
		ok(H.visible(card), what .. " row " .. i .. ": it still shows")
		judge(a, card, what .. " row " .. i)
	end
	eq(card.column.scroll.max, 0, what .. ": nothing to scroll")
end

test("setup over the drive tab: nothing of the open Drive tab is drawn over the card; its background is opaque; not across the phone's edge", function()
	local w, a, card = setup()
	ok(a.env.WuberFrame:IsShown(), "the Wuber window is open behind it")
	local btn = rawget(a.env, "WuberDriveButton")
	ok(btn ~= nil and H.visible(btn), "the big button is docked in the Drive tab, as in the game")
	judge(a, card, "after Open")
	-- fully opaque: the card itself and every part of its background
	eq(card:GetEffectiveAlpha(), 1, "the card is drawn at full alpha")
	for name, t in pairs(card.bg.parts) do
		local _, _, _, al = t:GetVertexColor()
		ok((al or 1) >= 0.999 and (t:GetAlpha() or 1) >= 0.999, "the card's background part " .. tostring(name) .. " is opaque (" .. tostring(al) .. ")")
	end
	-- the window is clicked (toplevel: the game raises it above its strata): the card stays above
	local win = a.env.WuberFrame
	local hand = phone(a)
	-- a part of the window the player can click (not under the card): the game raises the toplevel window
	local at
	for _, f in ipairs(a.frames) do
		if not at and under(f, win) and H.visible(f) and f:IsMouseEnabled() then
			local r = rect(f)
			if r and r.r - r.l > 2 and r.t - r.b > 2 then
				local top = a:frameAt((r.l + r.r) / 2, (r.b + r.t) / 2)
				if top and under(top, win) then at = top end
			end
		end
	end
	ok(at ~= nil, "a part of the window is there to click")
	local before = win:GetFrameLevel()
	a:clickOn(at)
	ok(win:GetFrameLevel() >= before, "(the click raised the window: " .. before .. " -> " .. win:GetFrameLevel() .. ")")
	w:advance(0.5)
	judge(a, card, "after a click on the window")
	H.raiseFrame(win)
	w:advance(0.5)
	judge(a, card, "after the window is raised")
	everyRow(w, a, card, "1920x1080")
	T.clean(w)
end)

test("setup over the drive tab: at the smallest and the largest screen", function()
	for _, sc in ipairs({ SMALL, LARGE }) do
		local w, a, card = setup({ screen = sc })
		everyRow(w, a, card, sc[1] .. "x" .. sc[2])
		T.clean(w)
	end
end)

test("setup over the drive tab: in all nine languages, at the smallest and the largest screen", function() C.realWidths(function() -- (the fonts' own widths: a guess makes Russian and Korean far too long)
	for _, loc in ipairs(NINE) do
		for _, sc in ipairs({ SMALL, LARGE }) do
			local w, a, card = setup({ locale = loc, screen = sc })
			everyRow(w, a, card, loc .. " " .. sc[1] .. "x" .. sc[2])
			T.clean(w)
		end
	end
end) end)

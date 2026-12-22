-- Version 3, UI.Rider.Trips: the page itself: what stands where in both widths, what a redraw touches, the counting number, the
-- burst of a new medal, the sleeping portal and the line that says more lies below. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DAY = 86400
local CREW, PLACES = { "Mia Runner", "Nia Walker" }, { "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff" }

-- a rider with n trips, the Trips tab open. o: simple, wide, effects
local function rider(n, o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.SetAdvanced(not o.simple)
	W.db.coach = true
	W.db.fx = o.effects or W.db.fx
	W.db.fold = { v = 1, pages = {}, narrow = not o.wide }
	W.db.rides, W.db.milestones, W.db.tierSeen, W.db.wrapped = {}, {}, nil, nil
	for i = 1, n do
		W.db.rides[i] = { at = r.env.GetServerTime() - (n - i + 1) * DAY / 2, dest = PLACES[i % 4 + 1], driver = CREW[i % 2 + 1], price = 5000,
			saved = 600, stars = i % 3 == 0 and 5 or nil }
	end
	W.RebuildTotals()
	W.CheckMilestones(true)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	return w, r, W, W.UI.trips
end

local function add(r, W, o)
	local t = { at = r.env.GetServerTime(), dest = "Gadgetzan", driver = CREW[1], price = 7500, saved = 1200 }
	for k, v in pairs(o or {}) do t[k] = v end
	W.db.rides[#W.db.rides + 1] = t
	W.RebuildTotals()
	W.UI.UpdateTrips()
end

local function words(fs) return fs.wuberText or fs:GetText() or "" end
local function tip(frame)
	local t = frame.wuberTip
	local function say(v) if type(v) == "function" then return v(frame) end return v end
	return say(t.title), say(t.text)
end
local function inside(part, view) -- all of it, up and down
	return part:GetTop() <= view:GetTop() + 0.5 and part:GetBottom() >= view:GetBottom() - 0.5
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 trips page: the number counts up as words and ends on the true one; nothing counts with effects off", function()
	local w, r, W, tr = rider(12)
	w:advance(0.4)
	local half = words(tr.hero.big)
	ok(half ~= "2h 0m" and half ~= "0m", "under way: " .. half)
	eq(tr.hero.big:GetScale(), 1, "never by size")
	w:advance(3)
	eq(words(tr.hero.big), "2h 0m")
	add(r, W)
	ok(words(tr.hero.big) ~= "0m", "it grows from what it showed, not from nothing")
	w:advance(3)
	eq(words(tr.hero.big), "2h 20m")
	done(w)
	local w2, _, _, tr2 = rider(12, { effects = "off" })
	eq(words(tr2.hero.big), "2h 0m", "effects off: there at once")
	done(w2)
end)

test("v3 trips page: narrow, all of it in one column; the last trip can be scrolled to whole", function()
	local w, _, W, tr = rider(40)
	w:advance(3)
	eq(words(tr.title), "Trips")
	eq(#tr.rows, 40)
	eq(words(tr.hCount), "40 trips")
	eq(words(tr.rows[1].price), "50s")
	ok(not tr.wide)
	local y = 1e9
	for _, part in ipairs({ tr.hero, tr.level, tr.cells[1], tr.cells[#W.MILESTONES], tr.hCount, tr.rows[1], tr.rows[40] }) do
		ok(part:GetTop() < y, "one under the other")
		y = part:GetTop()
	end
	local view = tr.column.scroll
	view:ScrollTo(view.max, true)
	w:advance(1)
	ok(inside(tr.rows[40], view), "the last trip is whole at the end")
	done(w)
end)

test("v3 trips page: wide, the milestones stand beside it; narrow again puts them back", function()
	local w, _, W, tr = rider(12, { wide = true })
	w:advance(3)
	eq(tr.wide, true)
	local function side(part)
		local at = part
		while at do
			if at == tr.sideColumn then return true elseif at == tr.column then return false end
			at = at:GetParent()
		end
	end
	eq(side(tr.cells[1]), true)
	eq(side(tr.shelfBtn), true)
	eq(side(tr.rows[1]), false)
	eq(side(tr.level), false)
	ok(H.visible(tr.cells[1]) and H.visible(tr.rows[1]), "both to be seen at once")
	W.UI.Fold.Toggle()
	w:advance(2)
	eq(tr.wide, false)
	eq(side(tr.cells[1]), false)
	eq(side(tr.shelfBtn), false)
	done(w)
end)

test("v3 trips page: a redraw makes no frame and leaves a trip's row to its trip", function()
	local w, r, W, tr = rider(12)
	w:advance(3)
	local made, real = 0, r.env.CreateFrame
	r.env.CreateFrame = function(...) made = made + 1 return real(...) end
	local first = tr.rows[1]
	for _ = 1, 3 do W.UI.UpdateTrips() end
	eq(made, 0, "the same page again")
	eq(tr.rows[1], first)
	r.env.CreateFrame = real
	add(r, W, { guild = true })
	eq(#tr.rows, 13)
	eq(words(tr.rows[1].price), "On the house")
	eq(tr.rows[2], first, "the trip before it kept its row")
	eq(words(first.title), "Undercity")
	local title, text = tip(first)
	eq(title, "To Undercity")
	ok(text:find("^With "), text)
	done(w)
end)

test("v3 trips page: a medal earned while the page is open bursts once; not on the first look, not with effects off", function()
	local function bursts(effects)
		local w, _, W, tr = rider(12, { effects = effects })
		local n, real = 0, W.FX.Play
		W.FX.Play = function(kind, on, ...) if kind == "milestone" and on == tr.cells[20].medal then n = n + 1 end return real(kind, on, ...) end
		w:advance(2)
		eq(n, 0, "nothing at the first look")
		W.db.milestones[W.MILESTONES[20].id] = 1
		W.Fire("MILESTONE", W.MILESTONES[20].id)
		W.UI.UpdateTrips()
		w:advance(1)
		W.FX.Play = real
		done(w)
		return n
	end
	eq(bursts(), 1)
	eq(bursts("off"), 0)
end)

test("v3 trips page: the portal sleeps while it is scrolled away", function()
	local w, _, _, tr = rider(40)
	w:advance(3)
	local portal = tr.hero.portal
	eq(portal.stopped, nil, "awake at the top")
	local view = tr.column.scroll
	view:ScrollTo(view.max, true)
	w:advance(0.5)
	eq(portal.stopped, true, "scrolled away")
	view:ScrollTo(0, true)
	w:advance(0.5)
	eq(portal.stopped, nil, "and awake again")
	done(w)
end)

test("v3 trips page: the line under it says where more lies, in a strip of its own, and goes at the end", function()
	local w, _, _, tr = rider(40)
	w:advance(3)
	eq(words(tr.cue), "Scroll for your trips")
	ok(H.visible(tr.cue))
	ok(tr.cue:GetTop() <= tr.view:GetBottom() + 0.5, "nothing of the page lies under it")
	tr.column:Reveal(tr.rows[5])
	w:advance(2)
	eq(words(tr.cue), "Scroll for more", "among the trips")
	tr.column.scroll:ScrollTo(tr.column.scroll.max, true)
	w:advance(1)
	ok(not tr.cue:IsShown(), "nothing below")
	done(w)
	local w2, _, _, tr2 = rider(0, { simple = true })
	w2:advance(3)
	ok(not tr2.cue:IsShown(), "a page that fits has none")
	done(w2)
end)

test("v3 trips page: Simple shows less, and turning everything on while it is open brings the rest", function()
	local w, _, W, tr = rider(12, { simple = true })
	w:advance(3)
	for what, part in pairs({ medal = tr.cells[1], shelf = tr.shelfBtn, habit = tr.habits[1] }) do ok(not part:IsVisible(), what .. " hidden") end
	ok(tr.rows[1]:IsVisible() and tr.level:IsVisible())
	W.SetAdvanced(true)
	w:advance(1)
	for what, part in pairs({ medal = tr.cells[1], shelf = tr.shelfBtn, habit = tr.habits[1] }) do ok(part:IsVisible(), what .. " there") end
	done(w)
end)

test("v3 trips page: a Pioneer's and a Silver Badge show before the first level too, and stand on the medal once there is one", function()
	local w, r, W, tr = rider(0)
	W.db.ballerBadge = 1
	W.PioneerKind = function() return "rider" end
	W.UI.UpdateTrips()
	w:advance(1)
	local a, b = tr.level.pioneer, tr.level.ballerBadge
	ok(not tr.level.medal:IsShown(), "no level yet")
	ok(a:IsVisible() and b:IsVisible(), "both badges")
	ok(a:GetRight() < b:GetLeft(), "beside each other")
	for i = 1, 3 do add(r, W, { at = r.env.GetServerTime() + i }) end
	w:advance(1)
	ok(tr.level.medal:IsShown() and a:IsVisible() and b:IsVisible(), "Bronze with both")
	ok(a:GetBottom() > b:GetTop(), "one above the other on its rim")
	done(w)
end)

test("v3 trips page: its tooltips", function()
	local w, _, W, tr = rider(12)
	W.db.ballerBadge = 1
	W.UI.UpdateTrips()
	w:advance(2)
	local title, text = tip(tr.hero)
	eq(title, "Time saved")
	ok(text:find("^Flying you didn't have to do"), text)
	title, text = tip(tr.level)
	eq(title, "Rider levels")
	eq(text, "Bronze from 3 rides, Silver from 10, Gold from 25. Drivers see your level when you request.")
	title, text = tip(tr.level.ballerBadge)
	eq(title, "Silver Badge")
	eq(text[1], "Earned by going BALLER MODE on a ride.")
	title, text = tip(tr.habits[1])
	eq(title, "Your go-to driver")
	ok(text:find("^Your go%-to driver: "), text)
	title = tip(tr.shelfBtn)
	eq(title, "Trophy shelf")
	title, text = tip(tr.cells[1])
	eq(title, "First Ride")
	ok(text:find("^Earned"), text)
	done(w)
end)


test("v3 trips page: a medal not earned yet can be read in every theme, and goes back with it", function()
	local w, _, W, tr = rider(12)
	local Th = W.Theme
	w:advance(2)
	local earned, waits = tr.cells[1].medal, nil
	for _, cell in ipairs(tr.cells) do
		if cell.m and not cell.m.earned then waits = cell.medal break end
	end
	ok(waits, "one is not earned")
	for _, id in ipairs(Th.THEME_ORDER) do
		Th.SetTheme(id)
		local light = Th.IsLight()
		eq(waits.tile:IsShown(), not light, id .. ": the dark tile")
		eq(waits.disc:IsShown(), light, id .. ": the light disc")
		ok(earned.tile:IsShown() and not earned.disc:IsShown(), id .. ": an earned one keeps its colour")
		if light then
			local ink, under = { waits.glyph:GetVertexColor() }, { waits.disc:GetVertexColor() }
			ok(Th.Contrast(ink, under) >= 3, id .. ": its icon reads, " .. Th.Contrast(ink, under))
		end
	end
	done(w)
end)

test("v3 trips page: wide, the milestones' card keeps the page's margin on the right and stands clear of the foot", function()
	local w, _, W, tr = rider(40, { wide = true })
	w:advance(3)
	local card, pane = tr.side.card, tr.side.holder
	eq(math.floor(pane:GetRight() - card:GetRight() + 0.5), W.Theme.Look("pad.page"), "as much room as the title has on the left")
	ok(card:GetBottom() > pane:GetBottom() + 8, "not cut off at the foot")
	for _, cell in ipairs(tr.cells) do
		if cell:IsVisible() then ok(cell:GetLeft() >= card:GetLeft() and cell:GetRight() <= card:GetRight(), "in the card") end
	end
	done(w)
end)


test("v3 trips page: an icon that fills its square stays inside its medal", function()
	local w, _, _, tr = rider(12)
	w:advance(2)
	local plain = 0
	for _, cell in ipairs(tr.cells) do
		local m, medal = cell.m, cell.medal
		if m and (m.icon:find("^ms_wuberhour") or not m.icon:find("^ms_")) then
			plain = plain + 1
			ok(medal.glyph:GetWidth() <= medal:GetWidth() * 0.65, m.icon .. ": " .. medal.glyph:GetWidth())
		end
	end
	ok(plain > 0, "there are some")
	done(w)
end)

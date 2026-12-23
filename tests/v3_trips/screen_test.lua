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
	local w, _, _, tr = rider(40)
	w:advance(3)
	eq(words(tr.title), "Trips")
	eq(#tr.rows, 40)
	eq(words(tr.hCount), "40 trips")
	eq(words(tr.rows[1].price), "50s")
	ok(not tr.wide)
	local y = 1e9
	for _, part in ipairs({ tr.hero, tr.level, tr.habits[1], tr.cells[1], tr.cells[8], tr.week, tr.hCount, tr.rows[1], tr.rows[40] }) do
		ok(part:GetTop() < y, "one under the other")
		y = part:GetTop()
	end
	local view = tr.column.scroll
	view:ScrollTo(view.max, true)
	w:advance(1)
	ok(inside(tr.rows[40], view), "the last trip is whole at the end")
	done(w)
end)

test("v3 trips page: the first opening makes one screen of trips, the next frames the others; closed on the way, the next opening goes on", function()
	local w, r, W, tr = rider(60)
	local function rows() local n = 0 for i = 1, 60 do if tr.rows[i] then n = n + 1 end end return n end
	local first = rows()
	ok(first >= 8 and first <= 14, "at once: " .. first)
	ok(tr.rows[first]:GetBottom() < tr.view:GetBottom(), "more than the screen shows")
	tr.body:Hide()
	w:advance(2)
	eq(rows(), first, "no work for a page nobody sees")
	tr.body:Show()
	w:advance(2)
	eq(rows(), 60, "all of them")
	for i = 2, 60 do ok(tr.rows[i]:GetTop() < tr.rows[i - 1]:GetTop(), "in their order: " .. i) end
	add(r, W)
	ok(tr.rows[61], "a trip that comes later is there at once")
	done(w)
end)

test("v3 trips page: wide, the milestones stand beside it; narrow again puts them back", function()
	local w, _, W, tr = rider(12, { wide = true })
	w:advance(3)
	eq(tr.wide, true)
	local function side(part)
		local at = part
		while at do
			if at == tr.side.card then return true elseif at == tr.column then return false end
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
	local function bursts(o)
		local w, r, W, tr = rider(12, o)
		local all, mine, real, new = 0, 0, W.FX.Play, W.MILESTONES[20].id
		W.FX.Play = function(kind, on, ...)
			for _, cell in ipairs(tr.cells) do -- (the notice at the top of the screen has its own)
				if kind == "milestone" and cell.medal == on then
					all = all + 1
					if cell:IsVisible() and cell.m.id == new then mine = mine + 1 end
				end
			end
			return real(kind, on, ...)
		end
		w:advance(2)
		eq(all, 0, "nothing at the first look")
		if o.simple then
			W.SetAdvanced(true)
			w:advance(1)
			ok(tr.cells[1]:IsVisible(), "the medals are there now")
			eq(all, 0, "and nothing for those the player has had all along")
		end
		W.db.milestones[new] = r.env.time()
		W.Fire("MILESTONE", new)
		W.UI.UpdateTrips()
		w:advance(1)
		W.FX.Play = real
		done(w)
		eq(all, mine, "on its own medal")
		return all
	end
	eq(bursts({}), 1)
	eq(bursts({ wide = true }), 1)
	eq(bursts({ simple = true }), 1, "turned from Simple to everything while it is open")
	eq(bursts({ effects = "off" }), 0)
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

test("v3 trips page: the portal sleeps under the month's story and under the trophy shelf, and wakes when they go", function()
	for _, wide in ipairs({ false, true }) do
		local w, _, W, tr = rider(60, { wide = wide })
		w:advance(3)
		local portal, WR = tr.hero.portal, W.Mod("UI.Rider.Wrapped")
		local function calls() -- how often the portal's pictures are told something in two seconds
			local n, back = 0, {}
			for _, f in ipairs({ portal, portal:GetChildren() }) do
				for _, g in ipairs({ f:GetRegions() }) do
					for _, m in ipairs({ "SetRotation", "SetAlpha", "SetVertexColor", "SetTexCoord" }) do
						local real = g[m]
						if real then
							back[#back + 1] = function() g[m] = real end
							g[m] = function(...) n = n + 1 return real(...) end
						end
					end
				end
			end
			w:advance(2)
			for _, f in ipairs(back) do f() end
			return n
		end
		eq(portal.stopped, nil, "awake")
		ok(calls() > 0, "it moves")
		local months = WR.Months()
		ok(#months > 0, "a month to open")
		WR.Open(months[1].year, months[1].month)
		w:advance(1)
		eq(portal.stopped, true, "under the story")
		eq(calls(), 0, "nothing moves there")
		eq(tr.clip:GetAlpha(), 0, "the page is out of sight")
		WR.Close()
		w:advance(1)
		eq(portal.stopped, nil, "the story is over")
		eq(tr.clip:GetAlpha(), 1)
		W.UI.OpenShelf()
		w:advance(1)
		eq(portal.stopped, not wide and true or nil, wide and "the shelf stands beside it" or "under the shelf")
		if not wide then eq(calls(), 0, "nothing moves there either") end
		WR.Open(months[1].year, months[1].month)
		eq(W.UI.ShelfShown(), false, "the story closes the shelf")
		WR.Close()
		w:advance(1)
		eq(portal.stopped, nil, "both are gone")
		done(w)
	end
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
	local w, r, W, tr = rider(12)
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
	W.db.rainchecks = { abcd0001 = { state = "active", driver = CREW[1], driverKey = "mia runner", cover = 5000, at = 1, expires = r.env.time() + 9 * DAY },
		abcd0002 = { state = "active", driver = CREW[2], driverKey = "nia walker", cover = 5000, at = 2, expires = r.env.time() + 9 * DAY } }
	W.UI.UpdateTrips()
	eq(words(tr.rain.title), "Rainchecks (2)")
	title, text = tip(tr.rain)
	eq(title, "Rainchecks", "its tooltip's name has no number")
	ok(text:find("Mia: one summon at no charge", 1, true) and text:find("Nia: one summon at no charge", 1, true), text)
	title = tip(tr.shelfBtn)
	eq(title, "Trophy shelf")
	title, text = tip(tr.cells[1])
	eq(title, words(tr.cells[1].name))
	ok(tr.cells[1].m.earned, "the first one is earned")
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

-- how strong a picture is drawn now
local function strength(t) return math.min(t:GetAlpha(), (select(4, t:GetVertexColor())) or 1) end
test("v3 trips page: Wuber opens on Trips: the circle in a trip's row is faint, so its letter or sign can be seen", function()
	local w, r, W = rider(6)
	W.UI.Toggle(false)
	w:advance(1)
	W.UI.Show("trips")
	w:advance(3)
	local n = 0
	local function walk(f)
		for _, c in ipairs({ f:GetChildren() }) do
			if c.disc and c:IsVisible() and c.disc.GetVertexColor and c.disc:IsVisible() then
				n = n + 1
				ok(strength(c.disc) < 0.3, "circle " .. n .. ": " .. strength(c.disc))
			end
			walk(c)
		end
	end
	walk(W.UI.state.win)
	ok(n > 1, "control: circles " .. n)
	done(w)
end)

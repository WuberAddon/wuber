-- Version 3, UI.Rider.Trips and UI.Rider.Shelf: how the page looks, asked as numbers: every trip as tall as the next, words that can be
-- read in every theme, nothing cut at an edge, the trips near the top, and what a longer language does to it. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local DAY = 86400
local PLACES, CREW = { "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff" }, { "Mia Runner", "Nia Walker" }

-- the Trips tab open for a rider with these rides (a number, or a function that fills W.db.rides). o: wide, loc, effects, screenH,
-- prepare(W, r)
local function rider(rides, o)
	o = o or {}
	local w = T.newWorld()
	local opts = { spot = "Orgrimmar", class = "MAGE", money = 100000, screenW = 1365, screenH = o.screenH or 768 }
	if o.loc then
		w:setLocale(o.loc)
		opts.locale, opts.saved = o.loc, { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return o.loc end end
	end
	local r = w:addClient(T.TESTCHAR, opts)
	T.settle(w)
	w:advance(10)
	local W = r.W
	W.SetAdvanced(true)
	W.db.coach = true
	W.db.fx = o.effects or W.db.fx
	W.db.fold = { v = 1, pages = {}, narrow = not o.wide }
	W.db.rides, W.db.milestones, W.db.tierSeen, W.db.wrapped = {}, {}, nil, nil
	local now = r.env.GetServerTime()
	if type(rides) == "function" then
		rides(W, now)
	else
		for i = 1, rides do
			W.db.rides[i] = { at = now - (rides - i + 1) * DAY / 2, dest = PLACES[i % 4 + 1], driver = CREW[i % 2 + 1], price = 5000, saved = 600,
				stars = i % 3 == 0 and 5 or nil }
		end
	end
	W.RebuildTotals()
	W.CheckMilestones(true)
	if o.prepare then o.prepare(W, r) end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(3)
	return w, r, W, W.UI.trips
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function top(r) return r.b + r.h end
local function words(fs) return fs.wuberText or fs:GetText() or "" end
-- how far its words reach from its left (they wrap in the width it has)
local function reach(fs) return math.min(fs:GetStringWidth(), fs:GetWidth()) end
local function near(a, b, by) return math.abs(a - b) <= (by or 0.6) end

-- every region under root that can be seen at all (shown, and not clear): { region, rect }
local function seen(root, out)
	out = out or {}
	for _, g in ipairs({ root:GetRegions() }) do
		if H.visible(g) and g:GetEffectiveAlpha() > 0.01 and (not g.GetText or words(g) ~= "") then out[#out + 1] = { g, H.rect(g) } end
	end
	for _, c in ipairs({ root:GetChildren() }) do if c:IsShown() then seen(c, out) end end
	return out
end
local function said(root)
	local out = {}
	for _, one in ipairs(seen(root)) do if one[1].GetText then out[#out + 1] = one end end
	return out
end

test("v3 trips looks: every trip is as tall as the first, whoever drove, wherever to and whatever it cost", function()
	local letters = "Abcdefghijkl"
	local function hundred(W, now)
		for i = 1, 100 do
			W.db.rides[i] = { at = now - (101 - i) * DAY / 3, dest = W.PLACES[(i - 1) % #W.PLACES + 1].name, driver = letters:sub(1, 2 + i % 11) .. " Runner",
				price = 5000 + (i % 25) * 5000 + (i % 7 == 0 and 67 or 0), saved = 600 + i * 60, stars = i % 2 == 0 and i % 5 + 1 or nil }
		end
	end
	for _, o in ipairs({ {}, { wide = true }, { loc = "deDE" } }) do
		local w, _, W, tr = rider(hundred, o)
		local what = o.loc or o.wide and "wide" or "narrow"
		eq(#tr.rows, 100, "all of them are listed")
		local first, star = H.rect(tr.rows[1]).h, nil
		for i, row in ipairs(tr.rows) do
			local r = H.rect(row)
			ok(near(r.h, first), what .. ": trip " .. i .. " is " .. r.h .. " tall, the first " .. first .. ": " .. words(row.title))
			local price = H.rect(row.price)
			ok(near(price.l + price.w, r.l + r.w), what .. ": the price ends the row")
			local all = { row.title, row.sub, row.price }
			if row.trip.stars then
				local s = H.rect(row.stars[5])
				ok(near(s.l + s.w, r.l + r.w), what .. ": the stars stand under the price")
				ok(top(s) <= price.b + 0.5 and s.b >= r.b, what .. ": under it, in the row")
				star = star or r.b - s.b
				ok(near(star, r.b - s.b, 1), what .. ": always at the same place")
			end
			for _, fs in ipairs(all) do
				local q = H.rect(fs)
				ok(fs:IsTruncated() ~= true, what .. ": whole: " .. words(fs))
				ok(q.b >= r.b and top(q) <= top(r), what .. ": in its row: " .. words(fs))
			end
			local t, s = H.rect(row.title), H.rect(row.sub)
			ok(math.max(t.l + math.min(t.w, row.title:GetStringWidth()), s.l + math.min(s.w, row.sub:GetStringWidth())) <= price.l + price.w - row.price:GetStringWidth(),
				what .. ": the words stay clear of the price: " .. words(row.title))
		end
		if what == "narrow" then ok(first <= 56, "one line for the place, one for who and when: " .. first) end
		done(w)
	end
end)

test("v3 trips looks: a trip is a line on the glass with its driver's letter; a hair line between two, none under a month's name", function()
	local w, r, W, tr = rider(40)
	local heads = 0
	for i, row in ipairs(tr.rows) do
		eq(row.surface, nil, "no card")
		eq(words(row.letter), row.trip.who:sub(1, 1))
		ok(not row.icon:IsShown())
		if i > 1 then
			local newMonth = r.env.date("*t", row.trip.at).month ~= r.env.date("*t", tr.rows[i - 1].trip.at).month
			eq(row.line:IsShown(), not newMonth)
			if newMonth then heads = heads + 1 end
		end
	end
	ok(heads > 0, "they are of more than one month")
	eq(tr.rows[1].line:IsShown(), false, "nothing over the first")
	W.db.rides = { { at = r.env.GetServerTime(), dest = "Undercity", price = 5000 } }
	W.RebuildTotals()
	W.UI.UpdateTrips()
	ok(tr.rows[1].icon:IsShown() and not tr.rows[1].letter:IsShown(), "a driver nobody knows has a picture")
	done(w)
end)

-- all the rides in the month before, and today its successor's third day: its recap is due
local function lastMonth(W, r)
	local real, asked = r.env.date, r.env.date("*t", r.env.GetServerTime())
	asked.day = 3
	r.env.date = function(fmt, at) if fmt == "*t" and at == nil then return asked end return real(fmt, at) end
	for i, t in ipairs(W.db.rides) do t.at = r.env.time({ year = asked.year, month = asked.month - 1, day = i, hour = 12 }) end
	W.RebuildTotals()
end
test("v3 trips looks: the recap's chip, card and the week's row can be read in every theme", function()
	local w, _, W, tr = rider(12, { prepare = lastMonth })
	local Th = W.Theme
	ok(tr.wrapCard and tr.wrapCard:IsVisible(), "the card of last month")
	eq(words(tr.wrapCard.title), "Your October in Azeroth is ready")
	local function kind(row, id)
		local under = Th.Look(row.cardKind .. ".fill")
		for _, fs in ipairs({ row.title, row.sub }) do
			if words(fs) ~= "" then
				local c = Th.Contrast({ fs:GetTextColor() }, { Th.RGB(under) })
				ok(c >= 4.5, id .. ": " .. words(fs) .. " " .. c)
			end
		end
	end
	for _, id in ipairs(Th.THEME_ORDER) do
		Th.SetTheme(id)
		w:advance(0.2)
		kind(tr.wrapCard, id)
		kind(tr.week, id)
	end
	-- seen: only the chip is left
	W.UI.SelectTab("Ride")
	W.UI.SelectTab("Trips")
	w:advance(2)
	ok(not tr.wrapCard:IsVisible() and tr.wrapChip:IsVisible(), "the chip")
	for _, id in ipairs(Th.THEME_ORDER) do
		Th.SetTheme(id)
		w:advance(0.2)
		local tag = tr.wrapChip.tag
		local fill = { Th.RGB(tag.fill.colour or tag.fillColour) }
		local c = Th.Contrast({ tag.label:GetTextColor() }, fill)
		ok(c >= 4.5, id .. ": the chip's word " .. c)
		ok(Th.Contrast(fill, { Th.RGB("accent") }) < 1.05, id .. ": the theme's own colour")
	end
	done(w)
end)
test("v3 trips looks: the recap's words stay inside its card, in both widths and in German", function()
	for _, o in ipairs({ {}, { wide = true }, { loc = "deDE" }, { loc = "deDE", wide = true } }) do
		o.prepare = lastMonth
		local w, r, W, tr = rider(12, o)
		local what = (o.loc or "enUS") .. (o.wide and " wide" or " narrow")
		local card = tr.wrapCard
		ok(card:IsVisible(), what .. ": it is there")
		local c = H.rect(card)
		for _, one in ipairs(seen(card)) do
			if one[1].GetText then
				ok(one[2].l >= c.l + 4 and one[2].l + reach(one[1]) <= c.l + c.w - 8, what .. ": inside: " .. words(one[1]))
				ok(one[2].b >= c.b and top(one[2]) <= top(c), what .. ": and in its height")
				ok(one[1]:IsTruncated() ~= true, what .. ": whole")
			end
		end
		if o.wide then
			local holder = H.rect(tr.side.card)
			ok(c.l >= holder.l and c.l + c.w <= holder.l + holder.w and c.b >= holder.b, what .. ": the card is in the milestones' one")
		end
		-- it is offered on this one visit: seen whole as the page opens
		local v = H.rect(o.wide and tr.side.card or tr.view)
		ok(c.b >= v.b and top(c) <= top(v), what .. ": no scroll is needed to see it")
		ok(card:GetEffectiveAlpha() > 0.99, what .. ": at full strength")
		local asked
		local WR = W.Mod("UI.Rider.Wrapped")
		local real = WR.Open
		WR.Open = function(...) asked = { ... } return real(...) end
		r:clickOn(card, "RightButton")
		eq(asked, nil, "only a left click opens it")
		r:clickOn(card)
		WR.Open = real
		ok(asked and asked[2] == card.month and WR.Shown(), what .. ": a click opens that month")
		done(w)
	end
end)

test("v3 trips looks: narrow shows two rows of medals and the trips begin soon after, in German too; wide shows them all", function()
	for _, loc in ipairs({ "enUS", "deDE", "frFR" }) do -- (Russian: the gallery, which has the real letters)
		local w, _, W, tr = rider(40, { loc = loc ~= "enUS" and loc or nil })
		local ys, n = {}, 0
		for _, cell in ipairs(tr.cells) do
			if cell:IsShown() then
				n = n + 1
				ys[math.floor(H.rect(cell).b + H.rect(cell).h + 0.5)] = true
				local name = cell.name
				ok(name:IsTruncated() ~= true, loc .. ": whole: " .. words(name))
				for word in words(name):gmatch("%S+") do
					ok(W.Theme.MeasureText(word, "caption") <= name:GetWidth() + 0.5, loc .. ": no word broken in two: " .. word)
				end
			end
		end
		local rows = 0
		for _ in pairs(ys) do rows = rows + 1 end
		eq(rows, 2, loc .. ": two rows")
		ok(n >= 6, loc .. ": at least three beside each other: " .. n)
		local view = tr.view:GetHeight()
		local down = tr.column.body:GetTop() - tr.hCount:GetTop()
		ok(down < 1.6 * view, loc .. ": the trips begin " .. down / view .. " screens down")
		-- the first row is what was earned last, the second what comes next
		eq(tr.cells[1].m.earned, true)
		eq(tr.cells[n].m.earned, false)
		done(w)
		local w2, _, _, tr2 = rider(40, { loc = loc ~= "enUS" and loc or nil, wide = true })
		local across, all = 0, 0
		for i, cell in ipairs(tr2.cells) do
			if cell:IsShown() then all = all + 1 end
			if near(H.rect(cell).b + H.rect(cell).h, H.rect(tr2.cells[1]).b + H.rect(tr2.cells[1]).h) then across = across + 1 end
			local nxt = tr2.cells[i + 1]
			if nxt and near(cell:GetTop(), nxt:GetTop()) then
				local a, b = cell.name, nxt.name
				local ca, cb = cell:GetCenter(), nxt:GetCenter()
				ok(ca + reach(a) / 2 < cb - reach(b) / 2, loc .. ": two names apart: " .. words(a) .. ", " .. words(b))
			end
		end
		eq(all, #W.MILESTONES, loc .. ": wide has room for all")
		eq(across, 3, loc .. ": one long word takes no column from the others")
		done(w2)
	end
end)

test("v3 trips looks: the habits stand in equal columns on one line, a value over what it is", function()
	for _, o in ipairs({ {}, { loc = "deDE" }, { wide = true } }) do
		local w, _, W, tr = rider(function(W, now)
			for i = 1, 30 do W.db.rides[i] = { at = now - (30 - i) * DAY, dest = "Undercity", driver = "Abcdefghijkl Runner", price = 123450, saved = 600 } end
		end, o)
		local first = H.rect(tr.habits[1])
		eq(#tr.habits, 3)
		for i, habit in ipairs(tr.habits) do
			local r = H.rect(habit)
			ok(habit:IsVisible(), "all three")
			ok(near(top(r), top(first)) and near(r.w, first.w), "beside each other, equally wide")
			local v, l = H.rect(habit.value), H.rect(habit.label)
			ok(v.b >= top(l) - 0.5, "the value over what it is")
			ok(near(v.l + v.w / 2, r.l + r.w / 2, 1), "in the middle")
			ok(habit.value:GetStringHeight() < 24, "the value on one line: " .. words(habit.value))
			ok(i < 3 or not words(habit.value):find("%d+[^%d%s]*%s+%d+[^%d%s]*%s+%d"), "the sum is round: " .. words(habit.value))
		end
		if not o.loc then eq(words(tr.habits[3].value), "370g") end
		done(w)
	end
	-- two of them share the width
	local w, _, _, tr = rider(function(W, now)
		for i = 1, 2 do W.db.rides[i] = { at = now - 20 * DAY, dest = "Undercity", driver = "Mia Runner", price = 5000, saved = 600 } end
	end)
	ok(tr.habits[1]:IsVisible() and not tr.habits[2]:IsVisible() and tr.habits[3]:IsVisible())
	ok(near(tr.habits[1]:GetWidth(), tr.habits[3]:GetWidth()) and tr.habits[1]:GetWidth() > 140, "half each")
	done(w)
end)

test("v3 trips looks: nothing is seen cut at an edge while it scrolls, and no shade lies on the glass; in every light theme", function()
	for _, o in ipairs({ { screenH = 600 }, { wide = true, screenH = 600 } }) do
		local w, _, W, tr = rider(40, o)
		W.Theme.SetTheme("daylight")
		w:advance(0.5)
		local columns = { tr.column }
		if o.wide then columns[2] = tr.sideColumn end
		for _, c in ipairs(columns) do
			local fade, s = c.scroll.edgeFade, c.scroll
			local hero = H.rect(tr.hero.spot)
			ok(hero, "the portal stands")
			for y = 0, s.max, 13 do
				s:ScrollTo(y, true)
				local low
				local v = H.rect(s)
				for _, part in ipairs(c.soft) do
					local r = part:IsVisible() and H.rect(part)
					if r and r.b > v.b + 25 and top(part.softWith and H.rect(part.softWith) or r) < top(v) - 25 then eq(part:GetAlpha(), 1, "clear of both edges it is at full strength, at " .. y) end
				end
				for _, part in ipairs(c.soft) do
					local a = part:GetAlpha()
					ok(a < 0.01 or a >= 0.3 or part:GetHeight() > 150, "faint words are gone, not a smudge, at " .. y .. ": " .. a)
				end
				for _, edge in ipairs({ fade.top, fade.bottom }) do ok(not (edge:IsShown() and edge:GetTexture()), "no shade at " .. y) end
				local portal = H.rect(tr.hero.spot)
				for _, one in ipairs(seen(c.body)) do
					local r = one[2]
					local isPortal = r.b >= portal.b - 40 and top(r) <= top(portal) + 40
					if not isPortal and top(r) > v.b + 0.5 and r.b < top(v) - 0.5 then
						ok(top(r) <= top(v) + 0.6 and r.b >= v.b - 0.6, "cut at " .. y .. ": " .. (one[1].GetText and words(one[1]) or tostring(one[1]:GetTexture())))
					end
					if r.b >= v.b - 0.6 and (not low or r.b < low) then low = r.b end
				end
				for _, cell in ipairs(c == (o.wide and tr.sideColumn or tr.column) and tr.cells or {}) do
					if cell:IsVisible() and top(H.rect(cell)) > top(v) + 1 and H.rect(cell).b < top(v) then
						ok(cell.words:GetAlpha() < 0.01, "no name without its medal, at " .. y)
					end
				end
				ok(low and low - v.b < 72, "and it leaves no hole over the edge at " .. y .. ": " .. tostring(low and low - v.b))
			end
			s:ScrollTo(0, true)
			for _, one in ipairs(said(tr.level)) do ok(one[1]:GetEffectiveAlpha() > 0.99, "at rest all of it is at full strength") end
		end
		done(w)
	end
end)

test("v3 trips looks: the line under the time saved breaks between its two halves", function()
	local function costly(W, now)
		for i = 1, 17 do W.db.rides[i] = { at = now - i * DAY, dest = PLACES[i % 4 + 1], driver = "Mia Runner", price = 5000, saved = 600, flightCost = 8730, flightExact = 1 } end
	end
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU" }) do
		local w, _, W, tr = rider(costly, { loc = loc ~= "enUS" and loc or nil })
		local h = tr.hero
		ok(h.line2:IsVisible() and words(h.line2) ~= "", loc .. ": two lines")
		eq(words(h.line) .. " · " .. words(h.line2), W.Mod("UI.Rider.Trips").Data().savedLine, loc)
		for _, fs in ipairs({ h.line, h.line2 }) do
			ok(W.Theme.MeasureText(words(fs), "sub") <= fs:GetWidth() and fs:GetStringHeight() < 20, loc .. ": one line each: " .. words(fs))
		end
		done(w)
	end
	local w, _, _, tr = rider(12)
	eq(words(tr.hero.line2), "", "a short one stays on one")
	done(w)
end)

test("v3 trips looks: wide, the milestones' heading stays while they scroll, and the bar stands clear of its button", function()
	local w, _, W, tr = rider(40, { wide = true })
	local c, button = tr.sideColumn, H.rect(tr.shelfBtn)
	ok(c.scroll.max > 0, "there is something to scroll")
	ok(H.rect(c).b + H.rect(c).h <= button.b + 0.5, "the scrolling part begins under the button")
	local bar = c.scroll.edgeFade.thumb
	ok(bar:IsVisible(), "its bar")
	ok(top(H.rect(bar)) <= button.b, "under the button")
	for _, cell in ipairs(tr.cells) do
		local r = H.rect(cell)
		ok(r.l + r.w <= H.rect(bar).l + 0.5, "beside the medals")
	end
	c.scroll:ScrollTo(c.scroll.max, true)
	w:advance(0.5)
	ok(tr.shelfBtn:IsVisible() and near(H.rect(tr.shelfBtn).b, button.b), "the button stands where it stood")
	ok(W.UI.ShelfShown() == false)
	done(w)
end)

test("v3 trips looks: narrow, the shelf takes the page's place; wide, the milestones' and nothing else; it goes with the window", function()
	for _, wide in ipairs({ false, true }) do
		local w, _, W, tr = rider(12, { wide = wide })
		local mine = H.rect(wide and tr.side.card or tr.view)
		ok(W.UI.Act(W.Mod("UI.Rider.Trips"), "shelf"))
		w:advance(1)
		local sheet = W.UI.ShelfFrame()
		local card = H.rect(sheet.card)
		local under = wide and tr.side.card or tr.view
		eq(under:GetEffectiveAlpha(), 0, "what lies under it is out of sight")
		ok(card.l >= mine.l - 1 and card.l + card.w <= mine.l + mine.w + 1, "in its place")
		ok(near(top(card), top(mine), 4), "from its top")
		if wide then
			ok(near(card.b, mine.b, 1), "to its foot")
			eq(tr.view:GetEffectiveAlpha(), 1, "the trips beside it stay")
		end
		ok(not sheet.dim:IsShown(), "nothing is half dark")
		eq(tr.title:GetEffectiveAlpha(), 1, "the header stays")
		-- the other width while it is open
		W.db.fold.narrow = false
		W.db.fold.pages.Trips = wide and "open" or "closed"
		ok(W.UI.Fold.Toggle())
		w:advance(2)
		eq(tr.wide, not wide)
		eq(W.UI.ShelfShown(), not wide, "unfolding takes it along; folding closes it with the side pane")
		if tr.wide then
			card, mine = H.rect(sheet.card), H.rect(tr.side.card)
			ok(card.l >= mine.l - 1 and card.l + card.w <= mine.l + mine.w + 1, "to its other place")
			eq(tr.side.card:GetEffectiveAlpha(), 0)
			eq(tr.view:GetAlpha(), 1)
			W.UI.CloseShelf()
			w:advance(1)
		end
		eq(tr.view:GetEffectiveAlpha(), 1, "and all is back")
		eq(tr.side.card:GetAlpha(), 1)
		done(w)
	end
end)

test("v3 trips looks: the week's row opens the week; the rainchecks' row says the newest one", function()
	local w, r, W, tr = rider(12, { prepare = function(W, r)
		local now = r.env.time()
		W.db.rainchecks = {
			abcd0001 = { state = "active", driver = CREW[1], driverKey = "mia runner", cover = 5000, at = now - 9, expires = now + 9 * DAY },
			abcd0002 = { state = "active", driver = CREW[2], driverKey = "nia walker", cover = 7500, at = now - 5, expires = now + 9 * DAY },
		}
	end })
	eq(words(tr.rain.title), "Rainchecks (2)")
	ok(words(tr.rain.sub):find("^Nia: one summon at no charge, up to 75s, until .-\n%+1 more$"), words(tr.rain.sub))
	local WK = W.Mod("UI.Weekly")
	eq(words(tr.week.title), "Show my week")
	ok(tr.week:GetHeight() < 60)
	tr.column:Reveal(tr.week)
	w:advance(1)
	r:clickOn(tr.week)
	w:advance(1)
	ok(WK.Shown(), "the week's card")
	done(w)
end)

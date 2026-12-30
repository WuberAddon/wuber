-- Version 3, "Where to?" (the first page of Ride home): its parts share the height of the page, the words stand in the middle of their
-- buttons, a text of two lines has two even ones, and the gold button never leaves the safe one that lies over it. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- a Simple player in Orgrimmar on "Where to?" with three drivers, who tapped the first town. o.mages: how many deliver nearby; o.locale; o.noDriver
local METRICS = dofile("tools/preview/textlayout.lua") -- (the shipped fonts' own widths: words wrap as in the game; done puts it back)
local MAGE = { name = "Ida Frost", map = 1454, sameZone = true, water = 20, food = 20, fee = 1500, rank = 12, maxWater = 7, maxFood = 7, readyWater = 64, readyFood = 20, age = 2 }
-- (24 Dec: Ride home has a row of Wuber Eats only for an order on its way, so n Mages come with an order from the first)
local function mages(W, n)
	local list = {}
	local order = n > 0 and { id = "o", role = "buyer", state = "accepted", mage = "mage1", mageName = "Ida Frost", rows = {}, fee = 1500, at = 0, acceptedAt = 0 } or nil
	for i = 1, n do
		list[i] = {}
		for k, v in pairs(MAGE) do list[i][k] = v end
		list[i].key = "mage" .. i
	end
	local says = { CardState = "on", IsOn = true, Couriers = list, IsMage = false, AskMages = false, MyOrder = order }
	for _, name in ipairs({ "CardState", "IsOn", "Couriers", "IsMage", "AskMages", "MyOrder" }) do W.Eats[name] = function() return says[name] end end
end
local function open(o)
	o = o or {}
	H.textMetrics = METRICS
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "PRIEST", screenW = 1365, screenH = 768, locale = o.locale, languageOn = o.locale ~= nil,
		saved = { Wuber = { coach = true, sizeAsked = true, advanced = false, groupFinder = false, heardSellers = false, tipsOn = false, flightMapCard = false, stowOff = true } } })
	T.settle(w)
	w:advance(20)
	local W = r.W
	W.SetAdvanced(false)
	W.db.flightMapCard, W.db.stowOff = false, true
	mages(W, o.mages or 0)
	W.Booking.ON, W.db.bookMaxGold = true, 10
	if not o.noDriver then
		for i, name in ipairs({ T.ANA, T.BEA, T.CAL }) do
			T.goOnline(T.driver(w, name, { spot = i < 3 and "Undercity" or "Ratchet", netOnly = true }), { price = 10000 + i * 5000 })
		end
		T.settle(w)
	end
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.Show("home")
	W.UI.Refresh(true)
	w:advance(1.5)
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	local s = W.UI.state.screens.home
	ok(s.where and s.where:IsVisible(), "Where to? shows")
	if not o.noDriver then -- (3.0.0: no town is picked before)
		r:clickOn(s.where.tiles[1])
		W.UI.Refresh(true)
		w:advance(1)
	end
	return w, r, W, s
end
local function done(w)
	H.textMetrics = nil
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end
local function near(a, b, by, why) ok(math.abs(a - b) <= by, ("%s: %.1f and %.1f"):format(why, a, b)) end

-- the parts of the page from the top down: { name, top, bottom }
local function parts(s)
	local w, out = s.where, {}
	local function add(name, upper, lower) out[#out + 1] = { name = name, top = upper:GetTop(), bottom = lower:GetBottom() } end
	add("the name", w.heading, w.count)
	add("the tiles", w.grid, w.grid)
	add("the button", w.go, w.pay2:IsShown() and w.pay2 or w.go)
	if s.shelf and s.shelf.over:IsShown() then add("the order's row", s.shelf.over, s.shelf.over) end -- (24 Dec)
	add("See all drivers", w.allBtn, w.allBtn)
	return out
end

test("v3 home where: the words stand in the middle of the tiles and of the gold button", function()
	for _, o in ipairs({ {}, { noDriver = true }, { locale = "deDE" }, { locale = "ruRU" } }) do
		local w, _, _, s = open(o)
		local all = { s.where.go }
		for _, t in ipairs(s.where.tiles) do if t:IsShown() then all[#all + 1] = t end end
		for i, b in ipairs(all) do
			local low = b.sub:IsShown() and b.sub or b.title
			near(b:GetTop() - b.title:GetTop(), low:GetBottom() - b:GetBottom(), 2, (o.locale or "enUS") .. " button " .. i .. ": as much room over the words as under them")
		end
		done(w)
	end
end)

test("v3 home where: the parts share the page: the same room between them with few cards and with many, and none on another", function()
	for _, o in ipairs({ {}, { mages = 1 }, { noDriver = true }, { locale = "deDE", mages = 1 } }) do
		local w, _, _, s = open(o)
		local list, gaps = parts(s), {}
		for i = 2, #list do
			gaps[#gaps + 1] = list[i - 1].bottom - list[i].top
			ok(gaps[#gaps] >= 5, ("%s: %.1f between %s and %s"):format(o.locale or "enUS", gaps[#gaps], list[i - 1].name, list[i].name))
		end
		ok(gaps[1] <= 17, "the tiles stay with the page's name: " .. gaps[1])
		for i = 3, #gaps do near(gaps[i], gaps[2], 2, "the room before " .. list[i + 1].name .. " is the room before " .. list[3].name) end
		done(w)
	end
end)

test("v3 home where: the words about the price end in two even lines, no word alone", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w, _, _, s = open({ locale = loc ~= "enUS" and loc or nil })
		local fs = s.where.pay2
		ok(fs:IsShown(), loc .. ": the words show")
		local path, size = fs:GetFont()
		local drawn = METRICS.layout(path, size, fs:GetText(), { width = fs:GetWidth(), wrap = true })
		local free = METRICS.layout(path, size, fs:GetText(), { width = s.where.grid:GetWidth(), wrap = true })
		eq(#drawn.lines, #free.lines, loc .. ": not one line more than the page's width needs")
		if #drawn.lines > 1 then
			local n = #drawn.lines
			ok(drawn.widths[n] > drawn.widths[1] * 0.6, loc .. ": the last line is no leftover: " .. table.concat(drawn.lines, " / "))
		end
		done(w)
	end
end)

test("v3 home where: the safe button lies on the gold one, and in a fight both stay where they are while the page changes", function()
	local w, r, W, s = open({ mages = 1 })
	local go, safe = s.where.go, r.env.WuberRequestButton
	local function same(why)
		ok(safe and safe:IsShown(), why .. ": the safe button is there")
		local a, b = H.rect(go), H.rect(safe)
		near(a.l, b.l, 1, why .. ", left") near(a.b, b.b, 1, why .. ", bottom") near(a.w, b.w, 1, why .. ", width") near(a.h, b.h, 1, why .. ", height")
		return a
	end
	w:advance(1)
	local before = same("at rest")
	-- the page changes: the card goes, the button takes its new place, and the safe one with it
	mages(W, 0)
	W.UI.Refresh(true)
	w:advance(1)
	local after = same("the card gone")
	ok(math.abs(after.b - before.b) > 5, "the button moved: the check means something")
	w:enterCombat(r)
	w:advance(0.5)
	mages(W, 1)
	W.UI.Refresh(true)
	w:advance(1)
	local a = H.rect(go)
	near(a.b, after.b, 0.1, "in a fight the gold button stays")
	near(H.rect(safe).b, after.b, 1, "and the safe one is still on it")
	local list = parts(s)
	for i = 2, #list do ok(list[i - 1].bottom - list[i].top >= 2.9, ("in a fight %s does not lie on %s: %.1f"):format(list[i].name, list[i - 1].name, list[i - 1].bottom - list[i].top)) end
	eq(#list, 5, "and the order that came in the fight is on the page")
	w:leaveCombat(r)
	W.UI.Refresh(true)
	w:advance(1.5)
	near(same("after the fight").b, before.b, 1, "then it takes its place")
	done(w)
end)

test("v3 home where: every tile has a solid ground in the look's own colour, so the corner light never comes through it", function()
	local w, _, W, s = open()
	local T3, was = W.Theme, W.Theme.LookInfo().id
	for _, id in ipairs(T3.LOOK_ORDER) do
		T3.SetLook(id)
		w:advance(0.1)
		local r, g, b = T3.RGB(T3.Look("track.solid"))
		for i, t in ipairs(s.where.tiles) do
			local seen = 0
			for _, tex in pairs(t.ground.parts) do
				local cr, cg, cb, ca = tex:GetVertexColor()
				ok(math.abs(cr - r) + math.abs(cg - g) + math.abs(cb - b) < 0.01, id .. ", tile " .. i .. ": the look's colour")
				eq(ca, 1, id .. ", tile " .. i .. ": whole")
				seen = seen + 1
			end
			ok(seen > 0, id .. ", tile " .. i .. ": it has one")
		end
	end
	T3.SetLook(was)
	w:advance(0.1)
	done(w)
end)

test("v3 where to: the line under the page's name keeps clear of the window's own buttons, also where it is long", function()
	for _, loc in ipairs({ "frFR", "esES", "esMX", "ptBR", "deDE" }) do
		local w, r, W, s = open({ locale = loc, noDriver = true })
		local line, head, win, asked = H.rect(s.where.count), H.rect(s.where.heading), H.rect(W.UI.state.win), 0
		local low, right = line.b + line.h, line.l + line.w * s.where.count:GetStringWidth() / s.where.count:GetWidth()
		for _, b in ipairs(r.widgets) do
			local at = H.state[b].otype == "Button" and H.visible(b) and H.rect(b)
			-- (a button of the window's own head: beside the page's name, at the window's upper right)
			if at and at.l + at.w <= win.l + win.w and at.l > win.l + win.w * 0.6 and at.b + at.h > head.b and at.b < head.b + head.h then
				asked = asked + 1
				ok(at.b >= low - 0.01 or at.l >= right, ("%s: the line begins at %.1f, a button beside it ends at %.1f"):format(loc, low, at.b))
			end
		end
		ok(asked >= 2, loc .. ": the window's buttons were looked at: " .. asked)
		done(w)
	end
end)

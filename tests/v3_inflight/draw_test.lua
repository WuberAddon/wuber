-- Version 3, UI.InFlight: the cards as a player uses them: what a click opens, what the x does, where the cards stand and when they go.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function rider(o)
	o = o or {}
	o.screenW, o.screenH = o.screenW or 1365, o.screenH or 768
	local w = T.newWorld(o.world)
	o.world = nil
	local r = T.rider(w, T.TESTCHAR, o)
	T.settle(w)
	return w, r, r.W, r.W.Mod("UI.InFlight"), r.W.Mod("UI.Bird")
end

local function driver(r, name, price)
	r.W.drivers[name:lower()] = { name = name, key = name:lower(), dest = "Tarren Mill", price = price or 5000, state = "open", team = 3,
		service = name .. "'s Rides", heard = r.env.GetTime() }
end

-- in the air for 240 s to a place with an open driver
local function flying(o)
	local w, r, W, Mod = rider(o)
	W.db.flights = W.db.flights or {}
	W.db.flights["H|undercity|tarren mill"] = { t = 240, tat = r.env.time(), tsrc = "own" }
	driver(r, "Mia Runner")
	w:openTaxiMap(r, NODES)
	w:fly(r, 2, 240, "Tarren Mill")
	w:advance(3)
	return w, r, W, Mod, Mod.Card()
end

-- no part lies over another, and every part is inside the card
local function tidy(c, parts, what)
	local card = H.rect(c)
	for i, a in ipairs(parts) do
		local ra = H.rect(a)
		ok(ra.l >= card.l - 0.5 and ra.l + ra.w <= card.l + card.w + 0.5 and ra.b >= card.b - 0.5 and ra.b + ra.h <= card.b + card.h + 0.5,
			what .. ": part " .. i .. " is inside the card")
		for j = i + 1, #parts do
			local rb = H.rect(parts[j])
			ok(ra.l + ra.w <= rb.l + 0.5 or rb.l + rb.w <= ra.l + 0.5 or ra.b + ra.h <= rb.b + 0.5 or rb.b + rb.h <= ra.b + 0.5,
				what .. ": parts " .. i .. " and " .. j .. " do not touch")
		end
	end
end

test("v3 inflight: Book opens that driver's page, says so first, and asks nobody; a click on the card itself does nothing", function()
	local w, r, W, Mod, c = flying()
	tidy(c, { c.pic, c.text, c.line, c.sub, c.fare, c.book, c.never }, "the offer") tidy(c, { c.text, c.x }, "the x")
	local at, sent = H.rect(c), #w.addonLog
	r:clickAt(at.l + 90, at.b + at.h - 30)
	w:advance(0.5)
	ok(H.visible(c), "a click on the card is no click on Book")
	local seen, picked, show = {}, W.UI.Picked, W.UI.Show
	W.UI.Picked = function(...) seen[#seen + 1] = "picked " .. tostring((...)) return picked(...) end
	W.UI.Show = function(page, what, ...) seen[#seen + 1] = page .. " " .. tostring(what) return show(page, what, ...) end
	r:clickOn(c.book)
	w:advance(1)
	local said = table.concat(seen, ", ")
	ok(said:find("picked request, confirm mia runner", 1, true), "the pick is said right before the page opens: " .. said)
	eq(W.UI.state.confirmKey, "mia runner") ok(not H.visible(c), "the card is gone") eq(Mod.Driver(), nil)
	eq(#w.addonLog, sent, "nothing was sent") eq(W.ride, nil)
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v3 inflight: the offer follows its driver: a new price, another driver when that one closes, and it goes in a fight", function()
	local w, r, W, Mod, c = flying()
	driver(r, "Bob Rider", 9000)
	W.drivers["mia runner"].price = 7200
	w:advance(1.2)
	eq(c.fare:GetText(), "72s") eq(Mod.Driver(), "mia runner")
	W.drivers["mia runner"].state = "closed"
	w:advance(2.5)
	eq(Mod.Driver(), "bob rider") eq(c.fare:GetText(), "90s")
	w:enterCombat(r)
	w:advance(0.5)
	ok(not H.visible(c), "a fight hides it")
	w:leaveCombat(r)
	w:advance(3)
	ok(H.visible(c), "and it is back after")
	r:clickOn(c.book)
	w:advance(0.5)
	eq(W.UI.state.confirmKey, "bob rider", "the click opens the driver that is drawn")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v3 inflight: the offer does not lie on another card of Wuber's that is up", function()
	local w, r, W, Mod, Bird = rider()
	W.HelperStatus = function() return "none" end
	w:advance(65)
	ok(H.visible(Bird.HelperCard()), "the Helper card is up")
	W.OnTaxi = function() return true end
	W.FlightLeft = function() return 200, "Tarren Mill" end
	W.UI.MayOpen = function() return true end
	driver(r, "Mia Runner")
	eq(Mod.Check(), true, tostring(Mod.Why()))
	local a, b = H.rect(Mod.Card()), H.rect(Bird.HelperCard())
	ok(a.l + a.w <= b.l or b.l + b.w <= a.l or a.b + a.h <= b.b or b.b + b.h <= a.b, "the two are apart")
	T.clean(w)
end)

test("v3 inflight: Get it brings the address to copy in place of the card; typing does not change it, Escape closes it", function()
	for _, which in ipairs({ "nudge", "helper" }) do
		local w, r, W, _, Bird = rider()
		W.HelperStatus = function() return "none" end
		W.Char().helperSummons = 3
		if which == "nudge" then w:advance(65) else W.db.helperNudgeOff = true Bird.ShowGetHelper(nil, true) end
		w:advance(0.5)
		local c = which == "nudge" and Bird.HelperCard() or Bird.GetHelperCard()
		ok(H.visible(c), which .. " is up")
		tidy(c, { c.pic, c.text, c.line, c.primary, c.notNow, c.never }, which)
		r:clickOn(c.primary)
		ok(not H.visible(c), which .. " is gone at once")
		local box = W.UI.HelperCopyBox()
		ok(H.visible(box) and box.edit:HasFocus(), "the address is there to copy")
		w:advance(0.5)
		tidy(box, { box.pic, box.text, box.line, box.box }, "the copy box")
		eq(box.edit:GetText(), "wuber.io/helper")
		box.edit:SetText("x")
		box.edit:GetScript("OnTextChanged")(box.edit, true)
		eq(box.edit:GetText(), "wuber.io/helper", "typed over: the whole address is back")
		box.edit:GetScript("OnEscapePressed")(box.edit)
		ok(not H.visible(box), "Escape closes it")
		eq(W.db.helperNudgeOff == true, which == "helper") ok(not W.db.helperCardOff, "nothing was switched off")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)

test("v3 inflight: Don't show again and Not now keep what they kept in 2.9", function()
	for _, part in ipairs({ "notNow", "never", "x" }) do
		local w, r, W, _, Bird = rider()
		W.db.helperNudgeOff = true
		Bird.ShowGetHelper(nil, true)
		w:advance(0.5)
		local c = Bird.GetHelperCard()
		r:clickOn(c[part])
		w:advance(0.5)
		ok(not H.visible(c), part .. " closes it")
		eq(W.db.helperCardOff == true, part == "never", part) eq(W.db.helperCardLaterAt ~= nil, part == "notNow", part)
		T.clean(w)
	end
end)

test("v3 inflight: the realm question: the region stays on the card, one tap on a type answers, nothing else does", function()
	local w, r, W, _, Bird = rider({ world = { realm = "" }, realm = "", allowMissing = true })
	W.Ruleset = function() return nil end
	local set
	W.SetRuleset = function(rs) set = rs return true end
	ok(Bird.TryRealmAsk(true), "it asks: " .. tostring(Bird.RealmAskWhy(true)))
	w:advance(0.5)
	local c = Bird.RealmAskCard()
	local t = c.types
	tidy(c, { c.text, c.line, c.region, t.PvE, t.PvP, t.RP, t.RPPvP, t.HC, c.notNow }, "the realm question")
	ok(r:clickText("US"), "US")
	w:advance(0.3)
	ok(H.visible(c), "it stays") eq(set, nil, "the region alone is no answer")
	r:clickOn(t.RPPvP)
	w:advance(0.3)
	eq(set, "US-RPPvP") ok(not H.visible(c), "answered")
	eq(#w.errors, 0, table.concat(w.errors, "\n"))
	T.clean(w)
end)

test("v3 inflight: every card fits its words in every language: parts apart and inside", function()
	for _, loc in ipairs({ "deDE", "ruRU", "frFR", "koKR" }) do
		local w, _, W, Mod = rider({ locale = loc, screenW = 1024 })
		W.HelperStatus = function() return "stale" end
		w:advance(65)
		local c = W.Mod("UI.Bird").HelperCard()
		ok(c and H.visible(c), loc .. ": the Helper card is up")
		tidy(c, { c.pic, c.text, c.line, c.primary, c.notNow, c.never }, loc .. " stale")
		c:Hide()
		W.OnTaxi = function() return true end
		W.FlightLeft = function() return 900, "Tarren Mill" end
		W.drivers = { x = { name = "Wolfgangbert Runner", key = "x", dest = "Tarren Mill", price = 1234567, state = "open", team = 3, heard = W.Mod("UI.Kit") and 0 } }
		W.UI.Drivers = function() return { W.drivers.x } end
		W.UI.SummonWait = function() return 150 end
		eq(Mod.Check(), true, loc .. ": " .. tostring(Mod.Why()))
		w:advance(0.5)
		c = Mod.Card()
		tidy(c, { c.pic, c.text, c.line, c.sub, c.fare, c.book, c.never }, loc .. " offer")
		ok(not c.sub:GetText():find("·%s*\n") and not c.sub:GetText():find("\n%s*·"), loc .. ": no dot is left hanging: " .. c.sub:GetText())
		T.clean(w)
	end
end)

-- (the game sends no OnHide for a card put away while the whole interface is hidden: Alt-Z, a cinematic)
test("v3 inflight: landed with the interface hidden: no driver is named any more, and the next flight has its offer", function()
	local w, r, W, Mod, c = flying()
	ok(H.visible(c), "the first flight's offer")
	r.env.UIParent:Hide()
	w:advance(260)
	eq(W.OnTaxi(), false, "control: landed")
	eq(Mod.Driver(), nil, "no driver is offered on the ground")
	r.env.UIParent:Show()
	w:advance(2)
	ok(not H.visible(c), "and nothing is on the screen")
	W.db.flights["H|undercity|tarren mill"] = { t = 240, tat = r.env.time(), tsrc = "own" }
	driver(r, "Mia Runner")
	w:openTaxiMap(r, NODES)
	w:fly(r, 2, 240, "Tarren Mill")
	w:advance(5)
	ok(H.visible(Mod.Card()), "the second flight's offer: " .. tostring(Mod.Why()))
	eq(Mod.Driver(), "mia runner")
	T.clean(w)
end)

test("v3 inflight: one driver closes and another opens while the interface is hidden: the other one is offered when it is back", function()
	local w, r, W, Mod, c = flying()
	r.env.UIParent:Hide()
	w:advance(1)
	W.drivers["mia runner"].state = "closed"
	w:advance(3)
	eq(Mod.Driver(), nil, "nobody")
	driver(r, "Bob Rider", 9000)
	w:advance(3)
	r.env.UIParent:Show()
	w:advance(3)
	ok(H.visible(c), "it is on the screen: " .. tostring(Mod.Why())) eq(Mod.Driver(), "bob rider") eq(c.fare:GetText(), "90s")
	T.clean(w)
end)

local function cinematic(w, r)
	r.env.UIParent:Hide()
	r:fire("CINEMATIC_START")
	w:advance(5)
	r:fire("CINEMATIC_STOP")
	r.env.UIParent:Show()
	w:advance(1)
end

test("v3 inflight: the address to copy comes when it is asked for again after a cinematic", function()
	local w, r, W = rider()
	W.UI.ShowHelperCopy()
	w:advance(0.5)
	ok(H.visible(W.UI.HelperCopyBox()), "up")
	cinematic(w, r)
	ok(not H.visible(W.UI.HelperCopyBox()), "the cinematic put it away")
	W.UI.ShowHelperCopy()
	w:advance(0.5)
	ok(H.visible(W.UI.HelperCopyBox()), "asked for again: there") ok(W.UI.HelperCopyBox().edit:HasFocus(), "ready to copy")
	T.clean(w)
end)

local function asking()
	local w, r, W, _, Bird = rider({ world = { realm = "" }, realm = "", allowMissing = true })
	W.Ruleset = function() return nil end
	W.ServerId = function() return 77 end
	return w, r, W, Bird, function() return type(W.db.realmAsked) == "table" and W.db.realmAsked[77] == true end
end

test("v3 inflight: the realm question put away by a cinematic is not written down as asked, and is seen the next time", function()
	local w, r, W, Bird, asked = asking()
	ok(Bird.TryRealmAsk(true), tostring(Bird.RealmAskWhy(true)))
	w:advance(0.5)
	ok(H.visible(Bird.RealmAskCard()), "up") eq(asked(), true, "asked: the player sees it")
	cinematic(w, r)
	ok(not H.visible(Bird.RealmAskCard()), "put away") eq(asked(), false, "so it is still to be asked")
	ok(Bird.TryRealmAsk(true), "it asks again: " .. tostring(Bird.RealmAskWhy(true)))
	w:advance(0.5)
	ok(H.visible(Bird.RealmAskCard()), "and is seen") eq(asked(), true)
	T.clean(w)
end)

test("v3 inflight: with the interface hidden the realm question is not asked and not written down; it comes when the interface is back", function()
	local w, r, W, Bird, asked = asking()
	W.db.helperNudgeOff = true
	W.UI.MaybeCoach = function() end
	W.UI.Toggle(true)
	w:advance(5)
	eq(asked(), false, "control: too soon after login")
	r.env.UIParent:Hide()
	w:advance(90)
	eq(asked(), false, "nobody saw it") eq(Bird.TryRealmAsk(true), false, "also when it is told to ask")
	eq(asked(), false)
	r.env.UIParent:Show()
	w:advance(3)
	local c = Bird.RealmAskCard()
	ok(c and H.visible(c), "the window is on the screen again: it asks: " .. tostring(Bird.RealmAskWhy())) eq(asked(), true)
	T.clean(w)
end)

test("v3 inflight: the realm question stands beside Wuber's window, never on it, on a screen 1024 wide too", function()
	for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
		for _, wide in ipairs({ 1024, 1100, 1365 }) do
			local w, r, W, _, Bird = rider({ world = { realm = "" }, realm = "", allowMissing = true, screenW = wide, locale = loc })
			W.Ruleset = function() return nil end
			W.db.helperNudgeOff = true
			w:advance(65)
			if not W.UI.IsShown() then W.UI.Toggle(true) end
			w:advance(3)
			local c = Bird.RealmAskCard()
			local what = loc .. " " .. wide
			ok(c and H.visible(c), what .. ": it asks: " .. tostring(Bird.RealmAskWhy()))
			local a, b = H.rect(c), H.rect(W.UI.state.phone or W.UI.state.win)
			ok(a.l >= b.l + b.w or a.l + a.w <= b.l, what .. ": beside the window: " .. a.l .. ".." .. a.l + a.w .. ", window " .. b.l .. ".." .. b.l + b.w)
			ok(a.w <= 325, what .. ": " .. a.w .. " wide")
			local t = c.types
			ok(math.abs(H.rect(t.PvE).b - H.rect(t.PvP).b) < 1 and H.rect(t.RP).b < H.rect(t.PvE).b, what .. ": two types in a row, everywhere")
			tidy(c, { c.text, c.line, c.region, t.PvE, t.PvP, t.RP, t.RPPvP, t.HC, c.notNow }, what) tidy(c, { c.text, c.x }, what .. ", the x")
			T.clean(w)
		end
	end
end)

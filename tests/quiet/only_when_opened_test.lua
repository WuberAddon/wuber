-- (2.9.5, a player's report: "it feels like adware") Settings, Riding, "Only when I open it": nothing that offers something comes up
-- by itself. Rides, a place the player asked to be told about, new versions and an open driver's own notes still show.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function world(db)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
	for k, v in pairs(db or {}) do r.W.db[k] = v end
	w:advance(1)
	return w, r, r.W, r.W.UI
end

local OFFERS = { "bird", "inflight", "news", "weekly", "wuberHour", "helperNudge", "getHelper", "mageTip", "eatsOffer" }

test("only when opened: off by default; on, every offer card is held with the reason quiet, off again they may come", function()
	local w, r, W, UI = world()
	eq(W.db.onlyWhenOpened, false, "off by default")
	eq(UI.OnlyWhenOpened(), false)
	for _, what in ipairs(OFFERS) do
		local _, why = UI.MayOpen(what)
		ok(why ~= "quiet", what .. ": not held while the switch is off")
	end
	W.db.onlyWhenOpened = true
	for _, what in ipairs(OFFERS) do
		local may, why = UI.MayOpen(what)
		eq(may, false, what .. " is held") eq(why, "quiet", what .. ": the reason")
	end
	T.clean(w)
end)

test("only when opened: a ride, a payment, the crew, a raincheck and the window's own tips are never held by it", function()
	local w, r, W, UI = world({ onlyWhenOpened = true })
	for _, what in ipairs({ "toastnow", "pay", "crew", "raincheck", "tip", "coach", "mini", "realmAsk" }) do
		local may, why = UI.MayOpen(what)
		ok(may and why ~= "quiet", what .. " may come: " .. tostring(why))
	end
	ok(UI.Toast("Accept the summon to Orgrimmar!", "summon"), "a ride note shows")
	T.clean(w)
end)

test("only when opened: notes that offer something are dropped; asked-for ones, new versions and click answers show", function()
	local w, r, W, UI = world({ onlyWhenOpened = true })
	for _, kind in ipairs({ "favonline", "ask", "offer", "news" }) do
		eq(UI.Toast("Mia " .. kind, kind), nil, kind .. " is not shown")
	end
	w:advance(5)
	W.db.onlyWhenOpened = false
	w:advance(5)
	eq(UI.ToastShowing() and true or false, false, "a dropped note does not come back later")
	W.db.onlyWhenOpened = true
	ok(UI.Toast("A driver to Orgrimmar is online", "watch"), "a place the player asked about")
	w:advance(20)
	ok(UI.Toast("Wuber 9.9.9 is out", "update"), "a newer Wuber")
	w:advance(20)
	ok(UI.Toast("Mia is a favourite", "fav", nil, true), "the answer to a click")
	T.clean(w)
end)

test("only when opened: a note already waiting is dropped when the switch goes on", function()
	local w, r, W, UI = world()
	w:enterCombat(r)
	eq(UI.Toast("Mia is online", "favonline"), nil, "held by the fight")
	W.db.onlyWhenOpened = true
	w:leaveCombat(r)
	w:advance(5)
	eq(UI.ToastShowing() and true or false, false, "it never comes")
	T.clean(w)
end)

test("only when opened: a driver who is open still gets the notes their shift needs", function()
	local w, r, W, UI = world({ onlyWhenOpened = true })
	local isOpen = W.Drive.IsOpen
	W.Drive.IsOpen = function() return true end -- stub: true while selling; going open for real needs a Warlock at a summoning spot
	ok(UI.Toast("Bob asked for a summon", "ask"), "a rider asking shows while open")
	W.Drive.IsOpen = isOpen
	T.clean(w)
end)

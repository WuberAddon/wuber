-- 3.0.0: the card with the driver's news (a new title, the first fare) stands beside the window until it is closed. Two things happen under
-- it: the group that "Tell the guild" may be told to comes or goes, and the same player starts a ride of their own and pays for it.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

-- the first fare waits; the window is open and the line in it was clicked
local function card(w, c, who)
	local ch = c.W.Char()
	ch.rank, ch.firstFare, ch.firstFareSeen = { n = 1, seen = {} }, { copper = 5000, who = who or "Dan Miller" }, nil
	if c.W.UI.IsShown() then c.W.Fire("DRIVE_NEWS") else c.W.UI.Toggle(true) end
	w:advance(3)
	local l = c.W.UI.state.pop
	ok(l and l.open and l.arg.view == "firstFare", "control: the first fare is said in the window")
	c:clickOn(l)
	w:advance(1)
	local f = c.W.UI.state.rankCard
	ok(f and f.open, "control: the click brings its card")
	return f
end
local function up(f) return f.open == true and H.visible(f) end

-- how far the lowest words reach under the button's upper edge (more than 0: they touch), and whether the button stands in the card
local function under(f)
	local low = math.huge
	for _, part in ipairs({ f.kicker, f.head, f.sub, f.bar }) do low = math.min(low, part:GetBottom()) end
	return f.pill:GetTop() - low
end
local function whole(f, what)
	ok(f.pill:IsShown() and f.pill:GetTop() ~= nil, what .. ": the button is there, and has a place")
	ok(under(f) <= 0, ("%s: the words stand clear of the button (%.0f into it)"):format(what, under(f)))
	ok(f.pill:GetBottom() >= f.card:GetBottom(), what .. ": the button stands in the card")
end

for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("news card: a group that comes while it is open gets its button a place of its own, " .. locale, function()
		local w = T.newWorld()
		local c = T.driver(w, T.ANITA, { spot = "Ratchet", locale = locale })
		w:addBot("Dan Miller", { spot = "Ratchet", class = "MAGE" })
		w:advance(10)
		local f = card(w, c, "Wolfgangbert Runner")
		ok(not f.pill:IsShown(), "control: no guild and no group: nobody to tell")
		local small = f:GetHeight()
		w:group({ T.ANITA, "Dan Miller" })
		w:advance(2)
		ok(up(f), "control: the card is still open")
		whole(f, "in a group")
		w:leave("Dan Miller")
		w:advance(2)
		ok(up(f) and not f.pill:IsShown(), "control: alone again")
		eq(f:GetHeight(), small, "alone again: no empty foot")
		w:group({ T.ANITA, "Dan Miller" })
		w:advance(2)
		whole(f, "in a group again")
		T.clean(w)
	end)

	-- (the button has stood in the card before: it comes back to the place it had there, which is where the words are now)
	test("news card: opened again without the group, and the group comes back, " .. locale, function()
		local w = T.newWorld()
		local c = T.driver(w, T.ANITA, { spot = "Ratchet", locale = locale })
		w:addBot("Dan Miller", { spot = "Ratchet", class = "MAGE" })
		w:advance(10)
		w:group({ T.ANITA, "Dan Miller" })
		w:advance(1)
		local f = card(w, c)
		whole(f, "in a group")
		f:Close(true)
		w:advance(1)
		w:leave("Dan Miller")
		w:advance(2)
		eq(card(w, c), f, "control: the same card")
		ok(not f.pill:IsShown(), "control: nobody to tell")
		w:group({ T.ANITA, "Dan Miller" })
		w:advance(2)
		whole(f, "in a group again")
		T.clean(w)
	end)
end

-- a Warlock whose first fare was just told rides themselves
local function rides(price)
	local w = T.newWorld()
	local d = P.driver(w, P.DRIVER, { price = price or 10000 })
	P.open(w, d)
	local r = P.rider(w, P.RIDER, { class = "WARLOCK" })
	r.W.db.tipPct, r.W.db.autoLeave = 0, false
	P.knows(w, r, P.DRIVER)
	return w, d, r
end

test("news card: it goes when the player's own ride begins, not seen, and its line waits until the ride is over", function()
	local w, d, r = rides()
	local f = card(w, r)
	P.request(w, r, P.DRIVER)
	w:advance(0.5)
	ok(not up(f), "the ride is on: the card is gone")
	P.reach(w, r, "ingroup")
	w:advance(3)
	ok(not up(f), "nor does it come back during the ride")
	eq(r.W.Char().firstFareSeen, nil, "not seen: it waits")
	P.finish(w, d, r)
	ok(P.state(r) == "arrived" or P.state(r) == "paying", "control: time to pay: " .. tostring(P.state(r)))
	w:advance(5)
	ok(not up(f), "nothing of it at Pay")
	local l = r.W.UI.state.pop
	ok(not (l and l.open), "nor its line")
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done", "control: paid")
	T.clean(w)
end)

test("news card: a trade that opens takes it away at once", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:addBot("Dan Miller", { spot = "Ratchet", class = "MAGE" })
	w:advance(10)
	local f = card(w, c)
	ok(w:openTrade(w:player("Dan Miller"), c), "control: the trade opens")
	w:advance(0.25)
	ok(not up(f), "gone with the trade's first moment")
	eq(c.W.Char().firstFareSeen, nil, "not seen: it waits")
	T.clean(w)
end)

-- tests/v3_slots_request/purse_test.lua: nobody is asked for a summon the rider cannot pay. The purse (GetMoney) against the fare that would be
-- due, before the driver is asked: the button is grey and says how much is needed, it follows the gold at once, Wuber's own choice of a
-- driver leaves out who is dearer, and the lists keep them, the fare in grey. Who owes nothing is never stopped, nor a purse that can't be read,
-- nor a ride under way; and nobody hears what is in the purse. Run through tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C

local NEED, FARE = "You need 1g 1s", C.SHOWN -- (T.ANITA's fare: 1g 1s)

local function purse(S, copper, quiet)
	S.r.player.money = copper
	if not quiet then S.r:fire("PLAYER_MONEY") end
end
local function button(S) return S.UI.SlotButtons().request end
-- a press on the grey button itself, at the words on it
local function grey(S, way, what)
	X.asksNobody(S, what, way)
	local b = X.pick(S, NEED)
	ok(b, what .. ": the button says \"" .. NEED .. "\" (" .. T.list(S.r:visibleTexts()) .. ")")
	eq(b.inactive, true, what .. ": it is grey")
	X.nobody((X.click(S, b)), what .. ": a press on the grey button")
end

for _, page in ipairs(X.PAGES) do
	test("purse: " .. page.id .. ": too little gold: a grey button that says how much, and as soon as the gold is there one click asks", function()
		local S = X.scene({ rider = { money = 500 } })
		page.open(S)
		grey(S, "calm", "5s for a ride of 1g 1s")
		purse(S, FARE - 1)
		S.w:advance(0.5)
		grey(S, "calm", "one copper short")
		purse(S, FARE)
		S.w:advance(0.3)
		ok(button(S), "the gold came: the button asks again at once")
		S.w:advance(0.8)
		X.one(S, X.click(S, button(S)), { to = T.ANITA, place = C.PLACE, price = FARE }, "the whole fare in the purse")
		T.clean(S.w)
	end)
	test("purse: " .. page.id .. ": the gold goes while the page is open: the button is grey at once", function()
		local S = X.scene({ rider = { money = FARE } })
		page.open(S)
		ok(button(S), "control: the page asks")
		purse(S, 500)
		S.w:advance(0.3)
		grey(S, "calm", "the gold is gone")
		T.clean(S.w)
	end)
	test("purse: " .. page.id .. ": a click before the page knows that the gold is gone asks nobody, and says why", function()
		local S = X.scene({ rider = { money = FARE } })
		page.open(S)
		local x, y = X.middle(button(S))
		purse(S, 500, true)
		local sent, said = X.press(S, x, y)
		X.nobody(sent, "5s in the purse")
		eq(said, "You don't have enough gold for this ride.", "what the rider is told")
		S.w:advance(0.5)
		grey(S, "calm", "after that click")
		T.clean(S.w)
	end)
	for _, way in ipairs({ "stuck", "drawn" }) do
		test(("purse: %s, %s: the gold goes and comes in a fight, and nothing protected is touched"):format(page.id, way), function()
			local S = X.scene({ rider = { money = FARE } })
			page.open(S)
			X.fight(S, way)
			purse(S, 500)
			S.w:advance(0.5)
			grey(S, way, "in a fight")
			purse(S, FARE)
			S.w:advance(1)
			X.one(S, X.click(S, button(S)), { to = T.ANITA, place = C.PLACE, price = FARE }, "the gold is back", true)
			T.clean(S.w)
		end)
	end
end

-- Wuber's own choice -------------------------------------------------------
test("purse: a place asks only who the purse can pay, a dearer favourite too stays out, and the button says no more than that", function()
	local S = X.scene({ rider = { money = 10150 }, second = { price = 10200 } })
	S.W.ToggleFav(S.bkey)
	X.PAGES[2].open(S)
	ok(C.sees(S.r, "Summon me \194\183 1g 1s"), "the button says the fare the rider can pay: " .. T.list(S.r:visibleTexts()))
	X.one(S, X.click(S, button(S)), { to = T.ANITA, place = C.PLACE, price = FARE }, "one click")
	T.clean(S.w)
end)

-- the first driver does not answer: who comes next
local function second(money)
	local S = X.scene({ rider = { money = money }, second = { price = 10200 } })
	X.PAGES[2].open(S)
	S.a.offer.price = FARE
	S.w:advance(0.5)
	C.mark(S)
	ok(S.W.Booking.Start(C.PLACE, 100000), "control: the booking began")
	S.W.ride.state = "requesting"
	S.w:advance(1)
	return S
end
local function askedOf(S, who)
	for _, a in ipairs(C.sent(S).asks) do if a.to == who then return true end end
	return false
end
test("purse: a booking whose first driver does not answer goes on to the next, but never to one the purse can't pay", function()
	for _, x in ipairs({ { 20000, true }, { 10150, false } }) do
		local S = second(x[1])
		ok(askedOf(S, T.ANITA), "control: the cheaper one is asked first")
		S.w:advance(90)
		eq(askedOf(S, T.BOB), x[2], S.W.Money(x[1]) .. " in the purse: the one at 1g 2s is asked")
		T.clean(S.w)
	end
end)

local function rowOf(S, short)
	for _, f in ipairs(S.r.widgets) do
		if type(f) == "table" and rawget(f, "price") and rawget(f, "heart") and rawget(f, "ride") and f:IsVisible() and f.short == short then return f end
	end
	error("no row of " .. short)
end
-- the fare in this driver's row: is it in the theme's quiet grey?
local function greyFare(S, short)
	local r, g, b = rowOf(S, short).price:GetTextColor()
	local a = { S.W.Theme.RGB("quiet") }
	return math.abs(r - a[1]) + math.abs(g - a[2]) + math.abs(b - a[3]) < 0.01
end
test("purse: the list keeps a driver who is too dear: the fare is grey, no word more, and it follows the gold", function()
	local S = X.scene({ rider = { money = 10150 }, second = { price = 10200 } })
	S.W.SetAdvanced(true)
	S.UI.HomeView("list")
	S.UI.Show("home")
	X.up(S)
	ok(C.sees(S.r, "Anita") and C.sees(S.r, "Bob"), "both are listed: " .. T.list(S.r:visibleTexts()))
	ok(C.sees(S.r, "1g 2s"), "with the fare")
	eq(greyFare(S, "Bob"), true, "the dearer one's fare is grey")
	eq(greyFare(S, "Anita"), false, "the other one's is not")
	ok(not C.sees(S.r, "You need"), "no row says more: " .. T.list(S.r:visibleTexts()))
	purse(S, 10200)
	S.w:advance(0.5)
	eq(greyFare(S, "Bob"), false, "with the gold it is a fare like any other")
	purse(S, 10199)
	S.w:advance(0.5)
	eq(greyFare(S, "Bob"), true, "and grey again when the gold is spent")
	T.clean(S.w)
end)

test("purse: the grey fare can be read in every look and theme, on a plain row and on a gold card: 3:1 at least", function()
	local S = X.scene({ rider = { money = 500 }, second = { price = 10200 } })
	S.W.SetAdvanced(true)
	S.UI.HomeView("list")
	S.UI.Show("home")
	X.up(S)
	local W = S.W
	local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)
	local Wear = dofile(T.dir .. "/gallery/wear.lua")
	local Cards, bad, n = W.Mod("UI.Rider.Cards"), {}, 0
	for _, look in ipairs(Wear.looks(W)) do
		for _, theme in ipairs(Wear.themes(W)) do
			Wear.put(W, { look = look, theme = theme })
			S.w:advance(0.2)
			local row = rowOf(S, "Bob")
			local it = Cards.RowInto({ id = row.key }, W.UI.Driver(row.key))
			for _, kind in ipairs({ "plain", "gold" }) do
				it.kind, it.tag = kind == "gold" and "gold" or nil, kind == "gold" and "NEW" or nil
				Cards.PaintRow(row, it)
				row:Fit(row:GetWidth())
				for behind = 0, 1 do
					Drawn.behind(behind)
					for _, t in ipairs(Drawn.wordsOn(S.r, row)) do
						if t[1] == it.price then
							n = n + 1
							if t[2] < 3 then bad[#bad + 1] = ("%s, %s, %s, %s: %.2f"):format(look, theme, kind, behind == 1 and "snow" or "night", t[2]) end
						end
					end
				end
				Drawn.behind(0)
			end
		end
	end
	ok(n >= 4 * #Wear.looks(W) * #Wear.themes(W), "measured: " .. n)
	eq(#bad, 0, #bad .. " of " .. n .. " under 3:1: " .. table.concat(bad, "; ", 1, math.min(#bad, 30)))
	T.clean(S.w)
end)

test("purse: Ride again is grey and says how much is missing, until the gold is there", function()
	local S = X.scene({ rider = { money = 500 } })
	for i = 1, 3 do S.W.db.rides[i] = { driver = T.ANITA, driverKey = S.akey, dest = C.PLACE, price = FARE, at = S.env.GetServerTime() - i * 86400 } end
	S.W.SetAdvanced(true)
	S.UI.HomeView("list")
	S.UI.Show("home")
	X.up(S)
	ok(not C.sees(S.r, "Ride again"), "no way on: " .. T.list(S.r:visibleTexts()))
	eq((S.W.Mod("UI.Rider.Home").Data({}).main or {}).off, NEED, "the button at the foot")
	purse(S, FARE)
	S.w:advance(0.5)
	ok(C.sees(S.r, "Ride again"), "the gold is there: " .. T.list(S.r:visibleTexts()))
	eq(S.W.Mod("UI.Rider.Home").Data({}).main.off, nil, "and it is on")
	T.clean(S.w)
end)

-- never in the way ---------------------------------------------------------
local FREE = {
	{ "a guild ride on the house", { house = true, rider = { money = 0 } } },
	{ "the very fare", { rider = { money = FARE } } },
	{ "a purse the game keeps secret", { rider = { money = 0, secrets = { "GetMoney" } } } },
	{ "a game that says nothing of the gold", { rider = { money = 0 } }, function(S) S.env.GetMoney = function() end end },
	{ "a GetMoney that fails", { rider = { money = 0 } }, function(S) S.env.GetMoney = function() error("no") end end },
}
for _, one in ipairs(FREE) do
	test("purse: never stopped: " .. one[1], function()
		for _, page in ipairs(X.PAGES) do
			local S = X.scene(one[2])
			if one[3] then one[3](S) end
			page.open(S)
			ok(button(S), page.id .. ": the button asks (" .. T.list(S.r:visibleTexts()) .. ")")
			ok(not C.sees(S.r, "You need"), page.id .. ": no word of gold")
			local sent = X.click(S, button(S))
			eq(#sent.asks, 1, page.id .. ": one driver is asked")
			eq(sent.asks[1].to, T.ANITA, page.id .. ": the driver")
			T.clean(S.w)
		end
	end)
end
test("purse: a ride under way goes on, whatever happens to the gold", function()
	local S = X.scene({ rider = { money = FARE } })
	X.PAGES[1].open(S)
	X.one(S, X.click(S, button(S)), { to = T.ANITA, place = C.PLACE, price = FARE }, "one click")
	local id = S.W.ride.id
	C.mark(S)
	purse(S, 0)
	S.w:advance(5)
	eq(S.W.ride and S.W.ride.id, id, "the same ride")
	ok(S.W.RideActive(), "still under way")
	eq(#C.sent(S).cancels, 0, "nothing is called off")
	ok(not C.sees(S.r, "You need"), "and nothing on its page speaks of it")
	T.clean(S.w)
end)

-- nobody's business --------------------------------------------------------
test("purse: nobody hears what is in it and nothing is saved", function()
	for _, money in ipairs({ 4321, 7654321 }) do
		local S = X.scene({ rider = { money = money } })
		local from, whispers = #S.w.addonLog, #S.w.whispers
		for _, page in ipairs(X.PAGES) do page.open(S) end
		if button(S) then X.click(S, button(S)) end
		S.w:advance(70)
		local words = { tostring(money), S.W.Money(money) }
		local function clean(text, what)
			for _, x in ipairs(words) do ok(not tostring(text):find(x, 1, true), what .. " says " .. x .. ": " .. tostring(text)) end
		end
		local mine = 0
		for i = from + 1, #S.w.addonLog do
			local e = S.w.addonLog[i]
			if e.from == S.r.player.name then mine = mine + 1 clean(e.msg or e.text or table.concat(T.fields(e), "~"), "a message") end
		end
		for i = whispers + 1, #S.w.whispers do clean(S.w.whispers[i].text, "a whisper") end
		ok(mine > 0, "control: the rider's Wuber sent something")
		local seen = {}
		local function walk(t, path)
			if seen[t] then return end
			seen[t] = true
			for k, v in pairs(t) do
				if type(v) == "table" then walk(v, path .. "." .. tostring(k)) elseif type(v) ~= "function" and type(v) ~= "userdata" then
					ok(tostring(v) ~= words[1] and not tostring(v):find(words[2], 1, true), "saved in " .. path .. "." .. tostring(k))
				end
			end
		end
		walk(S.W.db, "db")
		walk(S.W.Char(), "char")
		T.clean(S.w)
	end
end)

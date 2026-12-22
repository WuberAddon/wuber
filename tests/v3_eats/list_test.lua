-- Version 3, the part "eats": the list of the Mages and the way from it to an order, with real Mages whose beacons go on all the time.
-- A player's own clicks and mouse. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local WATER, FOOD = 5350, 5349
local NAMES = { T.ANA, "Cara Lee", "Dov Mars", "Eli Fenn" }

-- a buyer with the card, and real Mages; those up to opts.on deliver, 13 s after one another
local function world(opts)
	local w, ms = T.newWorld({ tradeOrder = "real" }), {}
	for i = 1, opts.mages do ms[i] = E.mage(w, NAMES[i], { spells = i == opts.noWater and { 587 } or { 5504, 587 } }) end
	local b = T.rider(w, T.BEA, { class = "PRIEST" })
	for _, c in ipairs({ b, ms[1], ms[2], ms[3], ms[4] }) do c.W.db.helperNudgeOff = true end
	b.W.Char().eatsOffer = { bought = true }
	T.settle(w)
	for i, m in ipairs(ms) do
		if i ~= opts.noWater then m:setBag(WATER, 80) end
		m:setBag(FOOD, 80)
		m.W.Eats.SignUp()
		if i <= (opts.on or opts.mages) then
			m.W.Eats.SetDelivering(true)
			w:advance(13)
		end
	end
	local card = E.card(b, 324)
	w:advance(1)
	return w, b, ms, card
end
local function open(w, b, card, button)
	b:clickOn(button or card.seeAll)
	w:advance(0.5)
	b:moveMouse(1, 1) -- (off the card)
	return card.shop
end
-- the names as they stand, in the first word of each
local function names(sh)
	local out = {}
	for _, r in ipairs(sh.rows) do if H.visible(r) then out[#out + 1] = E.text(r.label):match("^%a+") end end
	return table.concat(out, " ")
end
local function row(sh, name)
	for _, r in ipairs(sh.rows) do if H.visible(r) and E.text(r.label):find(name, 1, true) then return r end end
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 eats list: three real Mages, the list open for four minutes: no name changes its place, and the one under the mouse is the one ordered from", function()
	local w, b, _, card = world({ mages = 3 })
	local sh = open(w, b, card)
	local first, heard, last = names(sh), 0, {}
	eq(select(2, first:gsub("%a+", "")), 3, "three names: " .. first)
	local aim = sh.rows[2]
	local said, place = E.text(aim.label), H.rect(aim)
	b:hoverOn(aim)
	for i = 1, 480 do
		w:advance(0.5)
		for _, c in ipairs(b.W.Eats.Couriers()) do
			if last[c.key] and c.age < last[c.key] then heard = heard + 1 end
			last[c.key] = c.age
		end
		eq(names(sh), first, "after " .. i / 2 .. " s")
	end
	ok(heard >= 9, "each was heard again several times meanwhile: " .. heard)
	eq(H.rect(aim).b, place.b, "nothing moved")
	b:clickOn(aim)
	w:advance(0.5)
	ok(H.visible(sh.order), "Order is there")
	ok(said:find(E.text(sh.head):match("%a+"), 1, true), E.text(sh.head) .. " is the one the mouse was on: " .. said)
	eq(sh.st.water + sh.st.food, 1, "one stack to begin with")
	b:clickOn(sh.order)
	w:advance(1)
	local o = b.W.Eats.MyOrder()
	ok(o and o.state == "waiting" and o.mage == sh.st.mage, "and one more click orders it")
	done(w)
end)

test("v3 eats list: a new Mage goes to the end; one who stops goes, but not from under the mouse", function()
	local w, b, ms, card = world({ mages = 4, on = 3 })
	local sh = open(w, b, card)
	local first = names(sh)
	ms[4].W.Eats.SetDelivering(true)
	w:advance(5)
	eq(names(sh), first .. " Eli", "the new one last")
	-- the mouse is on the third name, and the Mage of the first stops
	local gone, aim = first:match("^%a+"), sh.rows[3]
	local who, place = E.text(aim.label), H.rect(aim)
	local function mage(name) for i, n in ipairs(NAMES) do if n:find(name, 1, true) == 1 then return ms[i] end end end
	b:hoverOn(aim)
	mage(gone).W.Eats.SetDelivering(false)
	w:advance(5)
	eq(b.W.Eats.OpenCourierCount(), 3, "three deliver now")
	eq(E.text(aim.label), who, "the name under the mouse is still that name")
	eq(H.rect(aim).b, place.b, "in its place")
	b:clickOn(sh.rows[1])
	w:advance(0.5)
	eq(sh.st.mode, "list", "the pale name opens nothing")
	ok(E.text(sh.note):find("isn't delivering any more", 1, true), "it says why")
	b:moveMouse(1, 1)
	w:advance(0.5)
	eq(names(sh), first:gsub("^%a+ ", "") .. " Eli", "the mouse is gone: so is that name")
	mage("Eli").W.Eats.SetDelivering(false)
	w:advance(5)
	eq(names(sh), (first:gsub("^%a+ ", "")), "with the mouse elsewhere a name goes at once")
	done(w)
end)

test("v3 eats list: See all, a name, Order: one stack is chosen, also with a Mage who has no water", function()
	local w, b, _, card = world({ mages = 2, noWater = 2 })
	local sh = open(w, b, card)
	b:clickOn(row(sh, "Ana"))
	w:advance(0.5)
	eq(sh.st.water, 1) eq(sh.st.food, 0)
	ok(H.visible(sh.order), "Order is there at once")
	b:clickOn(card.back)
	w:advance(0.5)
	b:clickOn(row(sh, "Cara"))
	w:advance(0.5)
	eq(sh.st.water, 0) eq(sh.st.food, 1, "what this Mage has")
	ok(H.visible(sh.order), "Order is there at once")
	done(w)
end)

test("v3 eats list: names of every length: the button is higher exactly when its words stand on two lines", function()
	local w = T.newWorld()
	local b = T.rider(w, T.BEA, { class = "PRIEST" })
	b.W.db.helperNudgeOff = true
	T.settle(w)
	local zone = ""
	b.W.Mod("Eats.Order").zoneName = function() return zone end
	local mage = { key = "demo", name = "Talvenorith", map = 1453, water = 20, food = 20, fee = 25000, rank = 3, age = 1 }
	b.W.Eats.Couriers = function() return { mage } end
	local card = E.card(b, 324)
	b.W.Eats.RefreshCard()
	card.open(true)
	w:advance(0.5)
	local r, one, two = card.shop.rows[1], 0, 0
	for n = 4, 26 do
		zone = ("Stormwind City of Lakes and"):sub(1, n):gsub("%s$", "x")
		b.W.Eats.RefreshCard()
		local words = E.text(r.label)
		local long = b.W.Theme.FitWidth(r.label, (words:gsub("\n", " \194\183 "))) / b.W.Theme.FIT.margin > r.label:GetWidth()
		if long then two = two + 1 else one = one + 1 end
		eq(H.rect(r).h > 40, long, zone .. ": " .. H.rect(r).h .. " high")
		ok(long or not words:find("\n", 1, true), zone .. ": nothing broken that fits on one line")
	end
	ok(one > 0 and two > 0, "both were seen: " .. one .. ", " .. two)
	done(w)
end)

test("v3 eats list: the chosen Mage stops: the stacks go with the buyer to the next one", function()
	local w, b, ms, card = world({ mages = 2 })
	local sh = open(w, b, card)
	b:clickOn(row(sh, "Ana"))
	w:advance(0.5)
	b:clickOn(sh.waterStep.add)
	b:clickOn(sh.foodStep.add)
	w:advance(0.5)
	eq(sh.st.water, 2) eq(sh.st.food, 1, "two of water and one of food chosen")
	ms[1].W.Eats.SetDelivering(false)
	w:advance(5)
	eq(sh.st.mode, "list")
	ok(E.text(sh.note):find("isn't delivering any more", 1, true), "it says why")
	b:clickOn(row(sh, "Cara"))
	w:advance(0.5)
	eq(sh.st.water, 2, "still two of water") eq(sh.st.food, 1, "and one of food")
	done(w)
end)

test("v3 eats list: a long name and a long zone, in German and Russian: the words stay inside their button, the buttons apart", function()
	for _, l in ipairs({ { "deDE", "Vorgebirge des H\195\188gellands" }, { "ruRU", "\208\159\209\128\208\181\208\180\208\179\208\190\209\128\209\140\209\143 \208\165\208\184\208\187\209\129\208\177\209\128\208\176\208\180\208\176" }, { "enUS", "Hillsbrad Foothills" } }) do
		local w = T.newWorld()
		local b = T.rider(w, T.BEA, { class = "PRIEST", locale = l[1], languageOn = true })
		b.W.db.helperNudgeOff = true
		T.settle(w)
		b.W.Mod("Eats.Order").zoneName = function() return l[2] end
		local heard = {}
		for i, n in ipairs({ "Mommagwomwen", "Wommelgrumwa", "Hammerdwomma" }) do
			heard[i] = { key = n:lower() .. "-demo", name = n, map = 1424, water = i < 3 and 20 or 0, food = 20, fee = 125075, rank = i, age = i }
		end
		b.W.Eats.Couriers = function() return heard end
		local card = E.card(b, 324)
		b.W.Eats.RefreshCard()
		w:advance(0.5)
		local sh, under = open(w, b, card, card.orderWater), nil
		for i = 1, 3 do
			local r, words = H.rect(sh.rows[i]), H.rect(sh.rows[i].label)
			ok(H.visible(sh.rows[i]), l[1] .. ": name " .. i)
			ok(words.b >= r.b + 3 and words.b + words.h <= r.b + r.h - 3, ("%s: name %d: words %.1f high in %.1f"):format(l[1], i, words.h, r.h))
			ok(not under or r.b + r.h <= under - 4, l[1] .. ": name " .. i .. " under the one before")
			local label, Fit = sh.rows[i].label, b.W.Theme.FitWidth
			local one, two = E.text(label):match("^(.-)\n(.+)$")
			ok(one or Fit(label, E.text(label)) > label:GetWidth(), l[1] .. ": more than one line can hold")
			ok(r.h >= 44, ("%s: name %d: the button is as high as two lines need: %.1f"):format(l[1], i, r.h))
			ok(not one or Fit(label, one) <= label:GetWidth() and Fit(label, two) <= label:GetWidth(), l[1] .. ": name " .. i .. ": broken by hand where both parts fit")
			ok(one or l[1] ~= "enUS" or i == 3, "enUS: name " .. i .. ": no line begins with the dot: " .. E.text(label))
			under = r.b
		end
		done(w)
	end
end)

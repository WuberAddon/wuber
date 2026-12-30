-- Version 3, the last look over the rider's pages: a crossing beside a first name of two lines, a verdict of two even lines, the goods of an
-- order each on one line, the bold words of a page's main button, a card with as much room under its words as over them, and the
-- title of Explore on one height with its Back button. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local inRealWords = dofile(T.dir .. "/v3_riderparts/realwords.lua")
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local function real(name, fn) test(name, function() inRealWords(T, fn) end) end

local function rect(f) local b = H.rect(f) return { l = b.l, r = b.l + b.w, b = b.b, t = b.b + b.h, h = b.h, y = b.b + b.h / 2 } end
local function booking()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return w, r, r.W.Mod("UI.Rider.Booking")
end

real("v3 polish: a crossing that does not fit beside the route stands under the second name when the first takes two lines", function()
	local w, r, B = booking()
	local h = B.RouteHeader(r.env.UIParent, 324)
	h:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	h:Set("Orgrimmar", "Undercity", "zeppelin")
	w:advance(0.1)
	eq(h.viaBelow, false, "control: a short trip has it beside the names")
	local seen = 0
	for wide = 150, 324, 6 do
		h:SetMaxWidth(wide)
		h:Set("Thunder Bluff", "Undercity", "zeppelin")
		w:advance(0.1)
		local all, from, to, via = rect(h), rect(h.from), rect(h.to), rect(h.via)
		if h.viaBelow and from.h > to.h and to.l > from.r then
			seen = seen + 1
			ok(math.abs(via.l - to.l) < 0.6 and via.t <= to.b, wide .. ": under the second name")
			ok(all.h <= math.max(from.h, to.h + via.h + 2) + 10.5, wide .. ": and no line of its own under both: " .. all.h)
		end
		for _, x in ipairs({ from, to, via }) do ok(x.l >= all.l - 0.5 and x.r <= all.r + 0.5 and x.t <= all.t + 0.5 and x.b >= all.b - 0.5, wide .. ": inside") end
	end
	ok(seen > 0, "control: such widths are there")
	T.clean(w)
end)

real("v3 polish: a verdict of two lines never ends in one word alone, and takes no line more for it", function()
	local w, r, B = booking()
	local dial = B.Dial(r.env.UIParent, 324, 88)
	dial:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	local two = 0
	for _, info in ipairs({ { flySecs = 600, flightCost = 5000, fare = 2000, timeSaved = -420, wait = 1020, ready = 30, waitKnown = true },
		{ flySecs = 540, flyAbout = true, flightCost = 12000, fare = 150000, timeSaved = 480, wait = 60, ready = 30, waitKnown = true } }) do
		dial:Set(info)
		for wide = 180, 340, 8 do
			r.W.Theme.FitPart(dial, wide)
			local fs = dial.verdict
			local lines, need = fs:GetNumLines(), r.W.Theme.FitWidth(fs, fs.wuberText)
			ok(lines <= math.max(1, math.ceil(need / (wide - 16) * 1.35)), wide .. ": no line more: " .. lines)
			if lines == 2 then
				two = two + 1
				-- (its room is little wider than half of the words, so the second line has the other half)
				ok(fs:GetWidth() <= need / 2 * 1.2 + 1 or fs:GetWidth() >= wide - 17, wide .. ": " .. fs:GetWidth() .. " of " .. need)
			end
		end
	end
	ok(two > 0, "control: verdicts of two lines were there")
	T.clean(w)
end)

real("v3 polish: the picture of the trade gives the goods the room their names need, and a very high fee keeps its own", function()
	for _, fee in ipairs({ 1500, 99999999 }) do
		local S = X.scene({ fee = fee, buyer = { class = "WARRIOR", money = 100000000 } })
		X.accepted(S)
		local deal = S.b.W.Mod("UI.Eats.Card").page.frame.shop.strip.deal
		local box, price, goods = rect(deal.box), rect(deal.price), deal.goods[1].text
		ok(price.l >= box.l and price.r <= box.r and not deal.price:IsTruncated() and deal.price:GetNumLines() == 1, "the amount on one line in its box")
		ok(box.r < rect(deal.goods[1].pic).l, "the goods beside it")
		if fee == 1500 then eq(goods:GetNumLines(), 1, "one line: " .. goods:GetText()) end
		X.done(S)
	end
end)

test("v3 polish: the main button of every page of Wuber Eats is bold, as T.MainButton is, and the one under it is not", function()
	local S = X.scene()
	X.sheet(S)
	local page = S.b.W.Mod("UI.Eats.Card").page.frame
	local order = X.button(S.b, "Order \194\183")
	eq(order.label.wuberWeight, "bold", "Order")
	eq(page.shop.cancel.label.wuberWeight, "medium", "Cancel")
	X.press(S, S.b, "Order \194\183")
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	X.near(S)
	eq((X.button(S.b, "I got it")).label.wuberWeight, "bold", "I got it")
	X.press(S, S.b, "I got it")
	S.w:advance(1)
	eq((X.button(S.b, "Order again")).label.wuberWeight, "bold", "Order again")
	X.done(S)
end)

real("v3 polish: the card of a ride that was not paid has as much room under its words as over them", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.ride = { id = "r9", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "done", at = r.env.GetTime(),
		payee = "Mia Runner", service = "Mia's Rides", unpaid = true, arrivedAt = 1 }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("done")
	w:advance(3)
	local s = r.W.UI.state.screens.done
	ok(H.visible(s.unpaidText), "control: the card is there")
	local card, words = rect(s.unpaidCard), rect(s.unpaidText)
	ok(math.abs((card.t - words.t) - (words.b - card.b)) <= 1, ("over %.1f, under %.1f"):format(card.t - words.t, words.b - card.b))
	T.clean(w)
end)

test("v3 polish: the title of Explore stands on one height with its Back button", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(1)
	r.W.UI.Show("flightmap")
	w:advance(1)
	local s = r.W.UI.state.screens.flightmap
	ok(H.visible(s.frame.title), "control: the page is open")
	ok(math.abs(rect(s.frame.title).y - rect(s.back).y) <= 0.6, rect(s.frame.title).y .. " beside " .. rect(s.back).y)
	T.clean(w)
end)

test("v3 polish: a time that ends in a shortened word does not give its sentence two full stops", function()
	local w = T.newWorld()
	w:setLocale("deDE")
	local r = w:addClient("Wuber Rocks", { spot = "Orgrimmar", class = "MAGE", locale = "deDE", languageOn = true })
	T.settle(w)
	local mine, theirs = r.W.Mod("UI.Rider.Booking").OwnLines({ fare = 20000, wait = 30, own = { state = "walk", from = "Thunder Bluff", flight = 420, ride = 660, total = 1080 } })
	ok(theirs:find("Sek%.$"), "control: the shortened word is at the end: " .. theirs)
	for _, line in ipairs({ mine, theirs }) do ok(not line:find("..", 1, true) and line:find("%.$"), line) end
	T.clean(w)
end)

real("v3 polish: words in the middle under the trade and over the button take even lines, and no line more", function()
	local w, r = booking()
	local l = r.W.Mod("UI.Rider.Pay").wordsOf(r.env.UIParent, "body", "fare", "CENTER", "bold")
	l:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	l:Say("Wuber: a guild ride of 50s \194\183 nothing to pay")
	local need = r.W.Theme.FitWidth(l.text, l.text.wuberText)
	local wide = need - 40 -- (the last word alone would not fit)
	l:Fit(wide)
	eq(l.text:GetNumLines(), 2)
	ok(l.text:GetWidth() < wide * 0.7, "about half of the words on each: " .. l.text:GetWidth() .. " of " .. need)
	eq(l:GetWidth(), wide, "and its own place is as wide as before")
	l:Fit(need + 4)
	eq(l.text:GetNumLines(), 1, "one line where there is room")
	T.clean(w)
end)

-- Version 3, the part "eats": where things stand on its pages. A map as wide as the page's column, a list of Mages in which every row is as
-- tall as the others however dear one of them is, the fee on the line of the name, no name broken in its middle, and on Ride home the picture
-- of the Eats row under the picture of the row above it. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local E = X.E

local function near(a, b, why) ok(math.abs(a - b) < 0.6, ("%s: %.1f and %.1f"):format(why, a, b)) end
local function page(c) return c.W.Mod("UI.Eats.Card").page.frame end

test("v3 eats places: the map is as wide as the page's column, and hangs over neither side of it", function()
	local S = X.scene()
	X.accepted(S)
	local sh = page(S.b).shop
	local map, deal = H.rect(sh.track.wuberEatsTracker.panel), H.rect(sh.strip.deal)
	ok(map and deal and H.visible(sh.track.wuberEatsTracker.panel), "control: the map and the picture of the trade")
	near(map.l, deal.l, "the left sides")
	near(map.l + map.w, deal.l + deal.w, "the right sides")
	X.done(S)
end)

test("v3 eats places: the Mages: beside Order while there is room, over Order in every row when one fee is too long; no row is taller", function()
	local tall
	local plain = H.textMetrics
	H.textMetrics = dofile("tools/preview/textlayout.lua") -- (words as wide and as tall as in the game)
	for _, fee in ipairs({ 7000, 99999999 }) do
		local dear = fee > 1000000
		X.MAGE2 = dear and "Mommagwomwen" or T.CAL
		local S = X.scene({ two = { fee = fee }, buyer = { class = "WARRIOR", money = 500000000 } })
		if S.b.W.Eats.MyOrder() == nil and page(S.b).shop.st.mode ~= "list" then S.b.W.Eats.OpenOrder(nil) S.w:advance(1) end
		local rows, right = {}, nil
		for _, r in ipairs(page(S.b).shop.rows) do if H.visible(r) then rows[#rows + 1] = r end end
		eq(#rows, 2, "control: two Mages")
		for i, r in ipairs(rows) do
			local own, price, order = H.rect(r), H.rect(r.controls[1].frame), H.rect(r.controls[2].frame)
			tall = tall or own.h
			near(own.h, tall, fee .. ", row " .. i .. ": as tall as every other")
			right = right or order.l + order.w
			near(order.l + order.w, right, "the Orders end in one column")
			for name, it in pairs({ fee = price, order = order }) do
				ok(it.b >= own.b - 0.1 and it.b + it.h <= own.b + own.h + 0.1 and it.l + it.w <= own.l + own.w, ("%s inside its row: %.1f + %.1f in %.1f, the words %.1f"):format(name, it.b - own.b, it.h, own.h, H.rect(r.title).b + H.rect(r.title).h - H.rect(r.sub).b))
			end
			if dear then
				ok(price.b >= order.b + order.h - 0.1, "the fee over Order")
				local name = H.rect(r.title)
				ok(math.abs(price.b + price.h - name.b - name.h) <= 2, "and on the line of the name")
				near(price.l + price.w, right, "and ends where Order ends")
			else
				ok(price.l + price.w <= order.l, "the fee beside Order")
			end
			local words = H.rect(r.title)
			ok(words.l + words.w <= math.min(price.l, order.l) + 0.5, "the name under neither")
		end
		X.done(S)
	end
	H.textMetrics = plain
end)

test("v3 eats places: the order: the fee stands on the line of the Mage's name, the title under both", function()
	local S = X.scene()
	X.sheet(S)
	local sh = page(S.b).shop
	local name, fee, sub = H.rect(sh.head), H.rect(sh.price), H.rect(sh.headSub)
	near(name.b + name.h / 2, fee.b + fee.h / 2, "their middles")
	ok(sub.b + sub.h <= name.b + 0.5 and name.b - (sub.b + sub.h) < 6, "the title close under the name")
	near(fee.l + fee.w, H.rect(sh.kinds).l + H.rect(sh.kinds).w, "the fee ends where the page's column ends")
	-- each item: the picture, the name and the stepper on one line, and the small line under them as wide as all but the picture
	for _, kind in ipairs({ "water", "food" }) do
		local pic, rank, step, line = H.rect(sh[kind .. "Pic"]), H.rect(sh[kind .. "Rank"]), H.rect(sh[kind .. "Step"]), H.rect(sh[kind .. "Sub"])
		near(pic.b + pic.h / 2, step.b + step.h / 2, kind .. ": the picture and the stepper")
		ok(math.abs(rank.b + rank.h / 2 - step.b - step.h / 2) <= 1, kind .. ": the name and the stepper")
		near(line.l, rank.l, kind .. ": the small line begins where the name begins")
		near(line.l + line.w, step.l + step.w, kind .. ": and has the room under the stepper too")
		ok(line.b + line.h <= step.b + 0.5, kind .. ": under it")
	end
	X.done(S)
end)

test("v3 eats places: the order: a long name and a dear fee: the title stays close under the name, the fee has one line of its own at their left edge", function()
	local plain = H.textMetrics
	H.textMetrics = dofile("tools/preview/textlayout.lua") -- (words as wide and as tall as in the game)
	for _, fee in ipairs({ 125075, 99999999 }) do
		X.MAGE = "Mommagwomwen"
		local S = X.scene({ fee = fee, buyer = { class = "WARRIOR", money = 500000000 } })
		X.sheet(S)
		local sh = page(S.b).shop
		local name, price, sub = H.rect(sh.head), H.rect(sh.price), H.rect(sh.headSub)
		ok(sub.b + sub.h <= name.b + 0.5 and name.b - (sub.b + sub.h) < 4, fee .. ": the title close under the name")
		ok(price.b + price.h <= sub.b + 0.5, fee .. ": the fee under both")
		near(price.l, name.l, fee .. ": at their left edge")
		near(price.h, name.h, fee .. ": on one line")
		X.done(S)
	end
	X.MAGE, H.textMetrics = T.ANA, plain
end)

test("v3 eats places: an item says what it is for on a line of its own; the bags, and the line on Ride home, name one item on each line", function()
	local S = X.scene()
	X.sheet(S)
	local d = page(S.b).shop.data
	local seen = 0
	for _, k in ipairs({ "water", "food" }) do
		local caption = d[k] and d[k].caption
		if caption then
			seen = seen + 1
			ok(not caption:gsub("\n.*", ""):find(S.b.W.L["Best for your level"], 1, true), "not on the first line: " .. caption)
			ok(caption:find("^[^\n]+\n[^\n]+$"), "a line of its own: " .. caption)
		end
	end
	eq(seen, 2, "control: water and food")
	local bags = page(S.m).column and page(S.m).conHolder.wuberEatsConsole.stockLine.wuberText or ""
	eq(select(2, bags:gsub("\n", "")), 1, "the two in the bags: " .. bags)
	S.b.W.Eats.PlaceOrder(S.b.W.Key(X.MAGE), { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } })
	S.w:advance(1)
	local live = S.b.W.Mod("UI.Eats.Handover").Live(false)
	ok(live, "control: the order is on")
	eq(select(2, live.sub:gsub("\n", "")), 1, "the two ordered: " .. live.sub)
	X.done(S)
end)

test("v3 eats places: Ride home: the row of Wuber Eats has its picture and its words where a row's are, not deeper in", function()
	local S = X.scene()
	X.accepted(S)
	X.open(S, S.b, true)
	local card = E.home(S.b)
	ok(card and H.visible(card) and H.visible(card.live), "control: the row is there")
	local own, face, row = H.rect(card), H.rect(card.live.lead), H.rect(card.live)
	near(face.l - own.l, S.b.W.Theme.ROW.pad, "the picture: a row's own room")
	near(own.h, row.h, "the card is as tall as its row")
	X.done(S)
end)

test("v3 eats places: the mark beside the minimap: a number of two figures stays inside its gold disc", function()
	local S = X.scene()
	local offer = S.b.W.Mod("UI.Eats.Offer")
	offer.RefreshMark(1)
	local f = offer.Mark()
	local one = f.countBg:GetWidth()
	offer.RefreshMark(24)
	ok(f.countBg:GetWidth() >= S.b.W.Theme.FitWidth(f.count, "24") + 4, "the disc is wider than its number")
	offer.RefreshMark(1)
	eq(f.countBg:GetWidth(), one, "and small again for one")
	X.done(S)
end)

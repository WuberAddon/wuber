-- Version 3, slots-eats: how the pages of an order look, and the way to an order from the Mage's toast. The courier stands only where there is
-- room, over no words and no button, and still when the player wants no motion; every item has the game's own picture; the picture of the trade
-- says which side is the player's and what to type; every word reads in every look and theme. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_eats/setup.lua")(T)
local R = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local Drawn = assert(loadfile(T.dir .. "/lib/drawn_contrast.lua"))(T)

local function page(c) return c.W.Mod("UI.Eats.Card").page.frame end
-- the words and the buttons on the page, each with its place
local function parts(c)
	local out = {}
	local function walk(f)
		if not H.visible(f) then return end
		if f:GetObjectType() == "Button" and H.rect(f) then out[#out + 1] = { "a button", H.rect(f) } end
		for _, r in ipairs({ f:GetRegions() }) do
			if type(r.GetText) == "function" and H.visible(r) and X.E.text(r) ~= "" and H.rect(r) then out[#out + 1] = { X.E.text(r), H.rect(r) } end
		end
		for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
	end
	walk(page(c))
	return out
end
-- the courier on the page now ("wait", "way", "here"), nil when he is not there; when he is he lies on nothing
local function courier(c)
	local p = page(c)
	local f = H.visible(p.stage) and p.stage or H.visible(p.shop.face) and p.shop.face or nil
	if not f then return nil end
	local a, all = H.rect(f), parts(c)
	ok(#all > 3, "control: words and buttons " .. #all)
	for _, it in ipairs(all) do
		local b = it[2]
		ok(a.l >= b.l + b.w - 0.5 or b.l >= a.l + a.w - 0.5 or a.b >= b.b + b.h - 0.5 or b.b >= a.b + a.h - 0.5, "he lies over " .. it[1])
	end
	return f.kind, f
end
local function art(f) return tostring(H.state[f.pic].texture):match("([%w_]+)$") end

test("v3 slots eats looks: the courier waits on the order page, is on the way after the yes, and is happy when it is done; he lies over nothing", function()
	local S = X.scene()
	X.sheet(S)
	local kind, f = courier(S.b)
	eq(kind, "wait", "on the order page")
	eq(art(f), "eats_gnome")
	eq(f.steps:IsPlaying(), false, "he stands and waits")
	X.press(S, S.b, "Order \194\183")
	S.w:advance(1)
	eq((courier(S.b)), "wait", "while the Mage has not answered")
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	kind, f = courier(S.b)
	eq(kind, "way", "after the yes")
	ok(f.steps:IsPlaying(), "he walks")
	X.near(S)
	X.press(S, S.b, "I got it")
	S.w:advance(1)
	kind, f = courier(S.b)
	eq(kind, "here", "delivered")
	eq(art(f), "eats_pic_here", "he and the Mage")
	S.w:advance(3)
	eq(f.steps:IsPlaying(), false, "his joy ends")
	X.done(S)
end)

test("v3 slots eats looks: with too little room the courier goes and the buttons stay", function()
	local S = X.scene({ two = { fee = 7000 } })
	X.sheet(S)
	local p = page(S.b)
	eq((courier(S.b)), "wait", "control: he is there")
	local order = H.rect((X.button(S.b, "Order \194\183")))
	-- the room under the words, made small step by step as a small window does
	local h = p.room:GetHeight()
	local before = p.stage:GetHeight()
	p.room:SetHeight(100)
	S.w:advance(0.05)
	ok(h > 100 and H.visible(p.stage) and p.stage:GetHeight() < before, "less room: a smaller picture")
	p.room:SetHeight(80)
	S.w:advance(0.05)
	ok(not H.visible(p.stage), "too little: none")
	local now = H.rect((X.button(S.b, "Order \194\183")))
	for _, k in ipairs({ "l", "b", "w", "h" }) do ok(math.abs(order[k] - now[k]) < 0.6, "the button has not moved: " .. k) end
	X.done(S)
end)

test("v3 slots eats looks: Reduce motion: the courier on his way stands still", function()
	local S = X.scene()
	S.b.W.db.reduceMotion = true
	eq(S.b.W.Theme.ReduceMotion(), true, "control: the setting")
	X.accepted(S)
	local kind, f = courier(S.b)
	eq(kind, "way")
	S.w:advance(2)
	eq(f.steps:IsPlaying(), false, "still")
	X.done(S)
end)

test("v3 slots eats looks: each item has the game's own picture beside its name, the level stands on the small line, the price is the big gold one", function()
	local S = X.scene()
	X.sheet(S)
	local sh = page(S.b).shop
	eq(sh.waterPic.tex:GetTexture(), 132794, "the water's picture")
	ok(H.visible(sh.waterPic) and H.rect(sh.waterPic).l < H.rect(sh.waterRank).l, "left of the name")
	ok(not X.E.text(sh.waterRank):find("level", 1, true), "the name alone: " .. X.E.text(sh.waterRank))
	eq(X.E.text(sh.waterSub):sub(1, 6), "level ", "and the level first on the line under it: " .. X.E.text(sh.waterSub))
	eq(X.E.text(sh.price), "50s", "the price")
	ok(select(2, sh.price:GetFont()) >= select(2, sh.head:GetFont()), "as big as the Mage's name")
	-- a game that says nothing, or a secret: no picture, and the name all the same
	for _, answer in ipairs({ "none", "secret", "error" }) do
		local s2 = X.scene()
		s2.b.env.C_Item.GetItemIconByID = answer == "secret" and function() return H.SECRET end or answer == "error" and function() error("no") end or nil
		X.sheet(s2)
		sh = page(s2.b).shop
		ok(not H.visible(sh.waterPic) and H.visible(sh.waterRank), answer .. ": the row without a picture")
		X.done(s2)
	end
	X.done(S)
end)

test("v3 slots eats looks: the picture of the trade: the player's side at the left with the amount to type in its box, the Mage's with the goods", function()
	local S = X.scene({ fee = 99999999, buyer = { class = "WARRIOR", money = 100000000 } })
	X.accepted(S)
	local deal = page(S.b).shop.strip.deal
	ok(H.visible(deal), "it is there")
	eq(X.E.text(deal.me), "You")
	ok(X.E.text(deal.mage):find("Ana", 1, true), "the Mage's name: " .. X.E.text(deal.mage))
	eq(X.E.text(deal.price), S.b.W.Money(S.b.W.Eats.MyOrder().fee), "what to type")
	ok(X.says(S.b, "Type " .. X.E.text(deal.price)), "the same as the line above says")
	ok(H.rect(deal.box).l + H.rect(deal.box).w <= H.rect(deal.mage).l, "the box is on the player's side")
	ok(X.E.text(deal.goods[1].text):find("Conjured", 1, true) and H.visible(deal.goods[1].pic), "the goods on the other")
	ok(not H.visible(deal.goods[2].text), "no empty line")
	X.press(S, S.b, "Cancel")
	S.w:advance(1)
	ok(not H.visible(deal), "gone with the order")
	X.done(S)
end)

test("v3 slots eats looks: every word on the order page and on the hand-over reads in every look and theme, over night and over snow", function()
	local S, bad = X.scene(), {}
	X.sheet(S)
	ok(Drawn.everywhere(S.b, page(S.b), "order", bad) > 100, "measured")
	X.press(S, S.b, "Order \194\183")
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	ok(Drawn.everywhere(S.b, page(S.b), "hand-over", bad) > 100, "measured")
	eq(#bad, 0, #bad .. " times: " .. table.concat(bad, "; ", 1, math.min(#bad, 12)))
	X.done(S)
end)

-- the Mage's window is shut, an order comes, and she presses its toast
local function toastOf(S)
	S.m.W.UI.Toggle(false)
	S.w:advance(1)
	X.order(S)
	local toast = S.m.W.UI.ToastFrames()[1]
	ok(toast and H.visible(toast), "the Mage gets the toast")
	return toast
end
test("v3 slots eats looks: the Mage's toast opens the page of Wuber Eats, and Accept is one press away", function()
	local S = X.scene()
	S.m:clickOn(toastOf(S))
	S.w:advance(1)
	ok(S.m.W.Mod("UI.Eats.Card").page:IsOpen(), "the page is open")
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted", "one press")
	X.done(S)
end)

test("v3 slots eats looks: the toast in the middle of the Mage's own ride: the page, Accept, and back to the ride", function()
	local S = X.scene()
	R.put(S.w, S.m, "ingroup")
	S.w:advance(1)
	S.m:clickOn(toastOf(S))
	S.w:advance(1)
	X.press(S, S.m, "Accept")
	S.w:advance(1)
	eq(X.state(S.b), "accepted")
	ok(S.m.W.ride, "the ride goes on")
	X.ride(S, S.m)
	ok(S.m.W.ride and not H.visible(S.m.W.Mod("UI.Eats.Card").page.frame), "and the Ride tab leads back to it")
	T.clean(S.w)
end)

test("v3 slots eats looks: the toast of an order that ended meanwhile opens the page, with nothing to accept", function()
	local S = X.scene()
	local toast = toastOf(S)
	X.press(S, S.b, "Cancel")
	S.w:advance(0.5)
	eq(X.state(S.b), "cancelled", "control: called off")
	if H.visible(toast) then
		S.m:clickOn(toast)
		S.w:advance(1)
		ok(S.m.W.Mod("UI.Eats.Card").page:IsOpen(), "the page")
		ok(not X.button(S.m, "Accept"), "nothing to accept")
	end
	X.done(S)
end)

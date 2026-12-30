-- Version 3, the last polish of Wuber Eats: the list of the Mages on its page, an order that has ended leads on, and an order that did not
-- go out is told in a player's words. A buyer's own clicks. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local Made = assert(loadfile(T.dir .. "/v3_slots_eats/states.lua"))()

local function world(n, opts)
	opts = opts or {}
	local w = T.newWorld({ tradeOrder = "real" })
	local b = T.rider(w, T.BEA, { class = "PRIEST", screenW = 1365, screenH = 768, locale = opts.locale, languageOn = opts.locale ~= nil or nil })
	b.W.db.helperNudgeOff, b.W.db.coach, b.W.db.sizeAsked = true, true, true
	b.W.Char().wizard = true
	T.settle(w)
	local mages = {}
	for i = 1, n do
		mages[i] = { key = "mage" .. i .. "-demo", name = ({ "Miarosalind", "Talvenorith", "Bramwell", "Cara", "Dov", "Eli", "Fenn", "Gorm", "Hal" })[i], map = 1454, sameZone = i < 3,
			water = i ~= 3 and 20 or 0, food = i ~= 2 and 20 or 0, fee = 500 * i, rank = i, age = i }
	end
	b.W.Eats.Couriers = function() return mages end
	b.W.UI.Toggle(true)
	w:advance(3)
	return w, b, mages
end
local function open(w, b, kinds)
	b.W.Eats.OpenOrder(kinds)
	w:advance(1)
	return b.W.Mod("UI.Eats.Card").page.frame
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 last ride eats: each Mage has a row with name, place, what they bring and the fee, and the row and Order both open them", function()
	local w, b = world(3)
	local card = open(w, b)
	local sh = card.shop
	eq(E.row(sh.rows[1]), "Miarosalind \194\183 In your zone \194\183 Water \194\183 Food \194\183 5s")
	ok(E.row(sh.rows[2]):find("In your zone \194\183 Water \194\183 10s", 1, true), E.row(sh.rows[2]))
	ok(E.row(sh.rows[3]):find("Food \194\183 15s", 1, true) and not E.row(sh.rows[3]):find("Water", 1, true), E.row(sh.rows[3]))
	local right
	for i = 1, 3 do
		local fee = H.rect(sh.rows[i].controls[1].frame)
		right = right or fee.l + fee.w
		ok(math.abs(fee.l + fee.w - right) < 1, "the fees end in one column")
	end
	eq(sh.empty.wuberText, "3 Mages delivering")
	for _, part in ipairs({ sh.rows[2], sh.rows[2].controls[2].frame }) do
		b:clickOn(part)
		w:advance(0.5)
		eq(sh.st.mode, "sheet") eq(sh.st.mage, "mage2-demo")
		eq(b.W.Eats.MyOrder(), nil, "nothing is ordered yet")
		sh.goBack()
		b.W.Eats.RefreshCard()
		w:advance(0.5)
		eq(sh.st.mode, "list")
	end
	done(w)
end)

test("v3 last ride eats: the courier fills what the names leave, gives way to many, and nothing moves while the list is open", function()
	local sizes = {}
	for _, n in ipairs({ 0, 1, 3, 9 }) do
		local w, b, mages = world(math.max(n, 1))
		if n == 0 then
			open(w, b)
			mages[1] = nil
			b.W.Eats.RefreshCard()
			w:advance(0.5)
		end
		local card = n == 0 and b.W.Mod("UI.Eats.Card").page.frame or open(w, b)
		local sh = card.shop
		local hero = sh.hero
		ok(H.visible(hero.pic.pic), n .. ": the courier is there")
		sizes[n] = hero.size
		ok(not card.stage:IsShown(), n .. ": once, not twice")
		if n == 3 then
			local at = H.rect(sh.rows[1]).b
			mages[4] = { key = "new-demo", name = "Newcomer", map = 1454, sameZone = true, water = 20, food = 20, fee = 100, rank = 1, age = 0 }
			b.W.Eats.RefreshCard()
			w:advance(0.5)
			eq(H.rect(sh.rows[1]).b, at, "a new Mage moves no name")
			ok(E.row(sh.rows[4]):find("Newcomer", 1, true), "and stands last")
		end
		done(w)
	end
	eq(sizes[0], 152, "nobody there: as large as he gets")
	eq(sizes[1], 152)
	ok(sizes[3] >= 88 and sizes[3] <= 152, "three: " .. sizes[3])
	eq(sizes[9], 64, "many: small, beside the words")
end)

test("v3 last ride eats: nobody yet while an answer may still come is no \"no Mages\"", function()
	local w, b, mages = world(1)
	open(w, b)
	mages[1] = nil
	local Mod, asking = b.W.Mod("UI.Eats.Shop"), true
	b.W.Eats.StillAsking = function() return asking end
	eq(Mod.Data({ mode = "list" }).head, "Searching...")
	asking = false
	eq(Mod.Data({ mode = "list" }).head, "No Mages are delivering right now")
	done(w)
end)

test("v3 last ride eats: an order that has ended has a way on: the next Mage's page with the same goods, or back when there is nobody else", function()
	for _, why in ipairs({ "declined", "busy", "stock", "noanswer", "cancelled", "mcancel", "handover", "timeout", "offline" }) do
		for _, n in ipairs({ 2, 0 }) do
			local w, b, mages = world(2)
			local card = open(w, b)
			local o = Made.mine(why)
			o.state = why
			b.W.Eats.MyOrder = function() return o end
			o.mage = mages[1].key
			if n == 0 then mages[1], mages[2] = nil, nil end
			b.W.Eats.RefreshCard()
			w:advance(0.5)
			local sh = card.shop
			ok(H.visible(sh.others), why .. ": a button")
			eq(E.text(sh.others.label), n > 0 and "Try the next Mage" or "Back", why)
			eq(sh.others.style, "primary", "the one of the page")
			b:clickOn(sh.others)
			w:advance(0.5)
			if n > 0 then
				eq(sh.st.mode, "sheet") eq(sh.st.mage, "mage2-demo", why .. ": the other Mage")
				ok(H.visible(sh.order), why .. ": Order is there")
				b:clickOn(card.back)
				w:advance(0.5)
				ok(H.visible(sh.rows[1]) and H.visible(sh.rows[2]), why .. ": and behind it the Mages there are")
			else
				eq(sh.st.mode, "list", why .. ": the order has gone from the page")
				ok(not H.visible(sh.others), why .. ": and its button with it")
			end
			done(w)
		end
	end
end)

test("v3 last ride eats: an order on its way has no such button", function()
	local w, b = world(1)
	local card = open(w, b)
	for _, state in ipairs({ "waiting", "accepted" }) do
		local o = Made.mine(state)
		o.state = state
		b.W.Eats.MyOrder = function() return o end
		b.W.Eats.RefreshCard()
		ok(not card.shop.others:IsShown() and card.shop.cancel:IsShown(), state)
		eq((b.W.UI.Act(b.W.Mod("UI.Eats.Shop"), "others", { card = card.shop.nth, id = o.id })), false, "and its act does nothing")
	end
	done(w)
end)

test("v3 last ride eats: an order that did not go out is said in plain words, and Order steps back but stays for another try", function()
	local w, b = world(1)
	local card = open(w, b, { water = true })
	local sh = card.shop
	eq(sh.order.style, "primary")
	local tries = 0
	b.W.Eats.PlaceOrder = function() tries = tries + 1 return nil, "send" end
	b:clickOn(sh.order)
	w:advance(1.5)
	eq(tries, 1)
	eq(E.text(sh.note), "Your orders aren't getting through. Try again soon.")
	eq(sh.order.style, "dark", "not what the page asks for now")
	b:clickOn(sh.order)
	w:advance(1.5)
	eq(tries, 2, "another try is the player's to make")
	b:clickOn(sh.waterStep.add)
	w:advance(0.5)
	eq(sh.order.style, "primary", "another choice: as before")
	done(w)
end)

-- UI.Overpay before the trade (version 3): the big red card beside the game's trade window while the rider's typed gold is 10 times what is
-- due and 5g over it. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local MIA = "Mia Runner"

local function setup(over, opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts)
	w:advance(15)
	r.W.db.tipPct = 0
	local x = { id = "r6", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 8500, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	for k, v in pairs(over or {}) do x[k] = v end
	r.W.ride = x
	return w, r, x
end
local function openTrade(w, r, name, box)
	if not w:player(name) then w:addBot(name, { spot = "Orgrimmar" }) end
	local tf = r.env.TradeFrame
	tf:ClearAllPoints()
	tf:SetSize(336, 424)
	tf:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", box and box[1] or 16, box and box[2] or -116)
	H.state[tf].shown = true
	ok(w:openTrade(w:player(name), r.player), name .. " opens the trade")
	w:advance(1.5)
end
local function shutTrade(w, r, name)
	w:tradeCancel(w:player(name))
	H.state[r.env.TradeFrame].shown = false
	w:advance(1)
end
local function card(r)
	local f = r.W.UI.OverpayCard()
	return f and H.visible(f) and f or nil
end
local function typed(w, r, g, s, c)
	w:typeTradeMoney(r, g, s, c)
	w:advance(0.6)
end
local function wrongs(r)
	local n = 0
	for _, id in ipairs(r.sounds) do if id == r.W.SOUND.wrong then n = n + 1 end end
	return n
end
local function clear(a, b)
	return a:GetRight() <= b:GetLeft() + 0.5 or b:GetRight() <= a:GetLeft() + 0.5 or a:GetTop() <= b:GetBottom() + 0.5 or b:GetTop() <= a:GetBottom() + 0.5
end
local function done(w)
	eq(#w.violations, 0, tostring(w.violations[1]))
	T.clean(w)
end

test("overpay before: 85g for 85s - the card says what was typed and what is due, follows the gold and goes with it", function()
	local w, r = setup()
	openTrade(w, r, MIA)
	eq(card(r), nil, "nothing typed")
	typed(w, r, 0, 85)
	eq(card(r), nil, "the fare")
	typed(w, r, 85)
	local f = ok(card(r), "85g: the card") or card(r)
	eq(f.typed.text.wuberText, r.W.Money(850000), "what was typed")
	eq(f.due.text.wuberText, r.W.Money(8500), "what is due")
	eq(r.env.GetPlayerTradeMoney(), 850000, "the gold stays as it was typed")
	ok(clear(f, r.env.TradeFrame), "it is not over the trade window")
	typed(w, r, 80)
	eq(card(r).typed.text.wuberText, r.W.Money(800000), "live")
	typed(w, r, 0, 85)
	eq(card(r), nil, "mended: gone")
	typed(w, r, 85)
	ok(card(r), "again")
	shutTrade(w, r, MIA)
	eq(card(r), nil, "the trade has closed: gone")
	done(w)
end)

test("overpay before: both limits - 10 times what is due, and 5g over it; the red line comes from 3 times as before", function()
	local w, r = setup()
	openTrade(w, r, MIA)
	local UI = r.W.UI
	eq(UI.OverpaidBy(8500, 84999), nil, "under 10 times")
	eq(UI.OverpaidBy(8500, 85000), 76500, "10 times")
	eq(UI.OverpaidBy(1000, 50999), nil, "50 times, but not 5g over")
	eq(UI.OverpaidBy(1000, 51000), 50000, "5g over")
	eq(UI.OverpaidBy(0, 900000), nil, "nothing due")
	typed(w, r, 5)
	eq(card(r), nil, "5g for 85s: only the line")
	ok(#r:findText("Check the gold: you typed 5g, but 85s is due.", nil, true) > 0, "the line is there")
	typed(w, r, 8, 50)
	ok(card(r), "8g 50s: the card")
	ok(#r:findText("Check the gold: you typed 8g 50s, but 85s is due.", nil, true) > 0, "and still the line")
	done(w)
end)

test("overpay before: the tip the rider chose counts as due, also when it changes under the open trade", function()
	local w, r, ride = setup()
	openTrade(w, r, MIA)
	typed(w, r, 50)
	ok(card(r), "control")
	ride.baller = true
	r.W.Fire("RIDE", ride)
	w:advance(0.6)
	eq(card(r), nil, "BALLER MODE: 5g 85s is due, 50g is not 10 times that")
	typed(w, r, 85)
	eq(card(r).due.text.wuberText, r.W.Money(58500), "85g is")
	done(w)
	w, r = setup({ price = 100000 })
	r.W.db.tipPct = 50
	openTrade(w, r, MIA)
	typed(w, r, 100)
	eq(card(r), nil, "15g with the tip: 100g is not 10 times that")
	r.W.db.tipPct = 0 -- (nothing is told of this)
	w:advance(0.6)
	ok(card(r), "no tip any more: it is")
	done(w)
end)

test("overpay before: a part is paid already - what is left is due", function()
	local w, r = setup({ price = 100000, paidSoFar = 95000 })
	openTrade(w, r, MIA)
	typed(w, r, 10)
	ok(card(r), "10g for the 50s that are left")
	eq(card(r).due.text.wuberText, r.W.Money(5000))
	done(w)
end)

test("overpay before: nothing for a paid ride, a free one, a stranger, or before the rider is in the group; yes for a fare paid early", function()
	for _, o in ipairs({ { "paid", { paid = 8500, paidSoFar = 8500 } }, { "a ride on the house", { price = 0, guildRide = true, gifted = true } },
		{ "a gift", { price = 0, gifted = true } }, { "not in the group yet", { state = "waiting" } }, { "cancelled", { state = "cancelled" } } }) do
		local w, r = setup(o[2])
		openTrade(w, r, MIA)
		typed(w, r, 9)
		typed(w, r, 85)
		eq(card(r), nil, o[1])
		done(w)
	end
	local w, r = setup()
	openTrade(w, r, "Sly Fox")
	typed(w, r, 85)
	eq(card(r), nil, "a stranger's trade")
	done(w)
	w, r = setup({ state = "ingroup" })
	openTrade(w, r, MIA)
	typed(w, r, 85)
	ok(card(r), "paid early, before the summon")
	done(w)
	w, r = setup({ state = "done", unpaid = true, endedAt = 1 })
	openTrade(w, r, MIA)
	typed(w, r, 85)
	ok(card(r), "paid late, after the ride ended")
	done(w)
end)

test("overpay before: one sound a trade, none with the sounds off", function()
	local w, r = setup()
	openTrade(w, r, MIA)
	local before = wrongs(r)
	typed(w, r, 85) typed(w, r, 0, 85) typed(w, r, 85) typed(w, r, 86)
	eq(wrongs(r), before + 1, "one")
	shutTrade(w, r, MIA)
	openTrade(w, r, MIA)
	typed(w, r, 85)
	eq(wrongs(r), before + 2, "the next trade, one more")
	shutTrade(w, r, MIA)
	r.W.db.sound = false
	openTrade(w, r, MIA)
	typed(w, r, 85)
	ok(card(r), "control: the card")
	eq(wrongs(r), before + 2, "sounds off")
	done(w)
end)

test("overpay before: wherever the trade window stands, the card is on the screen and beside it, over no button that pays", function()
	for _, at in ipairs({ { 16, -116 }, { 660, -116 }, { 1000, -20 }, { 340, -300 } }) do
		local w, r = setup()
		openTrade(w, r, MIA, at)
		typed(w, r, 85)
		local f, ui, what = card(r), r.env.UIParent, at[1] .. "," .. at[2]
		ok(f, what .. ": shown")
		ok(clear(f, r.env.TradeFrame), what .. ": not over the trade")
		ok(f:GetLeft() >= -0.5 and f:GetBottom() >= -0.5 and f:GetRight() <= ui:GetRight() + 0.5 and f:GetTop() <= ui:GetTop() + 0.5, what .. ": on the screen")
		local strip = r.W.Mod("UI.Rider.Pay").StripFrame()
		ok(not H.visible(strip) or clear(f, strip), what .. ": not over the strip")
		eq(f:IsMouseEnabled(), false, what .. ": it takes no click")
		done(w)
	end
end)

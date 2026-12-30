-- tests/v3_slots_eats/states.lua: every state of ordering, of the Mage's console and of the handover, made up. The three declared screens
-- (tests/gallery/screens/slots_eats_*.lua) draw them; data_test.lua reads the new Mod.Data with them.
--   local Made = assert(loadfile("tests/v3_slots_eats/states.lua"))()
--   Made.install(W, d)       the engine answers as the state d says
--   Made.order, Made.mage, Made.handover       the states: { id, title, data = d, after, shows }
-- d: mages (numbers in Made.MAGES: who delivers), mine (the buyer's order), offers (the Mage's orders), says (any other answer of the engine: a
-- value, or a function that gets W first), level, bags, mage, off (signed up, not delivering), noSpell, trade ({ ticks = {} } an open trade)
local Made = {}
local Rides = assert(loadfile("tests/v3_slots_riding/rides.lua"))()
local ORG, UC = 1454, 1458
Made.MAGES = {
	-- 1: brings both; 2: an old Wuber, says no ranks; 3: a low Mage with food to conjure; 4: water only; 5-8: a long list
	{ key = "mia-demo", name = "Miarosalind", map = ORG, sameZone = true, water = 60, food = 40, fee = 5000, rank = 2, maxWater = 7, maxFood = 7, readyWater = 96, readyFood = 32, age = 2 },
	{ key = "tal-demo", name = "Talvenorith", map = UC, sameZone = false, water = "r", food = "r", fee = 25000, rank = 3, age = 9 },
	{ key = "low-demo", name = "Bramwell", map = ORG, sameZone = true, water = 0, food = 0, fee = 1000, rank = 1, maxWater = 4, maxFood = 3, readyWater = 0, readyFood = 0, age = 5 },
	{ key = "wat-demo", name = "Mommagwomwen", map = UC, sameZone = false, water = 20, food = 0, fee = 99999999, rank = 6, maxWater = 7, maxFood = 0, readyWater = 64, readyFood = 0, age = 1 },
	{ key = "one-demo", name = "Wommelgrumwa", map = UC, sameZone = false, water = 20, food = 20, fee = 125075, rank = 5, age = 3 },
	{ key = "two-demo", name = "Hammerdwomma", map = UC, sameZone = false, water = 20, food = 20, fee = 12000, rank = 4, age = 4 },
	{ key = "six-demo", name = "Ann", map = ORG, sameZone = true, water = 20, food = 20, fee = 1, rank = 0, age = 6 },
	{ key = "sev-demo", name = "Parsnip", map = ORG, sameZone = true, water = 20, food = 0, fee = 6000, rank = 0, age = 7 },
}
local BOTH = { { item = 8079, stacks = 2 }, { item = 22895, stacks = 1 } }
local function with(o, more)
	for k, v in pairs(more or {}) do o[k] = v end
	return o
end
-- the buyer's order, and an order at the Mage's
function Made.mine(state, more)
	return with({ id = "demo", role = "buyer", state = state, mage = "mia-demo", mageName = "Miarosalind", buyer = "me", buyerName = "Me", rows = BOTH, fee = 5000, map = ORG,
		at = 0, acceptedAt = state ~= "waiting" and 1 or nil }, more)
end
local BUYERS = { { "bea-demo", "Beatrix", 37, ORG }, { "pip-demo", "Pip Rider", 60, UC }, { "gru-demo", "Wommelgrumwa", 58, UC }, { "ann-demo", "Ann", 12, ORG }, { "bra-demo", "Bramwell", 60, ORG } }
function Made.offer(n, state, more)
	local b = BUYERS[n]
	return with({ id = "demo" .. n, role = "mage", state = state, buyer = b[1], buyerName = b[2], level = b[3], map = b[4], rows = BOTH, fee = 5000, at = n, acceptedAt = state == "accepted" and n or nil }, more)
end
local mine, offer = Made.mine, Made.offer

function Made.install(W, d, env)
	if d.fresh and env then d.mine.acceptedAt = env.GetTime() end -- (the yes came just now: no "I got it" yet)
	local E = W.Eats
	local function say(name, value) E[name] = function() return value end end
	local heard, offers, live = {}, d.offers or {}, nil
	for i, n in ipairs(d.mages or {}) do heard[i] = Made.MAGES[n] end
	for _, o in ipairs(offers) do if o.state == "accepted" and not live then live = o end end
	W.Mod("Eats.Order").zoneName = function(map) return map == ORG and "Orgrimmar" or map == UC and "Undercity" or nil end
	say("CardState", "on") say("IsOn", true) say("State", "on")
	say("Couriers", heard) say("AskMages", false) say("SilentText", nil)
	say("IsMage", d.mage == true) say("SignedUp", d.mage == true and d.first ~= true) say("Delivering", d.mage == true and not d.off and not d.first)
	if d.purse and env then env.GetMoney = function() return d.purse end end
	say("MyLevel", d.level ~= false and (d.level or 60) or nil)
	say("MyOrder", d.mine) say("Offers", offers) say("ActiveOrder", d.active and offers[d.active] or live)
	E.Order = function(id)
		if d.mine and d.mine.id == id then return d.mine end
		for _, o in ipairs(offers) do if o.id == id then return o end end
	end
	say("IsResting", false) say("Fee", 5000) say("BeaconFee", 5000) say("InviteBlock", "grouped") say("HasScrollReady", false) say("PauseReason", nil)
	local bags = d.bags or { { id = 8079, kind = "water", count = 40 }, { id = 8078, kind = "water", count = 20 }, { id = 22895, kind = "food", count = 20 } }
	say("Stock", { water = 60, food = 20, byHand = d.byHand == true, rows = bags })
	E.CanMake = function(kind) if d.noSpell then return 0 end return kind == "water" and 7 or 6 end
	E.CanDeliver = function() if d.noSpell then return false, "spell" end return true end
	say("Seen", d.mine and d.mine.state == "delivered" and "trade" or nil) say("Rated", nil) say("Refused", false)
	say("TradeOpenable", false) say("TradeWarning", nil) say("TradeTicks", d.trade and d.trade.ticks or nil) say("CanFill", false)
	E.PlaceOrder = function() if d.why then return nil, d.why, 27 end return "demo" end
	say("WaitLeft", d.why == "wait" and 27 or nil)
	E.AdvertPlan = function()
		if not E.Delivering() then return nil, "resting" end
		if E.PauseReason() then return nil, "paused" end
		if d.advert then return nil, d.advert, 540 end
		return { macro = "/2 demo", text = "demo", channel = "Trade", index = 2 }
	end
	E.PinView = function() return { state = "wait" } end
	for name, value in pairs(d.says or {}) do
		if type(value) == "function" then E[name] = function(...) return value(W, ...) end else say(name, value) end
	end
end

-- after = press("More"): the player's own click on the button of the card with these words, in the client's language ("Target %s": any name)
-- Made.frame(g): the page of Wuber Eats when it is open, else its card on Ride home; for the line on a ride's page that page
function Made.frame(g)
	if g.data and g.data.during then return g.UI.state.screens[g.data.during].frame or g.UI.state.screens[g.data.during] end
	local page = g.W.Mod("UI.Eats.Card").page
	if page and page.frame:IsVisible() then return page.frame end
	local card
	for _, f in ipairs(g.c.frames) do
		if type(rawget(f, "live")) == "table" and rawget(f, "nth") and f:IsVisible() then card = f end
	end
	return card
end
local function find(g, key, any)
	local card = Made.frame(g)
	local want = "^" .. g.W.L[key]:gsub("%%s", "\1"):gsub("%%d", "\2"):gsub("%p", "%%%0"):gsub("\1", ".-"):gsub("\2", "%%d+")
	local hit
	local function walk(f)
		if hit or not f:IsVisible() then return end
		if any or f:GetObjectType() == "Button" then
			for _, r in ipairs({ f:GetRegions() }) do
				local t = type(r.GetText) == "function" and r:IsVisible() and r:GetText() or nil
				if type(t) == "string" and t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find(want) then hit = f:GetObjectType() == "Button" and f or r return end
			end
		end
		for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
	end
	if card then walk(card) end
	return hit or error((any and "no words" or "no button") .. " \"" .. key .. "\" on the card", 0)
end
local function press(...)
	local keys = { ... }
	return function(g)
		for _, key in ipairs(keys) do
			local b = find(g, key)
			g.c:scrollIntoView(b)
			g.click(b)
			g.wait(0.5)
		end
	end
end
Made.press = press
-- Ride home's list opens the card at its top; a state at the card's foot is looked at there
local function look(key, still)
	return function(g)
		local at = find(g, key, true)
		local was = at:GetBottom()
		g.c:scrollIntoView(at)
		if at:GetBottom() ~= was and not still then g.c:wheelOn(at, -1) end -- (it stops with the middle in view: one more notch for the whole of it)
		g.wait(0.5)
	end
end
local function first(a, b) return function(g) a(g) b(g) end end
local function open(g) -- (the list of the Mages, from the mark at the minimap)
	g.W.Eats.OpenOrder(nil)
	g.wait(0.5)
end
local function sheet(...) -- (the first Mage's page)
	local more = select("#", ...) > 0 and press(...) or nil
	return function(g)
		open(g)
		g.click(g.W.Mod("UI.Eats.Card").page.frame.shop.rows[1])
		g.wait(0.5)
		if more then more(g) end
	end
end
local ORDER = { "Order", part = true }

---------------------------------------------------------------------------
-- The buyer: the list, the order screen, the order (inventory, part 2)
---------------------------------------------------------------------------
Made.order = {
	{ id = "eight", title = "the list, eight Mages, the longest names and fees", data = { mages = { 1, 2, 3, 4, 5, 6, 7, 8 } }, after = open,
		shows = { { "Miarosalind", part = true }, { "Ann", part = true } } },
	{ id = "both", title = "water and food from a Mage at the level", data = { mages = { 1 } }, after = sheet(), shows = { ORDER, { "Best for your level", part = true } } },
	{ id = "choose", title = "a Mage's page while another one delivers", data = { mages = { 1, 3 } }, after = function(g) open(g) press("Miarosalind")(g) end, shows = { ORDER, "Change Mage" } },
	{ id = "more", title = "More: stronger, weaker", data = { mages = { 1, 3 } }, after = function(g) open(g) press("Miarosalind")(g) press("+", "More")(g) look("Weaker", true)(g) end,
		shows = { "Stronger", "Weaker", "Change Mage" } },
	{ id = "six", title = "six stacks: the most", data = { mages = { 1 } }, after = sheet("+", "+", "+", "+", "+"), shows = { "Up to 6 stacks (one trade)", ORDER } },
	{ id = "conjure", title = "a lower Mage who conjures to order", data = { mages = { 3 } }, after = sheet(), shows = { { "This Mage's best", part = true }, { "Made to order", part = true }, ORDER } },
	{ id = "old", title = "a Mage with an old Wuber", data = { mages = { 2 } }, after = sheet(), shows = { "This Mage hasn't said what they can make.", ORDER } },
	{ id = "nolevel", title = "the game does not say the level", data = { mages = { 1 }, level = false }, after = sheet(), shows = { "Conjured water", "Conjured food", ORDER } },
	{ id = "dear", title = "the dearest fee, water only", data = { mages = { 4 }, purse = 100000000 }, after = sheet(), shows = { ORDER } },
	{ id = "long", title = "a long name and a dear fee, which has a line of its own", data = { mages = { 5 }, purse = 1000000 }, after = sheet(), shows = { ORDER } },
	{ id = "poor", title = "too little gold for the fee", data = { mages = { 4 }, purse = 500 }, after = sheet(), shows = { { "You need %s", part = true } } },
	{ id = "live", title = "refused: an order is on already", data = { mages = { 1 }, why = "live" }, after = first(sheet("Order"), look("You already have an order")), shows = { "You already have an order" } },
	{ id = "wait", title = "refused: too soon after a cancel", data = { mages = { 1 }, why = "wait" }, after = sheet(), shows = { "Wait %d s before ordering again" } },
	{ id = "limit", title = "refused: four in ten minutes", data = { mages = { 1 }, why = "limit" }, after = first(sheet("Order"), look("Too many orders. Try again in a few minutes.")), shows = { "Too many orders. Try again in a few minutes." } },
	{ id = "nozone", title = "refused: no zone", data = { mages = { 1 }, why = "zone" }, after = first(sheet("Order"), look("The game didn't say which zone you're in")), shows = { "The game didn't say which zone you're in" } },
	{ id = "nosend", title = "refused: not sent", data = { mages = { 1 }, why = "send" }, after = first(sheet("Order"), look("Your orders aren't getting through. Try again soon.")), shows = { "Your orders aren't getting through. Try again soon." } },
	{ id = "gone", title = "the Mage stopped a moment before", data = { mages = { 1 }, why = "mage" }, after = first(sheet("Order"), look("That Mage isn't delivering any more")), shows = { "That Mage isn't delivering any more" } },
	{ id = "inn_wait", title = "accepted, the Mage has a scroll", data = { mages = { 1 }, mine = mine("accepted", { mageScroll = true }) }, shows = { "Faster delivery: wait at an Inn or in a city." } },
	{ id = "inn_at", title = "accepted, the buyer rests", data = { mages = { 1 }, mine = mine("accepted", { mageScroll = true }), says = { IsResting = true } },
		shows = { "You're at an Inn: your Mage can reach you fast." } },
	{ id = "inn_flight", title = "accepted, the Mage is on a flight", data = { mages = { 1 }, mine = mine("accepted", { mageScroll = "landing" }) },
		shows = { "Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready." } },
}
for _, e in ipairs({ { "busy", "%s is busy right now" }, { "stock", "%s is out of stock" }, { "noanswer", "No answer from this Mage" }, { "off", "Your Mage switched Eats off" },
	{ "cancelled", "Order cancelled" }, { "mcancel", "Your Mage cancelled the order" }, { "reach", "Your Mage couldn't reach you. The order ended." },
	{ "handover", "Your Mage handed the order back. Choose another Mage." }, { "timeout", "The order ran out of time" }, { "offline", "Your Mage went offline. The order ended.", "gone" } }) do
	table.insert(Made.order, { id = "end_" .. e[1], title = "ended: " .. e[1], data = { mages = { 1 }, mine = mine(e[3] or e[1]) }, shows = { e[2] } })
end

table.insert(Made.order, { id = "end_next", title = "ended, and another Mage delivers", data = { mages = { 1, 3 }, mine = mine("noanswer") }, shows = { "No answer from this Mage", "Try the next Mage" } })

---------------------------------------------------------------------------
-- The Mage: the orders and the console (inventory, parts 3 and 4)
---------------------------------------------------------------------------
local function mage(more) return with({ mage = true }, more) end
local function console(g) -- (a Mage who is not delivering comes to the console from Settings)
	g.W.Eats.OpenMage()
	g.wait(0.5)
end
Made.mage = {
	{ id = "ready", title = "delivering, nothing ordered", data = mage(), shows = { "Delivering: on", "In your bags", "Fee per order", "Advertise deliveries" } },
	{ id = "resting", title = "not delivering", data = mage({ off = true }), after = console, shows = { "Delivering: off", "Fee per order" } },
	{ id = "more", title = "behind More", data = mage(), after = function(g) press("More")(g) look("Invite my buyers so we can find each other")(g) end,
		shows = { "You can make", "Water: up to %s", "Food: up to %s", "Up to 6 stacks (one trade)", "Invite my buyers so we can find each other" } },
	{ id = "title", title = "the longest title of a Mage", data = mage({ says = { TitleRank = 5, TitleName = function(W) return W.L["Assistant to the Regional Baker"] end, InviteOn = false } }),
		after = function(g) press("More")(g) look("Invite my buyers so we can find each other")(g) g.c:wheelOn((find(g, "More")), -3) g.wait(0.5) end, shows = { "Assistant to the Regional Baker" } },
	{ id = "empty", title = "nothing in the bags", data = mage({ bags = {} }), shows = { "In your bags" } },
	{ id = "byhand", title = "the game names no conjured item: said by hand", data = mage({ byHand = true, bags = {}, says = { Ready = function(_, kind) return kind == "water" end } }),
		shows = { "Water ready", "Food ready" } },
	{ id = "nospell", title = "signed up, no spell to conjure", data = mage({ off = true, noSpell = true, bags = {} }), after = console, shows = { "Learn Conjure Water or Conjure Food to deliver.", "Delivering: off" } },
	{ id = "away", title = "paused: Away", data = mage({ says = { PauseReason = "away" } }), shows = { "Delivering is paused while you are Away." } },
	{ id = "refused", title = "delivering, refused by every channel name", data = mage({ says = { Unheard = function(W)
		return W.L["The game won't let you into Wuber's channels. Log out to the character screen and back in."], "refused"
	end } }), shows = { "The game won't let you into Wuber's channels. Log out to the character screen and back in.", "Delivering: on" } },
	{ id = "ad_wait", title = "the advert waits", data = mage({ advert = "wait" }), shows = { "Advert %dm" } },
	{ id = "ad_fight", title = "no advert in a fight", data = mage({ advert = "combat" }), shows = { "In combat" } },
	{ id = "ad_channel", title = "no channel to advertise in", data = mage({ advert = "channel" }), shows = { "No channel" } },
	{ id = "fight", title = "a click in a fight", data = mage(), after = function(g) g.w:enterCombat(g.c) g.wait(0.2) press("More")(g) end, shows = { "After combat" } },
	{ id = "ask", title = "an order to answer", data = mage({ offers = { offer(1, "waiting") } }), shows = { "%s in %s \194\183 level %d", "Fee: %s", "Accept", "Decline" } },
	{ id = "ask_byname", title = "an order from a buyer with an old Wuber", data = mage({ offers = { offer(1, "waiting", { level = false, rows = { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } } }) } }),
		shows = { "%s in %s", "Accept", "Decline" } },
	{ id = "ask_conjure", title = "an order that needs conjuring", data = mage({ bags = { { id = 8079, kind = "water", count = 20 } }, offers = { offer(1, "waiting") } }),
		shows = { { "conjure %d", part = true }, "Accept" } },
	{ id = "two", title = "two orders to answer", data = mage({ offers = { offer(1, "waiting"), offer(2, "waiting") } }), shows = { "Accept", "Decline" } },
	{ id = "five", title = "one to answer, four on the way", data = mage({ offers = { offer(1, "accepted"), offer(2, "accepted"), offer(3, "accepted"), offer(4, "accepted"), offer(5, "waiting") } }),
		shows = { "Accept", "Decline" } },
	{ id = "inn", title = "on the way, the buyer at an Inn, the scroll ready", data = mage({ offers = { offer(1, "accepted", { buyerResting = true }) }, says = { HasScrollReady = true, BuyerInGroup = true } }), after = look("Can't reach them"),
		shows = { "Accepted. The buyer is waiting for you.", "Buyer is at an Inn.", "Your buyer is at an Inn: Scroll of Liminal Passage gets you there fast.", "Can't reach them" } },
	{ id = "askinn", title = "on the way, the buyer not at an Inn, the scroll ready", data = mage({ offers = { offer(1, "accepted", { buyerResting = false }) }, says = { HasScrollReady = true } }),
		shows = { "Buyer is not at an Inn.", "Ask to meet at an Inn", "Can't reach them" } },
	{ id = "reach", title = "Can't reach them: the three choices", data = mage({ offers = { offer(1, "accepted") } }), after = first(press("Can't reach them"), look("Cancel")),
		shows = { "Try again", "Hand over to another Mage", "Cancel" } },
}

---------------------------------------------------------------------------
-- The handover: the Mage's side, then the buyer's (inventory, part 5)
---------------------------------------------------------------------------
local function going(more) return mage(with({ offers = { offer(1, "accepted") } }, more)) end
local function got(more) return with({ mages = { 1 }, mine = mine("delivered") }, more) end
local HOW = "Right-click %s's portrait, then Trade."
Made.handover = {
	{ id = "invite", title = "the buyer is not in the group", data = going({ says = { InviteBlock = function() return nil end } }), after = look("Invite %s"), shows = { "Invite %s" } },
	{ id = "target", title = "the buyer is not the target", data = going(), shows = { HOW, "Target %s" } },
	{ id = "ticks", title = "the trade is open, one of two in", data = going({ trade = { ticks = { true, false } } }), after = look("Target %s"), shows = { HOW, "Target %s" } },
	{ id = "fill", title = "the trade is open, and what is missing has its button", data = going({ trade = { ticks = { true, false } }, says = { CanFill = true } }), after = look("Fill the trade"), shows = { HOW, "Fill the trade" } },
	{ id = "openable", title = "the game lets Wuber open the trade", data = going({ says = { TradeOpenable = true } }), after = look("Open trade"), shows = { "Open trade" } },
	{ id = "refused", title = "the game refused the trade", data = going({ says = { Refused = true } }), after = look("Cancel"), shows = { "The game refused the trade", "Try again", "Cancel" } },
	{ id = "others", title = "two more buyers wait", data = mage({ offers = { offer(1, "accepted"), offer(2, "accepted"), offer(3, "accepted") } }), after = look(HOW), shows = { HOW, "Target %s" } },
	{ id = "pay", title = "the buyer: what to type", data = { mages = { 1 }, mine = mine("accepted") }, after = look("I got it"), shows = { "Type %s", "I got it" } },
	{ id = "pay_most", title = "the dearest fee to type", data = { mages = { 1 }, mine = mine("accepted", { fee = 99999999 }) }, after = look("I got it"), shows = { "Type %s", "I got it" } },
	{ id = "early", title = "the buyer: the Mage is not here yet", data = { mages = { 1 }, mine = mine("accepted"), fresh = true }, shows = { "Type %s", "Cancel" } },
	{ id = "wrong", title = "the trade holds something else", data = { mages = { 1 }, mine = mine("accepted"), says = { TradeWarning = function(W) return W.Lf("You ordered %s.", "Conjured Crystal Water") end } }, after = look("I got it"),
		shows = { "You ordered %s.", "I got it" } },
	{ id = "toohigh", title = "the trade holds something too strong", data = { mages = { 1 }, mine = mine("accepted"), says = { TradeWarning = function(W)
		return W.Lf("Check the trade: %s needs level %d.", "Conjured Crystal Water", 55) .. " " .. W.Lf("You ordered %s.", "Conjured Mineral Water") end } }, after = look("I got it"),
		shows = { { "Check the trade: %s needs level %d.", part = true }, "I got it" } },
	{ id = "stars", title = "delivered: the stars", data = got(), shows = { "Delivered", { "Order again", part = true } } },
	{ id = "tags", title = "delivered: a word to the stars", data = got(), after = press("More", "Friendly Mage"), shows = { "Delivered" } },
	{ id = "thanks", title = "rated", data = got({ says = { Rated = 4 } }), shows = { "Delivered", { "Order again", part = true } } },
	{ id = "unseen", title = "delivered, but not seen here: no stars", data = got({ says = { Seen = false } }), shows = { "Delivered" } },
	{ id = "again_no", title = "Order again, refused", data = got({ why = "wait" }), after = press("Order again"), shows = { "Wait %d s before ordering again" } },
	{ id = "fight", title = "I got it in a fight", data = { mages = { 1 }, mine = mine("accepted") }, after = function(g) g.w:enterCombat(g.c) g.wait(0.2) press("I got it")(g) look("After combat")(g) end, shows = { "After combat" } },
}

-- States that no player can be shown today, so no scene draws them; the data half has them all the same: nobody delivers and the list is open
-- (the card is away then), and the pause in a dungeon (the engine part of the audit of 22 December brings its reason).
Made.unseen = {
	{ id = "none", title = "the list, nobody delivers", data = {}, words = "No Mages are delivering right now" },
	{ id = "instance", title = "paused: in an instance", data = mage({ says = { PauseReason = "instance" } }), words = "Paused: in an instance" },
}

-- the line of an order on the page of a ride, and on the page of a request
local function during(ride, screen)
	return function(g)
		local st = Rides.get(ride)
		Rides.before(g.w, g.c, st)
		g.W.UI.Show(screen)
		g.wait(1)
		Rides.later(g.w, g.c, st)
		g.wait(1)
	end
end
for _, e in ipairs({
	{ id = "live_buyer", title = "an order on its way, during a ride", views = { "folded" }, data = { mages = { 1 }, mine = mine("accepted"), during = "found" }, after = during("portal", "found"), shows = { "Accept summon", "%s accepted. Your Mage is on the way." } },
	{ id = "live_waits", title = "an order without an answer, during a ride", views = { "folded" }, data = { mages = { 1 }, mine = mine("waiting"), during = "found" }, after = during("ingroup", "found"), shows = { "Cancel ride", "Waiting for %s to answer" } },
	{ id = "live_mage", title = "a Mage who rides, an order to answer", views = { "folded" }, data = mage({ offers = { offer(1, "waiting") }, during = "found" }), after = during("casting", "found"), shows = { "Cancel ride", "%s wants food or water" } },
	{ id = "live_home", title = "Ride home: the row of an order", data = { mages = { 1 }, mine = mine("accepted"), home = true }, shows = { "%s accepted. Your Mage is on the way." } },
	{ id = "live_idle", title = "Ride home: the row of a Mage who delivers", data = mage({ home = true }), shows = { "Delivering: on" } },
}) do table.insert(Made.handover, e) end

-- Where a scene stands: a click on Ride home's row, as a player goes, for whatever has one (home: it stays there; during: a ride's page)
for _, list in ipairs({ Made.order, Made.mage, Made.handover }) do
	for _, s in ipairs(list) do
		local after, d = s.after, s.data
		if not (d.home or d.during) then
			s.after = function(g)
				local home = Made.frame(g)
				if home and home.live and home.live:IsVisible() then
					g.click(home.live)
					g.wait(1)
				end
				if after then after(g) end
			end
		end
	end
end

function Made.allow(_, _, own) return own or {} end
return Made

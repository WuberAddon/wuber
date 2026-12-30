-- Module: UI.Eats.Shop
-- Purpose: ordering conjured food and water. The list of the Mages who deliver (name, zone or "In your zone", fee), the order screen of one Mage
--   (water and food by the stack, six at most, which is one trade; behind More stronger and weaker) with Order and its price, and over it Change
--   Mage; then how the order stands, with the map (UI.Eats.Tracker) and the handover (UI.Eats.Handover). It is drawn on the page of Wuber Eats,
--   or in a frame of its own (Eats.HomeCard).
--   An order is what the button said: the Mage, the goods and the fee go with the click, and when one of them is not so any more nothing is
--   sent and the page shows what is true now.
--   (2.9.9) An order asks at most the fee that its button has shown long enough to be read (sh.fees, UI.Kit ReadPrice): a dearer
--   one is told first. That is the one rule for the fee; the Mage and the goods have theirs (Hands).
-- API: Mod.Data, Mod.Acts, Mod.Say, Mod.at, Mod.listed, Mod.rowLabel, Mod.courier, Mod.stillOffered, Mod.SheetOf, OrderMod.nextFor, Eats.ShopDraw, Eats.SHOP_WORDS
-- Internals: WORDS, shops, noteFor, canMake, has, offers, kindChoices, pickedIndex, hasChosen, titleOf, clampCount, kindData, sheetData,
--   nextMage, statusData, listData, over, lastStacks, stacksOf, sheetOf, sameRows, build, stepper, inPlace, listHero, sheetHead, heroRoom, stackOf, fitRow, nameRow, paintList, paintKind, steady, sayFees, paint, goBack
-- Uses: UI.Kit, Eats.Core, Eats.Switch, Eats.Items, Eats.Net, Eats.Mage, Eats.Order, UI.Eats.Card, UI.Eats.Console
-- Later: UI.Eats.Handover (Buyer, PaintBuyer), Eats.TrackerDraw
-- Events: listens On PLAYER_REGEN_ENABLED, On PLAYER_ENTERING_WORLD; fires (none)
-- Standalone: no
-- Test: tests/v3_slots_eats/order_test.lua
-- Also tested in: tests/v3_slots_eats/data_test.lua, tests/v3_eats/list_test.lua, tests/eats/shop_layout_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("UI.Eats.Shop", { "UI.Kit", "Eats.Core", "Eats.Switch", "Eats.Items", "Eats.Net", "Eats.Mage", "Eats.Order",
	"UI.Eats.Card", "UI.Eats.Console" })
if not Eats.ENABLED then return end
local T, UI = W.Theme, W.UI
local OrderMod, MageMod = W.Mod("Eats.Order"), W.Mod("Eats.Mage")
local Con = W.Mod("UI.Eats.Console")
local CardMod = W.Mod("UI.Eats.Card")
local KitMod = W.Mod("UI.Kit")
local Hands = Con.Hands
local TWICE = 0.45 -- s after a Mage's page came in which Order does nothing: the second press of the double-click that opened it
local FEE_HOLD = 0.6 -- s after "the fee has changed" in which Order does nothing: the second press of a double-click

local DOT = " \194\183 "

local WORDS = W.LWords(function() return {
	none = W.L["No Mages are delivering right now"],
	here = W.L["In your zone"],
	promise = W.L["Your Mage comes to you. Your spot is shared with them until the order ends."],
	cap = W.L["Up to 6 stacks (one trade)"],
	add = W.L["Add a stack"],
	sub = W.L["Take a stack off"],
	order = W.L["Order"],
	cancel = W.L["Cancel"],
	combat = W.L["After combat"],
	water = W.L["Water"],
	food = W.L["Food"],
	plainWater = W.L["Conjured water"],
	plainFood = W.L["Conjured food"],
	best = W.L["Best for your level"],
	mageBest = W.L["This Mage's best"],
	ready = W.L["Ready now"],
	mto = W.L["Made to order"],
	oldMage = W.L["This Mage hasn't said what they can make."],
	stronger = W.L["Stronger"],
	weaker = W.L["Weaker"],
	more = W.L["More"],
	change = W.L["Change Mage"],
	next = W.L["Try the next Mage"], -- drawn on the page's main T.Pill (T.Box: grows, then wraps)
	innBuyerWait = W.L["Faster delivery: wait at an Inn or in a city."],
	innBuyerAt = W.L["You're at an Inn: your Mage can reach you fast."],
	innBuyerFlight = W.L["Your Mage is on a flight and can come to you by scroll when they land. Wait at an Inn to be ready."],
	changed = W.L["That has just changed. Look again."],
	gone = W.L["That Mage isn't delivering any more"],
	live = W.L["You already have an order"],
	limit = W.L["Too many orders. Try again in a few minutes."],
	zone = W.L["The game didn't say which zone you're in"],
	send = W.L["Your orders aren't getting through. Try again soon."],
	bring = W.L["A Mage can bring you food and water."],
	looking = W.L["Searching..."],
	back = W.L["Back"],
	once = W.L["One moment - click again"],
	fee = W.L["Their price has just changed."],
	inside = W.L["Paused: in an instance"], -- (on Order: no Mage gets in there)
} end)
Eats.SHOP_WORDS = WORDS

local shops = {} -- [card.nth] = the order screen of that card or page

-- why nothing was ordered, for the line over Order (Eats.PlaceOrder's why)
local NOTES = { combat = "combat", live = "live", limit = "limit", zone = "zone", mage = "gone", send = "send", changed = "changed", new = "once", fee = "fee", instance = "inside" }
local function noteFor(why, secs)
	if why == "wait" then return W.Lf("Wait %d s before ordering again", tonumber(secs) or 30) end
	if why == "purse" then return W.Lf("You need %s", W.Money(secs)) end
	return NOTES[why] and WORDS[NOTES[why]] or nil
end

---------------------------------------------------------------------------
-- What a Mage offers
---------------------------------------------------------------------------
local function has(c, kind)
	local v = c and c[kind]
	return v == "r" or (tonumber(v) or 0) >= (Eats.TUNE.stackSize or 20)
end
local function canMake(c, kind)
	if not (Eats.RANKS and c) then return false end
	local m = kind == "water" and c.maxWater or c.maxFood
	return type(m) == "number" and m > 0
end
local function offers(c, kind) return has(c, kind) or canMake(c, kind) end

-- the Mages the buyer can order from: those in the buyer's zone come first, then who can make the buyer's best, the lower fee, the newest beacon
local function listed()
	local out = {}
	for _, c in ipairs(Eats.Couriers()) do
		if offers(c, "water") or offers(c, "food") then out[#out + 1] = c end
	end
	if not Eats.RANKS or #out < 2 then return out end
	local lv = Eats.MyLevel()
	local bestW = lv and Eats.BestRank("water", lv) or nil
	local bestF = lv and Eats.BestRank("food", lv) or nil
	local function score(c)
		local s = 0
		if bestW and type(c.maxWater) == "number" and c.maxWater >= bestW.rank then s = s + 1 end
		if bestF and type(c.maxFood) == "number" and c.maxFood >= bestF.rank then s = s + 1 end
		return s
	end
	table.sort(out, function(a, b)
		local za, zb = a.sameZone == true, b.sameZone == true
		if za ~= zb then return za end
		local sa, sb = score(a), score(b)
		if sa ~= sb then return sa > sb end
		local fa, fb = a.fee or 0, b.fee or 0
		if fa ~= fb then return fa < fb end
		if a.age ~= b.age then return a.age < b.age end
		return a.key < b.key
	end)
	return out
end
Mod.listed = listed

local function whereOf(c) return c.sameZone and WORDS.here or OrderMod.zoneName(c.map) or nil end
-- "Miarosalind \194\183 In your zone \194\183 15s": the list's row, and what the card says of the one Mage there is
local function rowLabel(c)
	return W.ShowName(tostring(c.name), "mage", "as") .. DOT .. (whereOf(c) or "?") .. DOT .. W.MoneyShown(c.fee)
end
Mod.rowLabel = rowLabel

-- whether this Mage has any of what was chosen already (a: { changing, water, food }); true with nothing chosen
local function hasChosen(c, a)
	local water, food = tonumber(a.water) or 0, tonumber(a.food) or 0
	if not a.changing or water + food == 0 then return true end
	return water > 0 and offers(c, "water") or food > 0 and offers(c, "food") or false
end

-- the Mage's title in this client's language, else the number of the rank
local function titleOf(c)
	local title = type(Eats.TitleName) == "function" and Eats.TitleName(tonumber(c.rank) or 0) or nil
	return title or W.Lf("Rank %d", tonumber(c.rank) or 0)
end

-- the strengths of one kind that fit the buyer and this Mage, the best first; nil when the level or the Mage's Wuber does not say
local function kindChoices(kind, c)
	local lv = Eats.RANKS and Eats.MyLevel() or nil
	if not lv then return nil end
	local list = Eats.RankChoices(kind, lv, c)
	if #list == 0 then return nil end
	return list, lv
end
local function pickedIndex(list, id)
	for i, ch in ipairs(list) do if ch.id == id then return i end end
	return 1
end

local function courier(key)
	for _, c in ipairs(Eats.Couriers()) do if c.key == key then return c end end
	return nil
end
Mod.courier = courier

-- are these rows still what this Mage offers this buyer, each of them, by the same name?
local function stillOffered(c, rows)
	for _, r in ipairs(rows) do
		local found = false
		for _, kind in ipairs({ "water", "food" }) do
			if offers(c, kind) then
				local choices = kindChoices(kind, c)
				if r.item == kind:sub(1, 1) then found = true end -- (any water, any food: a Mage who does not say how strong)
				for _, ch in ipairs(choices or {}) do found = found or ch.id == r.item end
			end
		end
		if not found then return false end
	end
	return #rows > 0
end
Mod.stillOffered = stillOffered

local function trackHeight(holder, inner) return type(Eats.TrackerDraw) == "function" and Eats.TrackerDraw(holder, inner, 0) or 0 end
local function most() return Eats.EATS.MAX_STACKS or 6 end
local function clampCount(v, max)
	local n = tonumber(v)
	if not n or n ~= n or n <= 0 then return 0 end
	return math.min(max, math.floor(n))
end

-- [data]
-- All that the buyer's side shows. arg: what the page remembers: { card, mode ("list" or "sheet"), mage (the one picked), water, food (stacks),
-- waterId, foodId (the strength picked), more, changing (looking for another Mage with the stacks chosen), dismissed (the ended order that was put
-- away), note }.
--   view "list"           mages { id, name, where, fee, has (what was chosen), sub (where they are, and under it what they bring), price, pick }, head: how
--                         many, lead: the line under it
--                         (one Mage: pick is the page's main button)
--   view "sheet"          mage { id, name, where, fee, sub, price }, water and food { name, level, caption, icon, n, id, item, add, less,
--                         stronger, weaker, head }, old, cap, promise, order, moreBtn, change; wait: the seconds until Order is there again; gone: that Mage stopped, so it is the list again
--   view "status"         id, state, live, line, title, goods { { text, icon } } (on the way they are in the picture of the trade), inn, cancel,
--                         others (the order has ended: on to the next Mage's page with the same goods, or back when there is nobody else)
--   art                   which picture of the courier: "wait", "way" (beside the words, there is a map and a trade to show) or "here"
--   note                  why nothing was ordered
local FIELDS = { "view", "mages", "head", "mage", "water", "food", "old", "cap", "promise", "order", "moreBtn", "change", "gone", "id", "state", "live", "line",
	"title", "goods", "inn", "cancel", "others", "lead", "note", "art", "wait" }
local NOBODY = {}

local function listData(arg, out)
	local list = listed()
	out.view, out.mages, out.art = "list", {}, "wait"
	out.lead = #list <= 6 and WORDS.bring or nil -- (a long list speaks for itself)
	-- (nobody listed yet, but an answer to "any Mages?" may still come: it is too early to say that there is none)
	out.head = #list == 0 and (Eats.StillAsking() and WORDS.looking or WORDS.none) or W.Plural(#list, "%d Mage delivering", "%d Mages delivering")
	for i, c in ipairs(list) do
		local where, water, food = whereOf(c), offers(c, "water"), offers(c, "food")
		local brings = water and food and WORDS.water .. DOT .. WORDS.food or water and WORDS.water or WORDS.food
		out.mages[i] = { id = c.key, name = W.ShowName(tostring(c.name), "mage", "as"), where = where, fee = c.fee or 0, has = hasChosen(c, arg),
			sub = (where and where .. "\n" or "") .. brings, price = W.MoneyShown(c.fee),
			pick = { label = WORDS.order, style = #list == 1 and "primary" or nil, act = "pick", arg = { card = arg.card, key = c.key } } }
	end
	return out
end

-- one kind on the order screen; nil when this Mage has none of it
local function kindData(arg, c, kind, total)
	if not offers(c, kind) then return nil end
	local n, card = clampCount(arg[kind], most()), arg.card
	local k = { n = n, item = kind:sub(1, 1), many = false }
	k.add = { label = "+", act = "add", arg = { card = card, kind = kind }, tipTitle = WORDS.add, off = total >= most() and WORDS.cap or nil }
	k.less = { label = "-", act = "less", arg = { card = card, kind = kind }, tipTitle = WORDS.sub, off = n <= 0 or nil }
	local choices, lv = kindChoices(kind, c)
	if not choices then
		k.name, k.icon = kind == "water" and WORDS.plainWater or WORDS.plainFood, Eats.ItemIcon(k.item)
		return k
	end
	local at = pickedIndex(choices, arg[kind .. "Id"])
	local ch = choices[at]
	k.id, k.item, k.level = ch.id, ch.id, ch.minLevel
	k.name, k.icon = Eats.ItemName(ch.id), Eats.ItemIcon(ch.id)
	local says, parts = kind == "water" and c.maxWater or kind == "food" and c.maxFood, { (W.Lf("%s \194\183 level %d+", "", ch.minLevel):gsub("^%s*\194\183%s*", "")) } -- ("level 55+": the words after the name)
	local best = Eats.BestRank(kind, lv)
	local whose = best and ch.rank == best.rank and WORDS.best or says and at == 1 and WORDS.mageBest or nil
	if says then parts[2] = ch.ready and WORDS.ready or WORDS.mto end
	k.caption, k.many = table.concat(parts, DOT) .. (whose and "\n" .. whose or ""), #choices > 1 -- (a line of its own: it never breaks in the middle)
	if arg.more and k.many then
		k.head = kind == "water" and WORDS.water or WORDS.food
		local up, down = choices[at - 1], choices[at + 1]
		k.stronger = { label = WORDS.stronger, act = "rank", arg = { card = card, kind = kind, id = up and up.id }, off = not up or nil }
		k.weaker = { label = WORDS.weaker, act = "rank", arg = { card = card, kind = kind, id = down and down.id }, off = not down or nil }
	end
	return k
end

local function sheetData(arg, out, c)
	out.view, out.art = "sheet", "wait"
	local water, food = offers(c, "water") and clampCount(arg.water, most()) or 0, offers(c, "food") and clampCount(arg.food, most()) or 0
	local total, fee, where = water + food, tonumber(c.fee) or 0, whereOf(c)
	out.mage = { id = c.key, name = W.ShowName(tostring(c.name), "mage", "as"), where = where, fee = fee,
		sub = titleOf(c) .. (where and DOT .. where or ""), price = fee > 0 and W.Money(fee) or nil }
	out.water, out.food = kindData(arg, c, "water", total), kindData(arg, c, "food", total)
	out.old = Eats.RANKS and Eats.MyLevel() ~= nil and c.maxWater == nil and c.maxFood == nil and WORDS.oldMage or nil
	out.cap = total >= most() and WORDS.cap or nil
	out.promise = WORDS.promise
	if total > 0 then
		local rows = {}
		if water > 0 then rows[1] = { item = out.water.item, stacks = water } end
		if food > 0 then rows[#rows + 1] = { item = out.food.item, stacks = food } end
		-- (it has just not gone out: the button is there for another try, but it is not what the page asks for)
		out.order = { style = arg.why == "send" and "dark" or nil, label = fee > 0 and WORDS.order .. DOT .. W.Money(fee) or WORDS.order, act = "order",
			arg = { card = arg.card, from = "order", key = c.key, fee = fee, rows = rows } }
		-- (3.0.0) why it can't be pressed now, on the button itself: the buyer is where no Mage gets in, has less gold than that, or took an order back a moment ago
		local need, wait = W.DriverList.Needs(fee), Eats.WaitLeft(c.key)
		local no = W.InInstance() and WORDS.inside or need and noteFor("purse", need) or wait and noteFor("wait", wait) or nil
		if no then out.order.label, out.order.off, out.wait = no, no, wait end
	end
	if out.water and out.water.many or out.food and out.food.many then out.moreBtn = { label = WORDS.more, act = "more", arg = arg.card or 1 } end
	if #listed() > 1 then out.change = { label = WORDS.change, act = "change", arg = arg.card or 1 } end
	return out
end

-- after an order that has ended: the first of the other Mages who has all that was ordered, else the first who has some of it; nil: nobody.
-- (3.0.0) One the buyer must still wait for (Eats.WaitLeft) only when there is no other
local function nextMage(o)
	local some, later, laterSome
	for _, c in ipairs(listed()) do
		if c.key ~= o.mage then
			local all, wait = stillOffered(c, o.rows), Eats.WaitLeft(c.key)
			if all and not wait then return c end
			if not wait then some = some or c elseif all then later = later or c else laterSome = laterSome or c end
		end
	end
	return some or later or laterSome
end

-- (3.0.0) for an order that reached nobody (Eats.Order, passOn): the first of them who has all of it for no more than the buyer has read. Not one
-- the buyer has just cancelled an order with (Eats.WaitLeft: it would be refused), nor one heard over the community's channel: a whisper
-- there may reach a stranger of that name
function OrderMod.nextFor(o)
	for _, c in ipairs(listed()) do
		if c.key ~= o.mage and not c.comm and not Eats.WaitLeft(c.key) and (tonumber(c.fee) or 0) <= o.limit and stillOffered(c, o.rows) then return c end
	end
	return nil
end

local function statusData(arg, out, o)
	out.view, out.id, out.state, out.line = "status", o.id, o.state, Eats.StatusText(o)
	out.live = o.state == "waiting" or o.state == "accepted"
	out.art = o.state == "accepted" and "way" or o.state == "delivered" and "here" or "wait"
	if o.state ~= "accepted" then out.goods = Con.Goods(o.rows) end
	if o.state == "accepted" then
		local c = courier(o.mage)
		out.title = c and titleOf(c) or nil
		if o.mageScroll == true then out.inn = Eats.IsResting() and WORDS.innBuyerAt or WORDS.innBuyerWait
		elseif o.mageScroll == "landing" then out.inn = WORDS.innBuyerFlight end
	end
	if out.live then out.cancel = { label = WORDS.cancel, act = "cancel", arg = { card = arg.card, id = o.id } }
	else out.others = { label = nextMage(o) and WORDS.next or WORDS.back, act = "others", arg = { card = arg.card, id = o.id } } end
	return out
end

function Mod.Data(arg, out)
	arg, out = arg or NOBODY, out or {}
	for _, k in ipairs(FIELDS) do out[k] = nil end
	out.note = arg.note
	local o = Eats.MyOrder()
	if o and (o.state == "waiting" or o.state == "accepted" or o.id ~= arg.dismissed) then return statusData(arg, out, o) end
	if arg.mode == "sheet" then
		local c = courier(arg.mage)
		if c then return sheetData(arg, out, c) end
		out.gone, out.note = true, WORDS.gone
	end
	return listData(arg, out)
end
-- [acts]
-- Mod.at(n) -> what the order screen of card n remembers
function Mod.at(n) return shops[n] and shops[n].strip end
-- the line over the page's button: on every order screen there is
function Mod.Say(words, why)
	for _, sh in pairs(shops) do sh.st.note, sh.st.why = words, words and why or nil end
end
-- a reason that is over goes from that line
local function over(why)
	local any = false
	for _, sh in pairs(shops) do
		if sh.st.why == why then sh.st.note, sh.st.why, any = nil, nil, true end
	end
	if any and Eats.IsOn() and type(Eats.RefreshCard) == "function" then Eats.Safe("shop-over", Eats.RefreshCard) end
end
local function say(why, _, secs)
	Mod.Say(noteFor(why, secs), why)
	if why == "wait" then W.After(tonumber(secs) or 30, function() over("wait") end) end
end

-- how many stacks of each kind these rows are
local function stacksOf(rows)
	local n = { water = 0, food = 0 }
	for _, r in ipairs(rows) do
		local kind = r.item == "w" and "water" or r.item == "f" and "food" or nil
		for _, k in ipairs({ "water", "food" }) do
			for _, id in ipairs(Eats.ITEMS[k]) do if id == r.item then kind = k end end
		end
		if kind then n[kind] = n[kind] + r.stacks end
	end
	local water = clampCount(n.water, most())
	return water, clampCount(n.food, most() - water)
end

-- what was ordered last, for the next Mage picked from the list
local function saveStacks(rows)
	if type(W.db) ~= "table" then return end
	local water, food = stacksOf(rows)
	W.db.eatsLastStacks = { waterStacks = water, foodStacks = food }
end
local function lastStacks(c)
	local saved = W.db and W.db.eatsLastStacks
	if type(saved) ~= "table" then return 0, 0 end
	local water = offers(c, "water") and clampCount(saved.waterStacks, most()) or 0
	return water, offers(c, "food") and clampCount(saved.foodStacks, most() - water) or 0
end

-- the order screen of the Mage c with so many stacks chosen, as far as they have them (nothing of that: one stack of what they have, so
-- Order is there at once: water, but food for a class without mana)
local function sheetOf(sh, c, w, f)
	local st = sh.st
	w, f = offers(c, "water") and w or 0, offers(c, "food") and f or 0
	if w + f == 0 then
		local eats = offers(c, "food") and not (offers(c, "water") and MageMod.hasMana())
		w, f = eats and 0 or 1, eats and 1 or 0
	end
	st.mode, st.mage, st.water, st.food, st.waterId, st.foodId, st.more = "sheet", c.key, w, f, nil, nil, false
	sh.cameSheet = KitMod.now()
end
Mod.SheetOf = sheetOf

-- a click that only changes the page: fn(st, arg, sh)
local function turn(fn)
	return Con.Send("shop-click", say, function(arg)
		local sh = shops[type(arg) == "table" and arg.card or arg]
		if not sh then return false, "gone" end
		sh.mine = true -- (what Order says now is the player's own doing)
		return fn(sh.st, arg, sh)
	end, true)
end

Mod.Acts = {
	-- a name in the list: that Mage's order screen
	pick = turn(function(st, arg, sh)
		local c = courier(arg.key)
		if not c then return false, "mage" end
		local w, f = lastStacks(c)
		-- from "Change Mage", or what "Order water" asked for: the stacks chosen stay
		if st.changing and st.water + st.food > 0 then w, f = st.water, st.food end
		st.fromList, st.changing = st.changing and "chosen" or "plain", nil
		sheetOf(sh, c, w, f)
		sh.fees.order.Pick(sh.said[c.key] and sh.said[c.key].Read(c.key)) -- (2.9.9: the fee on the name, as far as it has been read)
	end),
	add = turn(function(st, arg, sh)
		sh.cameSheet = nil -- (the page is being used: no second press of a double-click any more)
		if st.water + st.food < most() then st[arg.kind] = st[arg.kind] + 1 end
	end),
	less = turn(function(st, arg, sh)
		sh.cameSheet = nil
		st[arg.kind] = math.max(0, st[arg.kind] - 1)
	end),
	rank = turn(function(st, arg) if arg.id then st[arg.kind .. "Id"] = arg.id end end),
	more = turn(function(st) st.more = not st.more end),
	change = turn(function(st) st.mode, st.more, st.changing = "list", false, true end),
	-- from an order that has ended: it is put away, and the next Mage's page comes up with the same goods (nobody else: the list, and without
	-- anybody the page closes)
	others = turn(function(st, arg, sh)
		local o = Eats.MyOrder()
		if not o or o.id ~= arg.id or o.state == "waiting" or o.state == "accepted" then return false, "gone" end
		st.dismissed, st.mode, st.more, st.changing, st.fromList = o.id, "list", false, nil, nil
		sh.card.isOpen = #listed() > 0
		local c = nextMage(o)
		if not c then return end
		st.fromList = "chosen"
		sheetOf(sh, c, stacksOf(o.rows))
		sh.fees.order.Pick()
	end),
	-- The order the button showed: this Mage, these goods, this fee, or none. Eats.PlaceOrder asks the rest (one order at a time, how often).
	order = Con.Send("shop-order", say, function(arg)
		local sh = shops[arg.card or 0]
		if sh and sh.feeTill and KitMod.now() < sh.feeTill then return false, "fee" end
		if sh and arg.from == "order" and sh.cameSheet and KitMod.now() - sh.cameSheet < TWICE then return false end
		if arg.from and not Hands.Read(arg.from .. (arg.card or 0)) then return false, "changed" end
		local c = courier(arg.key)
		if not c then return false, "mage" end
		if (tonumber(c.fee) or 0) ~= arg.fee or not stillOffered(c, arg.rows) then return false, "changed" end
		local fee = sh and sh.fees[arg.from] or nil
		local id, why, secs = Eats.PlaceOrder(arg.key, arg.rows, fee and fee.Read(arg.key) or arg.fee)
		if why == "fee" and fee then
			fee.Forget() -- (told now: the next press is for the fee the button says next)
			sh.feeTill = KitMod.now() + FEE_HOLD
		end
		if not id then return false, why, secs end
		if arg.from == "order" then saveStacks(arg.rows) end
		local st = shops[arg.card] and shops[arg.card].st
		if st then st.mode, st.water, st.food, st.waterId, st.foodId = "list", 0, 0, nil, nil end
	end),
	cancel = Con.Send("shop-cancel", say, function(arg)
		local o = Eats.MyOrder()
		if not (o and o.id == arg.id) then return false, "gone" end
		local silent = OrderMod.mageWentSilent(o)
		if not Eats.CancelOrder(o.id) then return false, "gone" end
		-- (a Mage who went silent: straight on to the others, if there are any)
		local st = shops[arg.card] and shops[arg.card].st
		if silent and st and #listed() > 0 then
			st.dismissed, st.mode = o.id, "list"
			shops[arg.card].card.isOpen = true
		end
	end),
}
-- [draw]
local ROW_H = 36 -- a button of the page that is not the main one
-- The picture and the words over the names (on the page of its own). most, least: how large the courier is over the words; small: beside them, where
-- the names need the room; rise: how much of the room that is left lies over him; spare: room for the line that says why nothing was ordered
local HERO = { most = 152, least = 88, small = 64, gap = 12, rise = 0.4, spare = 30, room = 440 }
local LINE = 5 -- between two names, with a thin line in the middle
local STEP_W, STEP_H = 112, 30
local ITEM, SMALL = 34, 26 -- an item's picture: on the order screen, in the list of what was ordered
local FACE = 60 -- the courier beside the words of an order on its way
local words, button, setWords = Con.Words, Con.Button, Con.SetWords

-- how many stacks: [ - ]  2  [ + ]
local function stepper(parent)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(STEP_W, STEP_H)
	row.sub = T.Pill(row, "-", "dark", 46, STEP_H)
	row.sub:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.add = T.Pill(row, "+", "dark", 46, STEP_H)
	row.add:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.val = T.Text(row, "body", "white", "CENTER", "bold")
	row.val:SetPoint("LEFT", row.sub, "RIGHT", 2, 0)
	row.val:SetPoint("RIGHT", row.add, "LEFT", -2, 0)
	return row
end

-- one kind on the order screen: its picture, its name and the stepper; under them, begun where the name begins, the small line about it, which has
-- the whole width that way and does not break
local function kindRow(sh, g, kind)
	local pic, rank, step = Con.ItemPic(g.body, ITEM), T.Text(g.body, "body", "white", "LEFT", "medium"), stepper(g.body)
	g:Row({ pic, rank, step }, { fill = rank, align = "RIGHT" }) -- (a name too long for the line leaves the stepper at the right, under it)
	local edge, sub = CreateFrame("Frame", nil, g.body), T.Text(g.body, "caption", "quiet", "LEFT", "regular")
	edge:SetSize(ITEM, 1)
	g:Add(g:Row({ edge, sub }, { fill = sub }), { gap = 2 })
	sh[kind .. "Rank"], sh[kind .. "Line"] = rank, rank -- (Line: its older name, for a Mage who does not say how strong)
	sh[kind .. "Sub"], sh[kind .. "Edge"], sh[kind .. "Step"], sh[kind .. "Pic"] = sub, edge, step, pic
	local name = kind == "water" and "Water" or "Food"
	sh["add" .. name], sh["sub" .. name] = step.add, step.sub
end
-- behind More: its heading, Stronger and Weaker
local function kindMore(sh, c, kind)
	sh[kind .. "Head"] = words(c, "sub", "quiet", "medium")
	local a, b = button(c, nil, ROW_H, false), button(c, nil, ROW_H, false)
	sh[kind .. "Stronger"], sh[kind .. "Weaker"] = a, b
	c:Grid({ a, b }, { cols = 2 })
end

-- The courier with the headline and the line under it: over one another in the middle, or beside each other (self.beside)
local function listHero(parent)
	local h = CreateFrame("Frame", nil, parent)
	h.size, h.over = HERO.small, 0
	h.pic = CardMod.Courier(h, HERO.small)
	h.pic:Be("wait")
	h.title, h.line = T.Text(h, "title", "white", "CENTER", "bold"), T.Text(h, "sub", "quiet", "CENTER", "regular")
	-- how high the words are at a width
	function h.Words(self, room) return T.FitPart(self.title, room) + (self.line:IsShown() and 4 + T.FitPart(self.line, room) or 0) end
	function h.Fit(self, width)
		local size, side = self.size, self.beside
		self.pic:SetSize(size, size)
		self.pic.pic:SetSize(size, size)
		local x = side and size + HERO.gap or 0
		self.title:SetJustifyH(side and "LEFT" or "CENTER")
		self.line:SetJustifyH(side and "LEFT" or "CENTER")
		local high = self:Words(width - x)
		local first = T.FitPart(self.title, width - x)
		local all = side and math.max(size, high) or self.over + size + HERO.gap + high
		local y = side and (all - high) / 2 or self.over + size + HERO.gap
		if side then T.PlaceOnce(self.pic, "LEFT", self, "LEFT", 0, 0) else T.PlaceOnce(self.pic, "TOP", self, "TOP", 0, -self.over) end
		T.PlaceOnce(self.title, "TOPLEFT", self, "TOPLEFT", x, -math.floor(y))
		T.PlaceOnce(self.line, "TOPLEFT", self, "TOPLEFT", x, -math.floor(y + first + 4))
		all = math.ceil(all) + HERO.gap
		self:SetSize(width, all)
		return all
	end
	return h
end

-- Over the order screen: the Mage's name with the title close under it, and the fee at the right on the line of the name. A fee that has no room
-- there has a line of its own under the two, at their left edge.
local function sheetHead(parent)
	local h = CreateFrame("Frame", nil, parent)
	h.name, h.sub = T.Text(h, "title", "white", "LEFT", "bold"), T.Text(h, "caption", "quiet", "LEFT", "regular")
	h.fee = T.Text(h, "title", "fare", "LEFT", "bold")
	function h.Fit(self, width)
		local fee = self.fee:IsShown() and math.ceil(T.FitWidth(self.fee, self.fee.wuberText or "")) + 1 or 0
		local beside = math.ceil(T.FitWidth(self.name, self.name.wuberText or "")) + 1 + T.Look("gap.usual") + fee <= width
		local high = T.FitPart(self.name, beside and width - fee or width)
		T.PlaceOnce(self.name, "TOPLEFT", self, "TOPLEFT", 0, 0)
		if self.sub:IsShown() then
			T.PlaceOnce(self.sub, "TOPLEFT", self, "TOPLEFT", 0, -(high + 2))
			high = high + 2 + T.FitPart(self.sub, width)
		end
		if fee > 0 then
			local own, corner = T.FitPart(self.fee, beside and fee or width), beside and "TOPRIGHT" or "TOPLEFT"
			self.fee:SetJustifyH(beside and "RIGHT" or "LEFT")
			T.PlaceOnce(self.fee, corner, self, corner, 0, beside and 0 or -(high + 6))
			high = beside and high or high + 6 + own
		end
		self:SetSize(width, math.ceil(high))
		return math.ceil(high)
	end
	return h
end

local function build(card, holder, inner)
	local sh = { card = card, nth = card.nth or 0, holder = holder, inner = inner, rows = {}, data = {}, low = {},
		page = card.page ~= nil, st = { mode = "list", water = 0, food = 0 }, fees = { order = KitMod.ReadPrice(), again = KitMod.ReadPrice() },
		said = {} } -- (said[Mage key] = KitMod.ReadPrice: the fee on that name in the list)
	local c = T.Column(holder, { pad = 0, gap = "gap.usual" })
	sh.column = c
	-- the list
	sh.listBox = c:Add(CreateFrame("Frame", nil, c.body))
	sh.listBox:SetSize(inner, 1)
	sh.list = T.Column(sh.listBox, { pad = 0, gap = LINE })
	if sh.page then
		sh.hero = sh.list:Add(listHero(sh.list.body))
		sh.empty, sh.lead = sh.hero.title, sh.hero.line
	else
		sh.empty = words(sh.list, "sub", "quiet")
	end
	-- the order screen
	sh.headBox = c:Add(sheetHead(c.body))
	sh.head, sh.headSub, sh.price = sh.headBox.name, sh.headBox.sub, sh.headBox.fee
	local g
	sh.kinds, g = Con.Group(sh, c.body)
	c:Add(sh.kinds)
	kindRow(sh, g, "water")
	kindRow(sh, g, "food")
	sh.oldMage = words(c, "sub", "quiet")
	sh.cap = words(c, "caption", "quiet")
	-- how the order stands
	local says = T.Column(c.body, { gap = 2 })
	sh.says, sh.status, sh.title = says, words(says, "body", "white", "bold"), words(says, "caption", "quiet")
	sh.face = CardMod.Courier(c.body, FACE)
	c:Row({ sh.face, says }, { fill = says, gap = "gap.big" })
	sh.goods = {}
	for i = 1, most() do
		local row = { pic = Con.ItemPic(c.body, SMALL), text = T.Text(c.body, "sub", "white", "LEFT", "medium") }
		sh.goods[i] = row
		c:Row({ row.pic, row.text }, { fill = row.text })
	end
	sh.innTip = words(c, "sub", "quiet")
	sh.track = c:Add(CreateFrame("Frame", nil, c.body))
	sh.track:SetSize(inner, 1)
	sh.strip = W.Mod("UI.Eats.Handover").Buyer(sh)
	holder.wuberStrip = sh.strip
	-- the foot: why nothing was ordered, and the one button of the page
	sh.promise = words(c, "caption", "quiet")
	sh.note = T.Text(c.body, "sub", "warn", "LEFT", "medium")
	sh.strip.noteLine = sh.note
	sh.order = button(c, "primary", T.Look("main.h"), false)
	sh.cancel = button(c, "ghost", 34, false) -- (3.0.0: small and quiet. Whoever clicks the biggest thing there is must not take the order back)
	sh.others = button(c, "primary", T.Look("main.h"), false)
	table.insert(sh.low, 1, sh.note)
	sh.change = button(c, "dark", T.Look("main.h"), false) -- (over Order, which stays where it is when this one comes or goes)
	sh.low[#sh.low + 1] = sh.change
	sh.low[#sh.low + 1] = sh.order
	sh.low[#sh.low + 1] = sh.cancel
	sh.low[#sh.low + 1] = sh.others
	if not sh.page then for _, part in ipairs(sh.low) do c:Add(part) end end
	-- More
	sh.more = T.Pill(c.body, WORDS.more, "dark", 72, 24)
	c:Row({ sh.more })
	kindMore(sh, c, "water")
	kindMore(sh, c, "food")
	return sh
end

-- The names keep their places for as long as the list is open: beacons come all the time, and a name must not change under the
-- mouse. A new Mage goes to the end. A Mage who stopped goes, and the names under it move up; but while the mouse is on that name or on
-- one under it, it stays, pale and not to be ordered from (sh.kept), until the mouse leaves.
-- sh.names: the Mages' keys as they stand, { key, ... } (nil: not open, the next drawing sorts them)
local function inPlace(sh, list)
	local here, old, order, known = {}, sh.names, {}, {}
	sh.came = nil
	for _, m in ipairs(list) do here[m.id] = m end
	if not (old and sh.holder:IsVisible()) then -- just opened: who has what was chosen first
		old, sh.came = {}, true
		for _, first in ipairs({ true, false }) do
			for _, m in ipairs(list) do if m.has == first then old[#old + 1] = m.id end end
		end
	end
	local under = 0 -- the lowest name the mouse is on
	for i, r in ipairs(sh.rows) do if r:IsVisible() and r:IsMouseOver() then under = i end end
	sh.kept = nil
	for i, key in ipairs(old) do
		if here[key] or i <= under then
			order[#order + 1], known[key] = key, true
			sh.kept = sh.kept or not here[key] or nil
		end
	end
	for _, m in ipairs(list) do if not known[m.id] then order[#order + 1] = m.id end end
	sh.names = order
	return order, here
end

-- How the page's picture stands over the names: chosen when the list opens (or gets its first name, or loses its last), and then it stays, so no
-- name moves under the mouse. It takes what the names leave of the page.
local function heroRoom(sh, n)
	local h = sh.hero
	if not h or not (sh.came or (h.names or 0) == 0 or n == 0) then return end
	h.names = n
	local room = (tonumber((sh.card.column:GetHeight())) or 0) - 2 * T.Look("pad.page") - HERO.spare
	if room < 100 then room = HERO.room end
	for i = 1, n do room = room - sh.rows[i].bed:Fit(sh.inner) - LINE end
	room = room - h:Words(sh.inner) - 2 * HERO.gap
	h.beside = room < HERO.least
	h.size = h.beside and HERO.small or math.min(HERO.most, math.floor(room))
	h.over = h.beside and 0 or math.floor((room - h.size) * HERO.rise)
end

-- The fee stands beside Order while every name of the list has the room for both. Where one has not (a long place, a dear fee, a long word for
-- Order) the fees of all of them stand over their Orders, in one column (sh.stack: its width): no row gets a second storey, and all look alike.
local function stackOf(sh, n)
	if sh.came or n == 0 then sh.stack = nil end -- (it stays while the list is open)
	local full, tight, col = sh.inner + (sh.page and 2 * T.Look("pad.card") or 0), sh.stack ~= nil, sh.stack or 0
	for i = 1, n do
		local r = sh.rows[i]
		local fee, order = r.controls[1], r.controls[2]
		if fee.on and order.on then
			local words = T.FitWidth(r.title, r.title.wuberText or "")
			for line in (r.sub.wuberText or ""):gmatch("[^\n]+") do words = math.max(words, T.FitWidth(r.sub, line)) end
			tight = tight or 2 * T.ROW.pad + T.ROW.disc + T.ROW.gap + math.ceil(words) + fee.w + order.w + 2 * T.Look("gap.usual") > full
			col = math.max(col, fee.w, order.w)
		end
	end
	sh.stack = tight and col or nil
end
local function fitRow(sh, r, width)
	local fee, order = r.controls[1], r.controls[2]
	local stacked = sh.stack ~= nil and fee.on and order.on
	if r.stacked ~= (stacked and sh.stack or nil) then r.stacked, r.layout = stacked and sh.stack or nil, r.layout + 1 end
	if not stacked then return r:Fit(width) end
	-- (to the row they are one part, as wide as the widest of the list; the words of a row, three lines or more, are as tall as the two)
	local w, h = order.w, fee.h
	fee.on, order.w = false, sh.stack
	local high = r:Fit(width)
	fee.on, order.w = true, w
	if order.drops then -- (not even one of them fits beside the longest word: as the row does it by itself)
		r.layout = r.layout + 1
		return r:Fit(width)
	end
	-- (the fee on the line of the name, on its first if it has two)
	local right, top = -T.ROW.pad, math.floor(-(select(5, r.title:GetPoint(1))) + T.DrawnSize(T.ROW.title) / 2 + 1 - fee.h / 2)
	top = math.min(top, high - order.h - h - 4) -- (few words: a low row)
	fee.frame:SetJustifyH("RIGHT")
	fee.frame:SetWidth(sh.stack)
	T.PlaceOnce(fee.frame, "TOPRIGHT", r, "TOPRIGHT", right, -top)
	T.PlaceOnce(order.frame, "TOPRIGHT", r, "TOPRIGHT", right, -(top + h))
	return high
end

-- One Mage of the list, drawn as a driver is on Ride home: no box, a letter on a disc, the name with the place and what they bring under it, the
-- fee in its column, and Order. The row and its button do the same: they open this Mage's order screen, and nothing is ordered yet.
local function nameRow(sh, i)
	local r = sh.rows[i]
	if r then return r end
	-- (on the page the row is wider than the words over it by its own edge at both sides: the letter begins where they begin, the button ends there)
	local bed, out = CreateFrame("Frame", nil, sh.list.body), sh.page and T.Look("pad.card") or 0
	r = T.ItemRow(bed, { left = "avatar", right = { "price", "button" }, mod = Mod })
	r.bed, r.wuberOn, bed.Again = bed, bed, sh.redraw -- (its button asks for another width)
	r:SetPoint("TOPLEFT", bed, "TOPLEFT", -out, 0)
	function bed.Fit(self, width)
		local high = fitRow(sh, r, width + 2 * out)
		self:SetSize(width, high)
		return high
	end
	sh.list:Add(bed)
	sh.rows[i], r.label, r.item = r, r.title, {}
	if i > 1 then
		r.line = T.Line(r, "hair")
		r.line:SetPoint("BOTTOMLEFT", r, "TOPLEFT", T.Look("pad.card") + T.ROW.disc + T.ROW.gap, 2) -- (in the middle of the gap)
		r.line:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", -T.Look("pad.card"), 2)
	end
	r.surface:SetShown(false)
	local function lit() r.surface:SetShown(r:IsMouseOver() == true) end
	r:HookScript("OnEnter", lit)
	r:HookScript("OnHide", function() r.surface:SetShown(false) end)
	r:HookScript("OnLeave", function() -- (a name that stood on only for the mouse can go too)
		lit()
		if sh.kept then W.After(0, function() if sh.kept then sh.redraw() end end) end
	end)
	r.onClick = function() UI.Act(Mod, r.pick.act, r.pick.arg) end
	return r
end

local function paintList(sh, d)
	local on = d.view == "list"
	sh.listBox:SetShown(on)
	if not on then
		for _, r in ipairs(sh.rows) do r.bed:Hide() end
		sh.names, sh.kept = nil, nil
		return
	end
	-- (there is always a line over the names: they would move when it came or went)
	setWords(sh.empty, d.head)
	if sh.lead then
		setWords(sh.lead, d.lead)
		sh.lead:SetShown(d.lead ~= nil)
	end
	local order, here = inPlace(sh, d.mages)
	sh.shownMages = {}
	for i, key in ipairs(order) do
		local r, m = nameRow(sh, i), here[key]
		local it = r.item
		sh.shownMages[i] = m
		if r.key ~= key then -- (a click that began on the one before is not for this one)
			r:Clean()
			r.key = key
		end
		if m then
			sh.said[key] = sh.said[key] or KitMod.ReadPrice()
			sh.said[key].Say(key, m.fee)
			it.title, it.who, it.sub, it.price, it.offer = m.name, m.name, m.sub, m.price, m.pick
			r.pick = m.pick
			it.off, it.tip = nil, WORDS.promise
		else -- (pale: the act says that this Mage is gone)
			it.off, it.tip = true, WORDS.gone
		end
		r:Set(it)
		r.bed:Show()
	end
	for i = #order + 1, #sh.rows do
		sh.rows[i].bed:Hide()
		sh.rows[i].key = nil
	end
	stackOf(sh, #order)
	heroRoom(sh, #order)
end

local function paintKind(sh, k, kind)
	local step = sh[kind .. "Step"]
	setWords(sh[kind .. "Rank"], k and k.name)
	setWords(sh[kind .. "Sub"], k and k.caption)
	sh[kind .. "Edge"]:SetShown(k ~= nil and k.caption ~= nil)
	step:SetShown(k ~= nil)
	sh[kind .. "Pic"]:Set(k and k.icon)
	if k then
		step.val:SetText(tostring(k.n))
		step.sub:Offer(k.less, Mod)
		step.add:Offer(k.add, Mod)
	end
	setWords(sh[kind .. "Head"], k and k.head)
	sh[kind .. "Stronger"]:Offer(k and k.stronger, Mod)
	sh[kind .. "Weaker"]:Offer(k and k.weaker, Mod)
end

-- an offer of goods as the button keeps it: the same goods are the same table, so a click that has begun is not lost to a redraw; and a button that
-- says something else than a moment ago is known (Hands; the fee: sayFees)
local function saysWhat(arg)
	local parts = { tostring(arg.key) }
	for _, r in ipairs(arg.rows) do parts[#parts + 1] = tostring(r.item) .. "x" .. tostring(r.stacks) end
	return table.concat(parts, " ")
end
local function steady(sh, name, offer)
	local says = offer and saysWhat(offer.arg) or nil
	sh.offered = sh.offered or {}
	local last = sh.offered[name]
	Hands.Shown(name .. sh.nth, says, sh.mine or name == "order" and last == nil)
	if not offer then sh.offered[name] = nil return nil end
	if last and last.says == says then offer.arg.rows = last.rows else sh.offered[name] = { says = says, rows = offer.arg.rows } end
	sh.offered[name].arg = offer.arg
	return offer
end

-- the fees that the order screen and "Order again" say now, to what was read of them (KitMod.ReadPrice). Only what is on the screen can be read. "Order again"
-- begins with the fee that was paid: a dearer one counts only after it has stood there.
local function sayFees(sh)
	local fees = sh.fees
	if sh.holder:IsVisible() ~= true then return end
	if sh.cameAt == KitMod.now() then -- (what is on the page when it opens counts at once, a dearer fee than the one read before has to be read)
		fees.order.Pick(nil, sh.hidAt)
		fees.again.Pick(nil, sh.hidAt)
	end
	local m, again = sh.mage, sh.offered.again
	again = again and again.arg
	fees.order.Say(m and m.id, m and m.fee) -- (beside the Mage's name, with or without Order under it)
	if again and fees.of ~= again.of then
		fees.of, fees.again = again.of, KitMod.ReadPrice()
		fees.again.Say(again.key, again.paid)
	end
	fees.again.Say(again and again.key, again and again.fee)
end

local function paint(sh, d, ride)
	paintList(sh, d)
	local m, o = d.mage, d.view == "status"
	sh.mage = m
	setWords(sh.head, m and m.name)
	setWords(sh.headSub, m and m.sub)
	setWords(sh.price, m and m.price)
	sh.headBox:SetShown(m ~= nil)
	sh.kinds:SetShown(m ~= nil)
	paintKind(sh, d.water, "water")
	paintKind(sh, d.food, "food")
	setWords(sh.oldMage, d.old)
	setWords(sh.cap, d.cap)
	setWords(sh.promise, d.promise)
	sh.more:Offer(d.moreBtn, Mod)
	sh.change:Offer(d.change, Mod)
	setWords(sh.status, d.line)
	setWords(sh.title, d.title)
	sh.says:SetShown(o)
	sh.face:Be(o and d.art == "way" and "way" or nil)
	for i, row in ipairs(sh.goods) do
		local it = d.goods and d.goods[i]
		row.pic:Set(it and it.icon)
		setWords(row.text, it and it.text)
	end
	setWords(sh.innTip, d.inn)
	local tall = trackHeight(sh.track, sh.inner)
	sh.track:SetShown(o and tall > 0)
	if o and tall > 0 then sh.track:SetHeight(math.max(1, tall - 8)) end -- (without the gap under it)
	W.Mod("UI.Eats.Handover").PaintBuyer(sh, o and d.id or nil, ride)
	setWords(sh.note, d.note)
	sh.order:Offer(steady(sh, "order", d.order), Mod)
	sh.cancel:Offer(d.cancel, Mod)
	sh.others:Offer((not sh.strip.again:IsShown() or sh.strip.again.inactive) and d.others or nil, Mod) -- ("Order again" is a way on already, when it can be clicked)
	sayFees(sh)
	sh.mine = nil
end
-- [end]

-- The way back: from a Mage's page to the list of the Mages, however it was opened (true: the order screen stays open); an order that ended is put away
local function goBack(sh)
	local st, o = sh.st, Eats.MyOrder()
	Mod.Say(nil)
	if st.mode == "sheet" and not (o and (o.state == "waiting" or o.state == "accepted" or o.id ~= st.dismissed)) then
		st.mode, st.more, st.changing, st.fromList = "list", false, st.fromList == "chosen" or nil, nil
		sh.mine = true
		return true
	end
	if o and o.state ~= "waiting" and o.state ~= "accepted" and o.id ~= st.dismissed then
		st.dismissed = o.id
		if #listed() == 0 then sh.card.isOpen = false end
	end
	st.mode, st.more, st.changing = "list", false, nil
end

local function make(card, holder, inner)
	local sh = build(card, holder, inner)
	card.shop, shops[sh.nth] = sh, sh
	sh.total = function() return sh.st.water + sh.st.food end
	sh.goBack = function() return goBack(sh) end
	sh.redraw = function() if type(Eats.RefreshCard) == "function" then Eats.Safe("shop-again", Eats.RefreshCard) end end
	sh.steady = function(name, offer) return steady(sh, name, offer) end
	holder:HookScript("OnHide", function() sh.hidAt, sh.names = KitMod.now(), nil end) -- (names: the list is sorted anew when it opens again)
	holder:HookScript("OnShow", function()
		sh.cameAt = KitMod.now()
		if sh.offered then sayFees(sh) end
	end)
	return sh
end

-- Eats.ShopDraw(card, holder, inner[, ride]) -> the height the buyer's screens take in holder (0: nothing). ride: a ride is on
function Eats.ShopDraw(card, holder, inner, ride)
	local sh = card.shop or make(card, holder, inner)
	local st = sh.st
	st.card = sh.nth
	local d = Mod.Data(st, sh.data)
	if d.gone then -- (what was chosen goes with the player to the next Mage)
		st.mode, st.changing, st.note, st.why = "list", st.water + st.food > 0 or nil, d.note, "mage"
		d = Mod.Data(st, d)
	elseif d.view == "sheet" then
		-- what this Mage does not have is not chosen
		for _, kind in ipairs({ "water", "food" }) do
			if d[kind] then st[kind .. "Id"] = d[kind].id else st[kind], st[kind .. "Id"] = 0, nil end
		end
	elseif d.view == "list" then st.mode = "list" end
	paint(sh, d, ride)
	if d.wait and not sh.counts then -- (the seconds on Order, until it can be pressed again)
		sh.counts = true
		W.After(1, function()
			sh.counts = nil
			sh.redraw()
		end)
	end
	return holder:Fit(inner)
end

-- a loading screen is over: whether an order can go out from here (out of the instance: the line about it goes)
W.On("PLAYER_ENTERING_WORLD", function()
	if not W.InInstance() then over("instance") end
	if Eats.IsOn() and type(Eats.RefreshCard) == "function" then Eats.Safe("shop-place", Eats.RefreshCard) end
end)
-- the fight is over: "After combat" goes
W.On("PLAYER_REGEN_ENABLED", function() over("combat") end)

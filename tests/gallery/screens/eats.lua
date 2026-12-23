-- Rider: the Wuber Eats card on Ride home (UI/Eats/Card.lua), what it holds (Shop, Console, Handover: the slot line's) and the map of an
-- order on its way (UI/Eats/Tracker.lua). The Mages, the order and the positions are made up.
local ORGRIMMAR = 1454
local MAGES = {
	{ key = "mia-demo", name = "Miarosalind", map = ORGRIMMAR, sameZone = true, water = 20, food = 20, fee = 1500, rank = 12,
		maxWater = 7, maxFood = 7, readyWater = 64, readyFood = 20, age = 2 },
	{ key = "tal-demo", name = "Talvenorith", map = 1453, sameZone = false, water = "r", food = 0, fee = 25000, rank = 3, age = 9 },
	{ key = "low-demo", name = "Bramwell", map = ORGRIMMAR, sameZone = true, water = 0, food = 20, fee = 1000, rank = 1,
		maxWater = 0, maxFood = 4, readyWater = 0, readyFood = 20, age = 5 },
	-- as long as names and fees get
	{ key = "mom-demo", name = "Mommagwomwen", map = 1424, sameZone = false, water = 20, food = 20, fee = 125075, rank = 6, age = 1 },
	{ key = "wom-demo", name = "Wommelgrumwa", map = 1424, sameZone = false, water = 20, food = 20, fee = 125075, rank = 5, age = 2 },
	{ key = "ham-demo", name = "Hammerdwomma", map = 1424, sameZone = false, water = 0, food = 20, fee = 125075, rank = 4, age = 3 },
}
-- one of the game's longest zone names (the fake game knows no zone in German or Russian)
local FOOTHILLS = { deDE = "Vorgebirge des H\195\188gellands", ruRU = "\208\159\209\128\208\181\208\180\208\179\208\190\209\128\209\140\209\143 \208\165\208\184\208\187\209\129\208\177\209\128\208\176\208\180\208\176" }
local WARES = { { item = 8078, stacks = 2 }, { item = 8076, stacks = 1 } }

local function order(state, more)
	local o = { id = "demo", role = "buyer", state = state, mage = "mia-demo", mageName = "Miarosalind", rows = WARES, fee = 1500, at = 0, acceptedAt = 0 }
	for k, v in pairs(more or {}) do o[k] = v end
	return o
end
local function offer(state, more)
	local o = { id = "demo", role = "mage", state = state, buyer = "bea-demo", buyerName = "Beatrix", map = ORGRIMMAR, level = 37, rows = WARES, fee = 5000, at = 1, acceptedAt = 0 }
	for k, v in pairs(more or {}) do o[k] = v end
	return o
end

-- g.data: mages (which of them are heard), order (mine, or the Mage's: offer), pin (Eats.PinView's answer), and what else the engine says
local function data(g)
	local E, d = g.W.Eats, g.data or {}
	local W, says = g.W, d.says or {}
	W.SetAdvanced(d.simple ~= true)
	if d.long then W.Mod("Eats.Order").zoneName = function() return FOOTHILLS[g.env.GetLocale()] or "Hillsbrad Foothills" end end
	local heard = {}
	for i, n in ipairs(d.mages or {}) do heard[i] = MAGES[n] end
	local function say(name, value) E[name] = function() return value end end
	say("CardState", "on") say("IsOn", true) say("State", "on")
	say("Couriers", heard) say("AskMages", false)
	say("IsMage", d.mage == true) say("SignedUp", d.mage == true and d.first ~= true) say("Delivering", d.delivering == true)
	say("MyOrder", d.order) say("SilentText", nil) say("MyLevel", 60) say("IsResting", false)
	say("Offers", d.offer and { d.offer } or {}) say("ActiveOrder", d.offer and d.offer.state == "accepted" and d.offer or nil)
	say("Fee", 5000) say("InviteBlock", "grouped") say("HasScrollReady", false)
	E.Stock = function() return { water = 40, food = 20, byHand = false, rows = { { id = 8078, kind = "water", count = 40 }, { id = 8076, kind = "food", count = 20 } } } end
	E.CanMake = function(kind) if d.noSpell then return 0 end return kind == "water" and 7 or 6 end
	say("CanDeliver", d.noSpell ~= true)
	if d.pin then
		say("PinView", d.pin)
		say("TrackLine", nil) say("EstimateText", nil) say("FindLines", nil)
		E.TrackJoke = function() return nil, nil end
	end
	for name, value in pairs(says) do
		if type(value) == "function" then E[name] = function(...) return value(W, ...) end else say(name, value) end
	end
end

local function card(g)
	local home = g.UI.state.screens.home
	return home.content.wuberEatsCard or home.eatsCard
end
local function press(part)
	return function(g) g.click(card(g)[part]) end
end
local function fight(g)
	g.w:enterCombat(g.c)
	g.wait(0.2)
	g.click(card(g).orderWater)
end
-- the Mage's map stands under the console: Ride home scrolled to its lowest line
local function toMap(part)
	return function(g)
		local tr = card(g).conHolder.wuberEatsConsole.track.wuberEatsTrack
		g.c:scrollIntoView(tr[part])
		g.wait(1)
	end
end
local function list(g) g.W.Eats.OpenOrder(nil) end

local PIN = { state = "shown", map = ORGRIMMAR, x = 0.62, y = 0.42, alpha = 1 }
local ESTIMATE = function(W) return W.Lf("About %d yards. About %d min (a guess).", 240, 2) end
local NEAR = function(W) return nil, W.L["Your Mage is nearby. Try to look like the one who ordered water."] end
local function find(W)
	return W.Lf("%s is near %s in %s", "Beatrix", "Razor Hill", "Durotar"), W.Lf("About %d yards southeast. About %d min (a guess).", 777, 2)
end
local LINE = { "A Mage can bring you food and water." }

return {
	id = "eats",
	title = "Wuber Eats",
	side = "rider",
	name = "Pip Rider",
	class = "PRIEST",
	files = { "UI/Eats/Card.lua", "UI/Eats/Tracker.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Ride") end,
	frame = card,
	data = data,
	states = {
		{ id = "one", title = "one Mage delivering", data = { mages = { 1 } }, shows = { LINE[1], { "Miarosalind", part = true }, "Order water", "Order food" } },
		{ id = "many", title = "three Mages", data = { mages = { 1, 2, 3 } }, shows = { LINE[1], "See all", "Order water", "Order food" } },
		{ id = "food", title = "only food on offer", data = { mages = { 3 } }, shows = { LINE[1], "Order food" } },
		{ id = "silent", title = "orders are not getting through", data = { mages = { 1 }, says = { SilentText = function(W) return W.L["Orders aren't getting through on this client"] end } },
			shows = { "Orders aren't getting through on this client", "Order water" } },
		{ id = "silent_none", title = "the same, no Mage around", data = { says = { SilentText = function(W) return W.L["Orders aren't getting through on this client"] end } },
			shows = { "Orders aren't getting through on this client" } },
		{ id = "fight", title = "Order pressed in a fight", data = { mages = { 1 } }, after = fight, shows = { "Order food", "After combat" } },
		{ id = "simple", title = "the simple view, from the mark", data = { mages = { 1 }, simple = true }, views = { "folded" }, after = list, shows = { "Back" } },
		{ id = "list", title = "the Mages, after Order water", data = { mages = { 1, 2, 3 } }, after = press("orderWater"), shows = { "Back", { "Miarosalind", part = true }, { "Talvenorith", part = true }, { "Bramwell", part = true } } },
		{ id = "names", title = "three long names and zones", data = { mages = { 4, 5, 6 }, long = true }, after = press("orderWater"),
			shows = { "Back", { "Mommagwomwen", part = true }, { "Wommelgrumwa", part = true }, { "Hammerdwomma", part = true } } },
		{ id = "sheet", title = "ordering", data = { mages = { 1 } }, after = press("orderWater"), shows = { "Back" } },
		{ id = "waiting", title = "waiting for the Mage's answer", data = { mages = { 1 }, order = order("waiting") }, shows = { "Cancel" } },
		{ id = "coming", title = "on the way, the Mage on the map", data = { mages = { 1 }, order = order("accepted"), pin = PIN, says = { EstimateText = ESTIMATE } },
			shows = { { "About %d yards. About %d min (a guess).", part = true } } },
		{ id = "edge", title = "on the way, further off than the map shows", data = { mages = { 1 }, order = order("accepted"), pin = { state = "shown", map = ORGRIMMAR, x = 0.6, y = 0.02, alpha = 1 },
			says = { EstimateText = ESTIMATE } }, shows = { { "About %d yards. About %d min (a guess).", part = true } } },
		{ id = "near", title = "nearly there", data = { mages = { 1 }, order = order("accepted"), pin = { state = "shown", map = ORGRIMMAR, x = 0.5, y = 0.66, alpha = 1 },
			says = { EstimateText = function(W) return W.Lf("About %d yards. About %d min (a guess).", 25, 1) end, TrackJoke = NEAR } },
			shows = { "Your Mage is nearby. Try to look like the one who ordered water." } },
		{ id = "faded", title = "not heard for a while", data = { mages = { 1 }, order = order("accepted"),
			pin = { state = "faded", map = ORGRIMMAR, x = 0.62, y = 0.42, alpha = 0.5 }, says = { TrackLine = function(W) return W.Lf("Last seen %s ago", W.Lf("%d sec", 70)) end, EstimateText = ESTIMATE } },
			shows = { "Last seen %s ago" } },
		{ id = "lost", title = "the position stopped arriving", data = { mages = { 1 }, order = order("accepted"), pin = { state = "hidden" },
			says = { TrackLine = function(W) return W.L["Your Mage's position stopped arriving."] end } }, shows = { "Your Mage's position stopped arriving." } },
		{ id = "zone", title = "in another zone", data = { mages = { 1 }, order = order("accepted"), pin = { state = "zone" },
			says = { TrackLine = function(W) return W.Lf("Your Mage is in %s", "Undercity") end } }, shows = { "Your Mage is in %s", "I got it" } },
		{ id = "boat", title = "somewhere without a map", data = { mages = { 1 }, order = order("accepted"), pin = { state = "none" },
			says = { TrackLine = function(W) return W.L["Your Mage is somewhere without a map. Probably a boat."] end } }, shows = { "Your Mage is somewhere without a map. Probably a boat." } },
		{ id = "declined", title = "the Mage said no", data = { mages = { 1 }, order = order("declined") }, shows = { "Back", "%s declined the order" } },
		{ id = "delivered", title = "delivered", data = { mages = { 1 }, order = order("delivered") }, shows = { "Back", "Delivered" } },
		{ id = "mage", title = "a Mage who has not signed up", data = { mage = true, first = true }, shows = { "Deliver it with Wuber Eats: riders order from you, and you set your own fee.", "Start delivering" } },
		{ id = "mage_nospell", title = "a Mage with no spell to conjure", data = { mage = true, noSpell = true },
			shows = { "Start delivering", "Learn Conjure Water or Conjure Food to deliver." } },
		{ id = "console", title = "delivering", data = { mage = true, delivering = true }, shows = { "Delivering: on", "Fee per order" } },
		{ id = "offer", title = "an order to answer", data = { mage = true, delivering = true, offer = offer("waiting") }, shows = { "Accept", "Decline" } },
		{ id = "buyer", title = "the Mage's buyer on the map", after = toMap("estimate"), data = { mage = true, delivering = true, offer = offer("accepted"), pin = PIN,
			says = { EstimateText = function(W) return W.Lf("About %d yards. About %d min (a guess).", 240, 2) end } }, shows = { { "About %d yards. About %d min (a guess).", part = true } } },
		{ id = "buyer_zone", title = "the buyer in another zone", after = toMap("status"), data = { mage = true, delivering = true, offer = offer("accepted"),
			pin = { state = "zone" }, says = { FindLines = find } }, shows = { "%s is near %s in %s" } },
		{ id = "buyer_none", title = "the buyer's position is not shared", after = toMap("status"), data = { mage = true, delivering = true, offer = offer("accepted", { acceptedAt = -60 }), pin = { state = "none" } },
			shows = { "Position not shared by the game here" } },
	},
	allow = {
		-- (Ride home's list scrolls, and the card is higher or lower with each state and language: these are the lines that come to stand at its edge)
		{ kind = "clipped", state = "many,silent,list,names,sheet,waiting,lost,zone,boat,console,offer,buyer_zone,buyer_none", words = { "No drivers online", "Drivers show up here the moment they go online. Fares from %s.", "Tell me when a driver opens", "More" },
			reason = "what Ride home shows under the card crosses the lower edge of its list, which scrolls" },
		{ kind = "clipped", state = "sheet", words = { "Your Mage comes to you. Your spot is shared with them until the order ends." }, reason = "the promise under Order crosses the lower edge of Ride home's list, which scrolls; Order itself is whole" },
		{ kind = "clipped", state = "coming,edge,near,faded", words = { "Your Mage is nearby. Try to look like the one who ordered water.", "Type %s", "Cancel" },
			reason = "an order on its way is higher than the narrow window: it crosses the lower edge of Ride home's list, which scrolls" },
		{ kind = "clipped", state = "boat", locale = "zhCN", words = { "Cancel" }, reason = "an order on its way is higher than the narrow window in Chinese: Cancel comes to stand on the lower edge of Ride home's list, which scrolls" },
		{ kind = "missing", state = "sheet", locale = "zhCN", key = '^"\232\191\148\229\155\158" missing$', known = "today's Ride home: in Chinese the order screen is 28 higher than its list, which opens at Order, so Back is one turn of the wheel up. The branch slots-eats draws this screen anew and must take this entry out" },
		{ kind = "clipped", state = "buyer,buyer_zone,buyer_none", locale = "deDE,ruRU,zhCN", words = { "More", "Accepted. The buyer is waiting for you.", "About %d yards. About %d min (a guess).", "About %d yards southeast. About %d min (a guess)." },
			reason = "the Mage's console is higher than the window: these scenes are scrolled down to the map, and a line stands at an edge of Ride home's list" },
	},
}

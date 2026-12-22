-- "Places right now", "What riders want" and the console's lines about them as plain data and named actions
-- (Wuber/UI/Driver/Demand.lua, Mod.Data and the other ...Data functions, Mod.Acts): every state, with the window never
-- built; then beside what today's screens draw, so that no word is lost when they are drawn anew.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local BOARD = "Open and busy summon drivers Wuber hears right now, plus riders waiting in their lines and asks heard in the last hour. Prices are what other open drivers list — your price is always yours."
local ALL = "See all places Wuber hears right now and in the last hour."
local START = "Start taking riders: Wuber shows you on riders' maps, answers whispers and invites people who ask."
local NOBODY = "No driver heard there right now"
local WIDE, NARROW = { wide = true }, { wide = false }

-- a Warlock in Undercity, never open; o.places: the summary of the places heard, o.demand: the riders' bounties
-- o.real: the engine's own reads, no stubs
local function world(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = o.simple, locale = o.locale, languageOn = o.locale and true or nil, saved = o.saved })
	w:advance(15)
	local W = a.W
	if o.real then return w, a, W, W.Mod("UI.Driver.Demand") end
	local s = { places = o.places or {}, demand = o.demand or {}, here = "Undercity" }
	W.DriverList.PlaceSummary = function() return s.places end -- stub: the real one is made from beacons (tests/driverlist/place_board_test.lua plays it)
	W.Bounty.Demand = function() return s.demand end -- stub: the real one is made from bounties heard over the channel
	W.DestHere = function() return s.here end -- stub: the driver walks without a map
	W.BusyZones.Summary = function() return s.asked end -- stub: the riders heard in the last 10 minutes
	return w, a, W, W.Mod("UI.Driver.Demand"), s
end
local function place(name, status, o)
	local e = { place = name, status = status, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 0 }
	for k, v in pairs(o or {}) do e[k] = v end
	return e
end
-- one place of each kind, in the engine's order
local function mixed()
	return {
		place("Gadgetzan", "nodriver", { bountyRiders = 3, bountyLow = 5000, bountyHigh = 10000, bountyNewest = 120 }),
		place("Thunder Bluff", "busy", { drivers = 2, waiting = 5, lo = 20000, hi = 30000 }),
		place("Undercity", "open", { drivers = 1, askedHour = 4, lo = 7500, hi = 7500 }),
		place("Everlook", "nodriver", { askedHour = 2 }),
		place("Kargath", "crowded", { drivers = 7 }),
	}
end
local function byId(items)
	local out = {}
	for _, it in ipairs(items) do
		ok(it.id ~= nil and out[it.id] == nil, "an id of its own: " .. tostring(it.id))
		out[it.id] = it
	end
	return out
end
local function ids(items)
	local out = {}
	for i, it in ipairs(items) do out[i] = it.id end
	return table.concat(out, ", ")
end
-- words, numbers, true or false, and tables of those; never one of the engine's own tables
local function plain(v, engine, path)
	local kind = type(v)
	if kind == "table" then
		ok(getmetatable(v) == nil, path .. ": no metatable")
		ok(not engine[v], path .. ": not the engine's table")
		for k, x in pairs(v) do plain(x, engine, path .. "." .. tostring(k)) end
	else
		ok(kind == "string" or kind == "number" or kind == "boolean", path .. " is a " .. kind)
	end
end
local function dump(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local byName = {}
	for k, x in pairs(v) do byName[tostring(k)] = x end
	for i, k in ipairs(keys) do out[i] = k .. "=" .. dump(byName[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

test("v3 places: the page says each kind of place, its numbers and its button", function()
	local w, a, W, Mod = world({ places = mixed() })
	local d = Mod.Data()
	eq(d.title, "Places right now")
	eq(d.sub, "Where riders are waiting or asking")
	eq(d.foot, "Shows places your Wuber heard right now and in the last hour. Prices are what other open drivers list — your price is always yours.")
	eq(d.empty, nil) eq(d.note, nil) eq(d.count, 5)
	eq(ids(d.items), "Gadgetzan, Thunder Bluff, Undercity, Everlook, Kargath", "the engine's order")
	local by = byId(d.items)
	local function says(id, word, tone, sub)
		eq(by[id].word, word, id) eq(by[id].tone, tone, id) eq(by[id].sub, sub, id) eq(by[id].full, sub, id)
		eq(by[id].tipText, BOARD, id)
	end
	says("Gadgetzan", "No driver", "glow", "0 drivers · 3 riders wish · wish 50s–1g · newest 2 min ago")
	says("Thunder Bluff", "Busy", "amber", "2 drivers · 5 waiting · 2g–3g")
	says("Undercity", "Open", "teal", "1 driver · 4 asked this hour · 75s")
	says("Everlook", "No driver", "glow", "0 drivers · 2 asked this hour")
	says("Kargath", "Crowded", "muted", "7 drivers · 0 waiting")
	-- where I stand: Serve it; elsewhere: Go there
	eq(by.Undercity.title, "Undercity (you are here)")
	eq(by.Undercity.here, true)
	eq(by.Undercity.offer.label, "Serve it") eq(by.Undercity.offer.act, "serve") eq(by.Undercity.offer.arg, "Undercity")
	eq(by.Undercity.offer.tip, "Opens your price and place with Undercity chosen. Your price stays yours.")
	eq(by.Kargath.title, "Kargath") eq(by.Kargath.here, false)
	eq(by.Kargath.offer.label, "Go there") eq(by.Kargath.offer.act, "travel") eq(by.Kargath.offer.arg, "Kargath")
	eq(by.Kargath.offer.tip, "Travel to Kargath first. Wuber summons riders to where you stand.")
	T.clean(w)
end)

test("v3 places: a place I summon at has no button, here or a few steps away, and gets it back", function()
	local w, a, W, Mod, s = world({ places = { place("Undercity", "open", { drivers = 1, mine = true }) } })
	local d = Mod.Data()
	eq(d.items[1].mine, true) eq(d.items[1].offer, nil, "nothing to serve") eq(d.items[1].word, "Open")
	eq(d.items[1].title, "Undercity (you are here)")
	s.here = "Kargath"
	Mod.Data(nil, d)
	eq(d.items[1].offer, nil, "nowhere to travel") eq(d.items[1].title, "Undercity")
	s.places = { place("Undercity", "open", { drivers = 1 }) }
	eq(Mod.Data(nil, d).items[1].offer.label, "Go there")
	s.places[1].mine = true
	eq(Mod.Data(nil, d).items[1].offer, nil, "gone again from the same table")
	T.clean(w)
end)

test("v3 places: the three sorts, their chips, at most 12 rows, and the two empty lines", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local d = Mod.Data()
	local labels, on = {}, {}
	for i, ch in ipairs(d.sorts) do
		labels[i], on[i] = ch.offer.label, tostring(ch.on)
		eq(ch.offer.act, "sort") eq(ch.offer.arg, ch.id) eq(ch.offer.tip, "Sort places by this view.")
	end
	eq(table.concat(labels, " | "), "Busy & few drivers | Most waiting | No driver yet")
	eq(table.concat(on, " "), "true false false")
	Mod.Data({ sort = "waiting" }, d)
	eq(d.sorts[2].on, true) eq(d.sorts[1].on, false)
	eq(ids(d.items), "Thunder Bluff, Gadgetzan, Undercity, Everlook, Kargath", "waiting and wishing riders first, then asks")
	Mod.Data({ sort = "nodriver" }, d)
	eq(ids(d.items), "Gadgetzan, Everlook", "only places without a driver") eq(d.count, 2)
	s.places = { place("Kargath", "open", { drivers = 1 }) }
	Mod.Data({ sort = "nodriver" }, d)
	eq(#d.items, 0) eq(d.empty, "Every active place has a driver right now.")
	eq(Mod.Data({ sort = "waiting" }, d).empty, nil, "gone when there is a place")
	s.places = {}
	local none = "No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here."
	eq(Mod.Data({ sort = "nodriver" }, d).empty, none) eq(Mod.Data({}, d).empty, none) eq(d.count, 0)
	for i = 1, 14 do s.places[i] = place("Place " .. i, "open", { drivers = 1 }) end
	Mod.Data({}, d)
	eq(d.count, 12) eq(#d.items, 12) eq(d.items[12].id, "Place 12")
	T.clean(w)
end)

test("v3 places: the travel note, from the page's memory", function()
	local w, a, W, Mod = world({ places = mixed() })
	eq(Mod.Data({ note = "Kargath" }).note, "Travel to Kargath first. Wuber summons riders to where you stand.")
	eq(Mod.Data({ note = "" }).note, nil)
	eq(Mod.Data(Mod.page).note, nil)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The sheet and the console
---------------------------------------------------------------------------

test("v3 places: What riders want, five at most, and which one I stand at", function()
	local demand = {
		{ place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 120 },
		{ place = "Undercity", riders = 1, low = 7500, high = 7500, newest = 30 },
		{ place = "Everlook", riders = 1 }, { place = "Ratchet", riders = 2, newest = 60 },
		{ place = "Moonglade", riders = 1 }, { place = "Tarren Mill", riders = 1 }, { place = "Bad", riders = 0 },
	}
	local w, a, W, Mod, s = world({ demand = demand })
	local d = Mod.SheetData()
	eq(d.title, "What riders want") eq(d.sub, "Places nobody summons to right now")
	eq(d.foot, "A bounty is a wish, not a payment: riders still pay your fare. Wuber never moves gold.")
	eq(ids(d.items), "Gadgetzan, Ratchet, Undercity, Everlook, Moonglade") eq(d.count, 5) eq(d.empty, nil)
	local by = byId(d.items)
	eq(by.Gadgetzan.sub, "3 riders · 50s–1g · newest 2 min ago") eq(by.Undercity.sub, "1 rider · 75s · newest just now")
	eq(by.Everlook.sub, "1 rider")
	eq(by.Gadgetzan.tipText, "Riders pinned a bounty for this place: nobody summons there right now. A bounty is a wish, not a payment: they still pay your fare.")
	for _, it in ipairs(d.items) do eq(it.offer.label, "Serve it") eq(it.offer.act, "serve") eq(it.offer.arg, it.id) end
	eq(by.Undercity.here, true) eq(by.Gadgetzan.here, false, "its button is quiet")
	eq(by.Undercity.offer.tip, "Opens your price and place with Undercity chosen. Riders who wanted it hear you serve it.")
	-- (the click asks where I stand and says why not: a reason written when it was drawn would still refuse me on arrival)
	for _, it in ipairs(d.items) do eq(it.offer.off, nil, it.id) end
	eq(by.Gadgetzan.offer.tip, "Go there to serve them. Wuber summons riders to where you stand.")
	s.here = "Gadgetzan"
	Mod.SheetData(nil, d)
	by = byId(d.items)
	eq(by.Gadgetzan.here, true) eq(by.Undercity.here, false, "once I left")
	s.demand = {}
	Mod.SheetData(nil, d)
	eq(d.count, 0) eq(#d.items, 0) eq(d.empty, "Nobody is asking for a place right now.")
	s.demand = demand
	W.Drive.opts().watchBounty = false
	eq(Mod.SheetData(nil, d).count, 0, "the setting off: none")
	T.clean(w)
end)

test("v3 places: the bounty line, only in Advanced on one pane, with how many more", function()
	local w, a, W, Mod, s = world({ demand = { { place = "Gadgetzan", riders = 3 }, { place = "Ratchet", riders = 1 }, { place = "Everlook", riders = 1 } } })
	W.SetAdvanced(true)
	local d = Mod.LineData(NARROW)
	eq(d.offer.label, "3 riders want Gadgetzan · +2 more") eq(d.offer.act, "openWanted") eq(d.title, "What riders want")
	eq(d.offer.tip, "Riders pinned bounties for places nobody summons to right now. Tap to see them all and serve one.")
	eq(Mod.LineData(WIDE), nil, "two panes: the card has it")
	W.SetAdvanced(false)
	eq(Mod.LineData(NARROW), nil, "Simple")
	W.SetAdvanced(true)
	s.demand = { { place = "Ratchet", riders = 1 } }
	eq(Mod.LineData(NARROW, d).offer.label, "1 rider wants Ratchet")
	s.demand = {}
	eq(Mod.LineData(NARROW, d), nil)
	T.clean(w)
end)

test("v3 places: riders looking, in each of its forms, and never with a rider in the queue", function()
	local w, a, W, Mod, s = world()
	W.Drive.IsOpen = function() return true end -- stub: open, so that "where to drive now" has nothing to say
	local queue = {}
	W.Drive.Sorted = function() return queue end -- stub: the riders on the page
	eq(Mod.HintData(), nil, "nobody heard")
	local function say(asking, checking, zones, capped)
		s.asked = { riders = asking + checking, asking = asking, checking = checking, zones = zones or {}, capped = capped or false }
		local d = Mod.HintData(NARROW)
		eq(d.kind, "looking") eq(d.title, "Riders looking") ok(d.tipText:find("each counted once", 1, true), d.tipText)
		return table.concat({ d.text, d.second or "-", d.third or "-" }, " | ")
	end
	eq(say(1, 0), "1 rider asked for a summon in the last 10 minutes | - | -")
	eq(say(3, 0, { { zone = "Orgrimmar", riders = 2 } }), "3 riders asked for a summon in the last 10 minutes | 2 of them to Orgrimmar | -")
	eq(say(3, 2, { { zone = "Orgrimmar", riders = 2 } }), "3 riders asked for a summon in the last 10 minutes | 2 of them to Orgrimmar | 2 Wuber players checked for drivers")
	eq(say(3, 1), "3 riders asked for a summon in the last 10 minutes | 1 Wuber player checked for drivers | -")
	eq(say(0, 1), "1 Wuber player checked for drivers | - | -")
	local cap = W.BusyZones.MAX
	eq(say(cap, 0, nil, true), cap .. "+ riders asked for a summon in the last 10 minutes | - | -")
	eq(say(0, cap, nil, true), cap .. "+ Wuber players checked for drivers | - | -")
	ok(Mod.HintData(WIDE), "on two panes too")
	queue[1] = { name = "Bob Stone", key = "bob stone" }
	eq(Mod.HintData(NARROW), nil, "a rider in the queue")
	queue[1] = nil
	W.Drive.Mode = function() return "raid" end -- stub: raid summons
	W.Driver.kit.RaidMode = function() return true end -- stub: the same, asked by the page
	eq(Mod.HintData(NARROW), nil, "raid summons")
	T.clean(w)
end)

test("v3 places: where to drive now takes that line's place, and says nothing twice", function()
	local w, a, W, Mod, s = world({ demand = { { place = "Gadgetzan", riders = 2, newest = 240 } } })
	W.SetAdvanced(false)
	s.asked = { riders = 1, asking = 1, checking = 0, zones = {}, capped = false }
	local d = Mod.HintData(NARROW)
	eq(d.kind, "where") eq(d.text, "2 riders want Gadgetzan · newest 4 min ago") eq(d.second, NOBODY) eq(d.third, nil)
	eq(d.title, "Where to drive now") ok(d.tipText:find("riders may have left since", 1, true), d.tipText)
	W.SetAdvanced(true)
	eq(Mod.HintData(NARROW, d).text, "newest 4 min ago", "the bounty line above names the place")
	eq(d.second, NOBODY)
	Mod.HintData(WIDE, d)
	eq(d.kind, "looking", "two panes: the card has it, so the other line shows") eq(d.place, nil)
	s.demand = { { place = "Gadgetzan", riders = 1, newest = 240 } }
	eq(Mod.HintData(NARROW, d).kind, "looking", "one rider is not enough")
	s.demand[1].riders = 2
	W.ChannelNote = function() return "off", "kept" end -- stub: Wuber is not on its channel
	eq(Mod.HintData(NARROW, d).kind, "looking", "it hears nobody then")
	W.ChannelNote = function() end
	eq(Mod.HintData(NARROW, d).kind, "where")
	W.drivers["zed driver"] = { key = "zed driver", name = "Zed Driver", state = "busy", dest = "Gadgetzan" }
	eq(Mod.HintData(NARROW, d).kind, "looking", "a driver heard busy there")
	W.drivers["zed driver"] = nil
	W.Drive.IsOpen = function() return true end -- stub: open
	eq(Mod.HintData(NARROW, d).kind, "looking", "open myself")
	T.clean(w)
end)

test("v3 places: the pill under the riders, in each of its forms", function()
	local w, a, W, Mod, s = world()
	eq(Mod.PillData(NARROW), nil, "nothing heard")
	local function pill(e)
		s.places = { e }
		local d = Mod.PillData(NARROW)
		eq(d.offer.act, "openPlaces") eq(d.offer.arg, nil) eq(d.offer.tip, BOARD) eq(d.title, "Places right now")
		return d.offer.label .. " | " .. d.tone
	end
	eq(pill(place("Gadgetzan", "nodriver", { bountyRiders = 1 })), "Places · Gadgetzan: 1 rider wishes | glow")
	eq(pill(place("Undercity", "busy", { drivers = 2, waiting = 5 })), "Places · Undercity: 2 drivers, 5 waiting | amber")
	eq(pill(place("Undercity", "open", { drivers = 1, askedHour = 4 })), "Places · Undercity: 1 driver, 4 asked this hour | teal")
	eq(pill(place("Undercity", "crowded", { drivers = 7 })), "Places · Undercity: 7 drivers | muted")
	eq(Mod.PillData(WIDE), nil, "two panes: the card")
	T.clean(w)
end)

test("v3 places: the card of the side pane, two places and See all", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	eq(Mod.CardData(NARROW), nil, "one pane: the pill")
	local d = Mod.CardData(WIDE)
	eq(d.title, "Places right now") eq(d.tipText, BOARD)
	eq(d.all.label, "See all") eq(d.all.act, "openPlaces") eq(d.all.tip, ALL)
	eq(ids(d.items), "Gadgetzan, Thunder Bluff") eq(d.count, 2)
	eq(d.items[1].sub, "3 riders wish · wish 50s–1g · newest 2 min ago", "short on the card")
	eq(d.items[1].full, "0 drivers · 3 riders wish · wish 50s–1g · newest 2 min ago", "whole in the tooltip")
	eq(d.items[1].offer.label, "No driver") eq(d.items[1].offer.act, "see") eq(d.items[1].here, false) eq(d.items[1].offer.arg, "Gadgetzan")
	eq(d.items[1].offer.tip, "Travel to Gadgetzan first. Wuber summons riders to where you stand.")
	s.here = "Thunder Bluff"
	Mod.CardData(WIDE, d)
	eq(d.items[2].offer.label, "Serve it") eq(d.items[2].offer.act, "serve") eq(d.items[2].here, true, "the strong button")
	eq(d.items[2].offer.tip, "Opens your price and place with Thunder Bluff chosen. Riders who wanted it hear you serve it.")
	s.places[2].mine = true
	Mod.CardData(WIDE, d)
	eq(d.items[2].offer.label, "Busy", "mine: its status word") eq(d.items[2].mine, true) eq(d.items[2].here, false, "and a quiet button, as today")
	eq(d.items[2].offer.act, "openPlaces") eq(d.items[2].offer.arg, nil)
	eq(d.items[2].offer.tip, ALL)
	s.places = {}
	eq(Mod.CardData(WIDE, d), nil)
	T.clean(w)
end)

test("v3 places: the row of Your business counts busy, else wanted places", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local d = Mod.BusinessData()
	eq(d.value, "1 busy") eq(d.tone, "amber")
	eq(d.offer.label, "Places") eq(d.offer.act, "openPlaces")
	eq(d.offer.tip, "Where riders are waiting or asking right now, how many drivers are open, and going prices.")
	s.places = { place("Gadgetzan", "nodriver", { bountyRiders = 1 }), place("Everlook", "nodriver", { askedHour = 1 }) }
	Mod.BusinessData(nil, d)
	eq(d.value, "2 wanted") eq(d.tone, "glow")
	s.places = { place("Undercity", "open", { drivers = 1 }) }
	Mod.BusinessData(nil, d)
	eq(d.value, nil) eq(d.tone, "muted")
	T.clean(w)
end)

test("v3 places: helpers, raid summons, Mages and other classes see none of the places", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local D, DR = W.Driver, W.Drive
	local none = "No busy places heard in the last hour. Leave Wuber open while you play and active spots will show here."
	local function seen()
		local n = (Mod.PillData(NARROW) and 1 or 0) + (Mod.CardData(WIDE) and 1 or 0) + (Mod.BusinessData() and 1 or 0)
		local d = Mod.Data()
		if d.count == 0 then eq(d.empty, none) end
		return n + (d.count > 0 and 1 or 0)
	end
	eq(seen(), 4, "a Warlock driver sees all four")
	local role, mode, mage, lock = D.Role, DR.Mode, W.Eats.IsMage, W.IsWarlock
	D.Role = function() return "helper" end eq(seen(), 0, "a helper") D.Role = role
	DR.Mode = function() return "raid" end eq(seen(), 0, "raid summons") DR.Mode = mode
	W.Eats.IsMage = function() return true end eq(seen(), 0, "a Mage") W.Eats.IsMage = mage
	W.IsWarlock = function() return false end eq(seen(), 0, "another class") W.IsWarlock = lock
	eq(seen(), 4, "back")
	T.clean(w)
end)

test("v3 places: a client with its own font gets a short dash in prices", function()
	for loc, sep in pairs({ ruRU = "-", deDE = "–" }) do
		local w, a, W, Mod = world({ locale = loc, places = mixed(), demand = { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000 } } })
		eq(W.Locale.Code(), loc)
		local range = W.Money(5000) .. sep .. W.Money(10000)
		ok(Mod.Data().items[1].sub:find(range, 1, true), loc .. " page: " .. Mod.Data().items[1].sub)
		ok(Mod.SheetData().items[1].sub:find(range, 1, true), loc .. " sheet: " .. Mod.SheetData().items[1].sub)
		eq(Mod.Data().items[1].id, "Gadgetzan", "the id stays the English name") eq(Mod.Data().items[1].offer.arg, "Gadgetzan")
		T.clean(w)
	end
end)

test("v3 places: a Russian, Korean or Chinese client that chose English keeps its font, and the short dash", function()
	for _, loc in ipairs({ "ruRU", "koKR", "zhCN" }) do
		local w, a, W, Mod, s = world({ locale = loc, saved = { Wuber = { showEnglish = true } }, places = mixed(),
			demand = { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000 } } })
		eq(W.Locale.Code(), "enUS", loc)
		local old = Mod.Range(s.demand[1])
		eq(old, "50s-1g", loc .. ": today's words")
		for name, d in pairs({ Data = Mod.Data(), SheetData = Mod.SheetData(), CardData = Mod.CardData(WIDE) }) do
			ok(d.items[1].sub:find(old, 1, true), loc .. " " .. name .. ": " .. d.items[1].sub)
		end
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- The promises of plain data
---------------------------------------------------------------------------

test("v3 places: data is plain, sends and saves nothing, builds no window and answers the same twice", function()
	local w, a, W, Mod, s = world({ places = mixed(), demand = { { place = "Gadgetzan", riders = 3, low = 5000, newest = 60 }, { place = "Undercity", riders = 1 } } })
	W.SetAdvanced(true)
	s.asked = { riders = 3, asking = 2, checking = 1, zones = { { zone = "Orgrimmar", riders = 2 } }, capped = false }
	w:advance(2)
	local engine = { [s.places] = true, [s.demand] = true, [s.asked] = true, [W.db] = true }
	for _, e in ipairs(s.places) do engine[e] = true end
	for _, e in ipairs(s.demand) do engine[e] = true end
	local sent, saved = #w.addonLog, dump(W.db)
	local n = 0
	for _, name in ipairs({ "Data", "SheetData", "LineData", "HintData", "PillData", "CardData", "BusinessData", "WantedData", "WishToastData", "LookingToastData" }) do
		for _, arg in ipairs({ NARROW, WIDE }) do
			local d = Mod[name](arg)
			if d then
				n = n + 1
				plain(d, engine, name)
				local first = dump(d)
				eq(Mod[name](arg, d), d, name .. " fills the table it is given")
				eq(dump(d), first, name .. " says the same again")
			end
		end
	end
	ok(n >= 14, "most of them had something to say: " .. n)
	eq(#w.addonLog, sent, "nothing sent") eq(dump(W.db), saved, "nothing saved") eq(W.Driver.ui, nil, "no page built")
	T.clean(w)
end)

test("v3 places: on the engine's own reads too, only what has run out goes, and nothing is sent or saved", function()
	local w, a, W, Mod = world({ real = true })
	W.SetAdvanced(true)
	local Bounty, fac = W.Mod("Net.Bounty"), W.Faction()
	Bounty.heard("Bob Stone", "Bob Stone", "bob stone", { "Gadgetzan", "5000", fac, "30" })
	Bounty.heard("Cal Brown", "Cal Brown", "cal brown", { "Gadgetzan", "10000", fac, "30" })
	Bounty.heard("Ana Smith", "Ana Smith", "ana smith", { "Ratchet", "7500", fac, "30" })
	W.BusyZones.Heard("bea jones", "Everlook")
	w:advance(6)
	W.bounties["Ratchet"]["ana smith"].untilAt = 0 -- (run out since the clock last looked)
	local kept = dump(W.bounties["Gadgetzan"])
	local sent, saved = #w.addonLog, dump(W.db)
	local d = Mod.SheetData()
	eq(ids(d.items), "Gadgetzan") eq(d.items[1].sub, "2 riders · 50s–1g · newest just now")
	local engine = { [W.db] = true, [W.bounties] = true, [W.bounties["Gadgetzan"]] = true }
	for _, e in ipairs(W.DriverList.PlaceSummary()) do engine[e] = true end
	local n = 0
	for _, name in ipairs({ "Data", "SheetData", "LineData", "HintData", "PillData", "CardData", "BusinessData", "WantedData", "LookingToastData" }) do
		for _, arg in ipairs({ NARROW, WIDE }) do
			local one = Mod[name](arg)
			if one then
				n = n + 1
				plain(one, engine, name)
				eq(dump(Mod[name](arg)), dump(one), name .. " says the same again")
			end
		end
	end
	ok(n >= 12, "most of them had something to say: " .. n)
	eq(dump(W.bounties["Gadgetzan"]), kept, "a wish that still counts is untouched")
	eq(#w.addonLog, sent, "nothing sent") eq(dump(W.db), saved, "nothing saved") eq(W.Driver.ui, nil, "no page built")
	T.clean(w)
end)

test("v3 places: a place keeps its table when the order changes, and no old field is left on it", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local d = Mod.Data()
	local was = byId(d.items)
	s.here = "Kargath"
	s.places = { s.places[5], s.places[3], place("Ratchet", "open", { drivers = 1 }), s.places[1] }
	Mod.Data(nil, d)
	eq(ids(d.items), "Kargath, Undercity, Ratchet, Gadgetzan") eq(#d.items, 4)
	for _, it in ipairs(d.items) do
		if it.id ~= "Ratchet" then ok(was[it.id] == it, it.id .. " has its own table") end
		eq(it.offer.arg, it.id, "its button is its own")
		eq(it.offer.label, it.id == "Kargath" and "Serve it" or "Go there")
	end
	eq(dump(Mod.Data(nil, d)), dump(Mod.Data()), "as if made new")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The actions
---------------------------------------------------------------------------

test("v3 places: the actions of the page, the sheet and the console open what they say and send nothing", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local D, Acts = W.Driver, Mod.Acts
	local calls, toasts = {}, {}
	D.ShowSheet = function(name, arg) calls[#calls + 1] = name .. ":" .. tostring(arg and arg.dest) return true end -- stub: which sheet
	D.ShowScreen = function(name, arg) calls[#calls + 1] = name .. ":" .. tostring(arg and arg.notePlace) return true end -- stub: which page
	W.UI.Toast = function(text) toasts[#toasts + 1] = text end -- stub: what is said
	local function last() local c = calls[#calls] calls = {} return c end
	w:advance(2)
	local sent = #w.addonLog
	local price, dest = W.Drive.char().price, W.Drive.char().dest
	eq(Acts.enter({ notePlace = "Kargath" }), true) eq(Mod.page.note, "Kargath")
	eq(Acts.sort("waiting"), true) eq(Mod.page.sort, "waiting")
	local okSort, why = Acts.sort("nonsense")
	eq(okSort, false) eq(why, "unknown") eq(Mod.page.sort, "waiting")
	eq(Acts.enter(), true) eq(Mod.page.note, nil, "a new opening has no note") eq(Mod.page.sort, "waiting", "and keeps the sort")
	eq(Acts.travel("Kargath"), true) eq(Mod.page.note, "Kargath") eq(last(), nil, "only the note")
	ok(Mod.Data(Mod.page).note:find("Travel to Kargath first", 1, true))
	eq(Acts.serve("Undercity"), true) eq(last(), "sheet:Undercity") eq(Mod.page.note, nil, "the note goes")
	local served, whyNot = Acts.serve("Gadgetzan")
	eq(served, false) eq(whyNot, "elsewhere") eq(last(), nil)
	eq(toasts[1], "Go to Gadgetzan to serve them: Wuber summons riders to where you stand")
	eq(Acts.see("Gadgetzan"), true) eq(last(), "places:Gadgetzan")
	eq(Acts.openPlaces(), true) eq(last(), "places:nil")
	eq(Acts.openWanted(), true) eq(last(), "demand:nil")
	eq(#w.addonLog, sent, "nothing sent") eq(W.Drive.char().price, price) eq(W.Drive.char().dest, dest) eq(#toasts, 1)
	T.clean(w)
end)

test("v3 places: a click does what its button said, also when I have walked since it was drawn", function()
	local w, a, W, Mod, s = world({ places = mixed(), demand = { { place = "Gadgetzan", riders = 3 }, { place = "Undercity", riders = 1 } } })
	local D, Acts = W.Driver, Mod.Acts
	local opened, said
	D.ShowSheet = function(name, arg) opened = name .. ":" .. tostring(arg and arg.dest) return true end -- stub: which sheet
	D.ShowScreen = function(name, arg) opened = name .. ":" .. tostring(arg and arg.notePlace) return true end -- stub: which page
	W.UI.Toast = function(text) said = text end -- stub: what is said
	local function click(it)
		opened, said, Mod.page.note = nil, nil, nil
		ok(not it.offer.off, it.id .. ": nothing refuses the click before it is asked")
		return Acts[it.offer.act](it.offer.arg)
	end
	local function drawn(here, name, id)
		s.here = here
		return byId(Mod[name](name == "CardData" and WIDE or nil).items)[id]
	end
	-- drawn in Undercity, clicked in Gadgetzan
	local go, busy, sheet = drawn("Undercity", "Data", "Gadgetzan"), drawn("Undercity", "CardData", "Gadgetzan"), drawn("Undercity", "SheetData", "Gadgetzan")
	eq(go.offer.label, "Go there") eq(busy.offer.label, "No driver") eq(sheet.offer.label, "Serve it")
	s.here = "Gadgetzan"
	eq(click(go), true) eq(opened, nil, "Go there opens nothing") eq(Mod.page.note, nil, "and does not send me where I stand")
	eq(click(busy), true) eq(opened, "places:nil", "the status word opens the page")
	eq(click(sheet), true) eq(opened, "sheet:Gadgetzan", "Serve it works on arrival") eq(said, nil)
	-- drawn in Gadgetzan, clicked in Undercity: Serve it says why not, everywhere
	for _, name in ipairs({ "Data", "CardData", "SheetData" }) do
		local it = drawn("Gadgetzan", name, "Gadgetzan")
		eq(it.offer.label, "Serve it", name)
		s.here = "Undercity"
		local okServe, why = click(it)
		eq(okServe, false, name) eq(why, "elsewhere", name) eq(opened, nil, name) eq(Mod.page.note, nil, name)
		eq(said, "Go to Gadgetzan to serve them: Wuber summons riders to where you stand", name)
	end
	T.clean(w)
end)

test("v3 places: every button of every view names an action there is", function()
	local w, a, W, Mod, s = world({ places = mixed(), demand = { { place = "Gadgetzan", riders = 3 } } })
	W.SetAdvanced(true)
	local n = 0
	local function walk(v)
		if type(v) ~= "table" then return end
		if v.act then n = n + 1 eq(type(Mod.Acts[v.act]), "function", tostring(v.act)) end
		for _, x in pairs(v) do walk(x) end
	end
	for _, arg in ipairs({ NARROW, WIDE }) do
		for _, f in ipairs({ "Data", "SheetData", "LineData", "PillData", "CardData", "BusinessData", "LookingToastData" }) do walk(Mod[f](arg)) end
	end
	ok(n > 15, "buttons found: " .. n)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Beside today's screens
---------------------------------------------------------------------------

test("v3 places: today's page, sheet and card draw the words the data has", function()
	local w, a, W, Mod, s = world({ places = mixed(), demand = { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 120 }, { place = "Undercity", riders = 1 } } })
	local D = W.Driver
	T.openDrive(a)
	D.ShowScreen("places")
	w:advance(1)
	local ps = W.UI.drive.screens.places
	for _, sort in ipairs({ "pressure", "waiting", "nodriver" }) do
		ps.sort = sort
		ps.update()
		local d = Mod.Data({ sort = sort })
		local shown = 0
		for _, r in ipairs(ps.rows) do if r:IsShown() then shown = shown + 1 end end
		eq(shown, d.count, sort)
		for i, it in ipairs(d.items) do
			local r = ps.rows[i]
			eq(r.place.wuberText, it.title) eq(r.sub.wuberText, it.sub)
			eq(r.btn:IsShown() and r.btn.label:GetText() or nil, it.offer and it.offer.label)
		end
		for i, ch in ipairs(d.sorts) do eq(ps.chips[i].label:GetText(), ch.offer.label) eq(ps.chips[i].chosen, ch.on) end
	end
	D.ShowScreen("console")
	D.ShowSheet("demand")
	w:advance(1)
	local sh, d = W.UI.drive.screens.demand, Mod.SheetData()
	for i, it in ipairs(d.items) do
		eq(sh.rows[i].place.wuberText, it.title) eq(sh.rows[i].sub.wuberText, it.sub)
		eq(sh.rows[i].serve.inactive and true or false, not it.here, it.id)
	end
	local host = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	host:SetSize(360, 544)
	local card = D.DemandCard(host, 340)
	for _, here in ipairs({ "Undercity", "Thunder Bluff", "mine" }) do
		if here == "mine" then s.places[2].mine = true else s.here = here end
		card:Update()
		for i, it in ipairs(Mod.CardData(WIDE).items) do
			eq(card.rows[i].place.wuberText, it.title) eq(card.rows[i].sub.wuberText, it.sub) eq(card.rows[i].serve.label:GetText(), it.offer.label)
			eq(card.rows[i].serve.inactive and true or false, not it.here, here .. ": how strong the button is")
		end
	end
	T.clean(w)
end)

test("v3 places: today's console draws the lines and the pill the data has", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local D = W.Driver
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	local wanted = { { place = "Gadgetzan", riders = 2, newest = 240 }, { place = "Ratchet", riders = 1 } }
	local asked = { riders = 4, asking = 3, checking = 1, zones = { { zone = "Orgrimmar", riders = 2 } }, capped = false }
	local function same(what)
		D.RefreshNow()
		eq(D.Wide("console"), false, "one pane")
		local v = D.ui.console
		local line, hint, pill = Mod.LineData(NARROW), Mod.HintData(NARROW), Mod.PillData(NARROW)
		local function words(f, fs) return f and f:IsShown() and fs:IsShown() and fs:GetText() or nil end
		eq(words(v.demand, v.demand and v.demand.text), line and line.offer.label, what .. ": the bounty line")
		eq(words(v.placesPill, v.placesPill.text), pill and pill.offer.label, what .. ": the pill")
		local kind = hint and hint.kind
		eq(words(v.where, v.where and v.where.text), kind == "where" and hint.text or nil, what .. ": where to drive")
		eq(words(v.busy, v.busy and v.busy.text), kind == "looking" and hint.text or nil, what .. ": riders looking")
		if kind == "looking" then
			eq(words(v.busy, v.busy.zone) or words(v.busy, v.busy.checking), hint.second, what)
			eq(words(v.busy, v.busy.zone) and words(v.busy, v.busy.checking) or nil, hint.third, what)
		end
		return kind
	end
	local kinds = {}
	for _, adv in ipairs({ true, false }) do
		W.SetAdvanced(adv)
		W.Driver.Mode = function() return "console" end -- stub: the console, not the welcome page of the Simple view
		for i, sc in ipairs({ {}, { wanted }, { nil, asked }, { wanted, asked } }) do
			s.demand, s.asked = sc[1] or {}, sc[2]
			kinds[same((adv and "Advanced " or "Simple ") .. i) or "none"] = true
		end
	end
	s.places = {}
	same("no places")
	ok(kinds.none and kinds.where and kinds.looking, "all three were drawn")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The notices of a closed window
---------------------------------------------------------------------------

-- the notices with the toast caught: say(fn) runs one and answers what was said, or nil
local function noticeWorld()
	local w, a, W, Mod, s = world()
	local DR = W.Drive
	s.short, s.ready = false, true
	DR.Mode = function() return "sell" end -- stub: selling
	DR.CrewShort = function() return s.short end -- stub: is somebody of the crew missing
	DR.IsCaptain = function() return true end -- stub: my own crew
	DR.on = true
	W.Char().wizard = true
	W.UI.MayOpen = function() return s.ready end -- stub: nothing else is on screen
	local said
	W.UI.Toast = function(text, kind, onClick, direct, button) -- stub: the toast's own drawing has its own tests
		if s.refused then return nil end
		said = { text = text, kind = kind, onClick = onClick, buttons = button.label and { button } or button, frame = {} }
		return said.frame
	end
	local function say(fn)
		said = nil
		fn()
		return said
	end
	return w, a, W, Mod, s, say
end
local function words(said)
	if not said then return "nothing" end
	local out = { said.text, said.kind, tostring(said.frame.tip) }
	for _, b in ipairs(said.buttons) do out[#out + 1] = b.label .. ": " .. b.tip end
	return table.concat(out, " | ")
end

test("v3 places: the closed crew's notice says and counts as today's does, in every state of its caps", function()
	local w, a, W, Mod, s, say = noticeWorld()
	local t = W.Num(a.env.time())
	s.demand = { { place = "Gadgetzan", riders = 3 }, { place = "Ratchet", riders = 2 }, { place = "Everlook", riders = 1 } }
	local cases = {
		{ id = "first", said = "Gadgetzan" },
		{ id = "one a while ago", at = { t - 700 }, by = { gadgetzan = t - 700 }, said = "Ratchet" },
		{ id = "both said", at = { t - 700, t - 650 }, by = { gadgetzan = t - 700, ratchet = t - 650 } },
		{ id = "three this hour", at = { t - 3000, t - 2000, t - 1000 }, by = {} },
		{ id = "an hour later", at = { t - 3700, t - 3650, t - 3601 }, by = { gadgetzan = t - 3700 }, said = "Gadgetzan" },
		{ id = "the clock was put back", at = { t + 9000, t + 9000, t + 9000 }, by = { gadgetzan = t + 9000 }, said = "Gadgetzan" },
	}
	for _, c in ipairs(cases) do
		local function saved() return c.at and { at = { unpack(c.at) }, byPlace = (function() local o = {} for k, v in pairs(c.by) do o[k] = v end return o end)() } or nil end
		W.db.drive.wishToast = saved()
		local old = words(say(Mod.maybeCrewWishToast))
		local oldSaved = dump(W.db.drive.wishToast)
		W.db.drive.wishToast = saved()
		local d = Mod.WishToastData()
		eq(d and d.place, c.said, c.id)
		eq(words(say(Mod.Acts.tellWish)), old, c.id)
		eq(dump(W.db.drive.wishToast), oldSaved, c.id .. ": what is saved")
	end
	W.db.drive.wishToast = nil
	eq(words(say(Mod.Acts.tellWish)), "3 riders want Gadgetzan | ask | Click to open your driver console. | Open my shift: " .. START)
	T.clean(w)
end)

test("v3 places: the closed crew's notice stays quiet when it must, and a held one is not counted", function()
	local w, a, W, Mod, s, say = noticeWorld()
	local DR = W.Drive
	s.demand = { { place = "Gadgetzan", riders = 2 } }
	W.db.drive.wishToast = nil
	local function quiet(what)
		eq(Mod.WishToastData(), nil, what)
		local okSaid, why = Mod.Acts.tellWish()
		eq(okSaid, false, what) eq(why, "nothing", what)
	end
	local function with(tbl, key, value, what)
		local was = tbl[key]
		tbl[key] = value
		quiet(what)
		tbl[key] = was
		ok(Mod.WishToastData(), "after " .. what)
	end
	ok(Mod.WishToastData(), "it has something to say")
	with(DR, "IsOpen", function() return true end, "open")
	with(DR, "on", false, "driving off")
	with(DR, "Mode", function() return "raid" end, "raid summons")
	with(s, "short", true, "the crew is short")
	with(DR, "IsWarlock", function() return false end, "no Warlock")
	with(DR, "IsCaptain", function() return false end, "in another's crew")
	with(W, "NewsHeldInside", function() return true end, "in an instance")
	with(W, "InCombat", function() return true end, "in a fight")
	with(DR.opts(), "watchBounty", false, "the setting is off")
	with(s, "demand", { { place = "Gadgetzan", riders = 1 } }, "one rider")
	for _, key in ipairs({ "ready", "refused" }) do
		s.ready, s.refused = key ~= "ready", key == "refused"
		local okSaid, why = Mod.Acts.tellWish()
		eq(okSaid, false) eq(why, "held") eq(W.db.drive.wishToast, nil, "not counted")
	end
	T.clean(w)
end)

test("v3 places: the riders looking notice says and counts as today's does, in every state of its caps", function()
	local w, a, W, Mod, s, say = noticeWorld()
	local t = W.Num(a.env.time())
	local HOUR, DAY = 3600, 86400
	local four = { { place = "Gadgetzan", riders = 4 }, { place = "Ratchet", riders = 3 }, { place = "Everlook", riders = 2 }, { place = "Moonglade", riders = 1 } }
	local cases = {
		{ id = "first", said = true },
		{ id = "an hour ago", lt = { at = { t - HOUR }, notNow = 1 } },
		{ id = "three hours ago", lt = { at = { t - 3 * HOUR }, notNow = 1 }, said = true },
		{ id = "twice today", lt = { at = { t - 9 * HOUR, t - 3 * HOUR } } },
		{ id = "yesterday", lt = { at = { t - DAY - 60, t - 3 * HOUR } }, said = true },
		{ id = "hushed for a week", lt = { at = {}, notNow = 0, quietUntil = t + DAY } },
		{ id = "the week is over", lt = { at = {}, notNow = 2, quietUntil = t - 1 }, said = true },
		{ id = "a quiet time that cannot be", lt = { at = {}, notNow = 1, quietUntil = t + 30 * DAY }, said = true },
		{ id = "a wish note just now", wt = { at = { t - 300 }, byPlace = {} } },
		{ id = "a wish note 11 minutes ago", wt = { at = { t - 660 }, byPlace = {} }, said = true },
	}
	for _, setUp in ipairs({ true, false }) do
		W.Char().wizard, W.Char().welcomed = setUp, setUp
		if not setUp then W.Char().rank = nil end
		for _, demand in ipairs({ four, {} }) do
			s.demand = demand
			s.asked = #demand == 0 and { riders = 2, asking = 0, checking = 2, zones = {}, byKey = { ["bob stone"] = "", ["cal brown"] = "" }, ageByKey = {} } or nil
			for _, c in ipairs(cases) do
				local function set()
					local lt = c.lt
					W.db.drive.lookingToast = lt and { at = { unpack(lt.at) }, notNow = lt.notNow, quietUntil = lt.quietUntil } or nil
					W.db.drive.wishToast = c.wt
				end
				set()
				local old = words(say(Mod.maybeRidersLookingToast))
				local oldSaved = dump(W.db.drive.lookingToast)
				set()
				eq(Mod.LookingToastData() ~= nil, c.said == true, c.id)
				eq(words(say(Mod.Acts.tellLooking)), old, c.id)
				eq(dump(W.db.drive.lookingToast), oldSaved, c.id .. ": what is saved")
				eq(old ~= "nothing", c.said == true, c.id .. ": today's")
			end
		end
	end
	W.db.drive.lookingToast, W.db.drive.wishToast = nil, nil
	eq(words(say(Mod.Acts.tellLooking)), "2 riders are looking for a ride. Nobody is open. | offer | Click to open Wuber. | See how: Sell summons: your driver console, crew, messages and earnings (Warlocks and their crews). | Not now: Hide this card.")
	W.Char().wizard = true
	W.db.drive.lookingToast, s.demand, s.asked = nil, four, nil
	eq(words(say(Mod.Acts.tellLooking)), "Drivers wanted: Gadgetzan (4), Ratchet (3), Everlook (2) and 1 more. Nobody is open there. | offer | Click to open your driver console. | Open up: " .. START .. " | Not now: Hide this card.")
	T.clean(w)
end)

test("v3 places: the notices' buttons: open the shift, refused in a fight, and Not now twice is quiet for a week", function()
	local w, a, W, Mod, s, say = noticeWorld()
	local D, Acts = W.Driver, Mod.Acts
	local opened, shown = 0, {}
	D.SetOnline = function(on) if on then opened = opened + 1 end return true end -- stub: opening for real needs the crew here
	W.UI.Toggle = function() end -- stub: the window
	W.UI.Show = function(name) shown[#shown + 1] = name end -- stub
	W.UI.ShowDrive = function(name) shown[#shown + 1] = name end -- stub
	s.demand = { { place = "Gadgetzan", riders = 2 } }
	W.db.drive.lookingToast, W.db.drive.wishToast = nil, nil
	local said = say(Acts.tellLooking)
	said.buttons[2].fn()
	eq(W.db.drive.lookingToast.notNow, 1)
	said.buttons[1].fn()
	eq(opened, 1, "Open up opens the shift") eq(W.db.drive.lookingToast.notNow, 0, "and forgets the Not now")
	eq(Acts.openShift(), true) eq(opened, 2)
	eq(Acts.notNow(), true) eq(Acts.notNow(), true)
	ok(W.db.drive.lookingToast.quietUntil > W.Num(a.env.time()) + 6 * 86400, "a week")
	eq(Mod.LookingToastData(), nil)
	eq(Acts.lookingConsole(), true) eq(Acts.openConsole(), true) eq(Acts.seeHow(), true)
	eq(table.concat(shown, " "), "console console drive console")
	W.InCombat = function() return true end -- stub: a fight
	local toastText
	W.UI.Toast = function(text) toastText = text end -- stub
	local okOpen, why = Acts.openShift()
	eq(okOpen, false) eq(why, "fight") eq(opened, 2) eq(toastText, "Opening works after the fight")
	T.clean(w)
end)

test("v3 places: the minimap's line and the Drive tab's mark", function()
	local w, a, W, Mod, s = noticeWorld()
	eq(Mod.WantedData(), nil)
	s.demand = { { place = "Gadgetzan", riders = 2 } }
	local d = Mod.WantedData()
	eq(d.riders, 2) eq(d.line, "Drivers wanted: Gadgetzan (2). Nobody is open there.")
	s.demand, s.asked = {}, { riders = 2, asking = 0, checking = 2, zones = {}, byKey = { ["bob stone"] = "", ["cal brown"] = "" }, ageByKey = {} }
	eq(Mod.WantedData(nil, d).line, "Drivers wanted: 2 riders asked, nobody is open.")
	eq(Mod.WantedData({ drivers = {} }).riders, 2, "with the list handed over")
	W.db.ridersWaiting = false
	eq(Mod.WantedData(), nil, "the setting is off")
	T.clean(w)
end)

-- Version 3, UI.Driver.Sheets: Mod.Data for every sheet and what the acts do, with the window never built.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(o)
	o = o or {}
	local w = T.newWorld({ locale = o.locale })
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	W.SetAdvanced(o.simple ~= true)
	DR.customers = {}
	local Mod = W.Mod("UI.Driver.Sheets")
	local said = {}
	W.UI.Toast = function(words, kind) said[#said + 1] = tostring(kind) .. ": " .. tostring(words) end
	local function rider(c)
		c.name = c.name or "Dan Rider"
		c.key = c.key or c.name:lower()
		for k, v in pairs({ state = "joined", source = "whisper", at = 953, price = 5000, paid = 0, order = 1 }) do if c[k] == nil then c[k] = v end end
		DR.customers[c.key] = c
		return c
	end
	local function act(name, arg) return W.UI.Act(Mod, name, arg) end
	return { w = w, a = a, W = W, DR = DR, D = D, Mod = Mod, said = said, rider = rider, act = act,
		data = function(view, arg) arg = arg or {} arg.view = view return Mod.Data(arg) end,
		menu = function() return Mod.Data(Mod.Kept.menu) end }
end
-- notes every call of these engine functions; they answer what `answers` says
local function watch(g, answers)
	local calls = {}
	for name, answer in pairs(answers) do
		g.DR[name] = function(...)
			calls[#calls + 1] = name .. "(" .. tostring((...)) .. ")"
			calls[name] = { ... }
			if type(answer) == "function" then return answer(...) end
			return answer
		end
	end
	return calls
end
local function ids(d)
	local out = {}
	for _, it in ipairs(d.items) do out[#out + 1] = it.id end
	return table.concat(out, " ")
end
local function item(d, id) for _, it in ipairs(d.items) do if it.id == id then return it end end end
local function form(more)
	local f = { price = "50s", mode = "here", place = "", also = "", name = "" }
	for k, v in pairs(more or {}) do f[k] = v end
	return f
end

---------------------------------------------------------------------------
-- Price and place
---------------------------------------------------------------------------

test("v3 sheets data: the boxes start with what is saved, or with the place somebody wants", function()
	local g = driver()
	local c = g.W.Char()
	c.price, c.dest, c.destWords, c.service = 12500, "Ratchet", "rat", "Anita's Taxi"
	local f = g.data("form")
	eq(table.concat({ f.price, f.mode, f.place, f.also, f.name }, "|"), g.W.Money(12500) .. "|choose|Ratchet|rat|Anita's Taxi")
	f = g.data("form", { dest = "Undercity" })
	eq(table.concat({ f.mode, f.place, f.also }, "|"), "choose|Undercity|", "another place does not keep the first one's words")
	eq(g.data("form", { dest = "Ratchet" }).also, "rat", "the same place does")
	c.dest = ""
	eq(g.data("form").mode, "here")
	T.clean(g.w)
end)

test("v3 sheets data: the price sheet says what is wrong with a price or a name, and Save says it too", function()
	local g = driver()
	local W = g.W
	W.Char().price = 10000
	local d = g.data("price", { form = form({ price = "1g" }) })
	eq(d.lessOff, W.Lf("Wuber's lowest fare is %s", W.Money(W.MIN_PRICE)), "the - says it, at the lowest fare") eq(d.priceNote, nil, "nothing is wrong: no words")
	eq(d.ok, true) eq(d.save.off, nil)
	d = g.data("price", { form = form({ price = "nonsense" }) })
	eq(d.priceNote, "Type it like 1g, 1g 50s or 2g") eq(d.noteTone, "warn") eq(d.ok, false) eq(d.save.off, d.priceNote)
	d = g.data("price", { form = form({ price = "10s" }) })
	ok(d.priceNote:find("it'll be", 1, true)) eq(d.ok, true, "too low is not wrong: it is lifted")
	W.SpamReason = function(name) return name == "cheap gold" and "gold" or nil end
	d = g.data("price", { form = form({ name = "cheap gold" }) })
	ok(d.why:find("looks like spam", 1, true)) eq(d.ok, false) eq(d.save.off, d.why)
	T.clean(g.w)
end)

test("v3 sheets data: the lowest fare of version 3 is 1g, and WUBER HOUR is said beside the price that comes back", function()
	local g = driver()
	local W, DR = g.W, g.DR
	W.MIN_PRICE = 10000
	W.Char().price = 5000
	eq(g.data("form").price, W.Money(10000), "an old 50s price opens as 1g")
	local d = g.data("price", { form = form({ price = "70s" }) })
	ok(d.priceNote:find(W.Money(10000), 1, true) and d.priceNote:find("it'll be", 1, true), d.priceNote)
	g.act("savePrice", form({ price = "70s" }))
	eq(W.Char().price, 10000, "saved as 1g")
	eq(d.hour, nil, "no WUBER HOUR now")
	W.Char().price = 15000
	DR.WuberHourActive = function() return true end
	DR.EffectivePrice = function() return 6700 end
	d = g.data("price", { form = form({ price = "1g 50s" }) })
	eq(d.hour, "WUBER HOUR · " .. W.Money(6700))
	eq(g.data("form").price, W.Money(15000), "the box keeps the own price")
	g.act("savePrice", form({ price = W.Money(15000) }))
	eq(W.Char().price, 15000, "the hour's fare is never saved as the own price")
	T.clean(g.w)
end)

test("v3 sheets data: a saved price under today's lowest stays when nobody changed the box", function()
	local g = driver()
	-- (a crew member's price is the captain's, who may drive with an older Wuber: the engine leaves it at 50s then)
	local c = g.W.Char()
	g.DR.char = function() return c end
	c.price = 5000
	g.W.MIN_PRICE = 10000
	local calls = watch(g, { SetPrice = true, SetDest = true })
	local d = g.data("price", { form = form({ price = g.W.Money(5000) }) })
	ok(not (d.priceNote or ""):find("it'll be", 1, true), d.priceNote)
	eq(g.act("savePrice", form({ price = g.W.Money(5000) })), true)
	eq(calls.SetPrice, nil, "a fare the crew agreed on is not lifted behind their back")
	T.clean(g.w)
end)

test("v3 sheets data: where riders are summoned to: here, a place with hits, or two places at once", function()
	local g = driver()
	local W, D = g.W, g.D
	local d = g.data("price", { form = form() })
	eq(d.spot.title, "Undercity", "the place is said by its name") eq(d.spot.sub, "Where I stand") eq(d.choose, false) eq(d.also, nil) eq(#d.hits, 0)
	d = g.data("price", { form = form({ mode = "choose", place = "ea", query = "ea" }) })
	eq(d.spot.title, "Choose a place", "\"ea\" is no place yet") eq(d.choose, true) ok(d.also ~= nil) ok(#d.hits >= 1 and #d.hits <= 3, "one to three hits") eq(d.hits[1].place ~= nil, true)
	eq(d.spot.sub, nil) eq(d.market, nil, "nothing about drivers in \"ea\"")
	eq(g.data("price", { form = form({ mode = "choose", place = "" }) }).spot.sub, W.L["Leave it empty to use where you stand."], "an empty box says what that means")
	D.MarketText = function(place) return "drivers in " .. tostring(place) end
	eq(g.data("price", { form = form({ mode = "choose", place = "ratchet", query = "ratchet" }) }).market, "drivers in ratchet", "a whole name does")
	D.Stations = function() return { { place = "Undercity" }, { place = "Orgrimmar" } } end
	d = g.data("price", { form = form({ mode = "choose", place = "Ratchet" }) })
	eq(d.multiSub, "Right now: Undercity · Orgrimmar") eq(d.choose, false) eq(d.toLabel, nil) eq(d.spot, nil, "no place to change")
	local calls = watch(g, { SetDest = true })
	eq(g.act("savePrice", form({ mode = "choose", place = "Ratchet" })), true)
	eq(#calls, 0, "with two places Save leaves the place alone")
	W.SetAdvanced(false)
	D.Stations = function() return {} end
	d = g.data("price", { form = form({ mode = "choose", place = "" }) })
	eq(d.also, nil) eq(d.service, nil, "simple: neither the other words nor the name")
	T.clean(g.w)
end)

test("v3 sheets acts: Save saves what the boxes say, once, and nothing when something is wrong", function()
	local g = driver()
	local W = g.W
	local c = W.Char()
	c.price, c.dest = 5000, "Ratchet"
	local calls = watch(g, { SetPrice = true, SetDest = true, SetService = true })
	eq(g.act("savePrice", form({ price = "nonsense", place = "Undercity", mode = "choose" })), false)
	eq(#calls, 0, "nothing was saved")
	eq(g.act("savePrice", form({ price = "1g 50s", mode = "choose", place = "Undercity", also = "uc", name = "Taxi" })), true)
	eq(table.concat(calls, " "), "SetPrice(15000) SetDest(Undercity) SetService(Taxi)")
	eq(c.destWords, "uc")
	eq(g.act("savePrice", form({ price = "10s" })), true)
	eq(calls.SetPrice[1], W.MIN_PRICE, "too low: lifted") ok(g.said[1]:find("lowest fare", 1, true), "and said")
	eq(calls.SetDest[1], "", "where I stand")
	T.clean(g.w)
end)

test("v3 sheets acts: a refused name keeps the sheet and its reason, until the name is another", function()
	local g = driver()
	watch(g, { SetPrice = true, SetDest = true, SetService = function() return false, "too long" end })
	local saved, why = g.act("savePrice", form({ name = "Taxi" }))
	eq(saved, false) eq(why, "name")
	eq(g.data("price", { form = form({ name = "Taxi" }) }).why, "Name not saved: too long")
	eq(g.data("price", { form = form({ name = "Tax" }) }).why, nil, "typed on: gone")
	g.act("openPrice")
	eq(g.data("price", { form = form({ name = "Taxi" }) }).why, nil, "opened again: gone")
	T.clean(g.w)
end)

---------------------------------------------------------------------------
-- Pick summoners
---------------------------------------------------------------------------

local function raid(g, locks)
	g.DR.RaidWarlocks = function() return locks end
	g.order = {}
	g.DR.Summoners = function() return g.order end
	g.DR.offers = {}
end
local function lock(d, key) for _, r in ipairs(d.rows) do if r.key == key then return r end end end

test("v3 sheets data: a Warlock's order, answer, shards and whether they have Wuber", function()
	local g = driver()
	raid(g, { { key = "vex shade", name = "Vex Shade", app = true, shards = 3 }, { key = "nyla dusk", name = "Nyla Dusk", app = false, shards = 0 } })
	g.order = { "nyla dusk" }
	local d = g.data("summoners")
	eq(d.rows[1].me, true, "me first") eq(d.rows[1].switch.on, false) eq(d.rows[1].switch.arg.on, true)
	local vex, nyla = lock(d, "vex shade"), lock(d, "nyla dusk")
	eq(vex.sub, "3 shards") eq(vex.without, nil) eq(vex.switch.on, false)
	eq(nyla.sub, "summons first · 0 shards") eq(nyla.subTone, "warn") eq(nyla.without, "no Wuber") eq(nyla.n, 1) eq(nyla.switch.on, true) eq(nyla.switch.arg.on, false)
	g.DR.offers = { ["vex shade"] = { state = "waiting" } }
	vex = lock(g.data("summoners"), "vex shade")
	eq(vex.sub, "waiting for a yes · 3 shards") eq(vex.switch.on, true)
	g.DR.offers = { ["vex shade"] = { state = "no" } }
	eq(lock(g.data("summoners"), "vex shade").sub, "said no · 3 shards")
	T.clean(g.w)
end)

test("v3 sheets acts: a tick asks a Warlock with Wuber, adds one without, and does nothing when the row had changed", function()
	local g = driver()
	local locks = { { key = "vex shade", name = "Vex Shade", app = true, shards = 3 }, { key = "nyla dusk", name = "Nyla Dusk", app = false } }
	raid(g, locks)
	local calls = watch(g, { OfferCrew = true, AddPlainSummoner = true, RemoveCrew = true, CrewEntry = function() end })
	eq(g.act("summoner", { key = "vex shade", app = true, on = true }), true)
	eq(calls.OfferCrew[2], "raid") ok(g.said[#g.said]:find("Asked Vex Shade to summon", 1, true))
	eq(g.act("summoner", { key = "nyla dusk", app = false, on = true }), true)
	eq(calls.AddPlainSummoner[1], "Nyla Dusk")
	calls = watch(g, { OfferCrew = true, AddPlainSummoner = true, RemoveCrew = true })
	-- the switch said "no Wuber: you call them in raid chat"; Wuber has heard theirs since
	locks[2].app = true
	local done, why = g.act("summoner", { key = "nyla dusk", app = false, on = true })
	eq(done, nil) eq(why, "changed")
	g.act("summoner", { key = "gone away", app = true, on = true })
	g.order = { "vex shade" }
	g.act("summoner", { key = "vex shade", app = true, on = true }) -- they said yes while the button was down: not taken off again
	eq(#calls, 0, "nobody was asked, added or taken off")
	eq(g.act("summoner", { key = "vex shade", app = true, on = false }), true)
	eq(calls.RemoveCrew[1], "Vex Shade")
	T.clean(g.w)
end)

test("v3 sheets acts: a refused tick answers false (the switch goes back) and a full crew is said", function()
	local g = driver()
	raid(g, { { key = "vex shade", name = "Vex Shade", app = true }, { key = "nyla dusk", name = "Nyla Dusk", app = false } })
	watch(g, { OfferCrew = false, AddPlainSummoner = function() end })
	local c = g.W.Char()
	c.crew = {}
	for i = 1, g.DR.CREW_MAX or 8 do c.crew[i] = { name = "Lock" .. i, key = "lock" .. i } end
	eq(g.act("summoner", { key = "vex shade", app = true, on = true }), false)
	ok(g.said[#g.said]:find("Couldn't ask Vex Shade", 1, true))
	eq(g.act("summoner", { key = "nyla dusk", app = false, on = true }), false)
	ok(g.said[#g.said]:find("Crew is full (8 players)", 1, true), g.said[#g.said])
	T.clean(g.w)
end)

---------------------------------------------------------------------------
-- The row menu
---------------------------------------------------------------------------

test("v3 sheets data: what the row menu offers in every state", function()
	local g = driver()
	local DR, W = g.DR, g.W
	DR.GetAppState = function() return "none" end
	DR.CanOops, DR.CanFalseLead = function(c) return c.oops == true end, function(c) return c.state == "lead" end
	for _, s in ipairs({
		{ "a whisper", { state = "lead" }, "invite note helper falselead drop block" },
		{ "wrongly invited", { state = "invited", oops = true }, "paid note gift helper oops drop block" },
		{ "ready", {}, "next paid note gift helper drop block" },
		{ "landed", { state = "arrived" }, "paid note gift helper drop block" },
	}) do
		g.act("openMenu", g.rider(s[2]))
		eq(ids(g.menu()), s[3], s[1])
	end
	g.act("openMenu", g.rider({ state = "waiting" }))
	eq(item(g.menu(), "next").offer.label, "Summon again")
	g.act("openMenu", g.rider({}))
	eq(item(g.menu(), "next").offer.label, "Summon next")
	eq(item(g.menu(), "next").group, "main") eq(item(g.menu(), "block").tone, "warn") eq(item(g.menu(), "note").group, "pair")
	W.SetAdvanced(false)
	eq(ids(g.menu()), "next drop block", "simple")
	eq(item(g.menu(), "drop").offer.foot, "Nothing is said", "simple: no word of a right click")
	T.clean(g.w)
end)

test("v3 sheets data: the raid's menu, and a claimed raider", function()
	local g = driver()
	local row = { name = "Dan Rider", key = "dan rider", state = "waiting" }
	g.DR.RaidQueue = function() return { row } end
	g.D.kit.RaidMode = function() return true end
	g.act("openMenu", row)
	eq(ids(g.menu()), "top rdrop") eq(g.menu().sub, "Raid summon · no charge")
	row.claimedBy = "vex shade"
	eq(ids(g.menu()), "rdrop")
	T.clean(g.w)
end)

test("v3 sheets acts: a menu click does what the row said, for the rider it said it about", function()
	local g = driver()
	local DR = g.DR
	local dan = g.rider({ state = "lead", msg = "summon please" })
	g.act("openMenu", dan)
	local shown = item(g.menu(), "invite").offer
	local calls = watch(g, { Invite = true, SetPriority = true, MarkPaid = true })
	-- they joined by themselves while the button was down: "Invite" is no longer there
	dan.state = "joined"
	local done, why = g.act(shown.act, shown.arg)
	eq(done, false) eq(why, "changed") eq(#calls, 0)
	-- the same words, still true
	shown = item(g.menu(), "next").offer
	eq(g.act(shown.act, shown.arg), true)
	eq(calls.SetPriority[1], dan)
	-- a rider of the same name who came again is not the one the menu is about
	g.act("openMenu", dan)
	shown = item(g.menu(), "paid").offer
	g.rider({})
	eq(g.menu().gone, true)
	eq(g.act(shown.act, shown.arg), false)
	eq(calls.MarkPaid, nil, "nobody was marked paid")
	DR.customers = {}
	eq(g.menu().gone, true, "off the list")
	-- the menu was opened for somebody else since
	g.act("openMenu", g.rider({ name = "Eve Night" }))
	eq(g.act(shown.act, shown.arg), false)
	eq(calls.MarkPaid, nil, "nor Eve")
	T.clean(g.w)
end)

test("v3 sheets acts: Block asks first, waits half a second, and blocks only the one it named", function()
	local g = driver()
	local calls = watch(g, { Blacklist = true })
	local dan = g.rider({ state = "arrived" })
	g.act("openMenu", dan)
	eq(g.Mod.Kept.menu.reason, "didn't pay")
	local step = { key = "dan rider", name = "Dan Rider", why = "rude" }
	eq(g.act("block", step), false) eq(#calls, 0, "not before the reason was asked")
	local ask = item(g.menu(), "block").offer
	eq(ask.act, "askBlock")
	eq(g.act(ask.act, ask.arg), true)
	eq(g.menu().blocking, true) eq(g.menu().title, "Block Dan?")
	local done, why = g.act("block", step)
	eq(done, false) eq(why, "early") eq(#calls, 0, "the second click of a double click")
	g.w:advance(0.6)
	eq(g.act("block", { key = "eve night", name = "Eve Night", why = "" }), false) eq(#calls, 0, "somebody else")
	eq(g.act("block", step), true)
	eq(calls.Blacklist[1], "Dan Rider") eq(calls.Blacklist[2], "rude")
	-- Customers' "Block": somebody who is in no queue, without a key
	g.act("openMenu", { name = "Eve Night", paid = 5000, state = "done" })
	eq(g.Mod.Kept.menu.reason, "blocked by hand") eq(g.menu().gone, false)
	T.clean(g.w)
end)

test("v3 sheets acts: what Customers adds runs its act with what its button showed", function()
	local g = driver()
	g.DR.GetAppState = function() return "ok" end
	local Cust = g.W.Mod("UI.Driver.Customers")
	local got = {}
	Cust.Acts.invite = function(arg) got[#got + 1] = arg.name .. tostring(arg.queued) return true end
	Cust.Acts.openNote = function(name) got[#got + 1] = "note " .. name return true end
	Cust.Acts.giftRide = function(name) got[#got + 1] = "gift " .. name return false, "changed" end
	g.act("openMenu", g.rider({}))
	for _, id in ipairs({ "getapp", "note", "gift" }) do
		local o = item(g.menu(), id).offer
		local done = g.act(o.act, o.arg)
		eq(done, id ~= "gift", id)
	end
	eq(table.concat(got, ", "), "Dan Riderfalse, note Dan Rider, gift Dan Rider")
	g.DR.GetAppState = function() return "live" end
	local why = item(g.menu(), "getappwhy")
	if why then eq(g.act(why.offer.act, why.offer.arg), true, "a reason is not an action") end
	T.clean(g.w)
end)

---------------------------------------------------------------------------
-- The end of a shift, the clicker's, the old addon
---------------------------------------------------------------------------

test("v3 sheets data: the shift card's sums, rate, tiles and split", function()
	local g = driver()
	local W, D = g.W, g.D
	D.lastShift = { rides = 7, copper = 31000, tips = 0, open = 7200, crewRides = 2, crewCopper = 10000, at = 1, bestHour = 20, bestCopper = 9000,
		cut = { rows = { { key = W.myKey, name = T.ANITA, casts = 5, clicks = 0, share = 21000 }, { key = "vex shade", name = "Vex Shade", casts = 2, clicks = 1, share = 20000 } }, rule = "clicks", pct = 40 } }
	local d = g.data("shift")
	eq(d.gold, W.Money(41000)) eq(d.goldSub, "this shift · 2g an hour")
	eq(d.stats[1].value .. "|" .. d.stats[1].sub, "9|7 yours · 2 crew") eq(d.stats[2].value, "-") eq(d.stats[3].value .. "|" .. d.stats[3].sub, "20:00|" .. W.Money(9000)) eq(d.stats[4].value, "2 h")
	eq(d.split.rows[1].name, "You") eq(d.split.rows[2].name .. "|" .. d.split.rows[2].did .. "|" .. d.split.rows[2].share, "Vex Shade|2 summons · 1 click|" .. W.Money(20000))
	ok(d.split.line:find("Vex Shade", 1, true)) eq(g.data("shift", { sharedAt = 1 }).split.line, nil, "posted: once per card")
	W.SetAdvanced(false)
	d = g.data("shift")
	eq(#d.stats, 2) eq(d.split, nil, "simple: two tiles, no split")
	T.clean(g.w)
end)

test("v3 sheets data: the best night is said once a server day, and looking does not use it up", function()
	local g = driver()
	local day = 10
	g.DR.ServerDay = function() return day end
	g.DR.IsBestNight = function() return true end
	g.D.lastShift = { rides = 3, copper = 15000, at = 1 }
	eq(g.data("shift").bestNight, "New best night!")
	eq(g.data("shift").bestNight, "New best night!", "looking twice")
	g.act("shiftSeen")
	eq(g.data("shift").bestNight, "New best night!", "the same shift keeps it")
	g.D.lastShift = { rides = 4, copper = 25000, at = 2 }
	eq(g.data("shift").bestNight, nil, "not twice a day")
	day = 11
	eq(g.data("shift").bestNight, "New best night!", "the next day")
	T.clean(g.w)
end)

test("v3 sheets data: the clicker's card and the Group Finder note", function()
	local g = driver()
	g.D.lastHelperShift = { clicks = 1, share = 0 }
	local d = g.data("helper")
	eq(d.share, "Suggested share: 0c") eq(d.clicks, "1 portal clicked this shift")
	g.D.kit.Dest = function() return "Booty Bay" end
	ok(g.data("note").text:find("Booty Bay", 1, true))
	T.clean(g.w)
end)

test("v3 sheets acts: the old addon goes off only out of a fight, and never by a reload of ours", function()
	local g = driver()
	local env, DR = g.a.env, g.DR
	DR.Lock = function() return "rr" end
	DR.db.imported = 1
	local off, reloaded = {}, false
	env.C_AddOns = env.C_AddOns or {}
	env.C_AddOns.DisableAddOn = function(name) off[#off + 1] = name end
	env.ReloadUI = function() reloaded = true end
	eq(g.data("retire").shown, true)
	local calls = watch(g, { MergeRetired = true })
	g.W.InCombat = function() return true end
	eq(g.act("retire"), false) eq(#off + #calls, 0)
	g.W.InCombat = function() return false end
	eq(g.act("retire"), true)
	eq(off[1], "RitualRides") eq(#calls, 1) eq(g.data("retire").text, "Type /reload to finish") eq(reloaded, false)
	eq(g.data("retire").go, nil, "its button did its job")
	env.C_AddOns.DisableAddOn = function() error("no") end
	eq(g.act("retire"), false)
	eq(g.data("retire").tone, "warn") ok(g.data("retire").text:find("Untick your old summoning addon", 1, true))
	eq(g.act("retireLater"), true)
	eq(g.data("retire").shown, false) eq(DR.db.rrCard, "later")
	T.clean(g.w)
end)

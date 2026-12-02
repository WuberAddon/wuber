-- Localised clients: Wuber on a German, French, Spanish (esES, esMX), Portuguese (ptBR), Russian, Korean and
-- Chinese (zhCN, zhTW) client, in the fake game's locale layer (w:setLocale, tests/lib/locales.lua; the names
-- in tests/lib/locales/<locale>.lua). Every check runs once per locale, enUS first (the same shape in English:
-- a check that passes in enUS and fails elsewhere fails because of the language).
--
-- A check that fails today on a locale is a KNOWN FAILURE: listed in tests/localisation/known_failures.lua
-- (with its reason; the readable list is tests/localisation/KNOWN-FAILURES.md). A known failure passes while it
-- still fails, and FAILS once it passes, so the localisation work takes it off the list as it fixes it. A check
-- not on the list is a guard: it must pass.
--
-- Run one locale:  lua5.1 tests/run.lua "localised deDE"    every locale: lua5.1 tests/run.lua "localised "
-- (or tools/locale-tests.sh --help)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

H.locales = H.locales or dofile(H.root .. "/tests/lib/locales.lua")(H)
local L = H.locales
local KNOWN = dofile(T.dir .. "/localisation/known_failures.lua")

local function world(loc)
	local w = T.newWorld()
	w:setLocale(loc)
	return w
end

local function text(e) return L.text(e) end

-- the game channel a client lists under an English base ("trade"): index, name
local function channel(c, base)
	for _, ch in ipairs(c.player.channels) do
		if ch.base == base then return ch.index, ch.name end
	end
end

local CHECKS = {}
local function check(id, title, fn) CHECKS[#CHECKS + 1] = { id = id, title = title, fn = fn } end

---------------------------------------------------------------------------
-- The fake itself (always guards: the locale layer must do what it says)
---------------------------------------------------------------------------

check("fake-client", "the fake plays the client: GetLocale, channel names, class name, globals", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local d = L.data(loc)
	eq(r.env.GetLocale(), loc, "GetLocale")
	local _, trade = channel(r, "trade")
	eq(trade, text(d.channels.trade) .. " - " .. text(d.cityWord), "the Trade channel's name")
	local _, general = channel(r, "general")
	eq(general, text(d.channels.general) .. " - " .. L.place(loc, "Orgrimmar"), "the General channel's name")
	eq((r.env.UnitClass("player")), d.classes.MAGE.male, "UnitClass names the class in the client's language")
	eq(select(2, r.env.UnitClass("player")), "MAGE", "the class token stays English")
	if loc ~= "enUS" then
		eq(r.env.ERR_TRADE_COMPLETE, text(d.globals.ERR_TRADE_COMPLETE), "ERR_TRADE_COMPLETE")
		eq(r.env.GetZoneText(), L.place(loc, "Orgrimmar"), "GetZoneText")
	end
end)

---------------------------------------------------------------------------
-- Channels (the German player's report: "join the General channel" while in "Allgemein - Dalaran")
---------------------------------------------------------------------------

check("advert-trade", "the advert finds the game's Trade channel by its local name", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local want = channel(r, "trade")
	local idx, name, base = r.W.AdvertChannel()
	eq(base, "trade", "advert channel base (got " .. tostring(name) .. ")")
	eq(idx, want, "advert channel index")
end)

check("advert-general-only", "General alone (by its local name) is still an advert channel", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	for _, base in ipairs({ "trade", "localdefense", "lookingforgroup" }) do
		local _, name = channel(r, base)
		if name then w:leaveChannel(r, name) end
	end
	local idx, name, base = r.W.AdvertChannel()
	eq(base, "general", "advert channel base (got " .. tostring(name) .. ")")
	eq(idx, (channel(r, "general")), "advert channel index")
end)

check("driver-adtargets", "a driver's advert targets are the local Trade and LookingForGroup", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local got = {}
	for _, c in ipairs(d.W.Drive.AdTargets()) do got[#got + 1] = c.index end
	eq(table.concat(got, ","), (channel(d, "trade")) .. "," .. (channel(d, "lookingforgroup")), "advert targets")
end)

for _, base in ipairs({ "general", "trade", "localdefense", "lookingforgroup", "services" }) do
	check("channel-base-" .. base, "W.ChannelBase reads the local " .. base .. " channel", function(ctx, loc)
		local w = world(loc)
		ctx.w = w
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
		T.settle(w)
		local name = L.channelName(loc, base, "Orgrimmar")
		eq(r.W.ChannelBase(name), base, name)
		eq(r.W.ChannelBase("2. " .. name), base, "2. " .. name)
	end)
end

check("buyer-watch-trade", "the driver's buyer watch (default channels) hears the local Trade channel", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local idx, name = channel(d, "trade")
	ok(d.W.Drive.Market(idx .. ". " .. name), "DR.Market(" .. idx .. ". " .. name .. ") with watchChannels " .. tostring(d.W.Drive.opts().watchChannels))
end)

check("buyer-watch-lfg", "the driver's buyer watch (default channels) hears the local LookingForGroup channel", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local idx, name = channel(d, "lookingforgroup")
	ok(d.W.Drive.Market(idx .. ". " .. name), "DR.Market(" .. idx .. ". " .. name .. ") with watchChannels " .. tostring(d.W.Drive.opts().watchChannels))
end)

---------------------------------------------------------------------------
-- Where the player stands (zone and subzone texts; the uiMapID does not change with the language)
---------------------------------------------------------------------------

check("dest-town", "a driver at Ratchet stands at the place Ratchet (map position)", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local name, p = d.W.DestHere()
	eq(p and p.name, "Ratchet", "place (name " .. tostring(name) .. ")")
end)

check("dest-city", "a rider in Undercity stands in the place Undercity (map position)", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity" })
	T.settle(w)
	local name, p = r.W.DestHere()
	eq(p and p.name, "Undercity", "place (name " .. tostring(name) .. ")")
end)

check("dest-city-no-position", "with no map position (just after login), Undercity is still found by its zone text", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity" })
	T.settle(w)
	r:blankMap(60)
	local name, p = r.W.DestHere()
	eq(p and p.name, "Undercity", "place (name " .. tostring(name) .. ")")
end)

check("dest-town-no-position", "with no map position, Ratchet is still found by its subzone text", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	d:blankMap(60)
	local name, p = d.W.DestHere()
	eq(p and p.name, "Ratchet", "place (name " .. tostring(name) .. ")")
end)

check("dest-name-shared", "the name a driver shares for where he stands is the place's own (English) name", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Booty Bay" })
	T.settle(w)
	d:blankMap(60)
	eq((d.W.DestHere()), "Booty Bay", "W.DestHere name (riders on other clients match it against their place table)")
end)

---------------------------------------------------------------------------
-- Flight masters (node names are localised: "Unterstadt, Tirisfal")
---------------------------------------------------------------------------

check("flights-learn", "a flight master's prices are learned under Wuber's place keys", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity" })
	T.settle(w)
	w:openTaxiMap(r, {
		{ name = "Undercity, Tirisfal Glades", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
		{ name = "Tarren Mill, Hillsbrad Foothills", type = "REACHABLE", cost = 330, x = 0.47, y = 0.44 },
	})
	w:advance(1)
	if r.W.LearnFlights then r.W.LearnFlights() end
	local keys = {}
	for k in pairs(r.W.db.flights or {}) do keys[#keys + 1] = k end
	table.sort(keys)
	ok((r.W.db.flights or {})["H|undercity|tarren mill"] ~= nil, "learned keys: " .. table.concat(keys, "; "))
end)

---------------------------------------------------------------------------
-- Class, system messages, money
---------------------------------------------------------------------------

check("class-warlock", "a Warlock is a Warlock on this client (class token, not the class name)", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	ok(d.W.Drive.IsWarlock(), "DR.IsWarlock (UnitClass name " .. tostring((d.env.UnitClass("player"))) .. ")")
end)

check("system-not-found", "\"No player named ...\" in the client's words is understood", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local line = r.env.ERR_CHAT_PLAYER_NOT_FOUND_S:format("Bobby")
	eq(r.W.NotFoundName(line), "Bobby", line)
end)

check("money-symbols", "a price written with the client's own coin letters is read", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local d = L.data(loc)
	local s = "5" .. text(d.money.GOLD_AMOUNT_SYMBOL) .. "20" .. text(d.money.SILVER_AMOUNT_SYMBOL)
	eq(r.W.ParseMoney(s), 52000, s)
end)

check("money-words", "a price written with the client's own coin words (GOLD_AMOUNT) is read", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local d = L.data(loc)
	local s = text(d.money.GOLD_AMOUNT):format(5)
	eq(r.W.ParseMoney(s), 50000, s)
end)

---------------------------------------------------------------------------
-- A whole ride on this client
---------------------------------------------------------------------------

check("ride-complete", "a whole ride (request, invite, summon, arrival) counts for the driver", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	d.W.Drive.opts().autoBlock = false
	T.requestVia(r, "anita lift")
	w:advance(8)
	if not d.W.InGroupWith(d.W.Key(T.TESTCHAR)) then
		w:invite(d, T.TESTCHAR)
		w:advance(2)
	end
	w:player(d.player.name).target = w:player(T.TESTCHAR)
	w:cast(d, w.ritualName)
	w:advance(1)
	w:summon(d, T.TESTCHAR)
	w:advance(1)
	w:move(T.TESTCHAR, "Ratchet")
	w:advance(4)
	eq(d.W.Drive.RankCount(), 1, "the driver's count (spell " .. tostring(w.ritualName) .. ")")
end)

check("mixed-dest", "an English rider sees this client's driver at his place's English name", function(ctx, loc)
	local w = world(loc)
	ctx.w = w
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	w:setLocale("enUS")
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	d:blankMap(600)
	T.goOnline(d)
	w:advance(30)
	local seen
	for _, x in pairs(r.W.drivers or {}) do seen = x.dest end
	eq(seen, "Ratchet", "the driver's place as the rider sees it")
end)

---------------------------------------------------------------------------
-- One test per check and locale; the known failures are checked to still fail
---------------------------------------------------------------------------

for _, loc in ipairs(L.LOCALES) do
	for _, c in ipairs(CHECKS) do
		local why = KNOWN[c.id] and KNOWN[c.id][loc]
		local name = "localised " .. loc .. " " .. c.id .. ": " .. c.title .. (why and " (KNOWN FAILURE)" or "")
		test(name, function()
			local ctx = {}
			local passed, err = T.runOne(function() c.fn(ctx, loc) if ctx.w then T.clean(ctx.w) end end)
			if not why then
				if not passed then error(err, 0) end
				return
			end
			ok(not passed, loc .. " " .. c.id .. " now PASSES: take it off tests/localisation/known_failures.lua and KNOWN-FAILURES.md (it was: " .. why .. ")")
		end)
	end
end

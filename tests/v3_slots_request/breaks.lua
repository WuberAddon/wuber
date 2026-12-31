-- The proof that the tests of the request pages can go red, and that those waiting for the guard can go green. Each entry changes a copy
-- of the addon's source in memory (A.with, tests/lib/attacks.lua; nothing on disk changes). Run by tests/v3_slots_request/proof_test.lua:
--   WUBER_PROVE=1 lua5.1 tests/run.lua --files=v3_slots_request/proof_test
-- { name, file = the test file, tests = { the start of a test's name, ... }, says = plain text of the failure, edits = { { file, find, put, times } } }
-- MENDED: the edits are the cure. A test marked as a known red (tests/lib/known_red.lua) goes red the moment its fault is gone, with
-- these words; so that is what the cure must bring.
local SECURE, CONFIRM = "UI/Secure.lua", "UI/Rider/Confirm.lua"
local MENDED = "this check passes now"
local SLOT = '		UI.Slot("request", s.request, d.slot, not (d.ask and d.ask.act) and d.why or nil)'
local function swap(file, find, put, times) return { file = file, find = find, put = put, times = times } end

return {
	-- the click's own question (UI/Secure.lua): price, place, guild ride and the half second have theirs in tests/attacks/breaks.lua
	{ name = "nobody looks for a double-click", file = "appears", tests = { "slots-request appears: a double-click on Request asks once" }, says = "cancels",
		edits = { swap(SECURE, "	if not d.name or d.name == name or now() - d.at > TWICE then return false end\n", "	do return false end\n") } },
	{ name = "Request takes a click the moment it is there", file = "appears", tests = { "slots-request appears: a double-click on a driver's row opens her page and asks nobody" },
		says = "a double-click", edits = { swap(SECURE, "local FRESH = 0.4", "local FRESH = 0") } },

	-- a place's price has to be read (UI/Secure.lua placePrice; UI/Rider/Confirm.lua, the tiles)
	{ name = "a place's price counts as soon as it is drawn", file = "price_read", tests = { "slots-request price read: where, calm: a dearer price drawn", "slots-request price read: place, drawn: a dearer price drawn",
		"slots-request price read: where, stuck: a dearer price drawn" }, says = "after 9g was drawn: asked", edits = { swap(SECURE, "	if max then max = math.min(max, placePrice.Read(place) or max) end\n", "") } },
	{ name = "the button never lets go of the old price once it has said so", file = "price_read", tests = { "slots-request price read: place, calm: a dearer price drawn" }, says = "the next click",
		edits = { swap(SECURE, "		placePrice.Forget()\n", "") } },
	{ name = "the tile's own price is not looked at when it is tapped", file = "price_read", tests = { "slots-request price read: where: a price that rose" }, says = "after the tap: asked",
		edits = { swap(CONFIRM, "where.high[place] and where.said[place].Read(place) or nil)", "nil)") } },
	-- (a Mage's fee: the same rule in UI/Eats/Shop.lua)
	{ name = "a Mage's fee counts as soon as it is drawn", file = "../v3_slots_eats/order", tests = { "v3 slots eats order: a dearer fee drawn just before" }, says = "0 s: nothing is ordered",
		edits = { swap("UI/Eats/Shop.lua", "fee and fee.Read(arg.key) or arg.fee)", "arg.fee)") } },
	{ name = "the fee on the Mage's name is not looked at when it is pressed", file = "../v3_slots_eats/order", tests = { "v3 slots eats order: a Mage's fee that rose" }, says = "nothing is ordered",
		edits = { swap("UI/Eats/Shop.lua", "sh.fees.order.Pick(sh.said[c.key] and sh.said[c.key].Read(c.key))", "sh.fees.order.Pick()") } },

	-- who is asked first (Net/DriverList.lua, Net/Beacons.lua W.VigStanding)
	{ name = "a proven VIG is first", file = "order", tests = { "slots-request order: a place's button asks a proven VIG" }, says = "the VIG asks 25000",
		edits = { swap("Net/DriverList.lua", " + W.VigStanding(d, shown) end", " + (W.IsVig(d.key) and 1 or W.VigStanding(d, shown)) end") } },
	-- a ride on the house before any that costs something (tests/v3_guild_rides/rider_test.lua)
	{ name = "a ride on the house goes by its driver's fare like the others", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: a ride on the house is asked for before" }, says = "Ana is first",
		edits = { swap("Net/Beacons.lua", "	if not shown and DL and W.GuildRideWith(d) and DL.FreeOnly(type(d.raw) == \"table\" and d.raw or d) then return 0 end\n", "") } },
	{ name = "a ride on the house is first while others wait for that driver", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: only a driver of the guild who is free now" }, says = "Bea is first",
		edits = { swap("Net/Beacons.lua", " and W.GuildRideWith(d) and DL.FreeOnly(type(d.raw) == \"table\" and d.raw or d) then return 0 end", " and W.GuildRideWith(d) then return 0 end") } },
	{ name = "the button names the others' price alone, not who is asked first", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: with another driver there" }, says = "up to Bea's fare",
		edits = { swap(CONFIRM, "return first ~= nil and W.GuildRideWith(first.driver) == true", "return false") } },
	{ name = "the number on the button is the usual fare of the driver who takes nothing", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: with another driver there" }, says = "up to Bea's fare",
		edits = { swap(CONFIRM, "if free or not W.GuildRideWith(e.driver) then", "if true then") } },
	{ name = "who gives the ride on the house is left out when their usual fare is over the button's number", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: a ride on the house is asked for before" }, says = "place: asked",
		edits = { swap("Net/DriverList.lua", " and not (houseMax and fare <= houseMax and W.GuildRideWith(d)) then return false end", " then return false end") } },
	{ name = "a yes over the button's number counts", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: the button said" }, says = "never read",
		edits = { swap("Net/Rides.lua", "	if most and (price or localInt(r.price) or 0) > most then", "	if false then") } },
	{ name = "the invite of a driver whose fare is not known yet is taken before their yes", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: the button said" }, says = "then Bea",
		edits = { swap("Net/Rides.lua", "(not fromDriver or r.fareToCome) and", "not fromDriver and") } },
	{ name = "the limit of a ride is not saved", file = "../v300/fare_as_read", tests = { "fare as read 300: a /reload between" }, says = "bound to more than was read",
		edits = { swap("Net/Rides.lua", ", \"fareToCome\",", ",") } },
	{ name = "a step of the ride counts as the yes", file = "../v300/fare_as_read", tests = { "fare as read 300: the yes is lost" }, says = "bound to more than was read",
		edits = { swap("Net/Rides.lua", "if not r or r.fareToCome then return end", "if not r then return end") } },
	{ name = "a place in the queue brings back a ride whose fare was never read", file = "../v300/fare_as_read", tests = { "fare as read 300: a ride that got no answer" }, says = "place bound to more than was read",
		edits = { swap("Net/Rides.lua", "rideFrom(key, id) or not (W.ride and W.ride.fareToCome) and reviveRide", "rideFrom(key, id) or reviveRide") } },
	{ name = "the driver's group brings back a ride whose fare was never read", file = "../v300/fare_as_read", tests = { "fare as read 300: a ride that got no answer" }, says = "invite bound to more than was read",
		edits = { swap("Net/Rides.lua", "r.wasGrouped or r.endedInGroup or r.fareToCome then return false end", "r.wasGrouped or r.endedInGroup then return false end") } },
	{ name = "a yes that names no fare counts", file = "../v300/fare_as_read", tests = { "fare as read 300: a yes that names no fare" }, says = "bound to more than was read",
		edits = { swap("Net/Rides.lua", "	if most and (price or localInt(r.price) or 0) > most then", "	if most and price and price > most then") } },
	{ name = "the word that the ride is a gift is not taken as the yes", file = "../v300/fare_as_read", tests = { "fare as read 300: Ana's game gets its guild list" }, says = "list after 12",
		edits = { swap("Net/Rides.lua", "	if waited then Mod.tookIt(r) end -- (3.0.0: their yes named", "	if false then Mod.tookIt(r) end -- (3.0.0: their yes named") } },
	{ name = "a refused driver's open invite stays", file = "../v300/fare_as_read", tests = { "fare as read 300: Ana's open invite" }, says = "rides with",
		edits = { swap("Net/Rides.lua", "			Mod.turnDown(r.driverKey)\n", "") } },
	-- the list a player looks through has an order of its own ("list"), which nothing Wuber picks may go by
	{ name = "the list on the screen is in the order Wuber picks by", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: a ride on the house is asked for before" }, says = "the screen shows that order",
		edits = { swap("UI/Kit.lua", '		if order == "best" then order = "list" end', "") } },
	{ name = "the list puts a ride on the house first", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: a ride on the house is asked for before" }, says = "the list on the screen keeps its order",
		edits = { swap("Net/DriverList.lua", 'lookAt(list, best, order == "list")', "lookAt(list, best)") } },
	{ name = "a booking asks in the order of the list", file = "../v3_guild_rides/rider", tests = { "v3 guild rides: a ride on the house is asked for before" }, says = "Ana is first",
		edits = { swap("Net/DriverList.lua", 'lookAt(list, best, order == "list")', "lookAt(list, best, best)") } },
	{ name = "the next driver after a no is the first of the list", file = "../v3_done/data", tests = { "v3 done data: the next one is who can take" }, says = "the one nobody waits for",
		edits = { swap("UI/Rider/Done.lua", 'UI.Drivers(nil, "best")', "UI.Drivers()") } },
	{ name = "a close fare takes no turn", file = "order", tests = { "slots-request order: of two close fares" }, says = "the dearer one's turn",
		edits = { swap("Net/DriverList.lua", "	if order == \"offer\" then shareCloseFares(list) end\n", "") } },
	{ name = "a mark that is only claimed counts for the order", file = "order", tests = { "slots-request order: a mark nobody has proven" }, says = "control: and not proven",
		edits = { swap("Net/Vig.lua", "	if not (m and m.serial and claims(m)) then return false end\n	local d = ", "	if m and claims(m) and not m.serial then return true end\n	if not (m and m.serial and claims(m)) then return false end\n	local d = ") } },
	{ name = "a tile names the lowest fare, not the fare of who is asked first", file = "order", tests = { "slots-request order: of two close fares" }, says = "where: the fare of who is asked stood",
		edits = { swap(CONFIRM, "	local first, house = N((plan and plan.drivers and plan.drivers[1] or open).price) or 0, houseFirst(plan)\n", "	local first, house = N(open.price) or 0, houseFirst(plan)\n	for _, e in ipairs(plan and plan.drivers or {}) do first = math.min(first, N(e.price) or 0) end\n") } },

	{ name = "Request takes the click that closed what lay over it", file = "uncovered", tests = { "v3 request uncovered: a card over Request" },
		says = "second click", edits = { swap(SECURE, " or justUncovered(rec.button, AFTER_COVER))", ")") } },

	-- the pages (UI/Rider/Confirm.lua). A greyed button asks nobody either, so the two pages that grey theirs are broken twice here
	{ name = "the driver's page forgets to say that its button asks nobody", file = "pages", tests = { "slots-request pages: driver, calm: the last driver leaves" },
		says = "a button still asks for a summon", edits = { swap(CONFIRM, SLOT, "		if d.slot then " .. SLOT .. " end"), swap(CONFIRM, "askButton(label, why and label, ask)", "askButton(label, nil, ask)") } },
	{ name = "the place's page forgets to say that its button asks nobody", file = "pages", tests = { "slots-request pages: place, calm: the last driver leaves" },
		says = "a button still asks for a summon", edits = { swap(CONFIRM, SLOT, "		if d.slot then " .. SLOT .. " end"), swap(CONFIRM, "askButton(words, why and words, ", "askButton(words, nil, ") } },
	{ name = "Where to? forgets to say that its button asks nobody", file = "pages", tests = { "slots-request pages: where, calm: the last driver leaves" },
		says = "a button still asks for a summon", edits = { swap(CONFIRM, '		UI.ArmPlaceRequest(nil)\n		UI.Slot("request", go, nil, not d.ask.act and d.why or nil)', "") } },
	{ name = "Where to? says the lowest price for the button's limit", file = "pages", tests = { "slots-request pages: where, calm: the driver leaves" },
		says = "the place's click", edits = { swap(CONFIRM, "needTip()\n		end\n	else\n		out.slot = free and houseSlot(free, place) or { place = place, max = hi, lands = lands }", "needTip()\n		end\n	else\n		out.slot = { place = place, max = lo, lands = lands }") } },

	-- Ask for a summon, the raid and the pin after a ride (UI/Rider/Confirm.lua)
	{ name = "the wish goes out at the first price whatever the button says", file = "ask", tests = { "slots-request ask: each price" }, says = "at the price shown",
		edits = { swap(CONFIRM, "UI.PinBounty(arg.place, arg.copper)", "UI.PinBounty(arg.place, UI.BOUNTY_PICKS[1])") } },
	{ name = "a wish may stand beside an open driver", file = "ask", tests = { "slots-request ask: a driver opens there as the player presses" },
		says = "no wish beside an open driver", edits = { swap("Net/Bounty.lua", '	if served(place) then return false, "served" end\n', "") } },
	{ name = "the raid's button never cancels", file = "raid", tests = { "slots-request raid: one press asks once" }, says = "one cancel",
		edits = { swap(CONFIRM, "	call(W.Drive.RaidCancel)\n", "") } },
	{ name = "the raid is asked though nobody runs its summons any more", file = "raid", tests = { "slots-request raid: the leader stops" }, says = "no ask went out",
		edits = { swap(CONFIRM, "	if info then ok, why = call(W.Drive.RaidAsk) end\n", "	ok, why, info = call(W.Drive.RaidAsk), nil, info or {}\n"),
			swap("Drive/Raid.lua", '	if not DR.RaidHere() then return false, W.L["Nobody runs raid summons in your group."] end\n', "") } },
	{ name = "the pin after a ride comes again at once", file = "pin", tests = { "slots-request pin: never over a wish" }, says = "29 minutes later",
		edits = { swap(CONFIRM, "local SELF_PIN_GAP = 30 * 60", "local SELF_PIN_GAP = 0") } },
	{ name = "the pin after a ride takes the place of the player's own wish", file = "pin", tests = { "slots-request pin: never over a wish" }, says = "over the player's own",
		edits = { swap(CONFIRM, "	if UI.BountyMine() then return false, \"pinned\" end\n", "") } },
}

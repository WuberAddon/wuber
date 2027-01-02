-- Made-up rides: one for every state of the riding screen (Finding, Riding, Pay) and of the strip under the trade window. The gallery's
-- screens (tests/gallery/screens/slots_riding*.lua) draw them, data_test.lua asks what the page says about them. No test in here.
--   local Rides = dofile(".../tests/v3_slots_riding/rides.lua")
--   Rides.states                    -> { { id, page = "finding" | "riding" | "pay" | "strip", title, ride, ... }, ... }
--   Rides.before(w, c, st)          -> the ride and the world round it
--   Rides.later(w, c, st)           -> what happens with the page open: a fight, a trade, gold typed
--   Rides.of(page), Rides.get(id)   -> the states of one page; one state
--   Rides.gallery(page, decl)       -> decl, a declared screen of the gallery, with these states
-- A state's fields: ride (over the standard ride), group ("driver" by default, "none", "other"), simple, tip (percent), db, driver (over the
-- driver's row in the list), invite (the game's invite box is up), map (what W.SummonerMapOK answers), crown ("creator"), gold,
-- dead (the rider is dead), hour (WUBER HOUR is on), far (the driver stands too far away for a trade), endAsked, ballerAsked (End ride, BALLER MODE was clicked once),
-- over (the words the mouse is on, in the gallery), booking (W.Booking.State's answer), fight, trade (who opened it), typed (copper), custom (the tip choice is open),
-- stall ((4.2.1) a wait that leads nowhere: "next", "line" or "summon", W.RideStalled), other (another driver goes to the same place), bell (the note for a driver there is on).
-- shows: the words that stand on it (English keys), for the gallery. says: what the page must say, whatever it looks like (setup.lua, look()).
local Rides = {}

local MIA, BOB, FOX, PIP = "Mia Runner", "Bob Stone", "Sly Fox", "Pip Rider"
Rides.DRIVER, Rides.SECOND, Rides.STRANGER = MIA, BOB, FOX
local LONG = "Bartholomewx Strongarm"

local states = {}
Rides.states = states
local page
local function st(id, title, t) t.id, t.title, t.page = id, title, page states[#states + 1] = t return t end

---------------------------------------------------------------------------
-- Finding: asked, nobody said yes yet
---------------------------------------------------------------------------
page = "finding"
local ASKED = { state = "requesting" }
local CANCEL_ONLY = { act = false, cancel = true, finish = false }
local function booked(more)
	local bs = { active = true, dest = "Undercity", asking = { key = "mia runner", name = MIA }, declined = {},
		list = { { key = "bob stone", name = BOB }, { key = "ivy moss", name = "Ivy Moss" }, { key = "mia runner", name = MIA } } }
	for k, v in pairs(more or {}) do bs[k] = v end
	return bs
end
st("asked", "one driver was asked", { ride = ASKED, group = "none", shows = { "Finding your driver", "Cancel request" }, says = CANCEL_ONLY })
st("whisper", "a driver without Wuber was asked by whisper: 120 seconds", { ride = { state = "requesting", noAddon = true }, group = "none",
	shows = { "Finding your driver", "Cancel request" }, says = CANCEL_ONLY })
st("booking", "a place was asked for: one said no, one never answered, the third is asked", { ride = ASKED, group = "none",
	booking = booked({ declined = { { key = "bob stone", name = BOB } } }), shows = { "Finding your driver", "Cancel request" }, says = CANCEL_ONLY })
st("booking_late", "an invite of a driver who answered too late", { ride = ASKED, group = "none", booking = booked({ lateInvite = true }),
	shows = { "Finding your driver", "That invite is from a driver who answered too late.", "Cancel request" }, says = CANCEL_ONLY })
st("finding_grouped", "the rider is in another group", { ride = ASKED, group = "other",
	shows = { "Finding your driver", "Leave group", "Cancel request" }, says = { act = "leave", cancel = true, finish = false, leave = true } })
st("finding_fight", "asked, in a fight", { ride = ASKED, group = "none", fight = true, shows = { "Finding your driver", "Cancel request" }, says = CANCEL_ONLY })
st("finding_long", "long names, in another group, a late invite", { ride = { state = "requesting", driver = LONG, dest = "Light's Hope Chapel" }, group = "other",
	booking = booked({ lateInvite = true, asking = { key = "bartholomewx strongarm", name = LONG } }),
	shows = { "Finding your driver", "Leave group", "Cancel request" }, says = { act = "leave", cancel = true, finish = false, leave = true } })

st("over_cancel", "the mouse is on Cancel request: its note", { ride = ASKED, group = "none", over = "Cancel request", shows = { "Finding your driver", "Cancel request" }, says = CANCEL_ONLY })
st("over_leave", "the mouse is on Leave group: its note", { ride = ASKED, group = "other", over = "Leave group",
	shows = { "Finding your driver", "Leave group", "Cancel request" }, says = { act = "leave", cancel = true, finish = false, leave = true } })

---------------------------------------------------------------------------
-- Riding: from the driver's yes to the summon
---------------------------------------------------------------------------
page = "riding"
local WAITS = { act = false, cancel = true, finish = false }
local function rit(phase, tapped, more)
	local g = { phase = phase, tapped = tapped or 0, need = 2, caster = MIA }
	for k, v in pairs(more or {}) do g[k] = v end
	return g
end
st("accepted", "the driver said yes, the invite comes in about 40 seconds", { ride = { state = "accepted", eta = 40 }, group = "none",
	shows = { "Undercity", "Waiting for the invite", "Cancel ride" }, says = WAITS })
st("accepted_soon", "the driver said yes, no time is known", { ride = { state = "accepted" }, group = "none",
	shows = { "Undercity", "Waiting for the invite", "Cancel ride" }, says = WAITS })
st("next", "next in the driver's line", { ride = { state = "accepted", position = 1, eta = 45 }, group = "none",
	shows = { "Undercity", "Waiting for the invite", "Cancel ride" }, says = WAITS })
st("third", "third in the line, some minutes", { ride = { state = "accepted", position = 3, eta = 260 }, group = "none",
	shows = { "Undercity", "Waiting for the invite", "Cancel ride" }, says = WAITS })
st("overdue", "the time has run out long ago: only the place in the line", { ride = { state = "accepted", position = 2, eta = -90 }, group = "none",
	shows = { "Undercity", "Waiting for the invite", "Cancel ride" }, says = WAITS })
st("own_group", "the rider is still in a group of their own", { ride = { state = "accepted", eta = 20 }, group = "other",
	shows = { "Undercity", "Leave group", "Cancel ride" }, says = { act = "leave", cancel = true, finish = false } })
st("invited", "the invite box is up", { ride = { state = "invited", autoAccepted = false }, group = "none", invite = true, db = { autoAccept = false },
	shows = { "Undercity", "Accept invite", "Cancel ride" }, says = { act = "invite", cancel = true, finish = false } })
st("joining", "Wuber accepted the invite, the group is a moment away", { ride = { state = "invited", autoAccepted = true }, group = "none",
	shows = { "Undercity", { "Wuber accepted %s's invite for you.", part = true }, "Joining %s's group...", "Cancel ride" }, says = WAITS })
st("ingroup", "in the group", { ride = { state = "ingroup" }, shows = { "Undercity", "Waiting for the portal", "Cancel ride" },
	says = { act = false, cancel = true, finish = false, row = "50s | Pay when you land" } })
st("instance", "in the group, the rider is in a dungeon: no word that the driver waits", { ride = { state = "ingroup", waitingOut = true }, instance = true,
	shows = { "Undercity", "Waiting for the portal", "Cancel ride" }, says = WAITS })
st("failed", "a summon did not go through, the driver tries again", { ride = { state = "ingroup", summonFailed = true, ritual = rit("f") },
	shows = { "Undercity", "Waiting for the portal", "Cancel ride" }, says = WAITS })
st("relog", "the summon waits while a clicker logs in again", { ride = { state = "ingroup", position = 1, eta = 0, ritual = rit("w") },
	shows = { "Undercity", "Waiting for the portal", "Cancel ride" }, says = WAITS })
st("passphrase", "the driver shows the passphrase", { ride = { state = "ingroup", showPass = true, ritual = rit("q"), position = 2, eta = 80 },
	shows = { "Undercity", { "Passphrase: %s", part = true }, { "Your driver sees the same words.", part = true }, "Cancel ride" }, says = WAITS })
st("ready", "the driver gets ready", { ride = { state = "summoning", ritual = rit("t") }, shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = WAITS })
st("casting", "the portal opens, nobody has tapped", { ride = { state = "summoning", ritual = rit("h", 0) },
	shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = { act = false, cancel = true, finish = false, taps = "0/2" } })
st("one_tap", "one of two has tapped", { ride = { state = "summoning", ritual = rit("h", 1) },
	shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = { act = false, cancel = true, finish = false, taps = "1/2" } })
st("two_taps", "both have tapped", { ride = { state = "summoning", ritual = rit("h", 2) },
	shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = { act = false, cancel = true, finish = false, taps = "2/2" } })
st("finishing", "the summon went out, no offer has come here", { ride = { state = "summoning", finishing = true, stage = "summoning", toldNoSummon = "summoning",
	ritual = rit("s", 2) }, shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = WAITS })
st("portal", "the summon can be accepted", { ride = { state = "portal", summonUp = true, ritual = rit("s", 2) },
	shows = { "Undercity", "Accept summon" }, says = { act = "summon", cancel = false, finish = false } })
st("portal_unnamed", "the game does not say who summons", { ride = { state = "portal", summonUp = true, summonNoName = true },
	shows = { "Undercity", "Accept summon" }, says = { act = "summon", cancel = false, finish = false } })
st("wrong_map", "the summoner stands somewhere else", { ride = { state = "portal", summonUp = true }, map = { false, "Durotar" },
	shows = { "Undercity", "Summoner is in %s", "Accept summon", "Cancel ride" }, says = { act = "summon", cancel = true, finish = false, note = true } })
st("wrong_map_unknown", "nobody of the group seems to be there", { ride = { state = "portal", summonUp = true }, map = { false },
	shows = { "Undercity", "Check before accepting", "Accept summon", "Cancel ride" }, says = { act = "summon", cancel = true, finish = false, note = true } })
st("danger", "enemies near the landing place", { ride = { state = "summoning", ritual = rit("h", 1, { danger = 1 }) },
	shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = { act = false, cancel = true, finish = false, note = true } })
st("danger_fight", "a fight at the landing place", { ride = { state = "portal", summonUp = true, ritual = rit("s", 2, { danger = 2 }) },
	shows = { "Undercity", "Accept summon" }, says = { act = "summon", cancel = false, finish = false, note = true } })
st("second_warlock", "another Warlock of the crew summons", { ride = { state = "summoning", summoner = BOB, payee = BOB, payto = "Bob", ritual = rit("h", 1, { caster = BOB }) },
	shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = WAITS })
st("crew_ride", "a crew ride: no fare", { ride = { state = "ingroup", crewRide = true, price = 0 },
	shows = { "Undercity", "Crew ride", "Cancel ride" }, says = WAITS })
st("guild_ride", "a guild ride on the house", { ride = { state = "ingroup", guildRide = true, price = 0 }, shows = { "Undercity", "Cancel ride" }, says = WAITS })
st("gift", "the driver gives the ride as a gift", { ride = { state = "ingroup", gifted = true, price = 0 }, shows = { "Undercity", "Gift", "Cancel ride" }, says = WAITS })
st("creator", "a summon of Wuber's maker", { ride = { state = "ingroup" }, crown = "creator", gold = true, shows = { "Undercity", "Cancel ride" }, says = WAITS })
st("creator_portal", "the same, with the summon box up", { ride = { state = "portal", summonUp = true }, crown = "creator", gold = true,
	shows = { "Undercity", "Accept summon" }, says = { act = "summon", cancel = false, finish = false } })
local function row(words) return { act = false, cancel = true, finish = false, row = words } end
st("paid_before", "the fare was traded before the summon", { ride = { state = "ingroup", paidSoFar = 5000, paid = 5000 },
	shows = { "Undercity", "Nothing to pay", "Paid %s to %s", "Waiting for the portal", "Cancel ride" }, says = row("Nothing to pay | Paid 50s to Mia") })
st("paid_part_before", "20s of 50s were traded before the summon", { ride = { state = "ingroup", paidSoFar = 2000 },
	shows = { "Undercity", "30s", "Pay when you land", "Cancel ride" }, says = row("30s | Pay when you land") })
st("no_charge", "the driver asks for nothing", { ride = { state = "ingroup", price = 0 },
	shows = { "Undercity", "Nothing to pay", "Cancel ride" }, says = row("Nothing to pay | ") })
st("riding_simple", "the simple view", { ride = { state = "summoning", ritual = rit("h", 1) }, simple = true,
	shows = { "Undercity", "Summon on its way", "Cancel ride" }, says = { act = false, cancel = true, finish = false } })
st("riding_fight", "the summon can be accepted, in a fight", { ride = { state = "portal", summonUp = true }, fight = true,
	shows = { "Undercity", "Accept summon" }, says = { act = "summon", cancel = false, finish = false } })
st("riding_long", "the longest names, a line, a warning", { ride = { state = "summoning", driver = LONG, dest = "Light's Hope Chapel", summoner = "Maximiliana Longfellow",
	service = "Bartholomewx's Very Fine Rides", ritual = rit("h", 1, { danger = 2, caster = "Maximiliana Longfellow" }) },
	shows = { "Light's Hope Chapel", "Summon on its way", "Cancel ride" }, says = { act = false, cancel = true, finish = false, note = true } })
st("creator_line", "a summon of Wuber's maker, long names, while the clickers click", { ride = { state = "summoning", driver = LONG, summoner = "Maximiliana Longfellow", ritual = rit("h", 1) }, crown = "creator", gold = true,
	shows = { "Clickers", "Cancel ride" }, says = WAITS })
st("dead", "the rider is dead: no summon reaches them", { ride = { state = "ingroup" }, dead = true,
	shows = { "Undercity", "Come back to life first.", "Waiting for the portal", "Cancel ride" }, says = WAITS })
st("dead_portal", "dead with the summon box up", { ride = { state = "portal", summonUp = true }, dead = true,
	shows = { "Undercity", "Come back to life first.", "Accept summon" }, says = { act = "summon", cancel = false, finish = false } })

-- (4.2.1) A wait that leads nowhere. The page says what has not come and offers another driver, or the note when nobody else goes there.
local ANOTHER, BELL = { act = "another", cancel = true, finish = false }, { act = "bell", cancel = true, finish = false }
local NOBODY = "Nobody else goes to %s right now. You can keep waiting or cancel."
st("stall_next", "next in line for minutes, the driver is open, and no invite: another driver goes there", { ride = { state = "accepted", position = 1, eta = 20 }, group = "none",
	stall = "next", other = true, shows = { "Undercity", "No invite has come yet", "You can keep waiting or try another driver.", "Try another driver", "Cancel ride" }, says = ANOTHER })
st("stall_line", "fourth in a line that does not move: another driver goes there", { ride = { state = "accepted", position = 4, eta = 240 }, group = "none", driver = { state = "busy" },
	stall = "line", other = true, shows = { "Undercity", "This line isn't moving", "You can keep waiting or try another driver.", "Try another driver", "Cancel ride" }, says = ANOTHER })
st("stall_summon", "in the group for a long time, and nobody summons: another driver goes there", { ride = { state = "ingroup" },
	stall = "summon", other = true, shows = { "Undercity", "No summon has come yet", "You can keep waiting or try another driver.", "Try another driver", "Cancel ride" }, says = ANOTHER })
st("stall_over", "the mouse is on Try another driver: its note", { ride = { state = "ingroup" }, stall = "summon", other = true, over = "Try another driver",
	shows = { "Undercity", "No summon has come yet", "Try another driver", "Cancel ride" }, says = ANOTHER })
st("stall_nobody", "a line that does not move, and nobody else goes there: the bell", { ride = { state = "accepted", position = 4, eta = 240 }, group = "none", driver = { state = "busy" },
	stall = "line", shows = { "Undercity", "This line isn't moving", NOBODY, "Tell me when a driver opens", "Cancel ride" }, says = BELL })
st("stall_bell", "the same, and the bell is on", { ride = { state = "accepted", position = 4, eta = 240 }, group = "none", driver = { state = "busy" },
	stall = "line", bell = true, shows = { "Undercity", "This line isn't moving", NOBODY, "We'll tell you when one's online", "Cancel ride" }, says = BELL })
st("stall_long", "the longest names, nobody else goes there", { ride = { state = "ingroup", driver = LONG, dest = "Light's Hope Chapel", service = "Bartholomewx's Very Fine Rides" },
	stall = "summon", shows = { "Light's Hope Chapel", "No summon has come yet", NOBODY, "Tell me when a driver opens", "Cancel ride" }, says = BELL })

---------------------------------------------------------------------------
-- Pay: landed
---------------------------------------------------------------------------
page = "pay"
local function pays(total, to, more) -- (to = false: nobody has to be named)
	local out = { cancel = false, finish = true, total = total, to = to or "Mia", tips = true, baller = "off" }
	for k, v in pairs(more or {}) do out[k] = v end
	if out.act == nil then out.act = not out.trade and total > 0 and "openTrade" end -- (Pay opens the trade; with it open the page says what to type)
	return out
end
local LANDED = { state = "arrived" }
local function landed(more)
	local out = { state = "arrived" }
	for k, v in pairs(more or {}) do out[k] = v end
	return out
end
st("arrived", "landed, 50s, no tip", { ride = LANDED, shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("tip10", "ten percent", { ride = LANDED, tip = 10, shows = { "55s", "BALLER MODE", "End ride" }, says = pays(5500) })
st("tip20", "twenty percent", { ride = LANDED, tip = 20, shows = { "60s", "BALLER MODE", "End ride" }, says = pays(6000) })
st("tip_custom", "a tip of their own", { ride = LANDED, tip = 50, shows = { "75s", "BALLER MODE", "End ride" }, says = pays(7500) })
st("custom_open", "the choice of tips is open", { ride = LANDED, custom = true, shows = { "50s", "100%", "End ride" }, says = pays(5000, nil, { baller = false }) })
st("over_none", "the mouse is on No tip: its note", { ride = LANDED, over = "No tip", shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("over_tip", "the mouse is on 20 percent: its note", { ride = LANDED, over = "20%", shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("over_baller", "the mouse is on BALLER MODE: its note", { ride = LANDED, over = "BALLER MODE", shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("over_custom", "the mouse is on Custom: its note", { ride = LANDED, over = "Custom", shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("over_sum", "the mouse is on the sum: what to do with it", { ride = LANDED, over = "to pay now", shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("over_end", "the mouse is on End ride: its note", { ride = LANDED, over = "End ride", shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("baller", "BALLER MODE", { ride = landed({ baller = true }), shows = { "5g 50s", "BALLER MODE", "End ride" }, says = pays(55000, nil, { baller = "on" }) })
st("hour", "WUBER HOUR: BALLER MODE at half price", { ride = landed({ wuberHour = true, price = 6700 }), hour = true,
	shows = { "67s", "BALLER MODE", "End ride" }, says = pays(6700) })
st("hour_baller", "WUBER HOUR, BALLER MODE on", { ride = landed({ wuberHour = true, price = 6700, baller = true }), hour = true,
	shows = { "3g 17s", "BALLER MODE", "End ride" }, says = pays(31700, nil, { baller = "on" }) })
st("glow", "the tip counts for the driver's GLOW UP and lifts it", { ride = LANDED, tip = 10, driver = { ver = "2.9.0", glow = "2" },
	shows = { "55s", "BALLER MODE", "End ride" }, says = pays(5500) })
st("glow_off", "no tip: the sign stays dark", { ride = LANDED, driver = { ver = "2.9.0", glow = "2" }, shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("glow_baller", "BALLER MODE lifts the driver a tier", { ride = landed({ baller = true }), driver = { ver = "2.9.0", glow = "3" },
	shows = { "5g 50s", "BALLER MODE", "End ride" }, says = pays(55000, nil, { baller = "on" }) })
st("other_payee", "pay the Warlock who summoned", { ride = landed({ summoner = BOB, summonedBy = BOB, payee = BOB, payto = "Bob", crew = { "bob stone" } }),
	shows = { "50s", "End ride" }, says = pays(5000, "Bob") })
st("far", "the driver stands too far away for a trade", { ride = LANDED, far = true, shows = { "50s", "Go to %s to pay", "End ride" }, says = pays(5000, nil, { act = false }) })
st("ask_baller", "BALLER MODE was clicked: the question", { ride = LANDED, ballerAsked = true, shows = { "50s", "Tip %s on top?", "End ride" }, says = pays(5000) })
st("ask_unpaid", "End ride was clicked with the fare open: the question", { ride = LANDED, endAsked = true, shows = { "50s", "End without paying %s?" }, says = pays(5000) })
st("part_paid", "20s of 50s are paid", { ride = landed({ paidSoFar = 2000 }), shows = { "30s", "End ride" }, says = pays(3000) })
st("part_paid_tip", "20s are paid, ten percent of the whole fare on top", { ride = landed({ paidSoFar = 2000 }), tip = 10, shows = { "35s", "End ride" }, says = pays(3500) })
st("guild", "a guild ride: nothing to pay", { ride = landed({ guildRide = true, price = 0 }),
	shows = { { "Nothing to pay", part = true }, "BALLER MODE", "End ride" }, says = pays(0, nil, { tips = false, to = false }) })
st("guild_baller", "a guild ride with BALLER MODE", { ride = landed({ guildRide = true, price = 0, baller = true }),
	shows = { "5g", "BALLER MODE", "End ride" }, says = pays(50000, nil, { tips = false, baller = "on" }) })
st("paying", "the driver's trade is open", { ride = { state = "paying" }, trade = MIA, shows = { "50s", "Type %s, click Trade", "End ride" }, says = pays(5000, nil, { trade = true }) })
st("paying_tip", "the driver's trade is open, ten percent", { ride = { state = "paying" }, tip = 10, trade = MIA,
	shows = { "55s", "Type %s, click Trade", "End ride" }, says = pays(5500, nil, { trade = true }) })
st("paying_guild", "a guild ride, BALLER MODE, the trade is open", { ride = { state = "paying", guildRide = true, price = 0, baller = true }, trade = MIA,
	shows = { "5g", "Type %s, click Trade", "End ride" }, says = pays(50000, nil, { trade = true, tips = false, baller = "on" }) })
st("stranger", "somebody else opened a trade", { ride = LANDED, trade = FOX, shows = { "%s isn't your driver", "Don't pay this trade: pay %s.", "End ride" },
	says = pays(5000, nil, { act = false, note = true, share = false }) })
st("stranger_free", "somebody else opened a trade on a guild ride", { ride = landed({ guildRide = true, price = 0 }), trade = FOX,
	shows = { "%s isn't your driver", "Don't pay this trade: pay %s.", "End ride" }, says = pays(0, nil, { act = false, tips = false, note = true, share = false, to = false }) })
st("flight", "what flying would have cost", { ride = landed({ flightCost = 2300, flightExact = 1 }), tip = 10,
	shows = { "55s", "Flying here costs %s · this summon really costs %s", "End ride" }, says = pays(5500) })
st("pay_simple", "the simple view: three tips, no share", { ride = LANDED, simple = true, shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000, nil, { share = false }) })
st("pay_fight", "landed in a fight", { ride = LANDED, fight = true, shows = { "50s", "BALLER MODE", "End ride" }, says = pays(5000) })
st("pay_max", "the most there is to say: long names, a big sum, a rest, flying, a tip of 50 percent, BALLER MODE", { ride = landed({ driver = LONG, dest = "Light's Hope Chapel",
	price = 1230000, paidSoFar = 200000, baller = true, flightCost = 8730, flightExact = 1, summoner = "Maximiliana Longfellow", payee = "Maximiliana Longfellow", payto = "Maximiliana" }),
	tip = 50, driver = { ver = "2.9.0", glow = "4" }, shows = { "169g 50s", "End ride" }, says = pays(1695000, "Maximiliana", { baller = "on" }) })
st("pay_creator", "Wuber's maker: the gold card and what stands under it", { ride = landed({ flightCost = 2300, flightExact = 1 }), tip = 10, crown = "creator",
	shows = { "55s", "BALLER MODE", "End ride" }, says = pays(5500) })

---------------------------------------------------------------------------
-- The strip under the game's trade window (Wuber's own window is shut)
---------------------------------------------------------------------------
page = "strip"
st("strip", "what to type", { ride = { state = "paying" }, trade = MIA, says = { strip = "50" } })
st("strip_payee", "the Warlock who summoned trades", { ride = { state = "paying", summoner = BOB, summonedBy = BOB, payee = BOB, payto = "Bob", crew = { "bob stone" } }, trade = BOB,
	says = { strip = "50" } })
st("strip_tip", "with the tip chosen on the page", { ride = { state = "paying" }, tip = 10, trade = MIA, says = { strip = "55" } })
st("strip_flight", "with the line about flying", { ride = { state = "paying", flightCost = 2300, flightExact = 1 }, trade = MIA, says = { strip = "50" } })
st("strip_over", "far too much was typed", { ride = { state = "paying" }, trade = MIA, typed = 500000,
	shows = { "Check the gold: you typed %s, but %s is due." }, says = { strip = "50", over = true } })
st("strip_wrong", "somebody else opened the trade", { ride = { state = "paying" }, trade = FOX,
	shows = { "%s isn't your driver or crew. Don't pay this trade: pay %s." }, says = { wrong = true } })

---------------------------------------------------------------------------

function Rides.of(which)
	local out = {}
	for _, s in ipairs(states) do if s.page == which then out[#out + 1] = s end end
	return out
end
function Rides.get(id)
	for _, s in ipairs(states) do if s.id == id then return s end end
	error("no made-up ride called " .. tostring(id), 2)
end

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- everybody of the ride is a player of this world: the driver, the second Warlock, a stranger, a friend of the rider
local function cast(w, r, spot)
	for _, n in ipairs({ MIA, BOB, FOX, PIP, r.driver, r.payee }) do
		if not w:player(n) then w:addBot(n, { spot = "Undercity", class = n == FOX and "ROGUE" or "WARLOCK" }) end
		if spot then w:placePlayer(w:player(n), spot) end
	end
end

-- The game's own trade window comes and goes with a trade (the fake game leaves that to the test). Once for each player's window.
function Rides.tradeWindow(c)
	if c.ridesTrade then return end
	c.ridesTrade = true
	local tf, f = c.env.TradeFrame, c.env.CreateFrame("Frame")
	if (tf:GetWidth() or 0) < 1 then
		tf:SetSize(336, 424)
		tf:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 16, -116) -- (where the game puts its left window)
	end
	f:RegisterEvent("TRADE_SHOW")
	f:RegisterEvent("TRADE_CLOSED")
	f:SetScript("OnEvent", function(_, event) if event == "TRADE_SHOW" then tf:Show() else tf:Hide() end end)
end

-- (4.2.1) What a wait that leads nowhere has brought so far (r.way of Net.Rides), fifteen minutes old, and who else goes there.
function Rides.stall(c, r, s)
	local W, t = c.W, c.env.time()
	local from, place = t - 900, r.position or 1
	r.way = { at = from, backs = 0, sat = 0, most = 1 }
	if s.stall ~= "summon" then r.way.last, r.way.low, r.way.whole, r.way.least = place, place, place, place end
	if s.stall == "next" then r.way.at, r.way.open, r.way.word = t - 200, t - 200, t - 5 end
	if s.other then
		W.drivers["bea jones"] = { name = "Bea Jones", key = "bea jones", dest = r.dest, price = 12000, state = "open", team = 3, service = "Bea's Rides", heard = c.env.GetTime() }
	end
	W.Mod("UI.Rider.Confirm").Listening = function() return false end -- (long after the login: who has not been heard is not there)
	if s.bell and not c.W.UI.IsWatching(r.dest) then c.W.UI.ToggleWatch(r.dest) end
end

function Rides.before(w, c, s)
	Rides.tradeWindow(c)
	local W, env, t = c.W, c.env, c.env.GetTime()
	local me = c.player.name
	local landedNow = s.page == "pay" or s.page == "strip"
	local r = { id = "g1", driver = MIA, dest = "Undercity", from = "Orgrimmar", price = 5000, at = t, changed = t, heardAt = t, addr = MIA, service = "Mia's Rides", saved = 840, savedHow = "own" }
	for k, v in pairs(s.ride) do r[k] = v end
	r.driverKey = key(r.driver)
	if r.eta then r.etaAt = t + r.eta r.eta = math.max(0, r.eta) end
	if landedNow then r.arrivedAt, r.summonAccepted = env.GetServerTime(), true end
	W.SetAdvanced(s.simple ~= true)
	W.db.tipPct, W.db.rides = s.tip or 0, {}
	for k, v in pairs(s.db or {}) do W.db[k] = v end
	W.Sound = function() end
	cast(w, r, landedNow and "Undercity" or nil)
	if landedNow then w:placePlayer(c.player, "Undercity") end
	if s.group ~= "none" then w:group({ s.group == "other" and (me == PIP and BOB or PIP) or r.driver, me, s.group ~= "other" and r.payee ~= r.driver and r.payee or nil }) end
	if s.instance then c.player.inInstance = true end
	if s.dead then c.player.dead = true end
	if s.far then env.CheckInteractDistance = function() return false end end
	-- what the driver's row says; a place of its own is not needed here
	local row = { name = r.driver, key = r.driverKey, dest = r.dest, price = r.price, state = "open", team = 3, service = r.service, heard = t, badge = "star" }
	for k, v in pairs(s.driver or {}) do row[k] = v end
	if row.glow and W.GlowTier then row.glowTier = W.GlowTier(row.glow) end
	W.drivers[r.driverKey] = row
	if s.stall then Rides.stall(c, r, s) end
	if s.map then W.SummonerMapOK = function() return s.map[1], s.map[2] end
	elseif r.state == "portal" then W.SummonerMapOK = function() return true, "Undercity" end end
	if s.crown then
		W.db.fxNoNative = true -- (the crown turned by Wuber itself: the gallery cannot draw the game's own turning of a sheet)
		W.IsCreator = function(k) return s.crown == "creator" and W.Key(k) == r.driverKey end
	end
	if s.gold then W.GoldSummon = function() return true end end
	if s.hour then W.WuberHourWindow = function() return "active" end end
	if s.booking then W.Booking.State = function() return s.booking end end
	if s.invite then c.popups.PARTY_INVITE = { which = "PARTY_INVITE" } end
	-- (the ride's clock would move a made-up ride along: a state without a group would time out, a summon that is no summon would end)
	W.CheckRide, W.CheckArrival = function() end, function() end
	W.ride = r
	W.Fire("RIDE")
end

function Rides.later(w, c, s)
	if s.fight then w:enterCombat(c) end
	if s.trade then assert(w:openTrade(w:player(s.trade), c), "the made-up trade opens") end
	if s.typed then w:typeTradeMoney(c.player, 0, 0, s.typed) end
	if s.ballerAsked then w:advance(1) c:clickOn(c:findText("^" .. c.W.L["BALLER MODE"]:gsub("%p", "%%%0") .. "$")[1]) end
	if s.endAsked then w:advance(1) c:clickOn(c:findText("^" .. c.W.L["End ride"] .. "$")[1]) end
end

-- the strip under the game's trade window: Wuber's own frame there, on the screen
function Rides.strip(c)
	for _, f in ipairs({ c.env.TradeFrame:GetChildren() }) do if f:IsVisible() and f.label and f.overpay then return f end end
end

-- the words of the tip choice that open every tip there is (the old page's fourth key; it is shown in the full view only)
Rides.CUSTOM = "Custom"

function Rides.gallery(which, d)
	d.views = { "folded" } -- (the ride has one width)
	d.data = function(g) Rides.before(g.w, g.c, g.data) end
	d.states = {}
	for i, s in ipairs(Rides.of(which)) do
		local after = (s.fight or s.endAsked or s.ballerAsked or s.trade or s.typed or s.custom or s.over) and function(g)
			Rides.later(g.w, g.c, s)
			g.wait(1)
			if s.custom then g.click(g.c:findText("^" .. g.W.L[Rides.CUSTOM] .. "$")[1]) end
			if which == "strip" and g.UI.IsShown() then g.UI.Toggle(false) end
			if s.over then g.c:hoverOn(g.c:findText("^" .. g.W.L[s.over]:gsub("%p", "%%%0") .. "$")[1]) end
			g.wait(1)
		end or nil
		d.states[i] = { id = s.id, title = s.title, data = s, shows = s.shows, after = after }
	end
	return d
end

return Rides

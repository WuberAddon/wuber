-- 2.7.0: crew offers to a big crew that is mostly offline. Full names (crew alts often share a first name), one summary
-- line instead of one per name, the game's "No player named" line hidden for Wuber's own crew whispers only, no whisper
-- to a member Wuber already knows is offline, and the polite pace. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local OFF = { "Moss Runner", "Moss Walker", "Moss Jumper", "Moss Diver", "Moss Climber" }
local ALL = { "Moss Runner", "Moss Walker", "Moss Jumper", "Moss Diver", "Moss Climber", "Moss Skater", "Moss Rower",
	"Moss Hiker", "Moss Surfer", "Moss Racer" }
local NOT_FOUND = "No player named"

local function lock(w, name) return w:addClient(name, { spot = "Orgrimmar", class = "WARLOCK" }) end

local function setup()
	local w = T.newWorld()
	local ana = lock(w, T.ANA)
	T.settle(w)
	return w, ana, ana.W.Drive
end

local function shownNotFound(c)
	local n = 0
	for _, l in ipairs(c.chatShown) do
		if tostring(l.text):find(NOT_FOUND, 1, true) then n = n + 1 end
	end
	return n
end

-- the crew offers (TO) that left this window, by target
local function offersSent(w, from)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBERT" and e.from == from and e.text:find("^TO~") then out[#out + 1] = e end
	end
	return out
end

local function friends(c, list)
	c.env.C_FriendList = {
		GetNumFriends = function() return #list end,
		GetFriendInfoByIndex = function(i) return list[i] end,
	}
end

local function guild(c, list)
	c.env.IsInGuild = function() return true end
	c.env.GetNumGuildMembers = function() return #list end
	c.env.GetGuildRosterInfo = function(i)
		local m = list[i]
		if not m then return nil end
		return m.name, "Member", 2, 60, "Warlock", "Orgrimmar", "", "", m.online
	end
end

test("crew offers: one offline character is named in full and the game's own line is hidden", function()
	local w, ana, DR = setup()
	ok(DR.OfferCrew("Moss Runner"), "the offer goes out")
	w:advance(8)
	ok(ana:said("Nobody called Moss Runner is online, so that crew offer is gone."), "the full name")
	eq(shownNotFound(ana), 0, "the game's line is hidden")
	eq(DR.offers[ana.W.Key("Moss Runner")], nil, "the offer is gone, so it can be sent again")
	T.clean(w)
end)

test("crew offers: many offline characters give one summary line", function()
	local w, ana, DR = setup()
	local bea = lock(w, T.BEA)
	T.settle(w)
	DR.OfferCrew(T.BEA)
	for _, n in ipairs(OFF) do DR.OfferCrew(n) end
	w:advance(20)
	ok(ana:said("1 of your crew got the offer; 5 are not online"), "one short line")
	ok(not ana:said("Nobody called"), "no line per name")
	eq(shownNotFound(ana), 0, "none of the game's lines")
	ok(DR.offers[ana.W.Key(T.BEA)], "the one who is online still has the offer")
	ok(bea.W.Drive.pendingOffers[ana.W.Key(T.ANA)], "and the card")
	T.clean(w)
end)

test("crew offers: the game's line stays for a whisper the player typed, and for a name Wuber did not ask", function()
	local w, ana, DR = setup()
	ana:chatEvent("CHAT_MSG_SYSTEM", "No player named 'Moss Runner' is currently playing.")
	eq(shownNotFound(ana), 1, "no offer sent: shown")
	DR.OfferCrew("Moss Walker")
	w:advance(1)
	eq(shownNotFound(ana), 1, "Wuber's own whisper: hidden")
	ana:chatEvent("CHAT_MSG_SYSTEM", "No player named 'Moss Walker' is currently playing.")
	eq(shownNotFound(ana), 2, "a second line about that name is the player's own /w: shown")
	DR.OfferCrew("Moss Jumper")
	w:advance(30)
	ana:chatEvent("CHAT_MSG_SYSTEM", "No player named 'Moss Jumper' is currently playing.")
	eq(shownNotFound(ana), 3, "long after the offer: shown")
	T.clean(w)
end)

test("crew offers: a member the friends list or guild roster shows offline is not whispered", function()
	local w, ana, DR = setup()
	friends(ana, { { name = "Moss Runner", connected = false }, { name = "Moss Diver", connected = true } })
	guild(ana, { { name = "Moss Walker", online = false }, { name = "Moss Jumper-" .. "Elsewhere", online = true } })
	local sent, why = DR.OfferCrew("Moss Runner")
	eq(sent, false, "friends list: offline")
	eq(why, "offline")
	eq(DR.OfferCrew("Moss Walker"), false, "guild roster: offline")
	ok(DR.OfferCrew("Moss Diver"), "friends list: online, whispered")
	ok(DR.OfferCrew("Moss Climber"), "not known: whispered as before")
	w:advance(10)
	eq(#offersSent(w, T.ANA), 2, "two whispers left")
	ok(ana:said("0 of your crew got the offer; 4 are not online"), "skipped and bounced are counted together")
	T.clean(w)
end)

test("crew offers: a grouped character who is offline is not whispered, and is asked again once back", function()
	local w, ana, DR = setup()
	local bea = lock(w, T.BEA)
	w:group({ T.ANA, T.BEA })
	T.settle(w)
	w:player(T.BEA).online = false
	eq(DR.OfferCrew(T.BEA), false, "the group shows them offline")
	w:advance(10)
	eq(#offersSent(w, T.ANA), 0)
	ok(ana:said("Nobody called " .. T.BEA .. " is online"), "one name: said by name")
	w:player(T.BEA).online = true
	ok(DR.OfferCrew(T.BEA), "back: the offer goes out")
	w:advance(3)
	ok(bea.W.Drive.pendingOffers[ana.W.Key(T.ANA)])
	T.clean(w)
end)

test("crew offers: many at once follow the polite pace (4, then 1 a second)", function()
	local w, ana, DR = setup()
	for _, n in ipairs(ALL) do ok(DR.OfferCrew(n), n) end
	eq(#offersSent(w, T.ANA), 4, "four at once")
	w:advance(2.05)
	ok(#offersSent(w, T.ANA) <= 6, "then one a second")
	w:advance(20)
	eq(#offersSent(w, T.ANA), 10, "all of them in the end")
	ok(ana:said("0 of your crew got the offer; 10 are not online"), "one line after the last one")
	eq(shownNotFound(ana), 0)
	T.clean(w)
end)

test("crew names: a crew character is named in full", function()
	local w, ana, DR = setup()
	DR.SetCrewMember("Moss Runner", "lock", true)
	DR.SetCrewMember("Moss Walker", "helper", true)
	eq(DR.WhoIs(ana.W.Key("Moss Runner")), "Moss Runner")
	eq(DR.WhoIs(ana.W.Key("Moss Walker")), "Moss Walker")
	eq(DR.WhoIs(ana.W.Key(T.ANA)), T.ANA, "my own character")
	eq(ana.W.Full("Moss Runner-Somewhere"), ana.W.SplitName("Moss Runner-Somewhere"), "without the realm")
	T.clean(w)
end)

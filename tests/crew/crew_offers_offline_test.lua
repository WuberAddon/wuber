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

-- (2.9.5) A clicker taken with "Add anyway" who has Wuber after all: one player, several windows, 20 s are over before the next
-- window is reached. Their window's hello brings them the normal crew offer, once a session; only their own Yes counts.
local function plainWorld(class, before)
	local w = T.newWorld()
	local ana = lock(w, T.ANA)
	local bea = w:addClient(T.BEA, { spot = "Orgrimmar", class = class or "MAGE" })
	T.settle(w)
	w:group({ T.ANA, T.BEA })
	w:advance(3)
	if before then before(w, ana, bea) end
	local DR = ana.W.Drive
	ok(DR.OfferCrew(T.BEA), "setup: the driver offers")
	w:advance(21)
	ok(DR.AddPlainHelper(T.BEA), "setup: Add anyway")
	eq(DR.CrewEntry(ana.W.Key(T.BEA)).app, false, "setup: a helper without Wuber")
	return w, ana, bea, DR, ana.W.Key(T.BEA)
end
local function toBea(w) return #offersSent(w, T.ANA) end -- (every offer in these scenes is for her)
local function lines(c) return #c.chatShown end

for _, class in ipairs({ "MAGE", "WARLOCK" }) do
	test("crew offers 2.9.5: Add anyway, then their Wuber is heard: one quiet offer, and their Yes makes them a member (" .. class .. ")", function()
		local w, ana, bea, DR, k = plainWorld(class)
		local before = toBea(w)
		local shown = lines(ana)
		w:advance(70)
		eq(toBea(w), before + 1, "one more offer went out by itself")
		eq(lines(ana), shown, "nothing is printed for it")
		eq(DR.CrewEntry(k).app, false, "still a plain helper before the Yes")
		eq(DR.TrustKey(k), false, "and their group messages are not trusted")
		eq(DR.offers[k].state, "waiting", "the offer waits")
		ok(bea.W.Drive.pendingOffers[bea.W.Key(T.ANA)], "their window has the offer")
		bea.W.Drive.AnswerOffer(T.ANA, true)
		w:advance(20)
		eq(DR.CrewEntry(k).app, true, "a real member after the Yes")
		eq(DR.TrustKey(k), true, "trusted now")
		ok(DR.peers[k], "their window is heard")
		eq(bea.W.Drive.CaptainKey(), ana.W.Key(T.ANA), "their window is in the crew")
		w:advance(120)
		eq(toBea(w), before + 1, "never asked again")
		T.clean(w)
	end)
end

test("crew offers 2.9.5: a No or no answer leaves the plain helper in the crew, and a /reload never asks twice", function()
	local w, ana, bea, DR, k = plainWorld("WARLOCK")
	w:advance(70)
	local n = toBea(w)
	eq(n, 2, "the click's offer and the one by itself")
	bea.W.Drive.AnswerOffer(T.ANA, false)
	w:advance(3)
	eq(DR.offers[k].state, "no", "they said no")
	ok(DR.CrewEntry(k) and DR.CrewEntry(k).app == false, "still a plain helper")
	ana = w:reload(ana)
	w:advance(90)
	bea = w:reload(bea)
	w:advance(90)
	eq(toBea(w), n, "no further offer after two reloads")
	local m = ana.W.Drive.CrewEntry(k)
	ok(m and m.app == false, "still in the crew")
	T.clean(w)
end)

test("crew offers 2.9.5: no offer by itself in raid summons, from a member, or to another captain's member", function()
	local w, ana, _, DR, k = plainWorld("WARLOCK")
	ana.W.Char().mode = "raid"
	w:advance(70)
	eq(toBea(w), 1, "raid summons: none")
	ana.W.Char().mode = "sell"
	ana.W.Char().captain = "Someone Else"
	w:advance(40)
	eq(toBea(w), 1, "in somebody's crew myself: none")
	ana.W.Char().captain = ""
	local lockWas = DR.Lock
	DR.Lock = function() return "rr" end
	w:advance(40)
	eq(toBea(w), 1, "the old addon drives: none")
	DR.Lock = lockWas
	w:advance(40)
	eq(toBea(w), 2, "none of that any more: the one offer")
	T.clean(w)

	local cal = "Cal Stone"
	w, ana, _, DR, k = plainWorld("MAGE", function(w2, _, bea2)
		local c = lock(w2, cal)
		w2:advance(3)
		w2:group({ T.ANA, T.BEA, cal })
		w2:advance(3)
		ok(c.W.Drive.OfferCrew(T.BEA), "setup: the other captain offers")
		w2:advance(2)
		bea2.W.Drive.AnswerOffer(cal, true)
		w2:advance(5)
		eq(bea2.W.Drive.CaptainKey(), bea2.W.Key(cal), "setup: in the other crew")
	end)
	local n = toBea(w)
	w:advance(90)
	eq(toBea(w), n, "another captain's member: none")
	ok(DR.CrewEntry(k), "the row stays")
	T.clean(w)
end)

test("crew offers 2.9.5: the Crew page and the setup tell the truth about a plain helper whose Wuber is heard", function()
	local w, ana, bea, DR, k = plainWorld("WARLOCK")
	T.openDrive(ana)
	ana.W.Driver.ShowScreen("crew")
	w:advance(65)
	local function row()
		ana.W.Driver.Refresh(true)
		w:advance(1)
		local s = ana.W.Mod("UI.Driver.Screens").st.screens.crew
		for _, r in ipairs(s.members.list) do
			if r:IsShown() and r.person and r.person.key == k then return r.sub:GetText() end
		end
	end
	ok(tostring(row()):find("Waiting for Bea", 1, true), "waiting: " .. tostring(row()))
	bea.W.Drive.AnswerOffer(T.ANA, false)
	w:advance(3)
	ok(tostring(row()):find("said no", 1, true), "said no: " .. tostring(row()))
	DR.offers[k] = nil
	ok(not tostring(row()):find("no Wuber", 1, true), "never 'no Wuber' while it is heard: " .. tostring(row()))
	DR.apps[k] = nil
	local says = ana.W.Mod("UI.Driver.Wizard").plainState(k, T.BEA)
	eq(says, nil, "not heard: the old words stay")
	T.clean(w)
end)

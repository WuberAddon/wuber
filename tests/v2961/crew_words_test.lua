-- 2.9.9: a crew's messages (Drive/Team.lua). The "Join this crew?" card is written in Wuber's own words, whatever the offer
-- carries; one offer takes one answer, and the same one again changes nothing; and the version a crew member's window names is only
-- repeated in chat when it is a version. An offer that is said no to and made again, a slow yes and a full crew work as before.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 crew"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA = T.ANA, T.BEA

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function lock(w, name) return w:addClient(name, { spot = "Orgrimmar", class = "WARLOCK" }) end
-- the crew messages of one kind that left a window (a whisper to `to`, if given)
local function team(w, kind, from, to)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBERT" and e.result == 0 and not e.dropped and e.from == from and (not to or e.target == to)
			and e.text:match("^([^~]*)") == kind then out[#out + 1] = e end
	end
	return out
end
local function apart()
	local w = T.newWorld()
	local ana, bea = lock(w, ANA), lock(w, BEA)
	T.settle(w)
	return w, ana, bea
end

test("2961 crew: the card for a crew offer shows Wuber's own words, whatever the offer carries", function()
	for _, text in ipairs({ "some other words", "|cffff0000words in red|r", "Raid", "raid now", "" }) do
		local w, _, bea = apart()
		local seen = {}
		bea.W.Listen("DRIVE_OFFER", function(from, service) seen[#seen + 1] = { from, service } end)
		w:inject(ANA, "TO~1~" .. text, "WHISPER", bea, "WUBERT")
		w:advance(2)
		eq(#seen, 1, "one card")
		eq(seen[1][2], "", "no words of the sender: " .. text)
		eq(bea.W.Drive.pendingOffers[key(ANA)].service, "")
		if T.HAVE_UI then
			local all = {}
			for _, line in ipairs(bea:visibleTexts()) do all[#all + 1] = tostring(type(line) == "table" and line.text or line) end
			local screen = table.concat(all, "\n")
			ok(screen:find("Join Ana", 1, true), "control: the card is on the screen")
			ok(screen:find("You'll get a call to click the portal", 1, true), "with Wuber's own sentence")
			if text ~= "" then eq(screen:find("some other words", 1, true), nil) eq(screen:find("words in red", 1, true), nil) end
		end
		T.clean(w)
	end
end)

test("2961 crew: a real offer and a raid offer still show their card, and Yes joins", function()
	for _, kind in ipairs({ "crew", "raid" }) do
		local w, ana, bea = apart()
		ana.W.Char().service = "Ana's Summons"
		local seen = {}
		bea.W.Listen("DRIVE_OFFER", function(from, service) seen[#seen + 1] = service end)
		ok(ana.W.Drive.OfferCrew(BEA, kind == "raid" and "raid" or nil), "offered")
		w:advance(3)
		eq(#seen, 1, "the card is shown")
		eq(seen[1], kind == "raid" and "raid" or "", "the raid card for a raid, the crew card for a crew")
		eq(#team(w, "TO", ANA, BEA), 1)
		eq(T.fields(team(w, "TO", ANA, BEA)[1])[3], kind == "raid" and "raid" or "Ana's Summons", "the message is the same as before")
		ok(bea.W.Drive.AnswerOffer(ANA, true))
		w:advance(4)
		eq(ana.W.Drive.offers[key(BEA)].state, "yes")
		ok(ana.W.Drive.CrewEntry(key(BEA)), "Bea is in the crew")
		eq(key(bea.W.Drive.char().captain), key(ANA))
		T.clean(w)
	end
end)

test("2961 crew: the same yes again sends nothing and changes nothing", function()
	local w, ana, bea = apart()
	ok(ana.W.Drive.OfferCrew(BEA))
	w:advance(3)
	bea.W.Drive.AnswerOffer(ANA, true)
	w:advance(5)
	local lists = #team(w, "CRW", ANA)
	ok(lists > 0, "control: the crew list went out")
	for _ = 1, 30 do w:inject(BEA, "TY~1~L", "WHISPER", ana, "WUBERT") w:advance(1) end
	w:advance(10)
	eq(#team(w, "CRW", ANA), lists, "no further list")
	eq(#ana.W.Drive.char().crew, 1, "one Bea")
	-- the captain takes her out: a late yes for the old offer does not bring her back
	ana.W.Drive.RemoveCrew(BEA)
	w:advance(3)
	eq(#ana.W.Drive.char().crew, 0, "control: out")
	w:inject(BEA, "TY~1~L", "WHISPER", ana, "WUBERT")
	w:advance(3)
	eq(#ana.W.Drive.char().crew, 0, "still out")
	-- a new offer takes a new yes
	w:advance(60)
	ok(ana.W.Drive.OfferCrew(BEA), "offered again")
	w:advance(3)
	bea.W.Drive.AnswerOffer(ANA, true)
	w:advance(5)
	eq(#ana.W.Drive.char().crew, 1, "back in")
	T.clean(w)
end)

test("2961 crew: no, a new offer, then yes; and a yes that comes late still counts", function()
	local w, ana, bea = apart()
	ok(ana.W.Drive.OfferCrew(BEA))
	w:advance(3)
	bea.W.Drive.AnswerOffer(ANA, false)
	w:advance(3)
	eq(ana.W.Drive.offers[key(BEA)].state, "no")
	w:advance(60)
	ok(ana.W.Drive.OfferCrew(BEA))
	-- her window is slow: the captain already reads "no Wuber heard"
	w:advance(45)
	ok(ana.W.Drive.offers[key(BEA)].state ~= "yes" and ana.W.Drive.offers[key(BEA)].state ~= "no", "still open")
	bea.W.Drive.AnswerOffer(ANA, true)
	w:advance(5)
	eq(ana.W.Drive.offers[key(BEA)].state, "yes")
	ok(ana.W.Drive.CrewEntry(key(BEA)), "in the crew")
	T.clean(w)
end)

test("2961 crew: a yes to a full crew is told once that it is full", function()
	local w, ana = apart()
	local DR = ana.W.Drive
	ok(DR.OfferCrew(BEA))
	w:advance(2)
	for i = 1, DR.CREW_MAX do DR.char().crew[i] = { name = "Full " .. string.char(64 + i) .. "xx", role = "helper", app = false } end
	for _ = 1, 10 do w:inject(BEA, "TY~1~L", "WHISPER", ana, "WUBERT") w:advance(1) end
	w:advance(10)
	eq(#team(w, "TL", ANA, BEA), 1, "told once")
	eq(#DR.char().crew, DR.CREW_MAX)
	T.clean(w)
end)

-- one hello of Bea's window, naming `version`; returns the chat lines about another version
local function hello(version)
	local w, ana = apart()
	w:group({ ANA, BEA })
	w:advance(1)
	local DR = ana.W.Drive
	DR.on, DR.versionHint = true, nil
	DR.char().crew = { { name = BEA, role = "lock" } }
	DR.peers[key(BEA)] = nil
	local mark = #ana.chatLines
	DR.OnTeamAddon(DR.TPREFIX, "HI~1~" .. version .. "~5~0~0~0~L~WARLOCK~Orgrimmar~1454", "PARTY", BEA)
	w:advance(1)
	local said = {}
	for i = mark + 1, #ana.chatLines do
		if tostring(ana.chatLines[i]):find("runs Wuber", 1, true) then said[#said + 1] = tostring(ana.chatLines[i]) end
	end
	local peer = DR.peers[key(BEA)]
	eq(ana.W.lastError, nil)
	T.clean(w)
	return said, peer
end

test("2961 crew: a hello whose version is no version is a hello like any other, and its words are not repeated", function()
	for _, text in ipairs({ "9.9.9 and more words", "some words", "9.9.9-two words", "|cffff00009.9.9|r", "9.9.9-aaaaaaaaaaaaaaaa", "" }) do
		local said, peer = hello(text)
		eq(#said, 0, "nothing in chat: " .. text)
		ok(peer, "the member is known")
		eq(peer.version, "?")
		eq(peer.role, "L", "with her role")
		eq(peer.shards, 5, "and her shards")
	end
end)

test("2961 crew: a member with another version is still named with it", function()
	for text, number in pairs({ ["2.9.5"] = "2.9.5", ["2.9.5-dev"] = "2.9.5", ["2.10.0-rc1"] = "2.10.0", ["3.0"] = "3.0" }) do
		local said, peer = hello(text)
		eq(#said, 1, "said once: " .. text)
		ok(said[1]:find("runs Wuber " .. number .. ",", 1, true), said[1])
		eq(peer.version, text)
	end
end)

-- (4.2.1) only an older window is told of
test("2961 crew: a member whose copy names a newer version is not told of; one with an older version still is", function()
	for _, text in ipairs({ "4.2.2", "4.2.2-dev", "4.3.0", "9.9.9" }) do
		local said, peer = hello(text)
		eq(#said, 0, "nothing in chat: " .. text .. ": " .. tostring(said[1]))
		eq(peer.version, text, "the member is known, with the version")
	end
	eq(#hello("4.2.0"), 1, "4.2.0 is the older one")
end)

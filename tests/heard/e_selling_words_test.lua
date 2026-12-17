-- Heard in chat: a seller who writes "selling", "cheap", "gold", "dm me" or "w me pls" is read when the whole line is one plain
-- advert for one summon to one known place; everything else with those words in it stays out. Every line in this file is
-- INVENTED (no real chat, no player names); the kept real ones are in tests/chatlines. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, a.W.Drive, a.W
end

-- INVENTED sellers: line, place, price in copper (false: none named)
local SELLERS = {
	{ "selling summon to Booty Bay 3g pst", "Booty Bay", 30000 },
	{ "Selling summons to org 50s", "Orgrimmar", 5000 },
	{ "SELLING SUMMONS TO UC 1G!!", "Undercity", 10000 },
	{ "Selling lock summons to tb for 1g", "Thunder Bluff", 10000 },
	{ "selling cheap summons to Ironforge 40s, w me", "Ironforge", 4000 },
	{ "WTS cheap summons to Orgrimmar 50s", "Orgrimmar", 5000 },
	{ "WTS cheap warlock summon to Undercity, whisper me", "Undercity", false },
	{ "cheap lock summons to Stormwind 60s, pst", "Stormwind", 6000 },
	{ "Selling summons to Orgrimmar, whisper me", "Orgrimmar", false },
	{ "offering summons to Darnassus 2 gold", "Darnassus", 20000 },
	{ "Lock selling summons to Ratchet 1g50s, pm me pls", "Ratchet", 15000 },
	{ "selling summons to Gadgetzan 1.5g", "Gadgetzan", 15000 },
	{ "selling summons to Everlook 1g 50s dm me", "Everlook", 15000 },
	{ "Selling summons > Orgrimmar 1g", "Orgrimmar", 10000 },
	{ "selling sumons to undercity 75 silver", "Undercity", 7500 },
	{ "selling summons to UC 1g each, whisper me for inv", "Undercity", 10000 },
	{ "selling summons UC 1g", "Undercity", 10000 },
	{ "Selling summons 2 org 1g", "Orgrimmar", 10000 },
}

-- INVENTED hard not-sellers, by kind. Each has at least one of the words that used to keep a line out.
local NOT_SELLERS = {
	["gold seller"] = {
		"selling gold cheap, summons to Orgrimmar 1g",
		"cheap gold 100g, free summons to Orgrimmar",
		"Selling gold and summons to Undercity 1g",
		"WTS gold, summon to Orgrimmar for delivery",
		"selling 100 gold summon to Orgrimmar 5s",
		"selling summons to Orgrimmar 5 usd",
		"selling summons to Orgrimmar 100 gold = $5",
		"selling summons to Orgrimmar 1g cheap gold dot com",
		"cheapest gold on the realm, summons to Stormwind 1g",
		"selling summons to Orgrimmar 1500 gold",
	},
	["boost or carry"] = {
		"selling boost with summons to Stratholme 5g",
		"Selling SM boost, summon to Scarlet Monastery 1g",
		"selling ZF carry, summons to Gadgetzan 2g w me",
		"cheap boosts to 40, summons to Stratholme 2g",
		"Mage selling Maraudon boost summons included 3g",
		"selling summons to Zul'Farrak 2g boost included",
		"selling Scholomance runs 5g, summons to Scholomance",
		"WTS cheap dungeon carry, summon to Uldaman 1g",
		"selling Onyxia lockout, summon to Onyxia 10g",
		"Selling MC run spot 50 gold, summons to Blackrock Mountain",
	},
	["shop for items"] = {
		"selling runecloth 2g, summon to Orgrimmar 1g",
		"selling Lionheart Helm 800 gold, summons to org",
		"cheap bags in Orgrimmar 1g, summons too",
		"selling thorium bars cheap, summon to UC 1g",
		"selling herbs in Orgrimmar 1g pst",
		"WTS mount 80 gold Orgrimmar summon me",
		"selling soul shards and summons to Orgrimmar 1g",
		"Selling healthstones 10s and summons to Orgrimmar 1g",
		"selling summoning scroll to Orgrimmar 2g",
		"cheap enchants in Stormwind, summons 1g, dm me",
		"selling Silithus summons 5g pst",
		"selling summon pet Orgrimmar 5g w me",
	},
	["guild advert"] = {
		"guild selling summons to Orgrimmar 1g for members",
		"<The Cheap Seats> recruiting, summons to Orgrimmar, dm me",
		"<Gold Diggers> summons to Orgrimmar 1g",
		"Guild recruiting, cheap summons to Undercity for raiders, pst",
		"selling guild charter signatures 1g Orgrimmar summon",
		"join us, cheap summons to Stormwind 50s",
		"our guild has cheap summons to Ironforge 50s",
		"raid tonight, gold dkp, summons to Blackrock Mountain, dm me",
	},
	["Mage's portal"] = {
		"selling portals to Orgrimmar 1g",
		"Selling portals and summons to Undercity 1g",
		"Mage selling summons to Orgrimmar 1g",
		"selling mage summons to Stormwind 1g",
		"cheap portal to Ironforge 50s w me pls",
		"cheap ports to Stormwind 40s, no summons",
		"selling teleport to Thunder Bluff 1g, like a summon",
		"selling ports UC 1 gold pst",
		"selling water and summons to Darnassus 1g",
		"cheap portals to Orgrimmar and summons 50s dm me",
	},
	["rider who buys"] = {
		"whos selling summons to Orgrimmar 1g",
		"who is selling summon to Undercity pls",
		"any lock selling summons to Orgrimmar 1g",
		"is a warlock selling summons to Stormwind",
		"lf someone selling summons to Stormwind 1g",
		"need cheap summon to Ironforge 50s",
		"cheap summon to Stormwind pls",
		"cheap summon to Stormwind 50s",
		"cheap summon to Orgrimmar 50s pls",
		"summon to Orgrimmar 1 gold pls",
		"summon to Orgrimmar 1 gold dm me",
		"summon me to Orgrimmar 1 gold",
		"buying cheap summon to Undercity 1g dm me",
		"selling summons to Orgrimmar 1g?",
		"selling summon to Orgrimmar pls",
		"selling summon to Orgrimmar",
		"will give 2 gold for summon to Orgrimmar, dm me",
		"i have 1 gold for a summon to Undercity pls",
		"pls sell me a summon to Orgrimmar 1g",
		"selling me a summon to Orgrimmar 1g",
		"got 1g, selling summons to Orgrimmar anyone",
	},
	["not one clear offer"] = {
		"selling summons to Orgrimmar 1g and Undercity 2g",
		"selling summons to Orgrimmar, Undercity 1g",
		"selling summons from Undercity to Orgrimmar 1g",
		"selling summons Orgrimmar > Undercity 1g",
		"selling summons to Orgrimmar 1g, Undercity 2g, w me",
		"selling summons to Orgrimmar 1g or 2g",
		"selling summons to Orgrimmar 1g, 3g for two",
		"selling summons 1g whisper me",
		"selling summons to anywhere 1g",
		"selling cheap summons 50s dm me",
		"selling summons to dm 1g",
		"selling summons dm me 1g",
		"selling summons to the raid 1g Orgrimmar",
	},
	["talk"] = {
		"not selling summons to Orgrimmar 1g",
		"stop selling summons to Orgrimmar 1g",
		"he is selling summons to Orgrimmar 1g",
		"the lock selling summons to Orgrimmar 1g is a scammer",
		"was selling summons to Orgrimmar 1g yesterday",
		"no more selling summons to Orgrimmar 1g",
		"lol selling summons to Orgrimmar 50 gold",
		"cheap summons to Orgrimmar 1g would be nice",
		"dont dm me for summons to Orgrimmar 1g",
		"we are selling summons to Orgrimmar 1g",
		"locks selling summons to Orgrimmar 1g",
		"my friend selling summons to Orgrimmar 1g",
		"selling clicks for summons to Orgrimmar 1g",
	},
}

test("heard selling words: a plain advert with selling, cheap, gold, dm me or pls is a seller (invented lines)", function()
	local w, DR = driverWorld()
	local bad = {}
	for _, r in ipairs(SELLERS) do
		local place, price = DR.SellerLine(r[1])
		if place ~= r[2] or price ~= (r[3] or nil) then
			bad[#bad + 1] = r[1] .. " -> " .. tostring(place) .. ", " .. tostring(price)
		end
	end
	eq(#bad, 0, "sellers missed or read wrongly:\n" .. table.concat(bad, "\n"))
	T.clean(w)
end)

test("heard selling words: hard not-sellers with those words stay out (invented lines)", function()
	local w, DR = driverWorld()
	local n, seen, bad = 0, {}, {}
	for kind, lines in pairs(NOT_SELLERS) do
		for _, line in ipairs(lines) do
			local low = " " .. line:lower():gsub("[^%a]+", " ") .. " "
			ok(low:find(" sell") or low:find("cheap") or low:find(" gold ") or low:find(" dm ") or low:find(" pls "),
				"has one of the words: " .. line)
			ok(not seen[line], "written once: " .. line)
			seen[line], n = true, n + 1
			local place = DR.SellerLine(line)
			if place ~= nil then bad[#bad + 1] = kind .. ": " .. line .. " -> " .. tostring(place) end
		end
	end
	eq(#bad, 0, "read as a seller:\n" .. table.concat(bad, "\n"))
	ok(n >= 60, "enough lines (" .. n .. ")")
	T.clean(w)
end)

-- One word too many and the line is not understood: each of these at every position of a good line.
test("heard selling words: one foreign word anywhere in a good line keeps it out", function()
	local w, DR = driverWorld()
	local n, bad = 0, {}
	for _, line in ipairs({ "selling summons to Orgrimmar 1g w me pls", "cheap summons to Thunder Bluff 50s dm me", "lock selling cheap summon to Undercity 1 gold" }) do
		ok(DR.SellerLine(line) ~= nil, "a seller without it: " .. line)
		local words = {}
		for word in line:gmatch("%S+") do words[#words + 1] = word end
		for _, extra in ipairs({ "boost", "carry", "portal", "port", "mage", "guild", "wtb", "lf", "buying", "need", "anyone", "who", "any", "not",
			"gold", "runecloth", "stone", "and", "from", "Stormwind", "Barrens", "http", "com", "usd", "we", "raid", "run", "my", "7" }) do
			for at = 1, #words + 1 do
				local t = {}
				for i = 1, #words do
					if i == at then t[#t + 1] = extra end
					t[#t + 1] = words[i]
				end
				if at == #words + 1 then t[#t + 1] = extra end
				local made = table.concat(t, " ")
				-- ("1 gold gold", "Thunder Barrens Bluff": still no plain advert)
				n = n + 1
				local place = DR.SellerLine(made)
				if place ~= nil then bad[#bad + 1] = made .. " -> " .. tostring(place) end
			end
		end
	end
	eq(#bad, 0, "read as a seller:\n" .. table.concat(bad, "\n"))
	ok(n >= 600, "lines tried (" .. n .. ")")
	T.clean(w)
end)

-- Every name of every place: "selling" answers the place "WTS" answers, or nothing ("dm" alone could be two dungeons).
test("heard selling words: selling names the same place as WTS, for every place name", function()
	local w, DR = driverWorld()
	local read, bad = 0, {}
	for _, entry in ipairs(DR.PLACES) do
		for i = 2, #entry do
			local place = DR.SellerLine("selling summons to " .. entry[i] .. " 1g")
			if place ~= nil then
				read = read + 1
				local wts = DR.SellerLine("WTS summons to " .. entry[i] .. " 1g")
				if place ~= wts then bad[#bad + 1] = entry[i] .. " -> " .. tostring(place) .. ", WTS " .. tostring(wts) end
			end
		end
	end
	eq(#bad, 0, "another place than WTS:\n" .. table.concat(bad, "\n"))
	ok(read >= 200, "place names read (" .. read .. ")")
	T.clean(w)
end)

test("heard selling words: the advert filter and the chat reader still refuse or ignore these lines", function()
	local w, DR, W = driverWorld()
	DR.opts().autoInvite, DR.opts().watchPublic = true, true
	ok(DR.SetOpen(true), "driver open in Orgrimmar")
	w:advance(3)
	for _, line in ipairs({ "Selling summons to Orgrimmar 1g", "cheap summons to Orgrimmar 50s", "WTS summons to Orgrimmar 1 gold" }) do
		eq(DR.SellerLine(line), "Orgrimmar", "heard as a seller: " .. line)
		eq(W.SentenceSpam(line, true), "word", "refused in a driver's own line: " .. line)
		eq((DR.Careful(line, "public", "Dan Miller")), "ignore", "never a rider: " .. line)
	end
	T.clean(w)
end)

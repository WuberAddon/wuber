-- Audit of DR.SellerLine (Wuber/Drive/Careful.lua) on real chat lines already in the repository's test files,
-- hand-sorted into sellers and not-sellers before running DR.SellerLine, plus invented edge-case lines kept apart.
-- Test-only: nothing under Wuber/ is changed. Loaded by tests/run.lua; lua5.1 tests/run.lua "seller audit"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	return w, a.W.Drive
end

local function loadSellersTxt(path)
	local f = assert(io.open(path, "r"), path .. " opens")
	local rows = {}
	for row in f:lines() do
		row = row:gsub("\r$", "")
		if row ~= "" and row:sub(1, 1) ~= "#" then
			local cells = {}
			for cell in (row .. "\t"):gmatch("([^\t]*)\t") do cells[#cells + 1] = cell end
			rows[#rows + 1] = { kind = cells[1], text = (cells[2]:gsub("\\n", "\n")), place = cells[3], price = cells[4], why = cells[5] }
		end
	end
	f:close()
	return rows
end

-- Hand-sorted real Trade/General lines from tests/chatlines/real_lines_test.lua (17 Dec 2026)
local REAL_LINES_SELLERS = {
	{ text = "long way to THUNDER BLUFF? summons for tips /w me", place = "Thunder Bluff", src = "tests/chatlines/real_lines_test.lua" },
}

local REAL_LINES_NOT_SELLERS = {
	-- Riders asking for portals/summons
	"org port pls",
	"wtb org port",
	"WTB og port",
	"lf orgimmar port",
	"WTB OG to TB port",
	"wtb UC port :)",
	"LF UC Port 50s",
	"WTB port for UC",
	"lf mage for UC port + water",
	"WTB UC > TB port",
	"WTB TB PORT 1G",
	"wtb EPL port",
	"wtb loch modan port for sleeping bag",
	"lf portal OG-UC",
	"WTB portal OG - UC 1g",
	"need tp og- uc",
	"LF PORTAL UC-OG",
	"WTB portal UC - ORG",
	"WTB portal undercity-ogr",
	"Portal von ORg nach UC - 50s?",
	"WTB UC portal form ORg",
	"WTB portal to ogri",
	"MAGE PORTAL TO OGRI PLEASE I PAY",
	"evening any mage who can port me to oggri?",
	"LF PORT UC -> OGR",
	"WTB OGRI PORTAL from UC",
	"wtb summon to org w me",
	"can you summon me to org?",
	"anyone can summon me to org",
	"LF summon to org, tank here",
	"any lock can summ me to org?",
	"LF free portal to og",
	"Any portal from UC to org?",
	"WTB SUM - Gadget",
	"WTB portal ogr-tunderbluff",
	-- Group finders & lockboxes
	"LF Tank ZF Full Run Summon ready",
	"LF Tank ZF full run have Summ",
	"LF Healer DME last boss only (can sum)",
	"LF healer for the prison can summon",
	"onyxia test of skill need all winterspring can summ",
	"LF tank & heal for City of Dalaran. 3 DPS (priest lock pala) ready.",
	"anyone in UC doing lock boxes? Need some doing :)",
	"LF Rogue lock pick 175 and 125",
	-- Mages selling portals
	"Portals to TB UC OG come to me",
	"portals from UC. 80 silvers. Water on demand with every tp thx",
	"Free portal UC > OG mp",
	"TP for UC in OG dispo",
}

-- Hand-sorted lines from tests/chatlines/misread.txt
local MISREAD_SELLERS = {
	{ text = "WTS summons to Orgrimmar 1g, whisper me inv", place = "Orgrimmar", src = "tests/chatlines/misread.txt" },
	{ text = "WTS summons to Orgrimmar 1g, w me", place = "Orgrimmar", src = "tests/chatlines/misread.txt" },
}

local MISREAD_NOT_SELLERS = {
	"Port Orgrimmar",
	"WTS Port Orgrimmar 2g, WTB mage portal to SW",
	"LF sleeping bag summons",
	"LF MAGE portal",
	"[Wuber] Summons to Orgrimmar, whisper me",
	"wtb support org",
	"lf important org",
	"WTB summon to Undercity",
	"|cff9d9d9d|Hitem:12345::::::::60:::::|h[Portal Scroll: Orgrimmar]|h|r wtb summon to Orgrimmar pls",
	"WTB summon to Orgrimmar |cff71d5ff|Hspell:23161|h[Summon Dreadsteed]|h|r",
	"can i train dagggers in org? or UC",
	"WTB summon to Orgrimmar",
	"Any summons to org?",
}

-- Hand-sorted lines from tests/chatlines/book_from_chat_test.lua
local BOOK_CHAT_SELLERS = {
	{ text = "WTS summons to Undercity 50s", place = "Undercity", src = "tests/chatlines/book_from_chat_test.lua" },
}

local BOOK_CHAT_NOT_SELLERS = {
	"[Wuber] Selling summons to Undercity, 50s.",
	"[wuber] Selling summons to Undercity, 50s.",
	"[Wuber] Selling summons to Orgrimmar, 50s.",
	"[Wuber Eats] Conjured water in Orgrimmar!",
}

-- Invented edge-case lines (kept strictly apart from repo lines; zero player names)
local INVENTED = {
	sellers = {
		"WTS warlock sum to Gadgetzan 2g",
		"selling summon to Booty Bay 3g pst",
		"Warlock summon to Orgrimmar 1g, whisper for invite",
		"WTS summs to Felwood 2g",
		"selling summon 2 Orgrimmar 1g pls",
		"cheapest summons to Stormwind 50s, msg me",
	},
	not_sellers = {
		"WTS mage portal to Orgrimmar 1g",
		"WTT summon to Orgrimmar for runecloth",
		"Guild <Nightwatch> recruiting all! Summons to Orgrimmar for raid",
		"Haha imagine paying 5g for a summon to Orgrimmar",
		"WTB summon to Orgrimmar 2g",
		"LF mage water in Orgrimmar 1g",
		-- a carry, a farm or a boost that also has a summon ready
		"WTS Onyxia head quest carry 100g, summon to cave ready",
		"WTS Zul'Gurub idol farm carry 50g, summon ready",
		"WTS Zul'Gurub idol farm 50g, summon ready",
		"WTS Scarlet Monastery boost 3g, summon ready",
		"WTS Scholomance boosting 5g, summons ready",
		"WTS Maraudon run 4g, summon ready",
		"WTS Stratholme runs 5g each, summon available",
		"WTS Onyxia carries 100g, summons included",
		"offering Zul'Farrak farming 2g, summon ready",
		"cheapest summon to Stormwind pls",
		"cheapest summons to Stormwind?",
		"cheapest summons to Stormwind",
		"selling summon to Stormwind pls",
		"summon to Stormwind 1g pls",
	},
}

-- Known real sellers currently missed by DR.SellerLine (kept as exact audit record; Wuber/Drive/Careful.lua untouched)
local KNOWN_MISSED_SELLERS = {
	["tests/chatlines/real_lines_test.lua: long way to THUNDER BLUFF? summons for tips /w me"] = true,
}

local KNOWN_INVENTED_MISSED = {
	["Warlock summon to Orgrimmar 1g, whisper for invite"] = true,
}

test("seller audit: repo real chat lines match hand-sorted sellers (with known misses) and 0 false positives", function()
	local w, DR = driverWorld()
	local unexpectedMisses, falsePositives = {}, {}
	local repoSellerTotal, repoNotSellerTotal, repoSellerHits = 0, 0, 0

	-- 1. tests/chatlines/sellers.txt
	local stRows = loadSellersTxt("tests/chatlines/sellers.txt")
	for _, r in ipairs(stRows) do
		local place = DR.SellerLine(r.text)
		if r.kind == "seller" then
			repoSellerTotal = repoSellerTotal + 1
			local key = "sellers.txt: " .. r.text
			if place == nil then
				if not KNOWN_MISSED_SELLERS[key] then unexpectedMisses[#unexpectedMisses + 1] = key end
			else
				repoSellerHits = repoSellerHits + 1
				eq(place, r.place, "place for " .. r.text)
			end
		else
			repoNotSellerTotal = repoNotSellerTotal + 1
			if place ~= nil then
				falsePositives[#falsePositives + 1] = "sellers.txt: " .. r.text .. " -> " .. tostring(place)
			end
		end
	end

	-- 2. tests/chatlines/real_lines_test.lua
	for _, r in ipairs(REAL_LINES_SELLERS) do
		repoSellerTotal = repoSellerTotal + 1
		local place = DR.SellerLine(r.text)
		local key = r.src .. ": " .. r.text
		if place == nil then
			if not KNOWN_MISSED_SELLERS[key] then unexpectedMisses[#unexpectedMisses + 1] = key end
		else
			repoSellerHits = repoSellerHits + 1
			eq(place, r.place, "place for " .. r.text)
		end
	end
	for _, line in ipairs(REAL_LINES_NOT_SELLERS) do
		repoNotSellerTotal = repoNotSellerTotal + 1
		local place = DR.SellerLine(line)
		if place ~= nil then falsePositives[#falsePositives + 1] = "real_lines_test.lua: " .. line .. " -> " .. tostring(place) end
	end

	-- 3. tests/chatlines/misread.txt
	for _, r in ipairs(MISREAD_SELLERS) do
		repoSellerTotal = repoSellerTotal + 1
		local place = DR.SellerLine(r.text)
		local key = r.src .. ": " .. r.text
		if place == nil then
			if not KNOWN_MISSED_SELLERS[key] then unexpectedMisses[#unexpectedMisses + 1] = key end
		else
			repoSellerHits = repoSellerHits + 1
			eq(place, r.place, "place for " .. r.text)
		end
	end
	for _, line in ipairs(MISREAD_NOT_SELLERS) do
		repoNotSellerTotal = repoNotSellerTotal + 1
		local place = DR.SellerLine(line)
		if place ~= nil then falsePositives[#falsePositives + 1] = "misread.txt: " .. line .. " -> " .. tostring(place) end
	end

	-- 4. tests/chatlines/book_from_chat_test.lua
	for _, r in ipairs(BOOK_CHAT_SELLERS) do
		repoSellerTotal = repoSellerTotal + 1
		local place = DR.SellerLine(r.text)
		local key = r.src .. ": " .. r.text
		if place == nil then
			if not KNOWN_MISSED_SELLERS[key] then unexpectedMisses[#unexpectedMisses + 1] = key end
		else
			repoSellerHits = repoSellerHits + 1
			eq(place, r.place, "place for " .. r.text)
		end
	end
	for _, line in ipairs(BOOK_CHAT_NOT_SELLERS) do
		repoNotSellerTotal = repoNotSellerTotal + 1
		local place = DR.SellerLine(line)
		if place ~= nil then falsePositives[#falsePositives + 1] = "book_from_chat_test.lua: " .. line .. " -> " .. tostring(place) end
	end

	ok(repoSellerTotal >= 60, "checked repo seller lines (" .. repoSellerTotal .. ")")
	ok(repoNotSellerTotal >= 150, "checked repo not-seller lines (" .. repoNotSellerTotal .. ")")
	ok(repoSellerHits >= 60, "matched repo sellers (" .. repoSellerHits .. ")")
	eq(#unexpectedMisses, 0, "unexpected missed sellers:\n" .. table.concat(unexpectedMisses, "\n"))
	eq(#falsePositives, 0, "false positives on repo not-seller lines:\n" .. table.concat(falsePositives, "\n"))

	-- 5. Invented edge cases (counted apart)
	local invUnexpectedMiss, invFP = {}, {}
	for _, line in ipairs(INVENTED.sellers) do
		if DR.SellerLine(line) == nil and not KNOWN_INVENTED_MISSED[line] then
			invUnexpectedMiss[#invUnexpectedMiss + 1] = line
		end
	end
	for _, line in ipairs(INVENTED.not_sellers) do
		local place = DR.SellerLine(line)
		if place ~= nil then invFP[#invFP + 1] = line .. " -> " .. tostring(place) end
	end
	eq(table.concat(invFP, " | "), "", "false positives on invented not-seller lines")
	eq(table.concat(invUnexpectedMiss, " | "), "", "unexpected invented seller misses")
	T.clean(w)
end)

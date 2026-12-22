-- Issue #957: sharper public-chat parser for the 27 unsure 'port'/'portal' lines.
-- Proves all 27 lines are read as Undercity portal requests (including buyer offers with prices),
-- none of them are recorded in DR.UnsureLog(), origin-city drivers ignore all 27, extended
-- port/sum / port-from / two-word-place forms work, and no seller or non-request becomes a buyer.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"

local LINES_957 = {
	"wtb port to uc",
	"WTB portal from TB to UC",
	"lf port to uc from org",
	"WTB mage port TB to UC",
	"LF port TB>UC",
	"LF Port Org --> UC",
	"LF port to UC from TB",
	"wtb port to UC from org",
	"LF Portal/Sum TB-> UC",
	"WTB mage portal to UC",
	"wtb port tb to uc",
	"lf portal from tb to uc",
	"lf port TB to UC",
	"LF port to UC in Org",
	"LF port ORG to UC",
	"WTB port TB > UC 60s",
	"wtb port org to uc 50s",
	"buying port to UC from TB",
	"WTB port TB > UC",
	"WTB Port Org to UC",
	"any port to UC from TB?",
	"looking for port to UC.",
	"wtb port to undercity from thunder bluff",
	"wtb port uc",
	"LF portal ORG to UC",
	"need port to UC",
	"lf port to uc",
}

local function setup(spot, price)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = spot or "Undercity", class = "WARLOCK", faction = "Horde", shards = 10 })
	w:advance(15)
	local DR = a.W.Drive
	DR.SetDest(spot or "Undercity")
	DR.char().price = price or 5000
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	DR.opts().autoPublic = true
	DR.opts().answerPortals = true
	DR.opts().autoReply = true
	ok(DR.SetOpen(true), "open at " .. tostring(spot or "Undercity"))
	w:advance(3)
	return w, a, DR
end

test("957: all 27 portal lines have exact DR.PortalAsk and DR.WouldDo verdicts (priced portal lines stay price-refused)", function()
	local w, _, DR = setup("Undercity", 10000)
	DR.opts().skipLowOffers = false -- (3.0.0: a driver's price is 1g or more, so both offers are under it)
	for i, line in ipairs(LINES_957) do
		local isPriced = (i == 16 or i == 17)
		local place, why = DR.PortalAsk(line)
		if isPriced then
			eq(place, nil, string.format("#%d PortalAsk priced nil: %s", i, line))
			eq(why, "price", string.format("#%d PortalAsk reason price: %s", i, line))
			eq(DR.WouldDo(line, "public").action, "lead", string.format("#%d WouldDo(1g) lead: %s", i, line))
		else
			eq(place, "Undercity", string.format("#%d PortalAsk: %s", i, line))
			eq(DR.WouldDo(line, "public").action, "invite", string.format("#%d WouldDo(1g): %s", i, line))
		end
	end
	-- When driver price is 1g 70s and skipLowOffers is on, the two low-price offers (60s, 50s) skip cleanly
	DR.char().price = 17000
	DR.opts().skipLowOffers = true
	for i, line in ipairs(LINES_957) do
		local expected = (i == 16 or i == 17) and "skip" or "invite"
		eq(DR.WouldDo(line, "public").action, expected, string.format("#%d WouldDo(1g 70s): %s", i, line))
	end
	T.clean(w)
end)

test("957: hearing all 27 portal lines in public chat invites the 25 non-priced and records 0 in DR.UnsureLog", function()
	local w, a, DR = setup("Undercity", 5000)
	for i, line in ipairs(LINES_957) do
		local sender = "Rider" .. i .. "-Realm"
		a:fire("CHAT_MSG_CHANNEL", line, sender, "", "Trade - City", "", "", 0, 2, "Trade", 0, i, "")
		w:advance(10)
	end
	eq(#w.invites, 25, "25 non-priced clear portal requests invited (2 priced stay leads)")
	eq(#DR.UnsureLog(), 0, "none of the 27 portal requests recorded as unsure")
	-- Control: a genuine unsure summon line (even with a price) is still recorded in DR.UnsureLog
	a:fire("CHAT_MSG_CHANNEL", "wtb summon to undercity 50s, whisper me", "UnsureOne-Realm", "", "Trade - City", "", "", 0, 2, "Trade", 0, 99, "")
	w:advance(3)
	eq(#DR.UnsureLog(), 1, "genuine unsure summon line still recorded")
	T.clean(w)
end)

test("957: origin-city drivers (Orgrimmar, Thunder Bluff) ignore all 27 Undercity portal lines", function()
	for _, spot in ipairs({ "Orgrimmar", "Thunder Bluff" }) do
		local w, _, DR = setup(spot, 5000)
		for i, line in ipairs(LINES_957) do
			eq(DR.PortalAsk(line), nil, string.format("%s #%d PortalAsk nil: %s", spot, i, line))
			eq(DR.WouldDo(line, "public").action, "ignore", string.format("%s #%d WouldDo ignore: %s", spot, i, line))
		end
		T.clean(w)
	end
end)

test("957: sharper port shapes (port/sum, buyer port from X to Y, two-word city) work without loosening sellers", function()
	local w, _, DR = setup("Undercity", 5000)
	for _, line in ipairs({
		"LF Port/Sum TB-> UC",
		"wtb port/sum to uc",
		"WTB port from TB to UC",
		"lf port from org to uc",
	}) do
		eq(DR.PortalAsk(line), "Undercity", "PortalAsk accepts: " .. line)
		eq(DR.WouldDo(line, "public").action, "invite", "WouldDo invites: " .. line)
	end
	w:move(ANA, "Thunder Bluff")
	w:advance(1)
	DR.SetDest("Thunder Bluff")
	eq(DR.PortalAsk("wtb port thunder bluff"), "Thunder Bluff", "two-word place after port")
	eq(DR.WouldDo("wtb port thunder bluff", "public").action, "invite", "WouldDo invites two-word place")
	T.clean(w)
end)

test("957: sellers, priced adverts without buyer word, and non-requests are never accepted", function()
	local w, _, DR = setup("Undercity", 5000)
	local reject = {
		"portal to Undercity 1g",
		"Ports to UC 50s",
		"WTS port to UC 50s",
		"WTS port to UC 60s",
		"Selling ports from Org to UC 60s",
		"-- Ports to UC from ORG -- For Tips!",
		"Ports to UC from ORG",
		"LF port",
		"LF MAGE portal",
		"Port Undercity",
		"where can i train portal to uc?",
		"[Wuber] portal to UC",
	}
	for _, line in ipairs(reject) do
		eq(DR.PortalAsk(line), nil, "PortalAsk rejects: " .. line)
		eq(DR.WouldDo(line, "public").action, "ignore", "WouldDo ignores: " .. line)
	end
	eq(DR.PortalAsk("Need a port to UC? 50s"), nil, "PortalAsk rejects priced question without buyer word")
	ok(DR.WouldDo("Need a port to UC? 50s", "public").action ~= "invite", "WouldDo never invites priced question without buyer word")
	-- Every SELLER row in the corpus remains rejected
	local f = assert(io.open("docs/corpus-270/portal-lines.tsv", "rb"))
	local sellers = 0
	for row in f:lines() do
		local line, label = row:match("^([^\t]*)\t([^\t]*)\t")
		if label == "SELLER" then
			sellers = sellers + 1
			eq(DR.PortalAsk(line), nil, "corpus SELLER rejected: " .. line)
		end
	end
	f:close()
	ok(sellers >= 100, "checked corpus SELLER lines")
	T.clean(w)
end)

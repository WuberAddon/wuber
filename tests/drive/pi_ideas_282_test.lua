-- 2.8.2 player ideas (design notes from a read-only review): portal requests with a real arrow between two places
-- (">", "->", "-->", "=>", ">>") read as "to"; ")" is no arrow (the maintainer, 19 Dec: nobody types ")" for one), so
-- "LF port TB)UC" stays what it was. Supply words a Mage's water and food request may use ("bread"), past water that is
-- no Mage's ("water breathing").
-- Every pattern has lines that must NOT match: seller adverts, smileys, brackets and look-alikes.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"

local function setup(spot)
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = spot or "Undercity", class = "WARLOCK", faction = "Horde", shards = 10 })
	w:advance(15)
	local DR = a.W.Drive
	DR.SetDest(spot or "Undercity")
	DR.char().price = 5000
	DR.opts().autoInvite = true
	DR.opts().watchPublic = true
	DR.opts().autoPublic = true
	DR.opts().answerPortals = true
	DR.opts().autoReply = true
	ok(DR.SetOpen(true), "open at " .. tostring(spot or "Undercity"))
	w:advance(3)
	return w, a, DR
end

-- real arrows between two places, with and without spaces
local ARROWS = {
	"LF port TB>UC",
	"LF port TB > UC",
	"LF port TB->UC",
	"LF Port Org -> UC",
	"LF port TB-->UC",
	"LF Port Org --> UC",
	"WTB port TB=>UC",
	"WTB portal TB => UC",
	"lf port org>>uc pls",
	"LF Portal/Sum TB >> UC",
}

-- ")" between two places: no arrow, so no request for the place on its right
local NOT_ARROWS = {
	"LF port TB)UC",
	"LF Port Org --) UC",
	"LF Portal/Sum TB-) UC",
	"WTB port TB ) UC",
	"lf port org)uc pls",
	"WTB portal TB =) UC",
}

test("pi282: a portal request with a real arrow is read as a request to the place on its right", function()
	local w, _, DR = setup("Undercity")
	for _, line in ipairs(ARROWS) do
		local place, why = DR.PortalAsk(line)
		eq(place, "Undercity", "PortalAsk: " .. line .. " (" .. tostring(why) .. ")")
		eq(DR.WouldDo(line, "public").action, "invite", "WouldDo: " .. line)
	end
	-- a price after the arrow stays a priced line (#957)
	local place, why = DR.PortalAsk("WTB port TB -> UC 60s")
	eq(place, nil, "priced") eq(why, "price", "the price reason")
	T.clean(w)
end)

test("pi282: ')' between two places is no arrow: the line reads as it always did", function()
	local w, _, DR = setup("Undercity")
	for _, line in ipairs(NOT_ARROWS) do
		ok(DR.PortalAsk(line) ~= "Undercity", "no request to UC: " .. line)
		ok(DR.WouldDo(line, "public").action ~= "invite", "no invite: " .. line)
	end
	T.clean(w)
end)

test("pi282: an arrow request is no request for the place it leaves from", function()
	local w, _, DR = setup("Thunder Bluff")
	for _, line in ipairs(ARROWS) do
		eq(DR.PortalAsk(line), nil, "a driver in Thunder Bluff: " .. line)
	end
	for _, line in ipairs(NOT_ARROWS) do
		eq(DR.PortalAsk(line), nil, "a driver in Thunder Bluff: " .. line)
	end
	T.clean(w)
end)

test("pi282: smileys, brackets, seller adverts and look-alikes never become a portal request", function()
	local w, _, DR = setup("Undercity")
	local NOT = {
		"portal? :)",
		"anyone in org? :)",
		"tb to uc flight path",
		"wtb port (good tip)",
		"LF tank TB>UC",
		"WTS port TB>UC",
		"Selling ports TB->UC 1g",
		"Portals TB>UC and Org>UC, tips",
		"[Wuber] port TB>UC",
		"port TB>UC up, tips",
		"ports TB>UC from TB",
		"lol uc :) tb",
		"mage portals tb> uc> org> whisper me",
	}
	for _, line in ipairs(NOT) do
		eq(DR.PortalAsk(line), nil, "no portal request: " .. line)
		ok(DR.WouldDo(line, "public").action ~= "invite", "no invite: " .. line)
	end
	-- a bracket after one place only reads as before
	eq(DR.PortalAsk("wtb port to uc)"), "Undercity", "a closing bracket after the place")
	T.clean(w)
end)

test("pi282: a portal request with misspelt, joined or bread supply words is held as a Mage's supply request", function()
	local w, a = setup("Undercity")
	a.W.Eats = nil
	local Mod = a.W.Mod("Drive.AutoReply")
	for _, line in ipairs({
		"wtb port to uc and magewater",
		"lf port uc watter pls",
		"wtb port uc lvl 55 foodwater",
		"WTB port UC + MAGEFOOD",
		"lf port to uc, need mage bread and water",
		"wtb port uc conjured bread",
	}) do
		ok(Mod.NeedsMageSupplies(line), "supply request: " .. line)
	end
	T.clean(w)
end)

test("pi282: water that is no Mage's and look-alike words are no supply request", function()
	local w, a = setup("Undercity")
	a.W.Eats = nil
	local Mod = a.W.Mod("Drive.AutoReply")
	for _, line in ipairs({
		"wtb port to uc, have water breathing",
		"wtb port to uc water walking",
		"wtb port uc waterbreathing pots after",
		"lf port uc for water elemental kill group",
		"wtb port uc, need water totem quest",
		"lf port uc for underwater quest",
		"lf port uc waterfall quest",
		"wtb port uc pewter",
		"lf port uc fodder",
	}) do
		ok(not Mod.NeedsMageSupplies(line), "no supply request: " .. line)
	end
	T.clean(w)
end)

test("pi282: a portal request naming only water breathing is not held back as a Mage's supply request", function()
	local w, a, DR = setup("Undercity")
	local Mod = a.W.Mod("Drive.AutoReply")
	ok(Mod.NeedsMageSupplies("wtb port to uc and magewater"), "real water")
	ok(not Mod.NeedsMageSupplies("wtb port to uc, have water breathing"), "water breathing")
	ok(not Mod.NeedsMageSupplies("wtb port to uc water walking"), "water walking")
	T.clean(w)
end)

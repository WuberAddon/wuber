-- 2.8.2 player ideas (design notes from a read-only review): portal requests written with an arrow typed as ")"
-- ("LF port TB)UC", "LF Port Org --) UC") and misspelt or joined water and food requests (DR.SupplyAsk).
-- Every new pattern has lines that must NOT match: seller adverts, smileys, brackets and look-alikes.
-- Loaded by tests/run.lua with its helper table T.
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

-- the lines players typed with ")" for the arrow (the unsure log of 14 Dec)
local ARROWS = {
	"LF port TB)UC",
	"LF Port Org --) UC",
	"LF Portal/Sum TB-) UC",
	"WTB port TB ) UC",
	"lf port org)uc pls",
	"WTB portal TB =) UC",
}

test("pi282: a portal request with ')' typed for the arrow is read as a request to the place on its right", function()
	local w, _, DR = setup("Undercity")
	for _, line in ipairs(ARROWS) do
		local place, why = DR.PortalAsk(line)
		eq(place, "Undercity", "PortalAsk: " .. line .. " (" .. tostring(why) .. ")")
		eq(DR.WouldDo(line, "public").action, "invite", "WouldDo: " .. line)
	end
	-- a price after the arrow stays a priced line, as with ">" (#957)
	local place, why = DR.PortalAsk("WTB port TB ) UC 60s")
	eq(place, nil, "priced") eq(why, "price", "the price reason")
	-- the ">" arrows still read as before
	eq(DR.PortalAsk("LF port TB>UC"), "Undercity", "TB>UC")
	eq(DR.PortalAsk("LF Port Org --> UC"), "Undercity", "Org --> UC")
	T.clean(w)
end)

test("pi282: an arrow request is no request for the place it leaves from", function()
	local w, _, DR = setup("Thunder Bluff")
	for _, line in ipairs(ARROWS) do
		eq(DR.PortalAsk(line), nil, "a driver in Thunder Bluff: " .. line)
	end
	T.clean(w)
end)

test("pi282: ')' that is no arrow, seller adverts and look-alikes never become a portal request", function()
	local w, _, DR = setup("Undercity")
	local NOT = {
		"portal? :)",
		"anyone in org? :)",
		"tb to uc flight path",
		"wtb port (good tip)",
		"LF tank TB)UC",
		"WTS port TB)UC",
		"Selling ports TB)UC 1g",
		"Portals TB)UC and Org)UC, tips",
		"[Wuber] port TB)UC",
		"port TB)UC up, tips",
		"ports TB)UC from TB",
		"lol uc :) tb",
		"mage portals tb) uc) org) whisper me",
	}
	for _, line in ipairs(NOT) do
		eq(DR.PortalAsk(line), nil, "no portal request: " .. line)
		ok(DR.WouldDo(line, "public").action ~= "invite", "no invite: " .. line)
	end
	-- a bracket after one place only is still read the old way
	eq(DR.PortalAsk("wtb port to uc)"), "Undercity", "a closing bracket after the place")
	T.clean(w)
end)

test("pi282: DR.SupplyAsk reads misspelt and joined water and food requests", function()
	local w, _, DR = setup("Undercity")
	local function both(line) local a, b = DR.SupplyAsk(line) return tostring(a) .. "/" .. tostring(b) end
	eq(both("WTB magewater"), "true/false", "magewater")
	eq(both("lf watter pls"), "true/false", "watter")
	eq(both("wtb lvl 55 foodwater"), "true/true", "foodwater")
	eq(both("WTB MAGEFOOD 55"), "false/true", "magefood")
	eq(both("anyone selling conjured bread?"), "false/false", "a buyer asking who sells is still a seller word")
	eq(both("need mage bread and water"), "true/true", "bread and water")
	eq(both("LF mage water?"), "true/false", "a question")
	T.clean(w)
end)

test("pi282: DR.SupplyAsk ignores sellers, lines that ask for nothing and water that is no Mage's", function()
	local w, _, DR = setup("Undercity")
	local NOT = {
		"LF tank for underwater quest",
		"WTB water breathing pots",
		"wtb elixir of water walking",
		"LF water elemental kill group",
		"magewater is nice",
		"WTS magewater 1g a stack",
		"selling food and water, whisper me",
		"[Wuber Eats] Conjured food & water, up to 6 stacks for 50s. I come to you. Whisper me.",
		"LF waterfall quest",
		"wtb pewter",
		"lf fodder",
		"",
	}
	for _, line in ipairs(NOT) do
		local a, b = DR.SupplyAsk(line)
		ok(not a and not b, "asks for nothing: " .. line)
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

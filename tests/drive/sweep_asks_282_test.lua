-- 2.8.2 sweep (a second look at the portal and supply reading, and the mail whisper): Drive.AutoReply's DR.PortalAsk
-- and DR.PortalSeller read a dash between two place names ("OG-UC") as "to", exactly as Drive.Places does; a NOT_SUPPLY
-- phrase said twice in a row is no Mage's water; "also carry" in a buyer's line (lf/wtb) is no seller's advert; and
-- under "Wuber users only" a rider who booked through Wuber still gets the pay-by-mail whisper.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, DAN = "Ana Smith", "Dan Miller"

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

test("sweep282: a dash between two place names asks as Drive.Places reads it: one place, two places, a seller", function()
	local w, _, DR = setup("Undercity")
	-- "OG-UC and TB" names two places after "to": no auto-invite for either
	local place, why = DR.PortalAsk("LF port OG-UC and TB")
	eq(place, nil, "two places") eq(why, "more than one place", "the reason")
	ok(DR.WouldDo("LF port OG-UC and TB", "public").action ~= "invite", "no invite for two places")
	-- one place after the dash is still a request
	eq(DR.PortalAsk("LF port OG-UC"), "Undercity", "one place")
	eq(DR.PortalAsk("LF port OG - UC"), "Undercity", "spaced dash")
	-- the Mage's advert shape: "Ports X-Y from X"
	eq(DR.PortalSeller("Ports OG-UC from OG"), true, "a seller with a dash")
	-- a dash next to a word that is no place is no arrow
	eq(DR.PortalSeller("Ports to UC - from OG"), true, "the plain advert reads as before")
	eq(DR.PortalAsk("LF port to UC - asap"), "Undercity", "a dash before a word that is no place changes nothing")
	-- ")" is never an arrow
	ok(DR.PortalAsk("LF port OG)UC") ~= "Undercity", "no arrow")
	T.clean(w)
end)

test("sweep282: a phrase that is no Mage's water, said twice in a row, is still no Mage's water", function()
	local w, a = setup("Undercity")
	local Mod = a.W.Mod("Drive.AutoReply")
	eq(Mod.NeedsMageSupplies("wtb port uc water elemental water elemental"), false, "twice")
	eq(Mod.NeedsMageSupplies("wtb port uc water breathing water breathing water breathing"), false, "three times")
	eq(Mod.NeedsMageSupplies("wtb port uc water walking water"), true, "real water after it")
	T.clean(w)
end)

test("sweep282: 'also carry' in a buyer's line is no seller's advert; in a Mage's advert it still is", function()
	local w, _, DR = setup("Undercity")
	eq(DR.PortalAsk("LF port to UC, do you also carry water?"), "Undercity", "a buyer's portal ask")
	ok(DR.WouldDo("LF summon to UC, do you also carry water?", "public").action ~= "ignore", "a buyer's summon ask is not dropped")
	for _, line in ipairs({ "Pay what you feel PORT TO UC AND TB! I ALSO CARRY DA GOOD GOOD WATER!",
		"portals to UC! also carry water", "port to UC, also carry water" }) do
		eq(DR.PortalAsk(line), nil, "seller: " .. line)
		eq(DR.WouldDo(line, "public").action, "ignore", "seller ignored: " .. line)
	end
	T.clean(w)
end)

test("sweep282: Wuber users only: a rider who booked through Wuber and left owing is still owed the mail whisper", function()
	local w, _, DR = setup("Undercity")
	DR.SetOpt("mailWhisper", "wuber")
	DR.MailOwes({ name = DAN, key = "dan miller", source = "wuber", wuberVer = "2.8.2", rideId = "r1" }, 5000)
	local out = {}
	DR.MailOwed(out)
	eq(#out, 1, "the mail whisper is owed")
	eq(out[1] and out[1].kind, "mailpay", "its kind")
	-- a rider Wuber knows nothing about still is not
	DR.MailOwes({ name = "Cal Brown", key = "cal brown" }, 5000)
	out = {}
	DR.MailOwed(out)
	eq(#out, 1, "only the Wuber rider")
	T.clean(w)
end)

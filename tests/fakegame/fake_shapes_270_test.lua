-- The fake game answers in the shapes of Blizzard UI 1.60.1.71037 for the calls Wuber makes. Loaded by tests/run.lua
-- with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function pair()
	local w = T.newWorld()
	local a = w:addClient(T.ANITA, { spot = "Orgrimmar", class = "WARLOCK", addons = {}, allowMissing = true })
	local b = w:addClient(T.BOB, { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true })
	return w, a, b
end

test("fake shapes 270: trade slots (TradeFrame.lua)", function()
	local w, a, b = pair()
	w:openTrade(a, b)
	w:tradeItem(a, 1, 5512, 3)
	eq(select("#", a.env.GetTradePlayerItemInfo(1)), 8)
	local _, _, count, _, enchant, _, _, id = a.env.GetTradePlayerItemInfo(1)
	eq(count, 3)
	eq(enchant, nil)
	eq(id, 5512)
	eq(select("#", b.env.GetTradeTargetItemInfo(1)), 7)
	local _, _, _, _, usable, _, theirs = b.env.GetTradeTargetItemInfo(1)
	eq(usable, true)
	eq(theirs, 5512)
	ok(b.env.GetTradeTargetItemLink(1):find("item:5512", 1, true), "the other side's link")
end)

test("fake shapes 270: a mail header has 15 values (MailFrame.lua)", function()
	local w, a = pair()
	w:mail(a, { sender = T.BOB, money = 100, subject = "Hi" })
	w:openMailbox(a)
	eq(select("#", a.env.GetInboxHeaderInfo(1)), 15)
end)

test("fake shapes 270: spell, group finder, party invite, tooltip types", function()
	local w, a, b = pair()
	a.player.knowsRitual = true
	local info = a.env.C_Spell.GetSpellInfo(698)
	for _, k in ipairs({ "name", "iconID", "originalIconID", "castTime", "minRange", "maxRange", "spellID" }) do
		ok(info[k] ~= nil, "SpellInfo." .. k)
	end
	local cd = a.env.C_Spell.GetSpellCooldown(698)
	eq(cd.isActive, false)
	eq(cd.modRate, 1)
	local total, ids = a.env.C_LFGList.GetSearchResults()
	eq(total, 0)
	eq(type(ids), "table")
	local got
	local f = b.env.CreateFrame("Frame")
	f:RegisterEvent("PARTY_INVITE_REQUEST")
	f:SetScript("OnEvent", function(_, _, ...) got = { n = select("#", ...), ... } end)
	w:invite(a, T.BOB)
	w:advance(1)
	eq(got.n, 9)
	eq(got[7], false) -- allowMultipleRoles
	eq(type(got[8]), "string") -- inviterGUID
end)

test("fake shapes 270: calls Wuber makes that the fake did not have", function()
	local w, a = pair()
	local env = a.env
	eq(env.InCinematic(), false)
	eq(env.IsInCinematicScene(), false)
	eq(env.IsResting(), false)
	eq(env.IsMacClient(), false)
	eq(env.C_AddOns.GetNumAddOns(), #a.addons)
	eq(env.GetNumGuildMembers(), 0)
	a.player.guild = "Some Guild"
	eq(env.GetNumGuildMembers(), 1)
	eq(env.GetGuildRosterInfo(1), a.player.name)
	eq(env.FCF_GetCurrentChatFrame(), nil)
	eq(select("#", env.C_Container.GetItemCooldown(6948)), 3)
	local _, _, on = env.C_Item.GetItemCooldown(6948)
	eq(on, true)
	ok(type(env.debugstack()) == "string")
end)

-- the exact count of what each fixed call answers, against the client's own documentation
local function keys(t)
	local out = {}
	for k in pairs(t) do out[#out + 1] = k end
	table.sort(out)
	return table.concat(out, " ")
end

test("fake shapes 270: SpellInfo and SpellCooldownInfo have the client's fields (SpellDocumentation, SpellSharedDocumentation)", function()
	local w, a = pair()
	a.player.knowsRitual = true
	eq(select("#", a.env.C_Spell.GetSpellInfo(698)), 1, "one table")
	eq(keys(a.env.C_Spell.GetSpellInfo(698)), "castTime iconID maxRange minRange name originalIconID spellID", "the 7 SpellInfo fields")
	-- the non-nilable SpellCooldownInfo fields, with the ritual ready and then on cooldown
	local fields = "duration isActive isEnabled modRate startTime"
	eq(keys(a.env.C_Spell.GetSpellCooldown(698)), fields, "ready")
	a.player.cooldownUntil = w.time + 60
	local cd = a.env.C_Spell.GetSpellCooldown(698)
	eq(keys(cd), fields, "on cooldown")
	eq(cd.isActive, true)
	eq(cd.modRate, 1)
	eq(cd.duration, 60)
end)

test("fake shapes 270: the group finder's search answers two values (LFGListInfoDocumentation.lua)", function()
	local _, a = pair()
	eq(select("#", a.env.C_LFGList.GetSearchResults()), 2)
end)

-- PlayerScriptDocumentation.lua: GetNormalizedRealmName is not nilable. A client of build 71037 answers "". Only a
-- world or client that asks for no realm (realm = false) gets nothing.
test("fake shapes 270: the normalised realm name is nil only when a test asks for no realm", function()
	local w = T.newWorld()
	local function client(name, realm)
		return w:addClient(name, { spot = "Orgrimmar", realm = realm, addons = {}, allowMissing = true })
	end
	eq(client(T.ANITA).env.GetNormalizedRealmName(), "", "no realm asked for: empty, not nil")
	eq(client(T.BOB, "CAMWOW EU5 Realm 5 PvE").env.GetNormalizedRealmName(), "CAMWOWEU5Realm5PvE", "a named realm, no spaces")
	eq(client(T.TESTCHAR, false).env.GetNormalizedRealmName(), nil, "realm = false: asked for")
end)

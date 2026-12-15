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

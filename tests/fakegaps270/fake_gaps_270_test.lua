-- Shape tests for the gaps Wuber 2.7.0 found (and closed) in the fake game (tests/harness.lua and tests/lib/*.lua
-- vs Blizzard UI 1.60.1.71037). Every test cites its Blizzard UI source path relative to src/.
local T = ...
local H = T.H
local test, eq, ok = T.test, T.eq, T.ok

local function bare(opts)
	opts = opts or {}
	local w = T.newWorld(opts.world)
	local c = w:addClient(opts.name or T.ANITA, {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "WARLOCK",
		addons = opts.addons or {},
		allowMissing = true,
	})
	return w, c, c.env
end

test("fakegaps270 UnitFactionGroup returns Horde/Alliance strings, never H/A [Blizzard_APIDocumentationGenerated/UnitDocumentation.lua:1207]", function()
	local w, c, env = bare()
	local tag, loc = env.UnitFactionGroup("player")
	eq(tag, "Horde")
	eq(loc, "Horde")
	local b = w:addClient(T.BOB, { spot = "Stormwind", faction = "Alliance", class = "MAGE", addons = {}, allowMissing = true })
	local btag, bloc = b.env.UnitFactionGroup("player")
	eq(btag, "Alliance")
	eq(bloc, "Alliance")
	local n1, n2 = env.UnitFactionGroup("party4")
	eq(n1, nil)
	eq(n2, nil)
end)

test("fakegaps270 TaxiNodeGetType states and TAXIMAP_OPENED arg [Blizzard_UIPanels_Game/Shared/TaxiFrame.lua:15-32,69 | Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua:74]", function()
	local w, c, env = bare()
	local openedArgs
	local f = env.CreateFrame("Frame")
	f:RegisterEvent("TAXIMAP_OPENED")
	f:SetScript("OnEvent", function(_, ev, ...)
		if ev == "TAXIMAP_OPENED" then openedArgs = { n = select("#", ...), ... } end
	end)
	w:openTaxi(c, {
		{ name = "Orgrimmar, Durotar", type = "CURRENT", cost = 0 },
		{ name = "Crossroads, The Barrens", type = "REACHABLE", cost = 50 },
		{ name = "Ratchet, The Barrens", type = "DISTANT", cost = 100 },
		{ name = "Gadgetzan, Tanaris", type = "UNREACHABLE", cost = 0 },
	})
	eq(openedArgs.n, 1)
	eq(type(openedArgs[1]), "number")
	eq(env.NumTaxiNodes(), 4)
	eq(env.TaxiNodeGetType(1), "CURRENT")
	eq(env.TaxiNodeGetType(2), "REACHABLE")
	eq(env.TaxiNodeGetType(3), "DISTANT")
	eq(env.TaxiNodeGetType(4), "UNREACHABLE")
	eq(env.TaxiNodeGetType(99), "NONE")
	eq(env.TaxiNodeName(1), "Orgrimmar, Durotar")
	eq(env.TaxiNodeCost(2), 50)
end)

test("fakegaps270 GetChannelName and GetChannelList shapes and numbering [Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua:147,916 | Blizzard_Channels/Classic/ChannelButton.lua:199]", function()
	local w, c, env = bare()
	local id0, name0, inst0, comm0 = env.GetChannelName("Wuber")
	eq(id0, 0)
	eq(name0, nil)
	eq(inst0, 0)
	eq(comm0, false)

	env.JoinChannelByName("General")
	env.JoinChannelByName("Wuber")
	w:advance(1)

	local id1, name1, inst1, comm1 = env.GetChannelName("Wuber")
	eq(id1, 2)
	eq(name1, "Wuber")
	eq(inst1, 0)
	eq(comm1, false)

	local list = { env.GetChannelList() }
	eq(#list, 6)
	eq(list[1], 1)
	eq(list[2], "General")
	eq(list[3], false)
	eq(list[4], 2)
	eq(list[5], "Wuber")
	eq(list[6], false)
end)

test("fakegaps270 PARTY_INVITE_REQUEST payload slot 7 allowMultipleRoles, slot 8 inviterGUID [Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua:342]", function()
	local w, c, env = bare()
	local b = w:addClient(T.BOB, { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true })
	local got
	local f = env.CreateFrame("Frame")
	f:RegisterEvent("PARTY_INVITE_REQUEST")
	f:SetScript("OnEvent", function(_, _, ...) got = { n = select("#", ...), ... } end)
	w:invite(b, T.ANITA)
	w:advance(1)
	eq(got.n, 9)
	-- Matched: docs #7 allowMultipleRoles (bool), #8 inviterGUID (WOWGUID)
	eq(type(got[7]), "boolean")
	eq(type(got[8]), "string")
end)

test("fakegaps270 protected widget methods in combat [Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua:687 | SimpleButtonAPIDocumentation.lua:271]", function()
	local w, c, env = bare()
	local btn = env.CreateFrame("Button", "FakeGapsSecureBtn", env.UIParent, "SecureActionButtonTemplate")
	btn:SetSize(20, 20)
	btn:SetPoint("CENTER")
	c.player.combat = true

	local v0 = #w.violations
	btn:Hide()
	eq(#w.violations, v0 + 1)
	btn:Show()
	eq(#w.violations, v0 + 2)
	btn:SetPoint("TOPLEFT")
	eq(#w.violations, v0 + 3)

	-- Protected widget methods on SecureActionButtonTemplate are blocked in combat
	btn:Disable()
	btn:Enable()
	btn:SetFrameLevel(5)
	btn:RegisterForClicks("AnyUp")
	eq(#w.violations, v0 + 7)
	c.player.combat = false
end)

test("fakegaps270 C_Spell.GetSpellInfo and GetSpellCooldown shapes and nil cases [Blizzard_APIDocumentationGenerated/SpellDocumentation.lua:416,1183 | SpellSharedDocumentation.lua:19]", function()
	local w, c, env = bare()
	c.player.knowsRitual = true
	eq(select("#", env.C_Spell.GetSpellInfo(999999)), 0)
	eq(select("#", env.C_Spell.GetSpellCooldown(999999)), 0)

	local info = env.C_Spell.GetSpellInfo(698)
	ok(type(info) == "table")
	eq(info.spellID, 698)
	-- Matched: all 7 non-nilable SpellInfo fields of the docs are there
	eq(type(info.name), "string")
	eq(type(info.iconID), "number")
	eq(type(info.originalIconID), "number")
	eq(type(info.castTime), "number")
	eq(type(info.minRange), "number")
	eq(type(info.maxRange), "number")

	local cd = env.C_Spell.GetSpellCooldown(698)
	ok(type(cd) == "table")
	eq(cd.startTime, 0)
	eq(cd.duration, 0)
	eq(cd.isEnabled, true)
	-- Matched: SpellCooldownInfo docs define isActive and modRate
	eq(cd.isActive, false)
	eq(cd.modRate, 1)
end)

test("fakegaps270 GetTradePlayerItemInfo and GetTradeTargetItemInfo shapes [Blizzard_UIPanels_Game/Mainline/TradeFrame.lua:102,151]", function()
	local w, c, env = bare()
	local b = w:addClient(T.BOB, { spot = "Orgrimmar", class = "MAGE", addons = {}, allowMissing = true })
	eq(env.GetTradePlayerItemInfo(1), nil)
	eq(env.GetTradeTargetItemInfo(1), nil)
	w:openTrade(c, b)
	w:tradeItem(c, 1, 5512, 1)
	-- Matched: TradeFrame.lua:102 unpacks 8 values (enchantment at #5, itemID at #8)
	eq(select("#", env.GetTradePlayerItemInfo(1)), 8)
	local _, _, _, _, enchant, _, _, mine = env.GetTradePlayerItemInfo(1)
	eq(enchant, nil)
	eq(mine, 5512)
	-- Matched: TradeFrame.lua:151 unpacks 7 values (itemID at #7)
	eq(select("#", b.env.GetTradeTargetItemInfo(1)), 7)
	local _, _, _, _, _, _, theirs = b.env.GetTradeTargetItemInfo(1)
	eq(theirs, 5512)
	ok(b.env.GetTradeTargetItemLink(1):find("item:5512", 1, true) ~= nil)
end)

test("fakegaps270 GetInboxHeaderInfo shape [Blizzard_MailFrame/MailFrame.lua:340]", function()
	local w, c, env = bare()
	eq(env.GetInboxHeaderInfo(1), nil)
	w:mail(c, { sender = T.BOB, money = 100, subject = "Hi" })
	w:openMailbox(c)
	-- Matched: MailFrame.lua:340 unpacks 15 values (firstItemQuantity, firstItemLink)
	eq(select("#", env.GetInboxHeaderInfo(1)), 15)
end)

test("fakegaps270 C_LFGList.GetSearchResults and RemoveListing [Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua:446 | Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua:330]", function()
	local w, c, env = bare()
	ok(type(env.C_LFGList.RemoveListing) == "function")
	-- Matched: GetSearchResults returns 2 values by default (totalResultsFound, results)
	eq(select("#", env.C_LFGList.GetSearchResults()), 2)
	local n, res = env.C_LFGList.GetSearchResults()
	eq(n, 0)
	ok(type(res) == "table")
end)

test("fakegaps270 C_ChatInfo, UnitClass, GetNormalizedRealmName, WOW_PROJECT_ID, and missing globals [Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:469,516 | ProjectConstants.lua:1-2]", function()
	local w, c, env = bare()
	eq(env.C_ChatInfo.RegisterAddonMessagePrefix("FG270"), 0)
	eq(env.C_ChatInfo.SendAddonMessage("FG270", "hi", "PARTY"), 5) -- NotInGroup
	eq(env.C_ChatInfo.SendAddonMessage("FG270", "hi", "WHISPER", T.ANITA), 0)
	eq(select("#", env.UnitClass("player")), 3)
	eq(select("#", env.UnitClass("party4")), 0)
	eq(env.UnitLevel("party4"), 0)
	eq(type(env.GetNormalizedRealmName()), "string")
	eq(env.WOW_PROJECT_ID, 18)
	-- Matched: these calls are in the fake game now
	eq(env.C_AddOns.GetNumAddOns(), #c.addons)
	eq(env.InCinematic(), false)
	eq(env.IsResting(), false)
end)

-- Tests for 2.6.4 step 07: Every character knows its realm type
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local function setEmptyRealm(c, guid)
	c.realm = ""
	c.env.GetRealmName = function() return "" end
	c.env.GetNormalizedRealmName = function() return "" end
	c.env.UnitFullName = function() return c.name, "" end
	if guid then c.env.UnitGUID = function() return guid end end
end

test("realm type known: character on a server id another character knew gets that realm type (and nil without it)", function()
	local w = newWorld()
	-- First character has a named realm and server id 9123
	local c1 = w:addClient("First Char", { spot = "Orgrimmar", class = "WARLOCK" })
	c1.realm = "CAMWOW US2 Realm 1 PvP"
	c1.env.UnitGUID = function() return "Player-" .. "9123-00000001" end
	settle(w)
	eq(c1.W.Ruleset(), "US-PvP", "first character reads named realm")
	eq(c1.W.db.serverRuleset and c1.W.db.serverRuleset[9123], "US-PvP", "serverRuleset saves the server id")

	-- Second character on the same account and same server id, with empty realm name
	local saved = { Wuber = c1.W.db }
	local c2 = w:addClient("Second Char", { spot = "Orgrimmar", class = "MAGE", saved = saved })
	setEmptyRealm(c2, "Player-" .. "9123-00000002")
	settle(w)
	eq(c2.W.Ruleset(), "US-PvP", "second character on same server id gets US-PvP")
	eq(c2.W.db.chars[c2.W.myKey].ruleset, "US-PvP", "remembered for second character too")

	-- Third character on a different unknown server id, with empty realm name -> nil
	local c3 = w:addClient("Third Char", { spot = "Orgrimmar", class = "MAGE", saved = saved })
	setEmptyRealm(c3, "Player-" .. "9999-00000003")
	settle(w)
	eq(c3.W.Ruleset(), nil, "unknown server id with empty realm gives nil")
	clean(w)
end)

test("realm type known: a named realm wins over serverRuleset and over a player choice", function()
	local w = newWorld()
	local c = w:addClient("Named Wins", { spot = "Orgrimmar", class = "WARLOCK" })
	setEmptyRealm(c, "Player-" .. "9234-00000001")
	settle(w)
	eq(type(c.W.SetRuleset), "function", "W.SetRuleset exists")
	eq(c.W.SetRuleset("US-RPPvP"), true, "player chooses US-RPPvP")
	eq(c.W.Ruleset(), "US-RPPvP", "choice is active while realm is empty")

	-- Now the game names a realm again
	c.realm = "CAMWOW EU1 Realm 1 PvE"
	c.env.GetRealmName = function() return "CAMWOW EU1 Realm 1 PvE" end
	eq(c.W.Ruleset(), "EU-PvE", "named realm wins over serverRuleset and player choice")
	eq(c.W.db.serverRuleset[9234], "EU-PvE", "serverRuleset updates to named realm")

	-- If the game names a realm that does not parse, it still decides (nil)
	c.realm = "Unknown Realm"
	c.env.GetRealmName = function() return "Unknown Realm" end
	eq(c.W.Ruleset(), nil, "named non-ruleset realm still wins with nil")
	clean(w)
end)

test("realm type known: W.SetRuleset accepts only the 10 RULESETS values and updates PioneerKind and SeenHere", function()
	local w = newWorld()
	local c = w:addClient("Choice Char", { spot = "Orgrimmar", class = "WARLOCK" })
	setEmptyRealm(c, "Player-" .. "9345-00000001")
	settle(w)
	local W = c.W

	-- Refuses invalid values
	eq(W.SetRuleset(nil), false, "refuses nil")
	eq(W.SetRuleset(""), false, "refuses empty string")
	eq(W.SetRuleset("EU-Mythic"), false, "refuses unknown ruleset")
	eq(W.SetRuleset("EU PvE"), false, "refuses space-separated display string")
	eq(W.Ruleset(), nil, "still nil after invalid SetRuleset")

	-- Accepts all 10 valid values
	local valid = { "EU-PvE", "EU-PvP", "EU-RP", "EU-RPPvP", "EU-HC", "US-PvE", "US-PvP", "US-RP", "US-RPPvP", "US-HC" }
	for _, rs in ipairs(valid) do
		eq(W.SetRuleset(rs), true, "accepts " .. rs)
		eq(W.Ruleset(), rs, "Ruleset returns " .. rs)
	end

	-- PioneerKind and SeenHere use the chosen realm type
	local shipped = W.PIONEERS
	W.PIONEERS = {
		riders = { ["US-RP"] = { "Rp Rider" }, ["EU-PvE"] = { "Eu Rider" } },
		drivers = { ["US-RP"] = { "Rp Driver" }, ["EU-PvE"] = { "Eu Driver" } },
	}
	eq(W.SetRuleset("US-RP"), true)
	eq(W.PioneerKind("Rp Driver"), "driver", "PioneerKind finds US-RP driver after choice")
	eq(W.PioneerKind("Eu Driver"), nil, "PioneerKind ignores EU-PvE driver after US-RP choice")
	eq(W.SeenHere({ ruleset = "US-RP" }), true, "SeenHere keeps US-RP entry")
	eq(W.SeenHere({ ruleset = "EU-PvE" }), false, "SeenHere drops EU-PvE entry")
	W.PIONEERS = shipped
	clean(w)
end)

test("realm type known: second character on same server id inherits player choice and RulesetChosen, and older char does not overwrite it", function()
	local w = newWorld()
	local c1 = w:addClient("Older Char", { spot = "Orgrimmar", class = "WARLOCK" })
	setEmptyRealm(c1, "Player-" .. "9555-00000001")
	settle(w)
	c1.W.db.chars[c1.W.myKey].ruleset = "EU-PvE"
	eq(c1.W.Ruleset(), "EU-PvE", "older char starts with remembered EU-PvE")

	local saved = { Wuber = c1.W.db }
	local c2 = w:addClient("Choice Char Two", { spot = "Orgrimmar", class = "MAGE", saved = saved })
	setEmptyRealm(c2, "Player-" .. "9555-00000002")
	settle(w)
	eq(c2.W.SetRuleset("US-RP"), true, "second char sets US-RP")
	eq(c2.W.RulesetChosen(), true, "second char has RulesetChosen true")

	local c3 = w:addClient("Third Inherit", { spot = "Orgrimmar", class = "MAGE", saved = saved })
	setEmptyRealm(c3, "Player-" .. "9555-00000003")
	settle(w)
	eq(c3.W.Ruleset(), "US-RP", "third char on same server id inherits US-RP")
	eq(c3.W.RulesetChosen(), true, "third char inherits RulesetChosen true")

	-- Older char does not overwrite serverRuleset[9555] with its old EU-PvE
	eq(c1.W.Ruleset(), "US-RP", "older char gets player server choice US-RP")
	eq(c1.W.db.serverRuleset[9555], "US-RP", "serverRuleset[9555] is not overwritten")
	eq(c1.W.RulesetChosen(), true, "older char also sees RulesetChosen true")
	clean(w)
end)

test("realm type known: founders' server list still answers EU-PvE when unknown", function()
	local w = newWorld()
	local c = w:addClient("Founder Srv", { spot = "Orgrimmar", class = "WARLOCK" })
	setEmptyRealm(c, "Player-" .. "6939-00000001")
	settle(w)
	eq(c.W.Ruleset(), "EU-PvE", "founders server id 6939 still gives EU-PvE")
	eq(c.W.db.serverRuleset[6939], "EU-PvE", "serverRuleset also records founders server")
	clean(w)
end)

test("realm type known: Settings row shows Not known, opens picker on real click, saves choice and shows Set by you / Change", function()
	local w = newWorld()
	local c = w:addClient("Settings Char", { spot = "Orgrimmar", class = "WARLOCK" })
	setEmptyRealm(c, "Player-" .. "9456-00000001")
	settle(w)
	local W = c.W

	-- Simple mode: Settings row must exist and show Not known + Choose
	W.SetAdvanced(false)
	eq(W.Advanced(), false, "starts in Simple mode")
	W.UI.OpenSettings("window")
	w:advance(0.5)
	local st = W.UI.settings
	ok(st.realmTypeRow ~= nil, "realmTypeRow exists in Simple mode")
	ok(st.controls.realmTypeBtn ~= nil, "realmTypeBtn exists")
	eq(st.realmTypeRow.sub:GetText(), W.L["Not known"], "shows Not known when realm type is nil")
	ok(st.controls.realmTypeBtn:IsShown(), "Choose button is shown when unknown")

	-- Click the real Choose button via topmost click helper
	c:scrollIntoView(st.controls.realmTypeBtn) -- (2.7.1) the Streaming row above it pushes it down
	c:clickOn(st.controls.realmTypeBtn)
	w:advance(0.2)
	ok(st.controls.realmTypePicker and st.controls.realmTypePicker:IsShown(), "picker opens on click")

	-- Scroll to bottom of Settings so picker buttons are inside clip view
	st.scrollTarget = st.scrollMax or 0
	st.scroll = st.scrollTarget
	if st.content then
		st.content:ClearAllPoints()
		st.content:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, st.scroll)
	end
	w:advance(0.1)

	-- Click US region and RP-PvP type
	ok(st.controls.realmTypeRegion and st.controls.realmTypeRegion.buttonsByVal and st.controls.realmTypeRegion.buttonsByVal.US, "US region button exists")
	c:clickOn(st.controls.realmTypeRegion.buttonsByVal.US)
	w:advance(0.1)
	ok(st.controls.realmTypeTypes and st.controls.realmTypeTypes["RPPvP"], "RP-PvP type button exists")
	c:clickOn(st.controls.realmTypeTypes["RPPvP"])
	w:advance(0.2)

	eq(W.Ruleset(), "US-RPPvP", "clicking US + RP-PvP sets US-RPPvP")
	eq(W.RulesetChosen(), true, "RulesetChosen is true after player choice")
	ok(not st.controls.realmTypePicker:IsShown(), "picker closes after choosing")
	eq(st.controls.realmTypeBtn:IsShown(), true, "Change button is shown after player choice")
	eq(st.controls.realmTypeBtn.label:GetText(), W.L["Change"], "button label is Change")
	local baseW = st.controls.realmTypeBtn:GetWidth()
	st.realmTypeRow:SetValue("Choose a realm type")
	ok(st.controls.realmTypeBtn:GetWidth() > baseW, "SetValue grows r.button for a wider label")
	st.realmTypeRow:SetValue(W.L["Change"])
	eq(st.controls.realmTypeBtn:GetWidth(), baseW, "SetValue resizes r.button back for Change")
	ok((st.realmTypeRow.sub:GetText() or ""):find("US RP%-PvP") ~= nil, "row shows US RP-PvP")
	ok((st.realmTypeRow.sub:GetText() or ""):find("Set by you") ~= nil, "row shows Set by you")
	-- Also check Advanced mode keeps the row
	W.SetAdvanced(true)
	w:advance(0.2)
	ok(st.realmTypeRow:IsShown(), "realmTypeRow stays shown in Advanced mode")
	clean(w)
end)

test("realm type known: non-empty unrecognized realm name falls back to saved choice and serverRuleset", function()
	local w = newWorld()
	local c = w:addClient("Unrecognized", { spot = "Orgrimmar", class = "WARLOCK" })
	c.realm = "Mystery Realm"
	c.env.GetRealmName = function() return "Mystery Realm" end
	c.env.GetNormalizedRealmName = function() return "MysteryRealm" end
	c.env.UnitFullName = function() return c.name, "MysteryRealm" end
	c.env.UnitGUID = function() return "Player-" .. "9555-00000001" end
	settle(w)
	eq(c.W.Ruleset(), nil, "unrecognized realm name starts nil")
	ok(c.W.SetRuleset("EU-RP"), "SetRuleset saves choice")
	eq(c.W.Ruleset(), "EU-RP", "Ruleset returns saved choice when realm name is unrecognized")
	eq(c.W.RulesetChosen(), true, "RulesetChosen is true for unrecognized realm name")
	clean(w)
end)

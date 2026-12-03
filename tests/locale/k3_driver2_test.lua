-- Wave 3, group driver2 (Wuber/Drive, Wuber/Net, Wuber/UI/Driver/{Build,Rows,State,Draw,Mini,Raid,Demand}.lua):
--   1. words a file keeps from load time (W.LWords): a client that loaded in English (the gate shut) and then got German
--      from the saved test switch shows German in them, and goes back to English;
--   2. keys with two meanings: the Open button and the Open state have their own keys;
--   3. the pay line (W.FareSteps) is one whole sentence per mix of coins, English byte for byte.
-- A made-up German pack: every key of the code reads "[de] <key>" (the places stay, so the values show filled in).
-- Loaded by tests/run.lua (every folder of tests/ is found by name) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ROOT = T.dir .. "/.."
local MARK = "[de] "

local packText
local function packSource()
	if packText then return packText end
	local lib = assert(loadfile(ROOT .. "/tools/i18n/i18n.lua"))("--lib")
	local keys = lib.codeKeys(ROOT)
	local seen = {}
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(keys) do
		if not seen[k.key] then
			seen[k.key] = true
			lines[#lines + 1] = "\tL[" .. lib.quote(k.key) .. "] = " .. lib.quote(MARK .. k.key)
		end
	end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = ""
	packText = table.concat(lines, "\n")
	return packText
end

-- A Warlock on a German client. German is taken off the gate (languageOff: English while the files load); saved: the saved test switch is on,
-- so German is picked at ADDON_LOADED, after every file has loaded.
local function client(w, name, saved)
	return w:addClient(name, { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, locale = "deDE", languageOff = "deDE",
		allowMissing = not T.HAVE_UI,
		saved = saved and { Wuber = { languageTest = true } } or nil,
		prepare = function(env) env.GetLocale = function() return "deDE" end end,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
end

-- the words under test: { label, getter, English }
local function wordsList(W)
	return {
		{ "Group Finder words (Net/GroupFinder.lua)", function() return W.GroupFinder.DRAFT_WORDS.listButton end, "List me in the Group Finder" },
		{ "crew line (Drive/Service.lua)", function() return W.Drive.CREW_LINE end, "Open needs 2 others in your group to click the portal: invite them from Crew." },
		{ "public warning (Drive/Core.lua)", function() return W.Drive.PUBLIC_WARNING end,
			"Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread messages, so set your place and stations correctly first, and expect the odd wrong invite. Turn it on?" },
		{ "toggle words (Drive/Commands.lua)", function() return W.Drive.COMMAND_TOGGLES.kick.text end, "Removing riders after their ride" },
		{ "why Open said no (UI/Driver/State.lua)", function() return W.Driver.OPEN_WHY.lead end, "You need lead or assist in your raid" },
		{ "why no advert (UI/Driver/State.lua)", function() return W.Driver.AdvertWhy("combat") end, "Not in combat" },
	}
end

test("locale k3 driver2: words kept from load time are German after the saved switch and English again after going back", function()
	local w = T.newWorld()
	local c = client(w, "Lockale", true)
	T.settle(w)
	local W = c.W
	eq(W.Locale.Code(), "deDE", "German after the saved switch was read")
	for _, e in ipairs(wordsList(W)) do eq(e[2](), MARK .. e[3], e[1] .. ": German") end
	-- the same table object is read again: the held reference sees the new words
	local toggles = W.Drive.COMMAND_TOGGLES
	local pack = W.Locale.Packs().deDE -- (the pack is let go when English is chosen: kept to hand it back)
	W.Locale.Saved({})
	eq(W.Locale.Code(), "enUS", "back to English")
	for _, e in ipairs(wordsList(W)) do eq(e[2](), e[3], e[1] .. ": English again") end
	ok(toggles == W.Drive.COMMAND_TOGGLES, "the toggles table is the same table")
	eq(toggles.kick.text, "Removing riders after their ride", "a reader that kept the table sees English")
	W.Locale.Use("deDE", pack)
	eq(toggles.kick.text, MARK .. "Removing riders after their ride", "and German again")
	T.clean(w)
end)

test("locale k3 driver2: a client that stays English shows the old English in the same words", function()
	local w = T.newWorld()
	local c = client(w, "Lockale", false)
	T.settle(w)
	eq(c.W.Locale.Code(), "enUS", "the gate is shut for German")
	for _, e in ipairs(wordsList(c.W)) do eq(e[2](), e[3], e[1] .. ": English") end
	T.clean(w)
end)

test("locale k3 driver2: the Open button and the Open state are two keys", function()
	local w = T.newWorld()
	local c = client(w, "Lockale", true)
	T.settle(w)
	T.openDrive(c)
	local W = c.W
	eq(W.LC("button", "Open"), MARK .. "button: Open", "the button key")
	eq(W.L["Open"], MARK .. "Open", "the state key")
	local pill = W.Driver.ui and W.Driver.ui.console and W.Driver.ui.console.open
	ok(pill, "the console's Open pill exists")
	if pill and pill.label and pill.label.GetText then
		eq(string.upper(pill.label:GetText() or ""), string.upper(MARK .. "button: Open"), "the pill reads the button key")
	end
	T.clean(w)
	-- English: both are "Open"
	local w2 = T.newWorld()
	local e = client(w2, "Lockale", false)
	T.settle(w2)
	eq(e.W.LC("button", "Open"), "Open", "English button")
	eq(e.W.L["Open"], "Open", "English state")
	T.clean(w2)
end)

test("locale k3 driver2: the pay line is one whole sentence for each mix of coins", function()
	local cases = {
		{ 50000, "Type 5 in gold, then click Trade.", "Type %s in gold, then click Trade." },
		{ 5000, "Type 50 in silver, then click Trade.", "Type %s in silver, then click Trade." },
		{ 7, "Type 7 in copper, then click Trade.", "Type %s in copper, then click Trade." },
		{ 55000, "Type 5 in gold, 50 in silver, then click Trade.", "Type %s in gold, %s in silver, then click Trade." },
		{ 50007, "Type 5 in gold, 7 in copper, then click Trade.", "Type %s in gold, %s in copper, then click Trade." },
		{ 5007, "Type 50 in silver, 7 in copper, then click Trade.", "Type %s in silver, %s in copper, then click Trade." },
		{ 55007, "Type 5 in gold, 50 in silver, 7 in copper, then click Trade.", "Type %s in gold, %s in silver, %s in copper, then click Trade." },
	}
	local w = T.newWorld()
	local en = client(w, "Lockale", false)
	local de = client(w, "Lockade", true)
	T.settle(w)
	for _, k in ipairs(cases) do
		eq(en.W.FareSteps(k[1]), k[2], "English " .. k[1])
		eq(de.W.FareSteps(k[1]), MARK .. k[2], "German " .. k[1] .. " is the pack's whole sentence, values filled in")
	end
	eq(de.W.FareSteps(5000), MARK .. "Type 50 in silver, then click Trade.", "German silver only")
	eq(de.W.FareSteps(55007), MARK .. "Type 5 in gold, 50 in silver, 7 in copper, then click Trade.", "German all three")
	eq(en.W.FareSteps(0), "Nothing to pay.", "nothing")
	T.clean(w)
end)

-- Wave 3, coreui group: the words the core, theme, effects and window files keep from the moment they load (Stats' rider
-- levels, driver ranks and milestones, the Theme names, the Pioneer and rider-level looks, the first-open coach, the tips,
-- the What's new notes, the secure-request refusals) are built through W.LWords, so a language that arrives AFTER the files
-- loaded (the saved test switch, read at ADDON_LOADED) shows in them, and going back shows English again.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local MARK = "[de] "

-- the keys of the words below, made-up German "[de] <English>"
local KEYS = {
	"Bronze", "Silver", "Gold", "Learner", "Cabbie", "Black Cab", "Chauffeur", "Has The Knowledge",
	"First Ride", "Take your first ride.", "Weekend Warrior",
	"Classic", "Night-sky violet and gold.", "Rose",
	"Pioneer", "Pioneer: one of Wuber's first riders", "New rider",
	"Where to?", "Type a place, like Undercity. Only drivers who match are listed.",
	"Fly or summon? Wuber shows what flying costs and how long, before you book.",
	"What's new in Wuber 2.4", "Reduce motion now stops the arcane effects at once.",
	"That driver has gone offline", "Ring", "Wide", "Narrow",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, key in ipairs(KEYS) do
		lines[#lines + 1] = "\tL[" .. string.format("%q", key) .. "] = " .. string.format("%q", MARK .. key)
	end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = ""
	return table.concat(lines, "\n")
end

-- a German client that loaded in English (German taken off the gate: languageOff) and gets German from the saved test
-- switch at ADDON_LOADED
local function client(w)
	return w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE", languageOff = "deDE",
		allowMissing = not T.HAVE_UI,
		saved = { Wuber = { languageTest = true } },
		prepare = function(env) env.GetLocale = function() return "deDE" end end,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
end

-- every table checked, as a list of { name, function returning the words }
local function tables(W)
	local WN = W.Mod("UI.WhatsNew")
	local TT = W.Mod("UI.TipTexts")
	local SEC = W.Mod("UI.Secure")
	return {
		{ "W.TIERS", function() return { W.TIERS[1].name, W.TIERS[3].name } end, { "Bronze", "Gold" } },
		{ "W.RANKS", function() return { W.RANKS[3].label, W.RANKS[5].label } end, { "Black Cab", "Has The Knowledge" } },
		{ "W.MILESTONES", function() return { W.MILESTONES[1].name, W.MILESTONES[1].desc, W.MILESTONES[14].name } end,
			{ "First Ride", "Take your first ride.", "Weekend Warrior" } },
		{ "Theme.THEMES", function() return { W.Theme.THEMES.classic.name, W.Theme.THEMES.classic.desc, W.Theme.THEMES.rose.name } end,
			{ "Classic", "Night-sky violet and gold.", "Rose" } },
		{ "Theme.PIONEER and TIER", function() return { W.Theme.PIONEER.rider.word, W.Theme.PIONEER.rider.tip, W.Theme.TIER[0].name } end,
			{ "Pioneer", "Pioneer: one of Wuber's first riders", "New rider" } },
		{ "UI.COACH", function() return { W.UI.COACH[1].title, W.UI.COACH[1].text } end,
			{ "Where to?", "Type a place, like Undercity. Only drivers who match are listed." } },
		{ "UI.TipTexts.list", function() return { TT.list[1].text } end,
			{ "Fly or summon? Wuber shows what flying costs and how long, before you book." } },
		{ "UI.WhatsNew.NOTES", function() return { WN.NOTES["2.4.9"].title, WN.NOTES["2.4.9"][2] } end,
			{ "What's new in Wuber 2.4", "Reduce motion now stops the arcane effects at once." } },
		{ "UI.Secure.BLOCK_TEXT", function() return { SEC.BLOCK_TEXT.gone } end, { "That driver has gone offline" } },
	}
end

local function compare(W, german)
	for _, t in ipairs(tables(W)) do
		local got = t[2]()
		for i, key in ipairs(t[3]) do
			eq(got[i], german and (MARK .. key) or key, t[1] .. " [" .. i .. "] " .. (german and "in German" or "in English"))
		end
	end
end

test("locale k3 coreui: words kept at load show German after the saved test switch, and English again after going back", function()
	local w = T.newWorld()
	local c = client(w)
	T.settle(w)
	local W = c.W
	eq(W.Locale.Code(), "deDE", "the saved test switch was read after the files loaded")
	-- keep references to the tables as other files do
	local tiers, ranks, milestones, themes, notes = W.TIERS, W.RANKS, W.MILESTONES, W.Theme.THEMES, W.Mod("UI.WhatsNew").NOTES
	compare(W, true)
	-- (the pack is let go when the switch is read off: hand it back for the switch on again)
	local function pack(L) for _, key in ipairs(KEYS) do L[key] = MARK .. key end end
	W.Locale.Command("off")
	eq(W.Locale.Code(), "enUS", "back to English")
	compare(W, false)
	ok(tiers == W.TIERS and ranks == W.RANKS and milestones == W.MILESTONES and themes == W.Theme.THEMES and notes == W.Mod("UI.WhatsNew").NOTES,
		"the same tables as before: a reference kept at load sees the words")
	W.Locale.Use("deDE", pack)
	W.Locale.Use("enUS")
	W.Locale.Command("on")
	eq(W.Locale.Code(), "deDE", "on again")
	compare(W, true)
	T.clean(w)
end)

test("locale k3 coreui: a client that loads in English with no switch keeps the English words", function()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE", languageOff = "deDE", allowMissing = not T.HAVE_UI,
		prepare = function(env) env.GetLocale = function() return "deDE" end end,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
	T.settle(w)
	eq(c.W.Locale.Code(), "enUS", "the gate is shut for German")
	compare(c.W, false)
	eq(c.W.MILESTONES[1].id, "first", "an id is untouched")
	eq(c.W.RANKS[3].title, "Black Cab", "a rank title (an id) stays English")
	T.clean(w)
end)

test("locale k3 coreui: the English words are the same bytes as before", function()
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI })
	T.settle(w)
	local W = c.W
	eq(W.TIERS[2].name .. "|" .. W.TIERS[2].at, "Silver|10", "a rider level")
	eq(W.MilestoneInfo("tier3").name, "Gold rider", "a level-up milestone")
	eq(W.MilestoneInfo("rides25").desc, "Take 25 rides.", "a milestone line")
	eq(W.Theme.THEMES.night.name .. ": " .. W.Theme.THEMES.night.desc, "Night: Deep charcoal with cool ice-blue highlights.", "a theme")
	eq(W.Theme.TIER[3].name, "Gold", "the tier look")
	eq(W.Mod("UI.Secure").BLOCK_TEXT.self, "That's you!", "a refusal")
	T.clean(w)
end)

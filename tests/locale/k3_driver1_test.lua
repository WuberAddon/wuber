-- Wave 3 of the localisation round, the driver screens (Messages, Customers, Wizard, Earnings, Sheets, Crew, Console):
--   1. words a file kept in a table from the moment it loaded (W.LWords) follow the language: a client that loaded
--      in English and got German from the saved test switch shows German on the Messages, wizard and Earnings
--      screens, and one that goes back shows English;
--   2. sentences that were pieces glued together (the gifted toasts, "Don't serve again until ...") are whole keys;
--   3. words with two meanings (Tips / Open on the shift card) have their own keys (W.LC).
-- A made-up German pack marks each key with "[de] " (places filled in); an English client reads the old English
-- byte for byte. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local MARK = "[de] "

local DAY = 86400

-- the keys of this file's screens, every one answered with the mark
local KEYS = {
	"Greeting", "when you start their summon", "Thanks", "Send the greeting by itself",
	"Typing your own adverts in Trade? Put Wuber in them: other Wuber players' addons hear it and add you, so riders find you.",
	"Just me", "You need two others in your group to click.", "My friends help", "Summons and clicks", "Clicks the portal",
	"Today", "7 days", "30 days", "Mon", "Tue", "Sun",
	"Don't serve again until ", "Don't serve again until %s", "%s stamped gifted %s", "%s was already gifted on %s",
	"Already uses Wuber", "No need to tell them about it",
	"Rides", "Best hour", "Nice",
	"gold received: Tips", "hours open: Open", "gratuity: %s tips", "caster toggle: Summons",
}

local function pack(L) for _, k in ipairs(KEYS) do L[k] = MARK .. k end end

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = string.format("\tL[%q] = %q", k, MARK .. k) end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = ""
	return table.concat(lines, "\n")
end

local function shows(c, want)
	for _, t in ipairs(c:visibleTexts()) do
		if t == want or t:upper() == want:upper() then return true end
	end
	return false
end

local function seen(c) return table.concat(c:visibleTexts(), " | ") end

-- a Warlock that loads in English (German taken off the gate: languageOff) and gets German from the saved test switch
-- at ADDON_LOADED
local function lateGerman(w)
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, locale = "deDE", languageOff = "deDE",
		allowMissing = not T.HAVE_UI, saved = { Wuber = { languageTest = true } },
		prepare = function(env) env.GetLocale = function() return "deDE" end end,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
	T.settle(w)
	return c
end

test("locale k3 driver1: words kept from load time are German after the saved switch, English after going back", function()
	local w = T.newWorld()
	local d = lateGerman(w)
	local W = d.W
	eq(W.Locale.Code(), "deDE", "the saved test switch turned German on after the files loaded")
	T.openDrive(d)
	-- Messages: the list rows (MESSAGES) and the advert tip (UI.ADVERT_TIP)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	ok(shows(d, MARK .. "Greeting"), "Messages: the name of a message (" .. seen(d) .. ")")
	ok(shows(d, MARK .. "when you start their summon"), "Messages: its when line (" .. seen(d) .. ")")
	ok(W.UI.ADVERT_TIP:find(MARK, 1, true) == 1, "Messages: the advert tip is German")
	-- Wizard: the three cards of step 1 (CHOICES)
	W.Driver.ShowScreen("wizard")
	w:advance(1)
	ok(shows(d, MARK .. "Just me"), "Wizard: a card title (" .. seen(d) .. ")")
	ok(shows(d, MARK .. "My friends help"), "Wizard: another card title (" .. seen(d) .. ")")
	eq(W.Mod("UI.Driver.Wizard").ROLE_TEXT.lock, MARK .. "Summons and clicks", "Wizard: a role line (ROLE_TEXT)")
	-- Earnings: the range tabs (RANGES)
	W.Driver.ShowScreen("earnings")
	w:advance(1)
	ok(shows(d, MARK .. "7 days"), "Earnings: a range tab (" .. seen(d) .. ")")
	-- and back to English
	W.Locale.Saved({})
	eq(W.Locale.Code(), "enUS", "the saved choice is gone: English")
	eq(W.Mod("UI.Driver.Wizard").ROLE_TEXT.lock, "Summons and clicks", "Wizard: the role line is English again")
	eq(W.UI.ADVERT_TIP:sub(1, 15), "Typing your own", "Messages: the advert tip is English again")
	T.clean(w)
end)

test("locale k3 driver1: control, a client that never leaves English shows the old English", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("messages")
	w:advance(1)
	ok(shows(d, "Greeting") and shows(d, "when you start their summon"), "Messages (" .. seen(d) .. ")")
	d.W.Driver.ShowScreen("wizard")
	w:advance(1)
	ok(shows(d, "Just me") and shows(d, "My friends help"), "Wizard (" .. seen(d) .. ")")
	d.W.Driver.ShowScreen("earnings")
	w:advance(1)
	ok(shows(d, "7 days"), "Earnings (" .. seen(d) .. ")")
	T.clean(w)
end)

-- a driver with the console open and Dan Rider owing (left without paying)
local function console()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = { { name = "Dan Rider", key = "dan rider", state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 } }
	DR.Sorted = function() return cs end
	DR.customers = { ["dan rider"] = cs[1] }
	DR.IsOpen = function() return true end
	DR.Log().rides[#DR.Log().rides + 1] = table.concat({ a.env.time() - 90000, 5000, "Dan Rider", "Orgrimmar", "t", 5000 }, ",")
	DR.MailOwes({ name = "Dan Rider", key = "dan rider" }, 50000)
	W.UI.WindowWide(false)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	local toasts = {}
	W.UI.Toast = function(text) toasts[#toasts + 1] = tostring(text) end
	return w, a, W, DR, cs, toasts
end

local function noteSheet(W, who)
	W.Driver.ShowSheet("note", who)
	return W.Driver.ui.sheets.note
end

-- English first (the old words, byte for byte), then German with the places filled in
test("locale k3 driver1: the gifted toasts and the serve pill are whole sentences", function()
	local w, a, W, DR, cs, toasts = console()
	local dayOf = W.Mod("UI.Driver.Customers").dayText
	local s = noteSheet(W, cs[1])
	w:advance(3)
	local until30 = a.env.time() + DR.BOOK.HOLD_DAYS * DAY
	eq(s.serve.label:GetText(), "Don't serve again until " .. dayOf(until30), "English: the pill's label")
	a:clickOn(s.gift)
	local at = select(2, DR.SetGifted("Dan Rider"))
	eq(toasts[#toasts], "Dan stamped gifted " .. (dayOf(at) or "today"), "English: the first gift toast")
	a:clickOn(s.gift)
	eq(toasts[#toasts], "Dan was already gifted on " .. (dayOf(at) or "today"), "English: the second gift toast")
	-- German
	W.Locale.Use("deDE", pack)
	local s2 = noteSheet(W, cs[1])
	w:advance(3)
	s2.update()
	eq(s2.serve.label:GetText(), MARK .. "Don't serve again until " .. dayOf(until30), "German: the pill's label, date filled in")
	a:clickOn(s2.gift)
	eq(toasts[#toasts], MARK .. "Dan was already gifted on " .. (dayOf(at) or "today"), "German: the gift toast")
	T.clean(w)
end)

test("locale k3 driver1: Tips and Open on the shift card have their own keys", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	T.openDrive(d)
	local D = d.W.Driver
	D.lastShift = { rides = 3, copper = 15000, tips = 1000, open = 1800, bestHour = 17, bestCopper = 15000 }
	d.W.Locale.Use("deDE", pack) -- (the sheet builds its tiles when first opened)
	ok(D.ShowSheet("shift"), "the Shift complete sheet opens")
	w:advance(1)
	ok(shows(d, MARK .. "gold received: Tips"), "German: the tips tile has its own key (" .. seen(d) .. ")")
	ok(shows(d, MARK .. "Rides"), "German: Rides (" .. seen(d) .. ")")
	T.clean(w)
end)

test("locale k3 driver1: the keys with two meanings fall back to the English word", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	local W = d.W
	eq(W.LC("gold received", "Tips"), "Tips", "English: Tips")
	eq(W.LC("hours open", "Open"), "Open", "English: Open")
	eq(W.LC("caster toggle", "Summons"), "Summons", "English: Summons")
	eq(W.Format(W.LC("gratuity", "%s tips"), "2g"), "2g tips", "English: the tips tooltip")
	W.Locale.Use("deDE", function(L)
		L["gold received: Tips"] = MARK .. "Tips"
		L["caster toggle: Summons"] = MARK .. "Summons"
		L["gratuity: %s tips"] = MARK .. "%s tips"
	end)
	eq(W.LC("gold received", "Tips"), MARK .. "Tips", "German: Tips")
	eq(W.LC("caster toggle", "Summons"), MARK .. "Summons", "German: Summons")
	eq(W.Format(W.LC("gratuity", "%s tips"), "2g"), MARK .. "2g tips", "German: the tips tooltip")
	T.clean(w)
end)

-- Wave 4, group driver2 (Wuber/Drive, Wuber/Net, Wuber/UI/Driver/{Build,Rows,State,Draw,Mini,Raid,Demand}.lua):
--   1. whole-sentence keys of these files come back in German with their places filled in, and the English client reads the
--      old English byte for byte (ten keys from ten files);
--   2. a place shown on a driver screen is the client's own map name on a German client (Brachland), while what the
--      driver chose, sends and saves is still the English name (The Barrens); an English client sees the English name;
--   3. a translated word wider than its pill gets room, an English one is left as it was (D.RoomyPill);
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

local function german(w, name)
	w:setLocale("deDE") -- the fake game answers map names in German (tests/lib/locales/deDE.lua: Brachland)
	return w:addClient(name, { spot = "Undercity", class = "WARLOCK", money = 100000, shards = 20, locale = "deDE", languageOn = true,
		allowMissing = not T.HAVE_UI,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
end

local function english(w, name)
	return w:addClient(name, { spot = "Undercity", class = "WARLOCK", money = 100000, shards = 20, allowMissing = not T.HAVE_UI })
end

local calls = 0
-- the sentences a client says now: label -> text (each from a different file of the group)
local function sentences(c)
	calls = calls + 1
	local W = c.W
	local DR, D = W.Drive, W.Driver
	local out = {}
	out["pay line (Net/Rides)"] = W.FareSteps(55007)
	out["mail line (Drive/Mail)"] = DR.MailLine(5000, "Mia Runner")
	local idx, by = W.ChannelIndex, W.net.byWhisper
	W.ChannelIndex = function() return nil end
	W.net.byWhisper = 3
	out["network line (Net/Base)"] = W.NetStatus()
	W.net.byWhisper = 1
	out["network line, one (Net/Base)"] = W.NetStatus()
	W.ChannelIndex, W.net.byWhisper = idx, by
	local pr = W.Print
	local lines = {}
	W.Print = function(t) lines[#lines + 1] = tostring(t) end
	DR.ENGINE.onRating("rk1-" .. calls, "Bea Jones", 3)
	DR.ENGINE.onRating("rk2-" .. calls, "Bea Jones", 1)
	W.Print = pr
	out["rating, many (Drive)"] = lines[1]
	out["rating, one (Drive)"] = lines[2]
	out["advert wait (UI/Driver/State)"] = D.AdvertWhy("wait", 120)
	local what, right = D.Describe({ state = "arrived", price = 5000, paid = 2000 })
	out["paid words (UI/Driver/Rows)"] = what
	out["owed words (UI/Driver/Rows)"] = right
	out["retry words (UI/Driver/Rows)"] = (D.DescribeRaid({ state = "joined", tries = 1, key = "x y", name = "X Y" }))
	out["summary (UI/Driver/Mini)"] = W.UI.DriveSummary()
	return out
end

local EN = {
	["pay line (Net/Rides)"] = "Type 5 in gold, 50 in silver, 7 in copper, then click Trade.",
	["network line (Net/Base)"] = "Network: channel not joined, 3 drivers by whisper.",
	["network line, one (Net/Base)"] = "Network: channel not joined, 1 driver by whisper.",
	["rating, many (Drive)"] = "Bea Jones rated the ride 3 stars.",
	["rating, one (Drive)"] = "Bea Jones rated the ride 1 star.",
	["advert wait (UI/Driver/State)"] = "You can advertise again in 2 min",
	["paid words (UI/Driver/Rows)"] = "paid 20s",
	["owed words (UI/Driver/Rows)"] = "owes 30s",
	["retry words (UI/Driver/Rows)"] = "summon again (try 2)",
	["summary (UI/Driver/Mini)"] = "Driving: closed",
}

test("locale k4 driver2: ten whole sentences of the group's files read German with places filled in", function()
	local w = T.newWorld()
	local c = german(w, "Lockade")
	T.settle(w)
	eq(c.W.Locale.Code(), "deDE", "the fake German client")
	local got = sentences(c)
	for label, en in pairs(EN) do
		eq(got[label], MARK .. en, label)
	end
	eq(got["mail line (Drive/Mail)"], MARK .. "Send " .. c.W.Money(5000) .. " to Mia Runner by mail, subject Wuber.", "mail line (Drive/Mail)")
	T.clean(w)
end)

test("locale k4 driver2: the same sentences on an English client are the old English, byte for byte", function()
	local w = T.newWorld()
	local c = english(w, "Lockale")
	T.settle(w)
	eq(c.W.Locale.Code(), "enUS", "an English client")
	local got = sentences(c)
	for label, en in pairs(EN) do
		eq(got[label], en, label)
	end
	eq(got["mail line (Drive/Mail)"], "Send " .. c.W.Money(5000) .. " to Mia Runner by mail, subject Wuber.", "mail line (Drive/Mail)")
	T.clean(w)
end)

-- the driver's fare line on the console: "50s to <place>"
local function fareText(c)
	for _, t in ipairs(c:visibleTexts()) do
		if t:find(" to ", 1, true) and (t:find("Barrens", 1, true) or t:find("Brachland", 1, true)) then return t end
	end
end

test("locale k4 driver2: a German client sees the zone in the client's language on the console, what is chosen stays English", function()
	local w = T.newWorld()
	local c = german(w, "Lockade")
	T.settle(w)
	c.W.Drive.SetDest("The Barrens")
	T.openDrive(c)
	c.W.Driver.Refresh(true)
	w:advance(1)
	local fare = fareText(c)
	ok(fare, "the fare line is on the screen (" .. T.list(c:visibleTexts()) .. ")")
	ok(fare and fare:find("Brachland", 1, true), "the zone reads Brachland: " .. tostring(fare))
	ok(fare and not fare:find("The Barrens", 1, true), "no English zone name beside it: " .. tostring(fare))
	eq(c.W.Drive.Dest(), "The Barrens", "the chosen place is still the English name")
	eq(c.W.PlaceLabel("Ratchet"), "Ratchet", "a town stays as it is")
	T.clean(w)
end)

test("locale k4 driver2: an English client sees the English zone name on the console", function()
	local w = T.newWorld()
	local c = english(w, "Lockale")
	T.settle(w)
	c.W.Drive.SetDest("The Barrens")
	T.openDrive(c)
	c.W.Driver.Refresh(true)
	w:advance(1)
	local fare = fareText(c)
	ok(fare and fare:find("The Barrens", 1, true), "the zone reads The Barrens: " .. tostring(fare))
	eq(c.W.PlaceLabel("The Barrens"), "The Barrens", "an English client: the name as given")
	T.clean(w)
end)

test("locale k4 driver2: a translated word wider than its pill gets room, an English client keeps the pill as it was", function()
	local w = T.newWorld()
	local en = english(w, "Lockale")
	local de = german(w, "Lockade")
	T.settle(w)
	for _, c in ipairs({ de, en }) do
		local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
		local p = c.W.Theme.Pill(f, "Schlachtzugs-Beschwoerungen heute", "dark", 84, 26)
		local before = p:GetWidth()
		c.W.Driver.RoomyPill(p, 90, 9)
		if c == de then
			ok(p:GetWidth() > before and p:GetWidth() <= 90, "German: the pill grew from " .. before .. " to " .. tostring(p:GetWidth()))
		else
			eq(p:GetWidth(), before, "English: the pill keeps its width")
		end
	end
	T.clean(w)
end)

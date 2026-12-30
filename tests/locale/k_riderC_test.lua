-- Tests of the sentences converted in the rider trips, wrapped, done, moments, bird, in-flight and flight pin screens
-- (Phase K, group riderC): each sentence is one W.Lf / W.Plural key with its places, so a German client reads the
-- made-up German pack ("[de] " + the key, its places filled in), and an English client reads the old English bytes.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEYS = {
	"Your %s in Azeroth", "%s summons", "%s summon", "%s places", "%s place", "%s of flights skipped", "%s rides together",
	"Longest hop: %s to %s", "%s days in a row", "%s in short", "Favourite driver: %s", "About %s saved",
	"%s-day ride streak · ride tomorrow to keep it", "Your go-to driver: %s · %s rides", "Spent %s on summons in all",
	"Go-to: %s (%s)", "%s-day streak", "Spent %s",
	"Skip the bird: %s summons to %s for %s. Flying is %s and %s. ", "about %s",
	"%s - %s = really %s, and %s back.", "The summon saves %s of gold, and %s back.",
	"%s can't take this ride", "No answer from %s", "Joining %s's group", "You've arrived in %s",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

local function client(w, german)
	local extra = packSource()
	local opts = { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI }
	if german then
		opts.locale, opts.languageOn = "deDE", true
		opts.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local r = w:addClient(T.TESTCHAR, opts)
	T.settle(w)
	return r
end

local function joined(slides)
	local out = {}
	for _, s in ipairs(slides) do
		out[#out + 1] = s.kicker
		out[#out + 1] = s.big
		for _, l in ipairs(s.lines or {}) do out[#out + 1] = l end
	end
	return "|" .. table.concat(out, "|") .. "|"
end

local RECAP = { name = "May", rides = 4, places = 1, saved = 120, about = true, flightSaved = 100, topDriver = "Mia", topDriverN = 3,
	topPlace = "Undercity", longestHop = { from = "Orgrimmar", to = "Undercity" }, streak = 2 }

test("locale k riderC: Wrapped's slides put names and counts into the client's sentences, English unchanged", function()
	local w = T.newWorld()
	local r = client(w, true)
	local de = joined(r.W.Mod("UI.Rider.Wrapped").Slides(RECAP))
	ok(de:find("|[de] Your May in Azeroth|", 1, true), "kicker (" .. de .. ")")
	ok(de:find("|[de] 4 summons|", 1, true), "plural count (" .. de .. ")")
	ok(de:find("|[de] 1 place", 1, true), "the place count")
	ok(de:find("[de] Longest hop: Orgrimmar to Undercity", 1, true), "the hop")
	ok(de:find("[de] 3 rides together", 1, true), "rides together")
	ok(de:find("[de] 2 days in a row", 1, true), "streak days")
	ok(de:find("[de] May in short", 1, true), "summary head")
	ok(de:find("[de] Favourite driver: Mia", 1, true), "favourite driver line")
	ok(de:find("[de] About %s saved", 1, true) == nil, "places are filled")
	ok(de:find("[de] About 2", 1, true), "about line (" .. de .. ")")
	local w2 = T.newWorld()
	local e = client(w2, false)
	local en = joined(e.W.Mod("UI.Rider.Wrapped").Slides(RECAP))
	ok(not en:find("[de]", 1, true), "no German on an English client")
	ok(en:find("|Your May in Azeroth|4 summons|1 place · most of all Undercity|", 1, true), "English first slide (" .. en .. ")")
	ok(en:find("|Longest hop: Orgrimmar to Undercity|", 1, true), "English hop")
	ok(en:find("|3 rides together|", 1, true), "English rides together")
	ok(en:find("|2 days in a row|", 1, true), "English streak")
	ok(en:find("|May in short|", 1, true), "English summary head")
	ok(en:find("|Favourite driver: Mia|", 1, true), "English favourite")
	ok(en:find("|About 2", 1, true), "English about line")
end)

test("locale k riderC: Trips habits and chips read the client's sentences, English unchanged", function()
	local raw = { streakDays = 3, favouriteCount = 4, favouriteDriver = "Mia Runner", spent = 12345 }
	local w = T.newWorld()
	local r = client(w, true)
	local h, c = r.W.UI.TripsHabits(raw), r.W.UI.TripsChips(raw)
	eq(h[2], "[de] 3-day ride streak · ride tomorrow to keep it", "streak habit")
	ok(h[1]:find("^%[de%] Your go%-to driver: .* · 4 rides$"), "go-to habit (" .. tostring(h[1]) .. ")")
	ok(h[3]:find("^%[de%] Spent .* on summons in all$"), "spent habit (" .. tostring(h[3]) .. ")")
	ok(c[1]:find("^%[de%] Go%-to: .* %(4%)$"), "go-to chip (" .. tostring(c[1]) .. ")")
	eq(c[2], "[de] 3-day streak", "streak chip")
	ok(c[3]:find("^%[de%] Spent "), "spent chip")
	local w2 = T.newWorld()
	local e = client(w2, false)
	local eh, ec = e.W.UI.TripsHabits(raw), e.W.UI.TripsChips(raw)
	local money = e.W.Money(12345)
	eq(eh[2], "3-day ride streak · ride tomorrow to keep it", "English streak habit")
	eq(eh[1], "Your go-to driver: " .. e.W.Short("Mia Runner") .. " · 4 rides", "English go-to habit")
	eq(eh[3], "Spent " .. e.W.Money(12345) .. " on summons in all", "English spent habit (" .. money .. ")")
	eq(ec[1], "Go-to: " .. e.W.Short("Mia Runner") .. " (4)", "English go-to chip")
	eq(ec[2], "3-day streak", "English streak chip")
	eq(ec[3], "Spent " .. e.W.Money(12345), "English spent chip")
end)

test("locale k riderC: the Bird card's sentence reads the client's language, English unchanged", function()
	local d = { short = "Mia", dest = "Undercity", price = 5000 }
	local info = { about = true, cost = 3000, secs = 90, back = 20 }
	local w = T.newWorld()
	local r = client(w, true)
	local de = r.W.Mod("UI.Bird").Message(d, info)
	ok(de:find("^%[de%] Skip the bird: Mia summons to Undercity for "), "first sentence (" .. de .. ")")
	ok(de:find("%[de%] about ", 1) , "about places (" .. de .. ")")
	ok(de:find(" %[de%] .* = really .*, and .* back%.$"), "second sentence (" .. de .. ")")
	local w2 = T.newWorld()
	local e = client(w2, false)
	local M = e.W.Money
	local D = e.W.UI.Duration
	local en = e.W.Mod("UI.Bird").Message(d, info)
	eq(en, "Skip the bird: Mia summons to Undercity for " .. M(5000) .. ". Flying is about " .. M(3000) .. " and about " .. D(90)
		.. ". " .. M(5000) .. " - " .. M(3000) .. " = really about " .. M(2000) .. ", and about " .. D(20) .. " back.", "English Bird sentence")
	local cheaper = e.W.Mod("UI.Bird").Message({ short = "Mia", dest = "Undercity", price = 1000 }, { cost = 3000, secs = 90, back = 20 })
	eq(cheaper, "Skip the bird: Mia summons to Undercity for " .. M(1000) .. ". Flying is " .. M(3000) .. " and " .. D(90)
		.. ". The summon saves " .. M(2000) .. " of gold, and " .. D(20) .. " back.", "English Bird sentence, cheaper summon")
end)

test("locale k riderC: ride toasts read the client's sentences, English unchanged", function()
	local function toasts(german)
		local w = T.newWorld()
		local r = client(w, german)
		local W = r.W
		local got = {}
		W.UI.Toast = function(text) got[#got + 1] = text end
		for _, st in ipairs({ "declined", "timeout", "arrived" }) do
			W.ride = { id = "r9" .. st, driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = st, at = r.env.GetTime(),
				paid = true } -- (3.0.0: with the fare still due the trade's own words follow in place of "You've arrived")
			W.Fire("RIDE")
		end
		return table.concat(got, "|")
	end
	local de = toasts(true)
	ok(de:find("[de] Mia can't take this ride", 1, true), "declined (" .. de .. ")")
	ok(de:find("[de] No answer from Mia", 1, true), "timeout (" .. de .. ")")
	ok(de:find("[de] You've arrived in Undercity", 1, true), "arrived (" .. de .. ")")
	local en = toasts(false)
	ok(en:find("Mia can't take this ride|No answer from Mia|You've arrived in Undercity", 1, true), "English toasts (" .. en .. ")")
	ok(not en:find("[de]", 1, true), "no German on an English client")
end)

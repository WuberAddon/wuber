-- Localisation, the pieces shared between files: the one ordinal helper (UI.Ordinal: four keys by the English rule,
-- so a language writes its own), a rider's level and ride count (W.RiderLabel), the rank titles (English ids in
-- W.RANKS, translated where drawn), Done's short flight line (UI.FlightLine's brief form, a whole key) and the line
-- tester's reason (Drive.Careful's English ids, translated where shown). A made-up German pack ("[de] ...") is added
-- to Locales/deDE.lua as the client loads it (the harness option rewrite); the English client's exact text is
-- asserted beside each. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local PACK = {
	["%dst"] = "%d.", ["%dnd"] = "%d.", ["%drd"] = "%d.", ["%dth"] = "%d.",
	["%s rider"] = "[de] %s-Fahrgast", ["%s ride"] = "[de] %s Fahrt", ["%s rides"] = "[de] %s Fahrten",
	["Cabbie"] = "[de] Droschkenfahrer", ["Has The Knowledge"] = "[de] Kennt jede Strasse",
	["Flying: %s · the summon cost the same"] = "[de] Flug: %s · gleich teuer",
	["Flying: %s · this summon saved you %s"] = "[de] Flug: %s · %s gespart",
	["Flying: %s · this summon really cost %s"] = "[de] Flug: %s · eigentlich %s",
	["seller word: %s"] = "[de] Verkaeuferwort: %s", ["advert phrase: %s"] = "[de] Werbesatz: %s",
	["word not understood: %s"] = "[de] Wort nicht verstanden: %s",
	["%s badge"] = "[de] Abzeichen %s", ["%s %s"] = "[de] %2$s %1$s",
}

local function client(w, german, class)
	local o = { spot = "Undercity", class = class or "MAGE", money = 100000, shards = 10, allowMissing = not T.HAVE_UI }
	if german then
		local lines = { "", "W.LocalePacks.deDE = function(L)" }
		for k, v in pairs(PACK) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, v) end
		lines[#lines + 1] = "end"
		local extra = table.concat(lines, "\n")
		o.locale, o.languageOn = "deDE", true
		o.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local c = w:addClient(class and (T.ANITA or "Anita Lift") or T.TESTCHAR, o)
	w:advance(15)
	eq(c.W.Locale.Code(), german and "deDE" or "enUS", "the client's language")
	return c
end

test("locale k fixer: one ordinal helper, four keys by the English rule; English unchanged", function()
	local w = T.newWorld()
	local r = client(w, false)
	local O = r.W.UI.Ordinal
	local want = { [1] = "1st", [2] = "2nd", [3] = "3rd", [4] = "4th", [11] = "11th", [12] = "12th", [13] = "13th", [20] = "20th", [21] = "21st",
		[22] = "22nd", [23] = "23rd", [101] = "101st", [111] = "111th", [0] = "0th" }
	for n, text in pairs(want) do eq(O(n), text, "English " .. n) end
	eq(O(2.9), "2nd", "a fraction is floored, as before")
	eq(O(nil), "0th", "nothing: 0th, as before")
	T.clean(w)

	w = T.newWorld()
	r = client(w, true)
	O = r.W.UI.Ordinal
	for n in pairs(want) do eq(O(n), n .. ".", "German " .. n) end
	T.clean(w)
end)

test("locale k fixer: W.RiderLabel and the level milestone are whole keys; English unchanged", function()
	local w = T.newWorld()
	local r = client(w, false)
	eq(r.W.RiderLabel(3, 31), "Gold rider · 31 rides", "level and rides")
	eq(r.W.RiderLabel(0, 1), "1 ride", "one ride")
	eq(r.W.RiderLabel(1, 0), "Bronze rider", "level only")
	eq(r.W.RiderLabel(0, nil), "", "nothing known")
	eq(r.W.MilestoneInfo("tier2").name, "Silver rider", "the level milestone's name")
	T.clean(w)

	w = T.newWorld()
	r = client(w, true)
	eq(r.W.RiderLabel(3, 31), "[de] Gold-Fahrgast · [de] 31 Fahrten", "German: level and rides")
	eq(r.W.RiderLabel(0, 1), "[de] 1 Fahrt", "German: one ride")
	eq(r.W.MilestoneInfo("tier2").name, "[de] Silver-Fahrgast", "German: the level milestone's name")
	T.clean(w)
end)

test("locale k fixer: rank titles stay English ids (W.RankOf, W.RANKS) and carry a translated label", function()
	local w = T.newWorld()
	local r = client(w, true)
	local rung, title = r.W.RankOf(10)
	eq(rung, 2) eq(title, "Cabbie", "the id stays English on a German client")
	eq(r.W.RANKS[5].title, "Has The Knowledge", "the top rung's id (compared and posted in English)")
	eq(r.W.L[title], "[de] Droschkenfahrer", "drawn through W.L")
	T.clean(w)

	w = T.newWorld()
	r = client(w, false)
	rung, title = r.W.RankOf(10)
	eq(title, "Cabbie") eq(r.W.L[title], "Cabbie", "English: the same word")
	T.clean(w)
end)

test("locale k fixer: Done's short flight line is UI.FlightLine's brief form, one key per case; English unchanged", function()
	local function lines(german)
		local w = T.newWorld()
		local r = client(w, german)
		r.W.FlightCost = function() return 2300, 1 end
		r.W.TravelSaved = function() return nil end
		local UI = r.W.UI
		local out = { UI.FlightLine("Undercity", true, 2300, nil, true), UI.FlightLine("Undercity", true, 1000, nil, true),
			UI.FlightLine("Undercity", true, 6000, nil, true), UI.FlightLine("Undercity", true, 2300), UI.FlightLine("Undercity", false, 2300, nil, true) }
		T.clean(w)
		return out
	end
	local en = lines(false)
	eq(en[1], "Flying: 23s · the summon cost the same")
	eq(en[2], "Flying: 23s · this summon saved you 13s")
	eq(en[3], "Flying: 23s · this summon really cost 37s")
	eq(en[4], "Flying here would cost 23s · the summon cost the same", "the long form is as it was")
	eq(en[5], "Flying here costs 23s · the summon costs the same", "brief is only for a ride that is done")
	-- (the old short form was the long one with its first words swapped: the same bytes)
	eq(en[1], (en[4]:gsub("^Flying here would cost ", "Flying: ")), "the same as the old swap")
	local de = lines(true)
	eq(de[1], "[de] Flug: 23s · gleich teuer")
	eq(de[2], "[de] Flug: 23s · 13s gespart")
	eq(de[3], "[de] Flug: 23s · eigentlich 37s")
end)

test("locale k fixer: the line tester shows Careful's reason in the client's language; the reason itself stays English", function()
	local LINE = "WTS summons to Orgrimmar 5g"
	local function run(german)
		local w = T.newWorld()
		local a = client(w, german, "WARLOCK")
		local DR = a.W.Drive
		a.W.Char().wizard = true
		DR.opts().autoInvite = false
		ok(DR.SetOpen(true), "open")
		w:advance(3)
		local verdict, why = DR.Careful(LINE, "public")
		local res = DR.WouldDo(LINE, "public")
		T.clean(w)
		return verdict, why, res
	end
	local verdict, why, res = run(false)
	eq(verdict, "ignore", "a seller's line is ignored")
	eq(why, "seller word: wts", "Careful's reason")
	eq(res.action, "ignore") eq(res.reason, "seller word: wts", "English: the tester shows the same bytes")
	verdict, why, res = run(true)
	eq(why, "seller word: wts", "German client: Careful's reason is still the English id")
	eq(res.reason, "[de] Verkaeuferwort: wts", "German client: the tester shows it translated")
end)

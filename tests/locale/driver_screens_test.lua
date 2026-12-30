-- The driver screens (Wuber/UI/Driver/*.lua) show their words through W.L: on a client in another language
-- each converted text is that language's. A fake German pack marks every key it is asked for ("»Open"), so a text
-- still written in English (not through W.L) shows unmarked. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, list = T.test, T.eq, T.ok, T.list

local MARK = "\194\187" -- », the fake translation's mark

-- the client's Locales/deDE.lua swapped for a pack that translates every key as its English with the mark
local FAKE_PACK = table.concat({
	"local _, W = ...",
	"W.LocalePacks = W.LocalePacks or {}",
	"W.LocalePacks.deDE = function(L)",
	"	setmetatable(L, { __index = function(_, key) return '" .. MARK .. "' .. key end })",
	-- W.LC reads a context key raw (no fall-through to the marked lookup): a word with two meanings has its own entry
	"	L['button: Open'] = '" .. MARK .. "button: Open'",
	"end",
}, "\n")

local function germanDriver(name)
	local w = T.newWorld()
	local d = w:addClient(name or "Anita", { spot = "Ratchet", class = "WARLOCK", locale = "deDE", languageOn = true, shards = 20,
		prepare = function(_, client)
			client.rewrite = function(_, file) if file:find("Locales[\\/]deDE%.lua$") then return FAKE_PACK end end
		end })
	return d, w
end

-- a visible text that reads exactly the fake translation of key
local function shows(c, key)
	local want = MARK .. key
	for _, t in ipairs(c:visibleTexts()) do
		if t == want or t:upper() == want:upper() then return true end
	end
	return false
end

local function expect(c, keys, where)
	for _, key in ipairs(keys) do
		ok(shows(c, key), where .. ": '" .. key .. "' through W.L (" .. list(c:visibleTexts()) .. ")")
	end
end

test("locale driver: the console (Build, Draw, State) shows its words in the client's language", function()
	local d, w = germanDriver()
	eq(d.W.Locale.Code(), "deDE", "the fake German client")
	T.openDrive(d)
	expect(d, { "button: Open", "Riders", "Crew" }, "console")
	T.clean(w)
end)

test("locale driver: the setup wizard and the crew screen (Wizard, Crew, Screens) show the client's language", function()
	local d, w = germanDriver()
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard")
	w:advance(1)
	expect(d, { "Your crew", "Invite friends or your own characters to your group." }, "wizard")
	d.W.Driver.ShowScreen("crew")
	w:advance(1)
	expect(d, { "Your crew" }, "crew")
	T.clean(w)
end)

test("locale driver: Messages, Earnings and Customers show the client's language", function()
	local d, w = germanDriver()
	T.openDrive(d)
	d.W.Driver.ShowScreen("messages")
	w:advance(1)
	expect(d, { "Messages", "Greeting" }, "messages")
	d.W.Driver.ShowScreen("earnings")
	w:advance(1)
	expect(d, { "Earnings", "Today" }, "earnings")
	d.W.Driver.ShowScreen("customers")
	w:advance(1)
	expect(d, { "Customers" }, "customers")
	T.clean(w)
end)

test("locale driver: the price and place sheet (Sheets) shows the client's language", function()
	local d, w = germanDriver()
	T.openDrive(d)
	d.W.Driver.ShowSheet("sheet")
	w:advance(1)
	expect(d, { "Price and place", "Save" }, "price sheet")
	T.clean(w)
end)

test("locale driver: the drive summary (Mini) reads in the client's language", function()
	local d, w = germanDriver()
	T.openDrive(d)
	eq(d.W.UI.DriveSummary(), MARK .. "Driving: closed", "a closed driver's summary")
	T.clean(w)
end)

test("locale driver: an English client still reads the driver console in English, byte for byte", function()
	local w = T.newWorld()
	local d = w:addClient("Anita", { spot = "Ratchet", class = "WARLOCK", shards = 20 })
	T.openDrive(d)
	ok(#d:findText("^Open$") > 0 or #d:findText("^OPEN$") > 0, "the Open pill (" .. list(d:visibleTexts()) .. ")")
	ok(#d:findText(MARK, nil, true) == 0, "no marked text")
	eq(d.W.UI.DriveSummary(), "Driving: closed", "the summary")
	T.clean(w)
end)

-- (C6) the Ready checklist (Drive/Ready.lua) and the console's own check (UI/Driver/Draw.lua) both offer "Set up my crew"
-- for a driver with no crew; the console adds its own line only when the label is not already there. Both read the
-- label through W.L, so on a translated client the two agree and the fix is shown once, not twice.
test("locale driver: C6 a German driver with no crew sees the Set up my crew fix once", function()
	local w = T.newWorld()
	local chars = { anita = { captain = "", wizard = false, welcomed = true, crew = {} } }
	local d = w:addClient("Anita", { spot = "Ratchet", class = "WARLOCK", locale = "deDE", languageOn = true, shards = 20,
		saved = { Wuber = { chars = chars } } })
	local label = d.W.L["Set up my crew"]
	ok(label ~= "Set up my crew", "the German client translates the fix label (" .. tostring(label) .. ")")
	T.openDrive(d)
	d.W.Char().wizard = false -- (openDrive marks the crew wizard done)
	d.W.Driver.Refresh()
	w:advance(1)
	local readyFix, seen = false, {}
	for _, item in ipairs(d.W.Drive.Readiness()) do
		local f = d.W.Driver.Fix(item.fix)
		seen[#seen + 1] = tostring(item.text) .. " / " .. tostring(f and f.label)
		if f and f.label == label then readyFix = true end
	end
	ok(readyFix, "the Ready checklist offers the fix, in German (" .. list(seen) .. "; wizard=" .. tostring(d.W.Drive.char().wizard) .. " mode=" .. tostring(d.W.Drive.Mode()) .. " key=" .. tostring(d.W.myKey) .. ")")
	local n = 0
	for _, t in ipairs(d:visibleTexts()) do
		if t == label then n = n + 1 end
	end
	eq(n, 1, "exactly one fix labelled '" .. label .. "' is shown (" .. list(d:visibleTexts()) .. ")")
	T.clean(w)
end)

-- (C3) the Advertise pill's tip while the crew is not complete (see tests/driverpause/advertise_crew_paused_test.lua
-- for the English case): the same sentence, in German
test("locale driver: C3 a German driver paused for the crew gets the Advertise tip in German", function()
	local ANA, BEA, CAL, SPOT = "Ana Smith", "Bea Jones", "Cal Brown", "Undercity"
	local TIP = "No adverts while your crew is not complete."
	local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = { [key(ANA)] = { captain = "", wizard = true, crew = crew } }
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", locale = "deDE", languageOn = true, saved = { Wuber = { chars = chars } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "the crew is complete: open")
	w:advance(1)
	T.openDrive(a)
	w:leave(CAL)
	w:advance(1.5)
	eq(DR.AutoPauseReason(), "crew", "paused: crew not complete")
	local v = a.W.Driver.ui.console
	eq(v.advert.inactive, true, "Advertise is greyed while paused for the crew")
	local tip = v.advert.wuberTip and v.advert.wuberTip.text
	if type(tip) == "function" then tip = tip(v.advert) end
	if type(tip) == "table" then tip = type(tip[1]) == "table" and tip[1][1] or tip[1] end -- (3.0.0: why it is off is the first line)
	local german = a.W.L[TIP]
	ok(german ~= TIP, "the sentence has a German translation")
	eq(tip, german, "the Advertise tip says why, in German")
	T.clean(w)
end)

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
	expect(d, { "Open", "Riders", "Crew" }, "console")
	T.clean(w)
end)

test("locale driver: the setup wizard and the crew screen (Wizard, Crew, Screens) show the client's language", function()
	local d, w = germanDriver()
	T.openDrive(d)
	d.W.Driver.ShowScreen("wizard")
	w:advance(1)
	expect(d, { "Next" }, "wizard")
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

-- Tests for Drive helpers that had no test of their own. Loaded by tests/run.lua (this folder is found by itself).

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("crew refusal buttons: returns Invite my crew and Find clickers entries", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local btns = a.W.Drive.CrewRefusalButtons()

	eq(#btns, 2, "returns two refusal buttons")

	eq(btns[1][1], a.W.L["Invite my crew"], "first button positional label matches locale")
	eq(btns[1].label, a.W.L["Invite my crew"], "first button named label matches locale")
	eq(type(btns[1][2]), "function", "first button positional callback is a function")
	eq(btns[1].run, btns[1][2], "first button run matches positional callback")

	eq(btns[2][1], a.W.L["Find clickers"], "second button positional label matches locale")
	eq(btns[2].label, a.W.L["Find clickers"], "second button named label matches locale")
	eq(type(btns[2][2]), "function", "second button positional callback is a function")
	eq(btns[2].run, btns[2][2], "second button run matches positional callback")

	T.clean(w)
end)

test("crew refusal buttons: Invite my crew action calls InviteMissingCrew", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local calls = 0
	local orig = a.W.Drive.InviteMissingCrew
	a.W.Drive.InviteMissingCrew = function()
		calls = calls + 1
	end

	local btns = a.W.Drive.CrewRefusalButtons()
	btns[1].run()
	btns[1][2]()
	a.W.Drive.InviteMissingCrew = orig

	eq(calls, 2, "both run and positional callback invoke InviteMissingCrew")
	T.clean(w)
end)

test("crew refusal buttons: Find clickers selects Clickers tab and tolerates missing UI", function()
	local w = T.newWorld()
	local a = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local origUI = a.W.UI
	local selected
	a.W.UI = {
		SelectTab = function(tab)
			selected = tab
		end,
	}

	local btns = a.W.Drive.CrewRefusalButtons()
	btns[2].run()
	eq(selected, "Clickers", "Find clickers selects the Clickers tab")

	a.W.UI = { SelectTab = nil }
	btns[2][2]()
	a.W.UI = nil
	btns[2].run()
	ok(true, "Find clickers does not error when UI or SelectTab is nil")

	a.W.UI = origUI
	T.clean(w)
end)
end

do
-- Tests for DR.OopsMigrate in Wuber/Drive/Book.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Keldorn", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = a.W.Drive
	local now = (a.env and a.env.time and a.env.time()) or os.time()
	return w, a, DR, now
end

test("OopsMigrate does nothing when oops marks are missing or empty", function()
	local w, a, DR = driver()
	local d = a.W.db.drive
	d.oops = nil
	DR.OopsMigrate()
	eq(d.book, nil, "no book created when oops is nil")

	d.oops = {}
	DR.OopsMigrate()
	eq(d.book, nil, "no book created when oops.players is nil")

	d.oops = { players = {} }
	DR.OopsMigrate()
	eq(d.book, nil, "no book created when oops.players is empty")
	T.clean(w)
end)

test("OopsMigrate moves active oops marks into book hold and oopsHold", function()
	local w, a, DR, now = driver()
	local d = a.W.db.drive
	d.oops = { players = { ["anita lift"] = now - 60 } }

	DR.OopsMigrate()

	ok(type(d.book) == "table", "book created")
	ok(type(d.book.hold["anita lift"]) == "number" and d.book.hold["anita lift"] > now, "hold expiry set in future")
	eq(d.book.oopsHold["anita lift"], true, "oopsHold flag set")
	T.clean(w)
end)

test("OopsMigrate prunes expired marks and clamps invalid or future timestamps", function()
	local w, a, DR, now = driver()
	local d = a.W.db.drive
	d.oops = {
		players = {
			["anita lift"] = 1e9,
			["testchar"] = "not-a-number",
			["bramblex"] = now + 99999,
			["keldorn"] = 500,
		},
	}

	DR.OopsMigrate()

	eq(d.oops.players["anita lift"], nil, "expired mark removed from oops.players")
	eq(d.book.hold["anita lift"], nil, "expired mark not added to hold")

	for _, key in ipairs({ "testchar", "bramblex", "keldorn" }) do
		ok(type(d.book.hold[key]) == "number" and d.book.hold[key] > now, "clamped hold set for " .. key)
		eq(d.book.oopsHold[key], true, "oopsHold set for " .. key)
	end
	T.clean(w)
end)

test("OopsMigrate preserves an existing hold entry", function()
	local w, a, DR, now = driver()
	local d = a.W.db.drive
	local existingTill = now + 123
	d.book = { v = 1, seq = 0, list = {}, seen = {}, hold = { ["anita lift"] = existingTill } }
	d.oops = { players = { ["anita lift"] = now - 60 } }

	DR.OopsMigrate()

	eq(d.book.hold["anita lift"], existingTill, "existing hold expiry preserved")
	eq(d.book.oopsHold["anita lift"], nil, "oopsHold not added over existing hold")
	T.clean(w)
end)
end

do
-- Tests for DR.DefaultAdvertLine in Wuber/Drive/Service.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeClient()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(0.1)
	return w, c
end

test("DefaultAdvertLine returns non-empty line without leading tag", function()
	local w, c = makeClient()
	local DR = c.W.Drive
	local tag = c.W.ADVERT_TAG or "[Wuber]"

	local line = DR.DefaultAdvertLine()
	ok(type(line) == "string" and line ~= "", "returns non-empty advert string")
	ok(line:sub(1, #tag) ~= tag, "strips leading advert tag")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("DefaultAdvertLine uses DestHere fallback and strips custom tag", function()
	local w, c = makeClient()
	local DR = c.W.Drive
	local seenDest, seenPrice

	DR.Dest = function() return "" end
	c.W.DestHere = function() return "Winterspring" end
	c.W.ADVERT_TAG = "[Custom]"
	c.W.AdvertText = function(dest, price)
		seenDest, seenPrice = dest, price
		return "[Custom]   Summons to " .. tostring(dest)
	end

	eq(DR.DefaultAdvertLine(), "Summons to Winterspring", "strips custom tag and whitespace")
	eq(seenDest, "Winterspring", "falls back to W.DestHere when DR.Dest is empty")
	eq(seenPrice, DR.char().price, "passes DR.char().price to W.AdvertText")

	c.W.AdvertText = function() return "Untagged advert line" end
	eq(DR.DefaultAdvertLine(), "Untagged advert line", "leaves text without tag unchanged")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("DefaultAdvertLine returns empty string on missing, erroring, or non-string AdvertText", function()
	local w, c = makeClient()
	local DR = c.W.Drive

	c.W.AdvertText = nil
	eq(DR.DefaultAdvertLine(), "", "returns empty string when W.AdvertText is nil")

	c.W.AdvertText = function() error("boom") end
	eq(DR.DefaultAdvertLine(), "", "returns empty string when W.AdvertText errors")

	c.W.AdvertText = function() return 42 end
	eq(DR.DefaultAdvertLine(), "", "returns empty string when W.AdvertText returns non-string")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
end

do
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	w:advance(1)
	a.W.Drive.SetOpt("autoTrade", false)
	a.W.Drive.SetOpen(true)
	w:advance(2)
	return w, a, a.W.Drive
end

local function queueBot(w, a, name)
	w:addBot(name, { spot = "Undercity" })
	a:chatEvent("CHAT_MSG_WHISPER", "u summoning?", name) -- (they wait for the click; "summon" alone is invited)
	w:advance(1)
	local c = a.W.Drive.customers[name:lower()]
	ok(c, name .. " is in the queue")
	return c
end

test("SettleShort: settles short-paid customer when acceptUnder is enabled", function()
	local w, a, DR = driver()
	DR.SetOpt("acceptUnder", true)
	local c = queueBot(w, a, "Anita Lift")
	c.paid = 100
	ok(DR.Rank(c.state) < DR.Rank("paid"), "starts below paid")

	DR.SettleShort()
	ok(DR.Rank(c.state) >= DR.Rank("paid"), "settled to paid or higher")
	T.clean(w)
end)

test("SettleShort: does nothing when acceptUnder is disabled", function()
	local w, a, DR = driver()
	DR.SetOpt("acceptUnder", false)
	local c = queueBot(w, a, "Anita Lift")
	c.paid = 100
	local before = c.state

	DR.SettleShort()
	eq(c.state, before, "state is unchanged when acceptUnder is false")
	T.clean(w)
end)

test("SettleShort: handles empty queue and skips zero-paid, prepaid, and paid", function()
	local w, a, DR = driver()
	DR.SetOpt("acceptUnder", true)

	DR.SettleShort()

	local unpaid = queueBot(w, a, "Anita Lift")
	unpaid.paid = 0
	local unpaidState = unpaid.state

	local prepaid = queueBot(w, a, "Testchar")
	prepaid.paid = 100
	prepaid.prepaid = true
	local prepaidState = prepaid.state

	local alreadyPaid = queueBot(w, a, "Bob Rider")
	alreadyPaid.paid = 100
	alreadyPaid.state = "paid"

	DR.SettleShort()
	eq(unpaid.state, unpaidState, "zero-paid customer is not settled")
	eq(prepaid.state, prepaidState, "prepaid customer is not settled")
	eq(alreadyPaid.state, "paid", "already-paid customer stays paid")
	T.clean(w)
end)
end

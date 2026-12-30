-- Version 3, UI.Driver.Customers: Mod.Data for every state of the Customers page, the Note sheet, the row menu's items, a
-- queue row's marks and lines and the crew card's switch. The window is never built here. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAN, EVE, CAL = "Dan Rider", "Eve Night", "Cal Brown"
local PRIVATE = "Saved on this account for your Warlocks. Never sent to other players."

local function has(text, part, what) ok(type(text) == "string" and text:find(part, 1, true), (what or part) .. ": " .. tostring(text)) end

-- a driver in Undercity, Drive never opened; o.queue = the riders in the queue
local function driver(o)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.customers = {}
	for _, c in ipairs(o and o.queue or {}) do DR.customers[c.key] = c end
	return w, a, W, DR, W.Mod("UI.Driver.Customers")
end

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0, order = 1 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

local function ride(a, DR, name, ago, copper, place)
	local l = DR.Log()
	l.rides[#l.rides + 1] = table.concat({ a.env.time() - ago, copper or 5000, name, place or "Orgrimmar", "t", 5000 }, ",")
end

-- a value as text, tables by sorted key (functions by their being there)
local function dump(v, seen)
	if type(v) == "function" then return "function" end
	if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
	seen = seen or {}
	if seen[v] then return "again" end
	seen[v] = true
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k], seen) end
	seen[v] = nil
	return "{" .. table.concat(out, ",") .. "}"
end

local function chipIds(it)
	local out = {}
	for _, c in ipairs(it.chips) do out[#out + 1] = c.id end
	return table.concat(out, " ")
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

test("v3 customers data: nobody yet, and a search without a hit", function()
	local w, _, _, _, Mod = driver()
	local d = Mod.Data()
	eq(d.title, "Customers")
	eq(d.count, nil, "no count over an empty list")
	eq(#d.rows, 0)
	eq(d.empty, "Nobody yet. Riders who pay you show here, the latest first, with your notes and gifts.")
	eq(d.search.hint, "Search by name") eq(d.search.tip, "Type part of a name.") eq(d.search.text, "")
	eq(d.more, nil) eq(d.side, nil)
	d = Mod.Data({ view = "customers", query = "x" }, d)
	eq(d.empty, "Nobody by that name.")
	eq(d.search.text, "x")
	T.clean(w)
end)

test("v3 customers data: rows, the latest ride first, with rides, place, note, marks and Blocked", function()
	local w, a, W, DR, Mod = driver()
	ride(a, DR, DAN, 90000, 6000)
	ride(a, DR, DAN, 600, 5000)
	ride(a, DR, EVE, 7200, 5000, "Undercity")
	DR.SetNote(DAN, "Tips well, always Orgrimmar. Asked about the raid on Thursday night and the one after it")
	DR.SetGifted(DAN)
	DR.SetNote(CAL, "new")
	DR.Blacklist(EVE, "didn't pay")
	local d = Mod.Data({ view = "customers" })
	eq(d.count, "3 customers")
	eq(d.empty, nil)
	local dan, eve, cal = d.rows[1], d.rows[2], d.rows[3]
	eq(dan.name, DAN) eq(eve.name, EVE) eq(cal.name, CAL)
	eq(dan.id, "dan rider")
	eq(dan.rides, "2 rides") eq(eve.rides, "1 ride") eq(cal.rides, nil, "no rides: nothing on the right")
	has(dan.sub, "last ") has(dan.sub, " · Orgrimmar")
	has(dan.note, "\"Tips well") -- (a line of its own under the ride: 3.0.0 screens)
	has(dan.note, "and the one after it\"", "the whole note, never cut")
	eq(eve.note, nil, "no note, no line")
	eq(cal.sub, "no rides yet")
	eq(chipIds(dan), "note gift") eq(chipIds(eve), "blocked") eq(chipIds(cal), "note")
	eq(eve.chips[1].text, "Blocked") eq(eve.chips[1].tone, "bad")
	eq(dan.act, "openNote", "narrow: the Note sheet") eq(dan.picked, false)
	-- the tooltip, asked under the mouse
	local tip = dan.tip()
	has(tip, "2 rides with you") has(tip, "Note: Tips well") has(tip, "Gifted on ")
	has(tip, "Click: their note.")
	has(eve.tip(), "Blocked: didn't pay")
	eq(eve.tip():find("Note:", 1, true), nil, "no note, no line")
	T.clean(w)
end)

test("v3 customers data: the mail line and the reason for no Get Wuber stand on the row and in its tooltip", function()
	local w, a, W, DR, Mod = driver({ queue = { rider(DAN, { source = "wuber", wuberRide = "abcdef" }) } })
	ride(a, DR, DAN, 600)
	DR.MailNote = function() return "Mail seen: 5g from Dan, 21 Nov." end
	local row = Mod.Data().rows[1]
	has(row.sub, " · Mail seen: 5g from Dan, 21 Nov.")
	has(row.tip(), "Already uses Wuber.")
	T.clean(w)
end)

test("v3 customers data: search", function()
	local w, a, W, DR, Mod = driver()
	ride(a, DR, DAN, 600)
	ride(a, DR, EVE, 900)
	local d = Mod.Data({ view = "customers", query = "da" })
	eq(#d.rows, 1) eq(d.rows[1].name, DAN) eq(d.count, "1 customer")
	T.clean(w)
end)

test("v3 customers data: 100 rows at most, then how many more", function()
	local w, a, W, DR, Mod = driver()
	for i = 1, 103 do ride(a, DR, "Rider " .. string.char(65 + i % 26, 97 + math.floor(i / 26)), i * 60) end
	local d = Mod.Data()
	eq(#d.rows, 100)
	eq(d.more, "3 more: search by name")
	eq(d.count, "103 customers")
	T.clean(w)
end)

test("v3 customers data: wide - the pick beside the list, the first by default, kept while it is on the list", function()
	local w, a, W, DR, Mod = driver()
	local d = Mod.Data({ view = "customers", wide = true })
	eq(d.side.none, "A customer's note, rides and last gift show here.")
	eq(d.side.save, nil)
	ride(a, DR, DAN, 600)
	ride(a, DR, EVE, 900)
	d = Mod.Data({ view = "customers", wide = true }, d)
	eq(d.side.none, nil) eq(d.side.name, DAN) eq(d.rows[1].picked, true) eq(d.rows[2].picked, false)
	eq(d.rows[1].act, "pick") has(d.rows[1].tip(), "Click: their note on the right.")
	d = Mod.Data({ view = "customers", wide = true, picked = EVE }, d)
	eq(d.side.name, EVE) eq(d.rows[2].picked, true) eq(d.rows[1].picked, false)
	d = Mod.Data({ view = "customers", wide = true, picked = EVE, query = "dan" }, d)
	eq(d.side.name, DAN, "Eve is not on the list: the first")
	d = Mod.Data({ view = "customers", wide = false, picked = EVE }, d)
	eq(d.side, nil) eq(d.rows[2].picked, false)
	T.clean(w)
end)

test("v3 customers data: a row's table stays with its customer when the order changes", function()
	local w, a, W, DR, Mod = driver()
	ride(a, DR, DAN, 600)
	ride(a, DR, EVE, 900)
	local d = Mod.Data()
	local dan, eve = d.rows[1], d.rows[2]
	local tip = dan.tip
	ride(a, DR, EVE, 60)
	d = Mod.Data(nil, d)
	ok(d.rows[1] == eve and d.rows[2] == dan, "by id, not by position")
	eq(eve.name, EVE) eq(dan.name, DAN) ok(dan.tip == tip, "the same tooltip function")
	d = Mod.Data({ view = "customers", query = "dan" }, d)
	eq(#d.rows, 1) ok(d.rows[1] == dan)
	T.clean(w)
end)

test("v3 customers data: names are masked while Streaming is on; the click keeps the real one", function()
	local w, a, W, DR, Mod = driver()
	ride(a, DR, DAN, 600)
	W.db.streamHide = true
	local d = Mod.Data({ view = "customers", wide = true })
	eq(d.rows[1].title:find("Dan", 1, true), nil, d.rows[1].title)
	eq(d.side.title:find("Dan", 1, true), nil, d.side.title)
	eq(d.rows[1].name, DAN) eq(d.side.save.arg.name, DAN)
	T.clean(w)
end)

---------------------------------------------------------------------------
-- One record: the Note sheet and the wide pane
---------------------------------------------------------------------------

test("v3 customers data: the Note sheet of a rider without rides", function()
	local w, _, _, _, Mod = driver()
	local d = Mod.Data({ view = "note", name = DAN })
	eq(d.title, DAN) eq(d.sub, "Your note") eq(d.facts, "No rides with you yet")
	eq(d.box.text, "") eq(d.box.hint, "Anything you want to remember (200 letters)") eq(d.box.maxBytes, 200)
	eq(d.privacy, "Only you and your own windows see notes. Never the rider.")
	eq(d.save.label, "Save") eq(d.save.act, "save") eq(d.save.arg.name, DAN) eq(d.save.arg.view, "note") eq(d.save.arg.remove, nil)
	has(d.save.tip, "click Save twice")
	eq(d.gift, nil, "no ride to give away")
	eq(d.serve, nil, "owes nothing")
	eq(d.blocked, nil) eq(d.block.label, "Block") eq(d.block.act, "block")
	has(d.block.tip, "Undo it in Blocked.")
	eq(d.invite, nil, "the pill is the wide pane's") eq(d.app, nil)
	eq(d.over, false)
	T.clean(w)
end)

test("v3 customers data: facts - tip, no tip, and the total", function()
	local w, a, W, DR, Mod = driver()
	ride(a, DR, DAN, 90000, 6000)
	ride(a, DR, DAN, 600, 5000)
	ride(a, DR, EVE, 600, 6000)
	local dan = Mod.Data({ view = "note", name = DAN }).facts
	has(dan, "2 rides with you · last ") has(dan, "Orgrimmar · no tip · ") has(dan, " tipped in all")
	local eve = Mod.Data({ view = "note", name = EVE }).facts
	has(eve, "(20%)") eq(eve:find("in all", 1, true), nil, "the only ride is not told twice")
	T.clean(w)
end)

test("v3 customers data: the note box - the kept note, the typing, a newer note from my other window", function()
	local w, _, W, DR, Mod = driver()
	DR.SetNote(DAN, "old words")
	local m = { view = "note", name = DAN }
	eq(Mod.Data(m).box.text, "old words")
	m.textFor, m.text, m.was = "dan rider", "my typing", "old words"
	eq(Mod.Data(m).box.text, "my typing")
	local rec = DR.BookEntry(DAN)
	rec.note, rec.noteAt = "newer words", rec.noteAt + 5
	eq(Mod.Data(m).box.text, "my typing", "typing is never lost to a sync")
	m.text = m.was
	eq(Mod.Data(m).box.text, "newer words", "not edited: the newer note")
	m.text, m.textFor = "my typing", "eve night"
	eq(Mod.Data(m).box.text, "newer words", "another rider's typing is not theirs")
	T.clean(w)
end)

test("v3 customers data: Save says Remove note? only over an emptied box, and Saved", function()
	local w, _, W, DR, Mod = driver()
	DR.SetNote(DAN, "regular")
	local m = { view = "note", name = DAN, askFor = "dan rider", textFor = "dan rider", text = "", was = "regular" }
	local d = Mod.Data(m)
	eq(d.save.label, "Remove note?") eq(d.saveAsks, true) eq(d.save.arg.remove, true)
	m.text = "words again"
	d = Mod.Data(m, d)
	eq(d.save.label, "Save", "the next click saves words") eq(d.saveAsks, false) eq(d.save.arg.remove, nil)
	m.askFor, m.savedFor = nil, "dan rider"
	d = Mod.Data(m, d)
	eq(d.save.label, "Saved") eq(d.saveDone, true)
	m.savedFor, m.over = "eve night", true
	d = Mod.Data(m, d)
	eq(d.save.label, "Save", "saved for someone else") eq(d.over, true)
	T.clean(w)
end)

test("v3 customers data: Gift ride is there for a ride that can be given away, state by state, and the last gift is among the facts", function()
	local dan = rider(DAN, { state = "joined" })
	local w, _, W, DR, Mod = driver({ queue = { dan } })
	eq(Mod.Data({ view = "note", name = DAN }).gift.act, "giftRide")
	eq(Mod.Data({ view = "note", name = EVE }).gift, nil, "no ride")
	for _, state in ipairs({ "lead", "invited", "joined", "arrived", "paid", "done" }) do
		local cal = rider(CAL, { state = state })
		DR.customers["cal brown"] = cal
		local gift = Mod.Data({ view = "note", name = CAL }).gift
		eq(gift ~= nil, DR.CanGift(cal), state)
		eq(gift ~= nil, state == "invited" or state == "joined" or state == "arrived", state)
		if gift then has(gift.tip, "no fare, no reminder, nobody is blocked.") end
	end
	eq(Mod.Data({ view = "note", name = EVE }).facts:find("Gifted", 1, true), nil)
	DR.SetGifted(EVE)
	local d = Mod.Data({ view = "note", name = EVE })
	eq(d.gift, nil, "a date in the book is no button") has(d.facts, "Gifted ")
	DR.db.blocklist["dan rider"] = "blocked by hand"
	d = Mod.Data({ view = "note", name = DAN })
	eq(DR.CanGift(dan), true, "control: his ride could be given away")
	eq(d.gift, nil, "blocked: Unblock stands alone") eq(d.block.act, "unblock")
	T.clean(w)
end)

test("v3 customers data: Don't serve again only for a rider who left owing or is held, and only in Advanced", function()
	local w, a, W, DR, Mod = driver()
	DR.MailOwes({ name = DAN, key = "dan rider" }, 50000)
	local d = Mod.Data({ view = "note", name = DAN })
	has(d.serve.label, "Don't serve again until ") eq(d.serve.tipTitle, "Don't serve again")
	has(d.serve.tip, "For 30 days") eq(d.serve.arg.on, true) eq(d.serveHeld, false)
	DR.SetServeHold(EVE, true)
	d = Mod.Data({ view = "note", name = EVE }, d)
	eq(d.serveHeld, true) eq(d.serve.arg.on, false) eq(d.serve.arg.name, EVE) has(d.serve.tip, "Click to take it off.")
	W.Advanced = function() return false end
	eq(Mod.Data({ view = "note", name = DAN }, d).serve, nil, "Simple: none")
	T.clean(w)
end)

test("v3 customers data: Blocked with its reason, no reason, and never my crew", function()
	local w, _, W, DR, Mod = driver()
	DR.Blacklist(DAN, "didn't pay")
	local d = Mod.Data({ view = "note", name = DAN })
	eq(d.blocked, "Blocked") eq(d.blockedTip, "Blocked: didn't pay")
	eq(d.block.label, "Unblock") eq(d.block.act, "unblock") has(d.block.tip, "Your crew is told too.")
	DR.db.blocklist["eve night"] = "" -- an entry of an old version
	d = Mod.Data({ view = "note", name = EVE }, d)
	eq(d.blockedTip, "Blocked: no reason given")
	eq(DR.db.blocklist["eve night"], "", "reading it does not rewrite it")
	DR.IsCrewKey = function(k) return k == "cal brown" end
	eq(Mod.Data({ view = "note", name = CAL }, d).block, nil)
	T.clean(w)
end)

test("v3 customers data: Get Wuber on the record, state by state", function()
	local dan = rider(DAN)
	local w, a, W, DR, Mod = driver({ queue = { dan } })
	ride(a, DR, DAN, 600)
	ride(a, DR, EVE, 900)
	local page = { view = "customers", wide = true, picked = DAN }
	local sheet = { view = "note", name = DAN }
	local s = Mod.Data(page).side
	eq(s.invite.label, "Invite to Wuber") eq(s.invite.arg.queued, false) eq(s.app, nil) eq(s.inviteWhy, nil)
	has(s.invite.tip, "At most once a day per rider.")
	dan.getapp = true
	s = Mod.Data(page).side
	eq(s.invite.label, "Next click sends") eq(s.inviteQueued, true) eq(s.invite.arg.queued, true) has(s.invite.tip, "Click again to cancel.")
	eq(Mod.Data(sheet).sub, "Your note · \"Get Wuber\" queued")
	dan.getapp = nil
	local real = DR.GetAppState
	for _, c in ipairs({
		{ "app", "Already uses Wuber", "Invite to Wuber: this rider already has Wuber." },
		{ "crew", "Already uses Wuber", "Invite to Wuber: this rider is one of your crew." },
		{ "sent", "Sent \"Get Wuber\" today", "Invite to Wuber: already sent today." },
		{ "off", "\"Get Wuber\" is off", "Invite to Wuber: your whisper text is empty." },
		{ "raid", nil, "Invite to Wuber: not in raid mode." },
	}) do
		DR.GetAppState = function(_, peek) eq(peek, true, "read only") return c[1] end
		s = Mod.Data(page).side
		eq(s.invite, nil, c[1]) eq(s.app, c[2], c[1]) eq(s.inviteWhy, c[3], c[1])
		eq(Mod.Data(sheet).sub, c[2] and "Your note · " .. c[2] or "Your note", c[1])
	end
	DR.GetAppState = function() return "off" end
	DR.ChatMode = function() return "off" end
	eq(Mod.Data(page).side.inviteWhy, "Invite to Wuber: whispers to customers are off.")
	DR.GetAppState = real
	page.picked = EVE
	s = Mod.Data(page).side
	eq(s.invite, nil) eq(s.inviteWhy, "Invite to Wuber: only for a rider in your queue now.")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The row menu, the queue row and the crew card
---------------------------------------------------------------------------

test("v3 customers data: the row menu's items in every state", function()
	local dan = rider(DAN)
	local w, _, W, DR, Mod = driver({ queue = { dan } })
	local arg = { view = "menu", key = "dan rider" }
	local d = Mod.Data(arg)
	eq(d.getapp.label, "Send \"Get Wuber\"") eq(d.getapp.foot, "Your next big-button click whispers how to get Wuber")
	eq(d.getapp.tipTitle, "Get Wuber") eq(d.whynot, nil)
	eq(d.note.label, "Note...") eq(d.note.act, "openNote") eq(d.note.arg, DAN)
	eq(d.gift, nil, "a lead is no ride yet")
	-- a ride to be paid, a note, Get Wuber waiting
	dan.state, dan.getapp = "joined", true
	DR.SetNote(DAN, "regular")
	d = Mod.Data(arg, d)
	eq(d.getapp.label, "Cancel \"Get Wuber\"") eq(d.getapp.arg.queued, true)
	eq(d.note.label, "Edit note") has(d.note.tip, "\"regular\"\n\n")
	eq(d.gift.label, "Gift ride") eq(d.gift.act, "giftRide") has(d.gift.tip, "no fare, no reminder, nobody is blocked.")
	-- paid and stamped, and Wuber knows them
	dan.state, dan.source = "paid", "wuber"
	DR.SetGifted(DAN)
	d = Mod.Data(arg, d)
	eq(d.getapp, nil) eq(d.whynot.label, "Already uses Wuber") eq(d.whynot.foot, "No need to tell them about it")
	eq(d.gift, nil, "nothing left to give away")
	-- where there are none
	for what, a2 in pairs({ raid = { view = "menu", key = "dan rider", raid = true } }) do
		d = Mod.Data(a2, d)
		ok(not (d.getapp or d.whynot or d.note or d.gift), what)
	end
	dan.helperOf = EVE
	eq(Mod.Data(arg).note, nil, "came with someone")
	dan.helperOf = nil
	W.Advanced = function() return false end
	eq(Mod.Data(arg).note, nil, "Simple")
	T.clean(w)
end)

test("v3 customers data: a queue row's marks and tooltip lines", function()
	local dan = rider(DAN)
	local w, _, W, DR, Mod = driver({ queue = { dan } })
	local arg = { view = "row", key = "dan rider" }
	local d = Mod.Data(arg)
	eq(d.note, false) eq(d.gift, false) eq(#d.lines, 0)
	DR.SetNote(DAN, "regular")
	DR.SetGifted(DAN)
	dan.getapp = true
	DR.MailNote = function() return "Mail seen: 5g from Dan, 21 Nov." end
	d = Mod.Data(arg, d)
	eq(d.note, true) eq(d.gift, true)
	local lines = {}
	W.Driver.CustomerTip(dan, lines)
	eq(table.concat(d.lines, "\n"), table.concat(lines, "\n"), "the same lines as today")
	eq(#d.lines, 4)
	dan.helperOf = EVE
	d = Mod.Data(arg, d)
	eq(#d.lines, 3, "note, stamp and mail; no Get Wuber")
	T.clean(w)
end)

test("v3 customers data: my window on a crew card", function()
	local w, _, W, DR, Mod = driver()
	local arg = { view = "own", key = "bea jones", name = "Bea Jones" }
	local d = Mod.Data(arg)
	eq(d.shown, true) eq(d.on, false) eq(d.label, "This is my own character") eq(d.tipTitle, "My own window")
	has(d.tip, "Only mark your own characters.")
	DR.SetBookOwn("bea jones", true)
	eq(Mod.Data(arg, d).on, true)
	eq(Mod.Data({ view = "own", key = "bea jones", me = true }).shown, false)
	eq(Mod.Data({ view = "own", key = "bea jones", app = false }).shown, false)
	DR.BookShareOn = function() return false end
	eq(Mod.Data(arg, d).shown, true, "notes are not shared: still there, it also says whose settings count here (2.9.6)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The promises
---------------------------------------------------------------------------

test("v3 customers data: no view writes anything, the same state gives the same answer, and no window is needed", function()
	local dan = rider(DAN, { state = "joined", source = "wuber", wuberRide = "abcdef" })
	local eve = rider(EVE)
	local w, a, W, DR, Mod = driver({ queue = { dan, eve } })
	ride(a, DR, DAN, 600)
	DR.SetNote(DAN, "regular")
	DR.SetGifted(DAN)
	DR.MailOwes({ name = EVE, key = "eve night" }, 5000)
	DR.SetServeHold(EVE, true)
	DR.db.blocklist["eve night"] = "asked too often"
	DR.CharOnce(function() end)
	w:advance(1)
	local args = {
		{ view = "customers" }, { view = "customers", wide = true, picked = EVE, query = "e" },
		{ view = "note", name = DAN, askFor = "dan rider", textFor = "dan rider", text = "", was = "regular" }, { view = "note", name = EVE },
		{ view = "menu", key = "dan rider" }, { view = "menu", key = "eve night" },
		{ view = "row", key = "dan rider" }, { view = "row", key = "eve night" }, { view = "own", key = "bea jones" },
	}
	local before = dump({ W.db, DR.customers, args })
	for i, arg in ipairs(args) do
		local first = Mod.Data(arg)
		local text = dump(first)
		eq(dump(Mod.Data(arg)), text, "a new table, view " .. i)
		eq(dump(Mod.Data(arg, first)), text, "last time's table, view " .. i)
		for _, row in ipairs(first.rows or {}) do row.tip() end
	end
	eq(dump({ W.db, DR.customers, args }), before, "nothing was written")
	eq(W.Driver.ui, nil, "the Drive page was never built")
	ok(not pcall(Mod.Data, { view = "nowhere" }), "an unknown view is an error")
	T.clean(w)
end)

-- The engine reads that tidy up or start an empty list by themselves; whoever marks what [data] may call needs these names.
test("v3 customers data: all that a read may leave behind is an empty log, an empty templates list, and holds and mail records that ran out are gone", function()
	local dan = rider(DAN)
	local w, a, W, DR, Mod = driver({ queue = { dan } })
	DR.SetNote(DAN, "regular")
	DR.MailOwes({ name = DAN, key = "dan rider" }, 5000)
	DR.OopsHold(DAN)
	local d = W.db.drive
	d.oops = d.oops or {}
	d.oops.players = { ["dan rider"] = a.env.time() }
	d.book.hold["dan rider"] = a.env.time() - 1
	d.log, d.templates = nil, nil
	d.mailOwed["cal brown"] = { name = CAL, due = 5000, at = a.env.time() - 60 * 86400 }
	local function rest()
		local log, templates, book, oops = d.log, d.templates, d.book, d.oops
		local hold, mark, old = book.hold, book.oopsHold, d.mailOwed["cal brown"]
		d.log, d.templates, d.oops, book.hold, book.oopsHold, d.mailOwed["cal brown"] = nil, nil, nil, nil, nil, nil
		local text = dump({ W.db, DR.customers })
		d.log, d.templates, d.oops, book.hold, book.oopsHold, d.mailOwed["cal brown"] = log, templates, oops, hold, mark, old
		return text
	end
	local before = rest()
	for _, arg in ipairs({ { view = "customers", wide = true }, { view = "note", name = DAN }, { view = "menu", key = "dan rider" },
		{ view = "row", key = "dan rider" }, { view = "own", key = "bea jones" } }) do
		for _, row in ipairs(Mod.Data(arg).rows or {}) do row.tip() end
	end
	eq(rest(), before, "nothing else is touched")
	eq(#d.log.rides, 0, "DR.Log: made, empty") eq(next(d.templates or {}), nil, "DR.Template: made, empty")
	eq(d.book.hold["dan rider"], nil, "DR.ServeHold drops a hold that ran out") eq(d.oops.players["dan rider"], nil, "and its Oops mark")
	eq(d.mailOwed["cal brown"], nil, "a mail record that ran out")
	T.clean(w)
end)

test("v3 customers data: a sheet for nobody known says Save, not Saved", function()
	local w, _, _, _, Mod = driver()
	Mod.Acts.enter({ view = "note" })
	eq(Mod.Data(Mod.Kept.note).save.label, "Save")
	T.clean(w)
end)

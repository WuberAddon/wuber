-- Tests of UI.Driver.Customers (round 9: FIXROUND-2.3.0 items 1 and 3; owner D). Loaded by tests/run.lua
-- with its helper table T. The row menu's Get Wuber / Note... / Gift ride, the row marks and tooltip lines,
-- the Note sheet and the Customers screen (the footer link). The engine's queue is stubbed.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Fit = dofile(T.dir .. "/lib/fit.lua")

local DAN, EVE = "Dan Rider", "Eve Night"

local function key(n) return n:lower() end

-- a driver with the console open; o.queue = the customers (stubbed DR.Sorted)
local function console(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = o.queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	DR.IsOpen = function() return true end
	if o.wide then
		a.wide = true
		W.db.coach = true
		W.UI.WindowWide(true)
	elseif W.UI and W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("console") end
	w:advance(2)
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR
end

-- (3.0.0: the tick is the shared button's sign before its words)
local function tick(b) return b.signIs == "check" and b.sign ~= nil and H.visible(b.sign) end

local function texts(c) return table.concat(c:visibleTexts(), " | ") end

local function tipOf(c, f)
	local S = H.state
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	local fn = S[f].scripts and S[f].scripts.OnEnter
	ok(fn, "the control has a tooltip")
	fn(f)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

local function rider(name, o)
	local c = { name = name, key = key(name), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

test("ui.driver.customers: contract (registered, deps, header, public names); idle rows make no marks", function()
	local W, w, r, Mod = T.contract("UI.Driver.Customers", "tests/ui/driver/customers_test.lua", {
		["D.CustomerTip"] = "function",
		["D.PaintMarks"] = "function", ["D.CustomerFacts"] = "function", ["D.screens.note"] = "function",
		["D.screens.customers"] = "function", ["Mod.dayText"] = "function", ["Mod.factsText"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Driver.Customers\")")
	T.clean(w)
	local w2, a, W2 = console({ queue = { rider(DAN) } })
	local row = W2.Driver.ui.console.rows[1]
	ok(row and row.c, "a row")
	eq(row.noteMark, nil, "no note mark made") eq(row.giftMark, nil, "no gift mark made")
	ok(not tipOf(a, row):find("Note:", 1, true), "no note line")
	T.clean(w2)
end)

test("ui.driver.customers: row menu - Get Wuber (chat rider only), Note..., Gift ride; the last gift marks the row", function()
	local dan, eve = rider(DAN), rider(EVE, { source = "wuber", wuberRide = "abcdef", state = "joined" })
	local w, a, W, DR = console({ queue = { dan, eve } })
	DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop them)
	DR.customers[dan.key], DR.customers[eve.key] = dan, eve
	local D = W.Driver
	ok(D.OpenMenu(dan), "menu")
	w:advance(1)
	local t = texts(a)
	ok(t:find("Send \"Get Wuber\"", 1, true), "Get Wuber for a chat rider: " .. t)
	ok(t:find("Note...", 1, true), "Note...")
	local menu = D.ui.sheets.menu
	ok(not H.visible(menu.items.custnote.gift), "nothing to give away yet: he only asked")
	ok(menu.items.getapp and H.visible(menu.items.getapp), "the item shows")
	ok(tipOf(a, menu.items.getapp):find("once a day", 1, true), "its tooltip")
	a:click(menu.items.getapp)
	w:advance(1)
	ok(dan.getapp, "asked: owed on the next click")
	eq(DR.GetAppState(dan), "queued")
	ok(D.RowTip(dan):find("Get Wuber", 1, true), "the row tip says it waits for the click")
	-- an app rider: no Get Wuber
	D.OpenMenu(eve)
	w:advance(1)
	ok(not H.visible(menu.items.getapp), "no Get Wuber for an app rider")
	ok(H.visible(menu.items.custnote), "Note for everyone")
	ok(H.visible(menu.items.custnote.gift), "Eve's ride can be given away")
	-- the gift
	dan.state = "joined"
	D.OpenMenu(dan)
	w:advance(1)
	a:click(menu.items.custnote.gift)
	w:advance(7)
	ok(DR.BookEntry(DAN) and DR.BookEntry(DAN).gift, "in the book")
	dan.gifted = nil -- (their next ride)
	D.RefreshNow()
	w:advance(1)
	local row
	for _, r in ipairs(D.ui.console.rows) do if r.c == dan then row = r end end
	ok(row and row.giftMark and H.visible(row.giftMark), "the gift mark on Dan's row")
	ok(not (row.noteMark and H.visible(row.noteMark)), "no note mark yet")
	ok(D.RowTip(dan):find("Gifted on ", 1, true), "the tooltip says when")
	T.clean(w)
end)

test("ui.driver.customers: the Note sheet saves one note; the row shows the mark and the tooltip the text", function()
	local dan = rider(DAN)
	local w, a, W, DR = console({ queue = { dan } })
	local D = W.Driver
	D.OpenMenu(dan)
	w:advance(1)
	local menu = D.ui.sheets.menu
	a:click(menu.items.custnote.note)
	w:advance(1)
	local sh = D.ui.sheets.note
	ok(sh and sh.frame.open, "the Note sheet")
	ok(texts(a):find("No rides with you yet", 1, true), "the facts line")
	sh.field:SetText("Pays in silver, likes Org")
	a:click(sh.save)
	w:advance(1)
	eq(DR.BookEntry(DAN).note, "Pays in silver, likes Org", "saved")
	D.RefreshNow()
	w:advance(1)
	local row = D.ui.console.rows[1]
	ok(row.noteMark and H.visible(row.noteMark), "the note mark")
	ok(D.RowTip(dan):find("Note: Pays in silver, likes Org", 1, true), "the tooltip shows the note")
	T.clean(w)
end)

test("ui.driver.customers: the Customers screen - from the footer, newest ride first, search, a click opens the note", function()
	local w, a, W, DR = console({})
	local D = W.Driver
	local t0 = a.env.time()
	local l = DR.Log()
	l.rides[#l.rides + 1] = table.concat({ t0 - 90000, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	l.rides[#l.rides + 1] = table.concat({ t0 - 600, 5000, EVE, "Undercity", "t", 5000 }, ",")
	DR.SetNote(DAN, "regular")
	local link = D.ui.console.links.customers
	ok(link and H.visible(link), "the footer's Customers link")
	ok(tipOf(a, link):find("notes", 1, true), "its tooltip")
	-- the player scrolls the console down to the footer link first
	ok(a:scrollIntoView(link), "the Customers link scrolls into view")
	a:click(link)
	w:advance(1)
	eq(D.CurrentScreen(), "customers", "the screen")
	local s = D.ui.subs.customers
	local r1, r2 = s.pool.list[1], s.pool.list[2]
	ok(r1 and r1.e and r1.e.name == EVE, "Eve rode last: first")
	ok(r2 and r2.e and r2.e.name == DAN, "then Dan")
	ok(H.visible(r2.note), "Dan's note mark")
	ok(texts(a):find("2 customers", 1, true), "the count")
	s.search:SetText("da")
	s.update()
	ok(s.pool.list[1].e.name == DAN and not (s.pool.list[2] and H.visible(s.pool.list[2])), "search")
	ok(a:scrollIntoView(s.pool.list[1]), "the row scrolls into view")
	w:advance(0.6) -- (3.0.0: a list that has just changed under the mouse is read first)
	a:click(s.pool.list[1])
	w:advance(1)
	ok(D.ui.sheets.note and D.ui.sheets.note.frame.open, "a click opens the note")
	eq(D.ui.sheets.note.field:Text(), "regular")
	T.clean(w)
end)

test("ui.driver.customers: a long Customers list keeps the soft edge fade (S6), at the top and scrolled", function()
	local check = dofile(T.dir .. "/lib/listfade.lua")(H)
	local w, a, W, DR = console({})
	local D = W.Driver
	local t0 = a.env.time()
	local l = DR.Log()
	for i = 1, 30 do
		l.rides[#l.rides + 1] = table.concat({ t0 - i * 600, 5000, "Rider " .. string.char(64 + i % 26 + 1) .. i, "Orgrimmar", "t", 5000 }, ",")
	end
	D.ShowScreen("customers")
	w:advance(1)
	local bad = {}
	local function look(name)
		for _, b in ipairs(check(a, name)) do bad[#bad + 1] = b end
	end
	look("customers")
	local S = H.state
	for _, f in ipairs(a.frames) do
		local s = S[f]
		if s and s.clips and H.visible(f) and s.scripts.OnMouseWheel then
			for _ = 1, 4 do pcall(s.scripts.OnMouseWheel, f, -1) end
		end
	end
	w:advance(1.5)
	look("customers scrolled")
	ok(#D.ui.subs.customers.pool.list >= 30, "30 rows")
	eq(#bad, 0, "rows cut by a hard edge:\n  " .. table.concat(bad, "\n  "))
	T.clean(w)
end)

test("ui.driver.customers: (review) the note box takes 200 bytes; an empty Get Wuber template is not offered", function()
	local dan = rider(DAN)
	local w, a, W, DR = console({ queue = { dan } })
	local D = W.Driver
	D.ShowSheet("note", dan)
	w:advance(1)
	eq(H.state[D.ui.sheets.note.field.edit].maxBytes, DR.BOOK.NOTE_MAX + 1, "SetMaxBytes: the book's limit (plus the end byte)")
	D.ui.sheets.note.frame:Close(true)
	W.db.drive.templates.getapp = "||"
	D.OpenMenu(dan)
	w:advance(1)
	local menu = D.ui.sheets.menu
	ok(not (menu.items.getapp and H.visible(menu.items.getapp)), "no Get Wuber with nothing to send")
	T.clean(w)
end)

test("ui.driver.customers: (review) the Crew card's 'My own account' switch marks who gets the notes", function()
	local w, a, W, DR = console({})
	local D = W.Driver
	local BEA = "Bea Jones"
	DR.Crew = function()
		return { { name = a.player.name, key = W.myKey, role = "lock", app = true, me = true, here = true },
			{ name = BEA, key = "bea jones", role = "lock", app = true, here = true },
			{ name = "Cal Brown", key = "cal brown", role = "helper", app = false, here = true } }
	end
	D.ShowScreen("crew")
	w:advance(1)
	local rows = D.ui.subs.crew.members.list
	local bea, cal = rows[1], rows[2]
	ok(bea.own and H.visible(bea.own), "a switch on Bea's card")
	ok(tipOf(a, bea.own):find("Only mark your own characters", 1, true), "its tooltip")
	ok(not (cal.own and H.visible(cal.own)), "none for a helper without Wuber")
	-- the label clears the card's bottom edge: the card is taller than switch + label + gap
	ok(bea:GetHeight() >= 60, "member card height " .. tostring(bea:GetHeight()))
	Fit.expect(T, a, bea, { kinds = { "inside", "truncated" } })
	eq(DR.BookOwn("bea jones"), false, "not marked yet")
	a:click(bea.own)
	w:advance(1)
	eq(DR.BookOwn("bea jones"), true, "marked")
	eq(W.Char().bookOwn["bea jones"], true, "kept on this character")
	a:click(bea.own)
	w:advance(1)
	eq(DR.BookOwn("bea jones"), false, "unmarked")
	-- (review 6) the toast says the other window has to mark this one too; a refused change snaps back
	a:click(bea.own)
	w:advance(1)
	ok(texts(a):find("once it marks this window too", 1, true), "the toast: " .. texts(a))
	local real = DR.SetBookOwn
	DR.SetBookOwn = function() return false end
	a:click(bea.own)
	w:advance(1)
	DR.SetBookOwn = real
	eq(bea.own.on, true, "not changed: the switch shows what is saved")
	eq(bea.own.pos, 1, "its knob too")
	T.clean(w)
end)

test("ui.driver.customers: (review) unfolded, Customers is two panes: the list left, the picked customer's note right", function()
	local w, a, W, DR = console({ wide = true })
	local D, UI = W.Driver, W.UI
	local t0 = a.env.time()
	local l = DR.Log()
	l.rides[#l.rides + 1] = table.concat({ t0 - 90000, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	l.rides[#l.rides + 1] = table.concat({ t0 - 600, 5000, EVE, "Undercity", "t", 5000 }, ",")
	DR.SetNote(DAN, "regular")
	D.ShowScreen("customers")
	w:advance(2)
	eq(UI.Fold.Page(), "customers", "a page of its own")
	ok(UI.Fold.IsUnfolded(), "unfolded")
	eq(a.env.WuberFrame:GetWidth(), 720, "720 wide")
	local s = D.ui.subs.customers
	ok(texts(a):find("1 ride with you", 1, true), "the right pane shows the first (Eve): " .. texts(a))
	a:click(s.pool.list[2])
	w:advance(1)
	ok(not (D.ui.sheets.note and D.ui.sheets.note.frame.open), "no sheet: the right pane instead")
	ok(texts(a):find("regular", 1, true), "Dan's note on the right")
	-- the Save there keeps an edit
	local side
	for _, f in ipairs(a.frames) do
		local st = H.state[f]
		if st and st.otype == "EditBox" and H.visible(f) and f:GetText() == "regular" then side = f end
	end
	ok(side, "the note box on the right")
	side:SetText("regular, tips well")
	local save
	for _, f in ipairs(a.frames) do
		if f.label and H.visible(f) and f.label.GetText and f.label:GetText() == "Save" then save = f end
	end
	ok(save, "a Save button")
	a:click(save)
	w:advance(1)
	eq(DR.BookEntry(DAN).note, "regular, tips well", "saved from the right pane")
	-- folded, a click opens the Note sheet again
	UI.Fold.Toggle()
	w:advance(2)
	ok(not UI.Fold.IsUnfolded(), "folded by the button")
	a:click(s.pool.list[1])
	w:advance(1)
	ok(D.ui.sheets.note and D.ui.sheets.note.frame.open, "folded: the Note sheet")
	T.clean(w)
end)

test("ui.driver.customers: (review, 2.4 fix round 3) a long note on the Customers list wraps whole, the row grows", function()
	local w, a, W, DR = console({})
	local D, T2 = W.Driver, W.Theme
	local t0 = a.env.time()
	DR.Log().rides[1] = table.concat({ t0 - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR.SetNote(DAN, "Tips well, always Orgrimmar. Asked about Pioneers and the raid on Thursday night")
	D.ShowScreen("customers")
	w:advance(1)
	local r = D.ui.subs.customers.pool.list[1]
	local text = r.sub:GetText()
	ok(text:find("last ", 1, true) and text:find("Orgrimmar", 1, true), "the facts stay: " .. text)
	-- (3.0.0: the note stands on lines of its own under them)
	text = r.words:GetText()
	ok(H.visible(r.words) and text:find("Thursday night\"", 1, true) and not text:find("...", 1, true), "the whole note, never cut with ...: " .. text)
	ok(r:GetHeight() > 48, "the row grew for the second line: " .. r:GetHeight())
	T.clean(w)
end)

-- (Design 2) Save is the sheet's one main button (full width at the bottom); Gifted sits above it, to the right
test("ui.driver.customers: (round 9 previews) the Note sheet's Save and Gifted sit apart, inside the card", function()
	local dan = rider(DAN)
	local w, a, W = console({ queue = { dan } })
	local D = W.Driver
	D.ShowSheet("note", dan)
	w:advance(1)
	local sh = D.ui.sheets.note
	ok(sh and sh.frame.open, "the Note sheet")
	local sv, gf, fl, card = H.rect(sh.save), H.rect(sh.gift), H.rect(sh.field), H.rect(sh.frame.card)
	ok(gf.b >= sv.b + sv.h, "Gifted sits above Save, not over it")
	local e = sv.h / 46 -- the window's scale: 46 high on any screen
	ok(math.abs(sv.l - (card.l + 16 * e)) < 0.5, "Save is 16 from the card's left")
	ok(math.abs((card.l + card.w) - (sv.l + sv.w) - 16 * e) < 0.5, "Save is 16 from the card's right")
	ok(math.abs((card.l + card.w) - (gf.l + gf.w) - 16 * e) < 0.5, "Gifted lines up with Save's right")
	ok(gf.l + gf.w <= card.l + card.w, "inside the card")
	T.clean(w)
end)

test("ui.driver.customers: (review 5) the right pane takes a crew window's newer note while its box is unedited", function()
	local w, a, W, DR = console({ wide = true })
	local D = W.Driver
	local t0 = a.env.time()
	DR.Log().rides[1] = table.concat({ t0 - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR.SetNote(DAN, "old words")
	D.ShowScreen("customers")
	w:advance(2)
	local function box()
		for _, f in ipairs(a.frames) do
			local st = H.state[f]
			if st and st.otype == "EditBox" and H.visible(f) and f ~= D.ui.subs.customers.search.edit then return f end
		end
	end
	eq(box():GetText(), "old words", "the note on the right")
	-- a crew window's newer edit arrives (the merge a sync does)
	local rec = DR.BookEntry(DAN)
	rec.note, rec.noteAt = "newer words", rec.noteAt + 5
	W.Fire("DRIVE")
	D.RefreshNow()
	w:advance(1)
	eq(box():GetText(), "newer words", "the box shows the newer note")
	-- edited here: a later sync does not wipe what is being typed
	box():SetText("my typing")
	rec.note, rec.noteAt = "newest", rec.noteAt + 5
	W.Fire("DRIVE")
	D.RefreshNow()
	w:advance(1)
	eq(box():GetText(), "my typing", "an edit in progress stays")
	T.clean(w)
end)

test("ui.driver.customers: (round 12) no Get Wuber in the row menu for a rider Wuber knows runs Wuber", function()
	-- the 19 Nov screenshot: a Wuber user listed by whisper; Wuber heard his addon messages
	local rocks = rider("Wuber Rocks")
	local line = rider(EVE, { msg = "WTB summon to Orgrimmar for 50s" })
	local dan = rider(DAN)
	local w, a, W, DR = console({ queue = { rocks, line, dan } })
	local D = W.Driver
	a:fire("CHAT_MSG_ADDON", "WUBER", "Q~1", "CHANNEL", "Wuber Rocks", "", 0, 5, "WuberNet", 0)
	local menu
	for _, c in ipairs({ rocks, line }) do
		ok(D.OpenMenu(c), "menu")
		w:advance(1)
		menu = D.ui.sheets.menu
		ok(not (menu.items.getapp and H.visible(menu.items.getapp)), "no Get Wuber for " .. c.name .. ": " .. texts(a))
		ok(H.visible(menu.items.custnote), "Note and Gifted still there")
		ok(not D.RowTip(c):find("Get Wuber", 1, true), "no Get Wuber line in the tooltip")
		menu.frame:Close()
		w:advance(1)
	end
	D.OpenMenu(dan)
	w:advance(1)
	ok(menu.items.getapp and H.visible(menu.items.getapp), "a chat rider without the app still gets the offer")
	T.clean(w)
end)

test("ui.driver.customers: (round 12) Save says Saved with a tick, the note survives closing and reopening (sheet and right pane)", function()
	local dan = rider(DAN)
	local w, a, W, DR = console({ queue = { dan } })
	local D = W.Driver
	D.OpenMenu(dan)
	w:advance(1)
	a:click(D.ui.sheets.menu.items.custnote.note)
	w:advance(1)
	local sh = D.ui.sheets.note
	ok(sh and sh.frame.open, "the Note sheet")
	eq(sh.save.label:GetText(), "Save")
	sh.field:SetText("Tips well, always Org")
	a:click(sh.save)
	w:advance(0.3)
	eq(DR.BookEntry(DAN).note, "Tips well, always Org", "saved")
	eq(sh.save.label:GetText(), "Saved", "the button says so")
	ok(tick(sh.save), "with a tick")
	ok(sh.frame.open, "the sheet stays a moment so it can be seen")
	w:advance(3)
	ok(not sh.frame.open, "then it closes by itself")
	-- the whole window closed and opened again: the sheet shows the note, the button says Save
	a.env.WuberFrame:Hide()
	w:advance(1)
	T.openDrive(a)
	w:advance(1)
	D.ShowSheet("note", dan)
	w:advance(1)
	ok(sh.frame.open, "the sheet again")
	eq(sh.field:Text(), "Tips well, always Org", "the note is still there")
	eq(sh.save.label:GetText(), "Save", "Save again")
	ok(not (tick(sh.save)), "no tick")
	-- and after a reload
	w:reload(a)
	w:advance(5)
	eq(a.W.Drive.BookEntry(DAN) and a.W.Drive.BookEntry(DAN).note, "Tips well, always Org", "kept over a reload")
	T.clean(w)
	-- unfolded: the right pane's Save says Saved too, then Save again
	local w2, a2, W2, DR2 = console({ wide = true })
	local D2 = W2.Driver
	DR2.Log().rides[1] = table.concat({ a2.env.time() - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	D2.ShowScreen("customers")
	w2:advance(2)
	local side, save
	for _, f in ipairs(a2.frames) do
		local st = H.state[f]
		if st and st.otype == "EditBox" and H.visible(f) and f ~= D2.ui.subs.customers.search.edit then side = f end
		if f.label and H.visible(f) and f.label.GetText and f.label:GetText() == "Save" then save = f end
	end
	ok(side and save, "the right pane's box and Save")
	side:SetText("Likes  the zeppelin")
	a2:click(save)
	w2:advance(0.3)
	eq(DR2.BookEntry(DAN).note, "Likes the zeppelin", "saved")
	eq(save.label:GetText(), "Saved", "the button says so")
	ok(tick(save), "with a tick")
	eq(side:GetText(), "Likes the zeppelin", "the box shows what was kept")
	w2:advance(3)
	eq(save.label:GetText(), "Save", "Save again after a moment")
	ok(not tick(save), "the tick goes")
	-- away and back: still there
	D2.ShowScreen("console")
	w2:advance(1)
	D2.ShowScreen("customers")
	w2:advance(1)
	eq(side:GetText(), "Likes the zeppelin", "the note is still there")
	T.clean(w2)
end)

test("ui.driver.customers: (round 12) pointing at a queue row shows 'Note: ...' and 'Gifted on' in the game tooltip (lab f9_marks)", function()
	local dan, eve = rider(DAN, { state = "joined" }), rider(EVE)
	local w, a, W, DR = console({ queue = { dan, eve } })
	local D = W.Driver
	local function rowOf(c)
		for _, r in ipairs(D.ui.console.rows) do if r.c == c and H.visible(r) then return r end end
	end
	ok(not tipOf(a, rowOf(dan)):find("Note:", 1, true), "no note yet: no line")
	DR.SetNote(DAN, "Tips well, always Orgrimmar")
	DR.SetGifted(DAN)
	D.RefreshNow()
	w:advance(1)
	local r = rowOf(dan)
	ok(r, "Dan's row")
	local tip = tipOf(a, r)
	ok(tip:find("Note: Tips well, always Orgrimmar", 1, true), "the note in the tooltip: " .. tip)
	ok(tip:find("Gifted on ", 1, true), "and the stamp")
	ok(r.noteMark and H.visible(r.noteMark) and r.giftMark and H.visible(r.giftMark), "both marks on the row")
	ok(not tipOf(a, rowOf(eve)):find("Note:", 1, true), "Eve has no note line")
	-- a note that came from my own crew window (the sync's merge) shows the same way
	local rec = DR.BookEntry(DAN)
	rec.note, rec.noteAt, rec.noteBy = "From Farra: pays in gold", rec.noteAt + 5, "farra way"
	W.Fire("DRIVE")
	D.RefreshNow()
	w:advance(1)
	ok(tipOf(a, rowOf(dan)):find("Note: From Farra: pays in gold", 1, true), "the synced note in the tooltip")
	-- a rider listed under a realm-qualified name finds the same record
	local dan2 = rider(DAN .. "-Realm", { key = key(DAN) })
	ok(D.RowTip(dan2):find("Note: From Farra", 1, true), "realm suffix: the same note")
	T.clean(w)
end)

test("ui.driver.customers: (round 12) a row's tooltip that is showing takes a note saved or synced under it", function()
	local dan = rider(DAN, { state = "joined" })
	local w, a, W, DR = console({ queue = { dan } })
	local D = W.Driver
	local r = D.ui.console.rows[1]
	ok(r and r.c == dan, "Dan's row")
	local gt = a.env.GameTooltip
	ok(not tipOf(a, r):find("Note:", 1, true), "pointing at it: no note yet")
	H.state[gt].tipLines = {}
	DR.SetNote(DAN, "Pays in gold")
	D.RefreshNow()
	w:advance(1)
	local out = {}
	for _, l in ipairs(H.state[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	ok(table.concat(out, "\n"):find("Note: Pays in gold", 1, true), "the open tooltip shows the new note: " .. table.concat(out, " / "))
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Round 13 (agent B), I27: a stamped Gifted pill shows a tick and says what it means; the Note
-- sheet and the unfolded Customers pane put the note, the privacy line and Save | Gifted in one order
---------------------------------------------------------------------------

local function giftTip(a, pill)
	return tipOf(a, pill)
end

test("ui.driver.customers: I27 Gift ride - there while they have a ride to give away, a tooltip that says what it does, and the day afterwards", function()
	local dan = rider(DAN, { state = "joined" })
	local w, a, W, DR = console({ queue = { dan } })
	DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop them)
	DR.customers[dan.key] = dan
	local D = W.Driver
	D.ShowSheet("note", dan)
	w:advance(1)
	local sh = D.ui.sheets.note
	eq(sh.gift.label.wuberText, "Gift ride")
	ok(giftTip(a, sh.gift):find("no fare, no reminder, nobody is blocked", 1, true), "the tooltip says what it does: " .. giftTip(a, sh.gift))
	a:click(sh.gift)
	w:advance(1)
	ok(dan.gifted, "given")
	ok(not H.visible(sh.gift), "nothing left to click")
	w:advance(6)
	ok(DR.BookEntry(DAN) and DR.BookEntry(DAN).gift, "the date, when Undo is over")
	D.RefreshNow()
	w:advance(1)
	ok(texts(a):find("Gifted %d"), "and the day is among the facts")
	ok(D.RowTip(dan):find("ride as a gift", 1, true), "the queue row's tooltip says it too")
	T.clean(w)
end)

test("ui.driver.customers: I27 the Note sheet and the unfolded Customers pane: note, privacy line, then Save | Gift ride", function()
	local dan = rider(DAN, { state = "joined" })
	local function kept(DR) -- (nobody is in this group: the queue would drop them)
		DR.SyncRoster = function() end
		DR.customers[dan.key] = dan
	end
	-- the Note sheet (folded)
	local w, a, W, DR = console({ queue = { dan } })
	kept(DR)
	local D = W.Driver
	D.ShowSheet("note", dan)
	w:advance(1)
	local sh = D.ui.sheets.note
	local fl, pv, sv, gf = H.rect(sh.field), H.rect(sh.privacy), H.rect(sh.save), H.rect(sh.gift)
	-- (H.rect: l, b, w, h with y up; "under" = its top at or below the other's bottom)
	ok(pv.b + pv.h <= fl.b + 0.5, "sheet: the privacy line under the note box")
	ok(sv.b + sv.h <= pv.b + 0.5 and gf.b + gf.h <= pv.b + 0.5, "sheet: Save and Gifted under the privacy line")
	T.clean(w)
	-- the Customers screen unfolded: the right pane
	local w2, a2, W2, DR2 = console({ wide = true })
	local t0 = a2.env.time()
	DR2.Log().rides[1] = table.concat({ t0 - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR2.SetNote(DAN, "words")
	kept(DR2)
	W2.Driver.ShowScreen("customers")
	w2:advance(2)
	local function visibleOne(text)
		for _, fs in ipairs(a2:findText(text, true, true)) do if H.visible(fs) and fs:GetParent() then return fs end end
	end
	local privacy = W2.Mod("UI.Driver.Customers").side.privacy
	eq((privacy:GetText():gsub("\n", " ")), "Only you and your own windows see notes. Never the rider.") -- (it may break between the sentences)
	privacy = H.visible(privacy) and privacy
	local save = visibleOne("Save")
	local gift = visibleOne("Gift ride")
	local box
	for _, f in ipairs(a2.frames) do
		local st = H.state[f]
		if st and st.otype == "EditBox" and H.visible(f) and f ~= W2.Driver.ui.subs.customers.search.edit then box = f end
	end
	ok(privacy and save and gift and box, "the pane's parts")
	local fl2, pv2, sv2, gf2 = H.rect(box), H.rect(privacy), H.rect(save:GetParent()), H.rect(W2.Mod("UI.Driver.Customers").side.gift)
	ok(pv2.b + pv2.h <= fl2.b + 0.5, "pane: the privacy line under the note box")
	ok(sv2.b + sv2.h <= pv2.b + 0.5 and gf2.b + gf2.h <= pv2.b + 0.5, "pane: Save and Gifted under the privacy line (as the sheet)")
	T.clean(w2)
end)


---------------------------------------------------------------------------
-- BRIEF17 (2.3.2 fix round 3, group b): B2 "Invite to Wuber" on the queue row, B3 why it isn't
-- offered, S6 the Customers list says it scrolls, B1 the note Save tells the truth
---------------------------------------------------------------------------

local function catchToasts(c)
	local seen = {}
	local orig = c.W.UI.Toast
	c.W.UI.Toast = function(text, kind, onClick)
		seen[#seen + 1] = tostring(text)
		return orig(text, kind, onClick)
	end
	return seen
end

local function said(l, text)
	for _, t in ipairs(l) do if t:find(text, 1, true) then return true end end
	return false
end

local function rowOf(D, c)
	for _, r in ipairs(D.ui.console.rows) do if r.c == c and r:IsShown() then return r end end
end

test("ui.driver.customers: (BRIEF17 B2) (3.0.0) a chat rider's row has no Invite to Wuber (Options has it); once asked for, the row says so and a click cancels", function()
	local dan, eve = rider(DAN), rider(EVE, { source = "wuber", wuberRide = "abcdef", state = "joined" })
	local w, a, W, DR = console({ queue = { dan, eve } })
	local D = W.Driver
	local seen = catchToasts(a)
	local r = rowOf(D, dan)
	ok(r, "Dan's row")
	ok(not (r.getapp and H.visible(r.getapp)), "no pill on a chat rider's row")
	local er = rowOf(D, eve)
	ok(er and not (er.getapp and H.visible(er.getapp)), "none on an app rider's row")
	W.UI.Act(W.Mod("UI.Driver.Rows"), "invite", dan.key) -- (what Options does)
	w:advance(1)
	ok(dan.getapp, "asked for: queued")
	eq(DR.GetAppState(dan), "queued")
	ok(said(seen, "Your next big-button click tells Dan"), "the toast: " .. table.concat(seen, " / "))
	eq(dan.state, "lead", "the tap did nothing else (no invite)")
	local owed = DR.GetAppOwed({})
	eq(#owed, 1, "owed to the big button's next click (the only way it is sent)")
	D.RefreshNow()
	w:advance(1)
	r = rowOf(D, dan)
	eq(r.getapp.label:GetText(), "Next click sends", "queued shows on the row")
	ok(tipOf(a, r.getapp):find("cancel", 1, true), "the tooltip says a tap cancels")
	a:scrollIntoView(r.getapp)
	a:click(r.getapp)
	w:advance(1)
	ok(not dan.getapp, "tapped again: cancelled")
	eq(DR.GetAppState(dan), "ok")
	ok(said(seen, "won't be sent"), "the toast says so")
	D.RefreshNow()
	w:advance(1)
	ok(not H.visible(rowOf(D, dan).getapp), "and the row is as before")
	-- sent today: no pill
	DR.GetAppSent(dan)
	D.RefreshNow()
	w:advance(1)
	r = rowOf(D, dan)
	ok(not H.visible(r.getapp), "no pill once sent today")
	T.clean(w)
end)

test("ui.driver.customers: (BRIEF17 B2) rows without a pill make none (idle rows keep their widgets)", function()
	local eve = rider(EVE, { source = "wuber", wuberRide = "abcdef", state = "joined" })
	local w, a, W = console({ queue = { eve } })
	local r = rowOf(W.Driver, eve)
	ok(r, "Eve's row")
	eq(r.getapp, nil, "no pill made for an app rider")
	T.clean(w)
end)

test("ui.driver.customers: (BRIEF17 B3) the row menu and Customers say why Get Wuber isn't offered", function()
	local dan, eve = rider(DAN), rider(EVE, { source = "wuber", wuberRide = "abcdef", state = "joined" })
	local w, a, W, DR = console({ queue = { dan, eve } })
	DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop them)
	DR.customers[dan.key], DR.customers[eve.key] = dan, eve
	local D = W.Driver
	D.OpenMenu(eve)
	w:advance(1)
	local menu = D.ui.sheets.menu
	ok(not (menu.items.getapp and H.visible(menu.items.getapp)), "no offer for an app rider")
	ok(menu.items.getappwhy and H.visible(menu.items.getappwhy), "a line says why")
	eq(menu.items.getappwhy.label:GetText(), "Already uses Wuber")
	ok(tipOf(a, menu.items.getappwhy) ~= "", "its tooltip")
	a:click(menu.items.getappwhy)
	w:advance(1)
	ok(menu.frame.open, "a click on the reason does nothing (the menu stays)")
	menu.frame:Close(true)
	w:advance(1)
	DR.GetAppSent(dan)
	D.OpenMenu(dan)
	w:advance(1)
	ok(not (menu.items.getapp and H.visible(menu.items.getapp)), "no offer once sent today")
	eq(menu.items.getappwhy.label:GetText(), "Sent \"Get Wuber\" today")
	menu.frame:Close(true)
	w:advance(1)
	-- a chat rider still offered: no reason line
	local gus = rider("Gus Hill")
	DR.customers[gus.key] = gus
	D.OpenMenu(gus)
	w:advance(1)
	ok(menu.items.getapp and H.visible(menu.items.getapp), "the offer for a new chat rider")
	ok(not H.visible(menu.items.getappwhy), "and no reason line")
	menu.frame:Close(true)
	w:advance(1)
	-- the Note sheet (folded Customers) says it too
	D.ShowSheet("note", eve)
	w:advance(1)
	ok(texts(a):find("Already uses Wuber", 1, true), "the Note sheet: " .. texts(a))
	D.ui.sheets.note.frame:Close(true)
	D.ShowSheet("note", dan)
	w:advance(1)
	ok(texts(a):find("Sent \"Get Wuber\" today", 1, true), "the Note sheet for Dan")
	T.clean(w)
	-- unfolded: the right pane says it
	local dan2 = rider(DAN)
	local w2, a2, W2, DR2 = console({ wide = true, queue = { dan2 } })
	local D2 = W2.Driver
	DR2.Log().rides[1] = table.concat({ a2.env.time() - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR2.GetAppSent(dan2)
	D2.ShowScreen("customers")
	w2:advance(2)
	ok(texts(a2):find("Sent \"Get Wuber\" today", 1, true), "the right pane: " .. texts(a2))
	local row = D2.ui.subs.customers.pool.list[1]
	ok(tipOf(a2, row):find("Sent \"Get Wuber\" today", 1, true), "the list row's tooltip")
	T.clean(w2)
end)

local function cueShown(s) return H.visible(s.cue) and (s.cue:GetText() or "") ~= "" end
-- how many rows of the list are out of its view and take no click, and how many are whole in it; one cut by an edge fails
local function hiddenRows(a, s)
	local v, hidden, drawn = H.rect(s.pool.list[1]:GetParent():GetParent()), 0, 0 -- (the list's window on its rows)
	for i, row in ipairs(s.pool.list) do
		local r = H.rect(row)
		if r.b >= v.b - 0.5 and r.b + r.h <= v.b + v.h + 0.5 then
			drawn = drawn + 1
			ok(row:IsMouseEnabled() and a:topAt(row) == row, "a drawn row takes the mouse (row " .. i .. ")")
		else
			hidden = hidden + 1
			ok(r.b + r.h <= v.b + 1 or r.b >= v.b + v.h - 1, "no row is sliced (row " .. i .. ")")
			ok(not a:onScreen(row), "a hidden row takes no click (row " .. i .. ")")
		end
	end
	return hidden, drawn
end

test("ui.driver.customers: (BRIEF17 S6) a long Customers list says it scrolls, and how many more", function()
	local w, a, W, DR = console({})
	local D = W.Driver
	local t0 = a.env.time()
	local l = DR.Log()
	for i = 1, 22 do
		l.rides[#l.rides + 1] = table.concat({ t0 - i * 600, 5000, "Rider " .. string.char(64 + i % 26 + 1) .. i, "Orgrimmar", "t", 5000 }, ",")
	end
	D.ShowScreen("customers")
	w:advance(1)
	local s = D.ui.subs.customers
	ok(s.cue and cueShown(s), "a scroll cue under the list")
	local text = s.cue:GetText() or ""
	ok(text:find("^Scroll for %d+ more$"), "it says how many more: " .. text)
	local n = tonumber(text:match("(%d+)"))
	ok(n and n >= 1 and n < 22, "a count of the rows below: " .. tostring(n))
	eq(s.cue:GetObjectType(), "FontString", "it never takes the mouse (the wheel and clicks reach the list)")
	-- (3.0.0: the list rests on whole rows, and its words stand on a line of their own under it)
	local cutN, drawnN = hiddenRows(a, s)
	ok(cutN > 0 and drawnN > 0, "both kinds seen")
	local view = s.list.scroll
	view:ScrollTo(view.max, true)
	w:advance(1)
	ok(not cueShown(s), "gone at the bottom")
	view:ScrollTo(0, true)
	w:advance(1)
	ok(cueShown(s), "back at the top")
	T.clean(w)
	-- a short list: no cue
	local w2, a2, W2, DR2 = console({})
	DR2.Log().rides[1] = table.concat({ a2.env.time() - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	W2.Driver.ShowScreen("customers")
	w2:advance(1)
	local s2 = W2.Driver.ui.subs.customers
	ok(not (s2.cue and H.visible(s2.cue)), "no cue when everything shows")
	T.clean(w2)
end)

test("ui.driver.customers: (BRIEF17 B1) Save tells the truth: nothing to save, no change, and an empty Save asks before it removes", function()
	local dan = rider(DAN)
	local w, a, W, DR = console({ queue = { dan } })
	local D = W.Driver
	local seen = catchToasts(a)
	D.ShowSheet("note", dan)
	w:advance(1)
	local sh = D.ui.sheets.note
	-- an empty box and no note: nothing is saved, and nothing says it was
	sh.field:SetText("")
	a:click(sh.save)
	w:advance(0.3)
	ok(not said(seen, "Note saved"), "no 'saved' toast for nothing: " .. table.concat(seen, " / "))
	ok(said(seen, "Nothing to save"), "it says why")
	eq(sh.save.label:GetText(), "Save", "no Saved on the button")
	ok(sh.frame.open, "the sheet stays to be typed in")
	-- a real note saves
	sh.field:SetText("Tips well")
	a:click(sh.save)
	w:advance(0.3)
	eq(DR.BookEntry(DAN).note, "Tips well")
	ok(said(seen, "Note saved for Dan"), "saved")
	w:advance(3)
	-- the same words again: no change
	D.ShowSheet("note", dan)
	w:advance(1)
	for i = #seen, 1, -1 do seen[i] = nil end
	a:clickOn(sh.save)
	w:advance(0.3)
	ok(said(seen, "No changes to save"), "unchanged: " .. table.concat(seen, " / "))
	ok(not said(seen, "Note saved"), "not 'saved'")
	w:advance(3)
	-- an empty Save over a note (the box emptied by mistake): it asks first
	D.ShowSheet("note", dan)
	w:advance(1)
	sh.field:SetText("")
	a:click(sh.save)
	w:advance(0.3)
	eq(DR.BookEntry(DAN).note, "Tips well", "not removed on the first click")
	eq(sh.save.label:GetText(), "Remove note?", "the button asks")
	ok(said(seen, "click again"), "the toast says how: " .. table.concat(seen, " / "))
	-- left alone, it stops asking; the next empty Save asks again
	w:advance(6)
	eq(sh.save.label:GetText(), "Save", "back to Save after a moment")
	a:click(sh.save)
	w:advance(0.3)
	eq(DR.BookEntry(DAN).note, "Tips well", "still kept")
	eq(sh.save.label:GetText(), "Remove note?")
	-- typed again while it asks: a normal save
	w:advance(0.4) -- (3.0.0: a click counts once the changed words have stood there for half a second)
	sh.field:SetText("Pays in gold")
	a:click(sh.save)
	w:advance(0.3)
	eq(DR.BookEntry(DAN).note, "Pays in gold", "a real edit saves")
	w:advance(3)
	-- the second click removes it
	D.ShowSheet("note", dan)
	w:advance(1)
	sh.field:SetText("")
	a:click(sh.save)
	w:advance(0.7)
	a:click(sh.save)
	w:advance(0.3)
	local rec = DR.BookEntry(DAN)
	ok(not (rec and rec.note), "removed on the second click")
	ok(said(seen, "Note removed for Dan"), "the toast says removed")
	T.clean(w)
	-- the unfolded right pane: the same rules
	local w2, a2, W2, DR2 = console({ wide = true })
	local D2 = W2.Driver
	local seen2 = catchToasts(a2)
	DR2.Log().rides[1] = table.concat({ a2.env.time() - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR2.SetNote(DAN, "old words")
	D2.ShowScreen("customers")
	w2:advance(2)
	local side, save
	for _, f in ipairs(a2.frames) do
		local st = H.state[f]
		if st and st.otype == "EditBox" and H.visible(f) and f ~= D2.ui.subs.customers.search.edit then side = f end
		if f.label and H.visible(f) and f.label.GetText and f.label:GetText() == "Save" then save = f end
	end
	ok(side and save, "the right pane's box and Save")
	side:SetText("")
	a2:click(save)
	w2:advance(0.3)
	eq(DR2.BookEntry(DAN).note, "old words", "the pane asks before removing too")
	eq(save.label:GetText(), "Remove note?")
	w2:advance(0.4)
	a2:click(save)
	w2:advance(0.3)
	ok(not DR2.BookEntry(DAN).note, "then removes")
	ok(said(seen2, "Note removed for Dan"), "and says so")
	T.clean(w2)
end)

test("ui.driver.customers: (BRIEF17 review) painting rows and the Customers pane writes nothing to the book (GetAppState peek)", function()
	local eve = rider(EVE, { source = "wuber", wuberRide = "abcdef", state = "joined" })
	local w, a, W, DR = console({ wide = true, queue = { eve } })
	local D = W.Driver
	DR.Log().rides[1] = table.concat({ a.env.time() - 600, 5000, EVE, "Orgrimmar", "t", 5000 }, ",")
	DR.SetNote(EVE, "regular")
	eq(DR.BookEntry(EVE).wuber, nil, "no mark yet")
	D.RefreshNow()
	w:advance(1)
	D.ShowScreen("customers")
	w:advance(2)
	DR.customers[eve.key] = eve -- the live queue (the stub engine's tick may have pruned it)
	D.ui.subs.customers.update()
	ok(texts(a):find("Already uses Wuber", 1, true), "the pane still says why: " .. texts(a))
	tipOf(a, D.ui.subs.customers.pool.list[1])
	eq(DR.BookEntry(EVE).wuber, nil, "painting stamped nothing")
	eq(DR.GetAppState(eve, true), "app", "peek: the same answer")
	eq(DR.BookEntry(EVE).wuber, nil, "and no write")
	eq(DR.GetAppState(eve), "app")
	ok(DR.BookEntry(EVE).wuber, "without peek: stamped, as before")
	T.clean(w)
end)


test("ui.driver.customers: (BRIEF19 F4) a past customer (not in the queue) gets no invite and no extra line", function()
	local w, a, W, DR = console({ wide = true })
	DR.Log().rides[1] = table.concat({ a.env.time() - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	W.Driver.ShowScreen("customers")
	w:advance(2)
	ok(texts(a):find("Only you and your own windows", 1, true), "the privacy line stays")
	ok(not texts(a):find("Not in your queue", 1, true), "no queue line")
	T.clean(w)
end)

test("ui.driver.customers: (BRIEF19 F4) the unfolded pane offers Invite to Wuber, queued like the row's pill", function()
	local dan = rider(DAN)
	local w, a, W, DR = console({ wide = true, queue = { dan } })
	local D = W.Driver
	DR.Log().rides[1] = table.concat({ a.env.time() - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	D.ShowScreen("customers")
	w:advance(2)
	local p = D.ui.subs.customers
	local inv
	for _, f in ipairs(a.frames) do
		if f.SetLabel and f.label and H.visible(f) and f.label:GetText() == "Invite to Wuber" then inv = f end
	end
	ok(inv, "the Invite to Wuber pill is in the right pane: " .. texts(a))
	a:click(inv)
	w:advance(1)
	eq(DR.GetAppState(dan), "queued", "queued for the next big-button click, not whispered")
	ok(texts(a):find("Next click sends", 1, true), "the pane says it waits: " .. texts(a))
	a:click(inv)
	w:advance(1)
	eq(DR.GetAppState(dan), "ok", "a second click cancels")
	T.clean(w)
end)

test("ui.driver.customers: (BRIEF19 F4) a row that would peek under the Scroll pill is hidden whole", function()
	local w, a, W, DR = console({})
	local D = W.Driver
	local t0 = a.env.time()
	local l = DR.Log()
	for i = 1, 22 do
		l.rides[#l.rides + 1] = table.concat({ t0 - i * 600, 5000, "Rider " .. string.char(64 + i % 26 + 1) .. i, "Orgrimmar", "t", 5000 }, ",")
	end
	D.ShowScreen("customers")
	w:advance(1)
	local s = D.ui.subs.customers
	ok(H.visible(s.cue), "the cue shows")
	local hidden = hiddenRows(a, s)
	eq(hidden, tonumber(s.cue:GetText():match("(%d+)")) , "the cue counts exactly the hidden rows")
	ok(hidden > 0, "some rows are hidden")
	s.list.scroll:ScrollTo(s.list.scroll.max, true)
	w:advance(1)
	ok(a:onScreen(s.pool.list[22]), "the last row is there at the bottom")
	hiddenRows(a, s)
	T.clean(w)
end)

-- (BRIEF20 B1, the same cause as the top nav) the note's Save asks "Remove note?" in a pink look and
-- goes back to Save. In the game a fill kept its alpha when it changed while not drawn (the sheet shut
-- before the ask ran out, or another customer's note opened): Save would come back pale (alpha 0.16).
-- Here an alpha change on a texture that isn't drawn is not drawn, as in the game, and any alpha change
-- on a drawn texture is noted: the ask is its own pill, shown or hidden.
local function asGameBtn(btn, changed)
	for _, r in ipairs({ btn:GetRegions() }) do
		if r:GetObjectType() == "Texture" then
			local orig = r.SetVertexColor
			r.SetVertexColor = function(self, cr, cg, cb, ca)
				local _, _, _, a0 = self:GetVertexColor()
				if math.abs((ca or 1) - (a0 or 1)) > 0.01 then
					if self:IsVisible() then changed[#changed + 1] = ("%.2f -> %.2f"):format(a0 or 1, ca or 1) end
					if not self:IsVisible() then return orig(self, cr, cg, cb, a0) end
				end
				return orig(self, cr, cg, cb, ca)
			end
		end
	end
end

-- the look of a pill as the game draws it: "solid" (a drawn texture at alpha over 0.9, not pink),
-- "pink" (a drawn pinkish texture), or "pale"
local function drawn(btn)
	local look = "pale"
	for _, r in ipairs({ btn:GetRegions() }) do
		if r:GetObjectType() == "Texture" and r:IsVisible() then
			local cr, cg, cb, al = r:GetVertexColor()
			-- (3.0.0: a shape with a gradient has its strength in there; the plain colour under it stays white at 1)
			local g = T.H.state[r].gradient
			if g then al = (al or 1) * math.max(g[2].a or 1, g[3].a or 1) end
			if cr > 0.9 and cg < 0.5 and cb < 0.6 and (al or 1) > 0.05 then return "pink" end
			if (al or 1) > 0.9 then look = "solid" end
		end
	end
	return look
end
-- (Design 1) a destructive ask has red words and no solid fill (was a pink pill): nothing solid is drawn, the words are red
-- (3.0.0: the shared red button, with a thin red line round it)
local function asks(btn)
	local r, g, b = btn.label:GetTextColor()
	return btn.style == "danger" and drawn(btn) ~= "solid" and r > 0.9 and g < 0.6 and b < 0.7
end

test("ui.driver.customers: (BRIEF20 B1) Remove note? and back to Save draw right in the game (shut while asking, another note)", function()
	local dan, eve = rider(DAN), rider(EVE)
	local w, a, W, DR = console({ queue = { dan, eve } })
	local D = W.Driver
	DR.SetNote(DAN, "Tips well")
	D.ShowSheet("note", dan)
	w:advance(1)
	local sh = D.ui.sheets.note
	local changed = {}
	asGameBtn(sh.save, changed)
	eq(drawn(sh.save), "solid", "Save: the solid violet pill")
	sh.field:SetText("")
	a:click(sh.save)
	w:advance(0.3)
	eq(sh.save.label:GetText(), "Remove note?", "the button asks")
	ok(asks(sh.save), "asking: red words, no fill")
	-- the sheet shut while it asks; the ask runs out unseen; another customer's note opens
	sh.frame:Close()
	w:advance(6)
	D.ShowSheet("note", eve)
	w:advance(1)
	eq(sh.save.label:GetText(), "Save", "Save again")
	eq(drawn(sh.save), "solid", "Save is the solid violet pill again, as the game draws it")
	-- asked and answered by typing, while it shows
	DR.SetNote(EVE, "Quiet")
	D.ShowSheet("note", eve)
	w:advance(1)
	sh.field:SetText("")
	a:click(sh.save)
	w:advance(0.3)
	ok(asks(sh.save), "asking again")
	sh.save:GetScript("OnEnter")(sh.save)
	ok(asks(sh.save), "hovered while asking: still the ask")
	sh.save:GetScript("OnLeave")(sh.save)
	w:advance(0.4)
	sh.field:SetText("Pays in gold")
	a:click(sh.save)
	w:advance(0.3)
	eq(drawn(sh.save), "solid", "saved: solid again")
	-- (3.0.0: the ask is the shared red button, of a lighter fill, so the fill does change while it is drawn. What that must never do
	-- is asked above and here: a fill that changed while the sheet was shut comes back whole.)
	sh.frame:Close()
	w:advance(6)
	D.ShowSheet("note", eve)
	w:advance(1)
	sh.field:SetText("")
	a:click(sh.save)
	w:advance(0.3)
	ok(asks(sh.save), "asking once more")
	sh.frame:Close(true)
	w:advance(6)
	D.ShowSheet("note", dan)
	w:advance(1)
	eq(drawn(sh.save), "solid", "shut at once while asking: solid for the next rider")
	ok(#changed > 0, "(the test does see the fill change)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- (#757, 2.6.5 step 09a) Block and Unblock from the Customers list
---------------------------------------------------------------------------

test("ui.driver.customers: (#757) block and unblock from a folded customer record, reusing the queue dialog and blocklist", function()
	local w, a, W, DR = console({})
	local D = W.Driver
	local t0 = a.env.time()
	local l = DR.Log()
	l.rides[#l.rides + 1] = table.concat({ t0 - 600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR.SetNote(EVE, "asked twice") -- 0-ride customer record (note only)

	D.ShowScreen("customers")
	w:advance(1)
	local s = D.ui.subs.customers
	local r1, r2 = s.pool.list[1], s.pool.list[2]
	eq(r1.e.name, DAN, "Dan first (has ride)")
	eq(r2.e.name, EVE, "Eve second (note only, 0 rides)")
	ok(not (r1.blocked and H.visible(r1.blocked)), "Dan is not marked Blocked initially")
	ok(not (r2.blocked and H.visible(r2.blocked)), "Eve is not marked Blocked initially")
	ok(not tipOf(a, r1):find("Blocked:", 1, true), "unblocked row tooltip has no Blocked line")

	-- Open Dan's folded customer record (Note sheet)
	a:clickOn(r1)
	w:advance(1)
	local sh = D.ui.sheets.note
	ok(sh and sh.frame.open, "Dan's customer record sheet opens")
	ok(sh.block and H.visible(sh.block), "Block button is visible on the customer record")
	eq(sh.block.label:GetText(), "Block", "unblocked customer shows Block")
	eq(sh.block.style, "danger", "Block button uses danger style")
	ok(not (sh.blocked and H.visible(sh.blocked)), "no Blocked tag on unblocked customer record")

	-- Clicking Block opens the queue's existing block confirmation & reason dialog; closing it without confirming does not block
	a:clickOn(sh.block)
	w:advance(1)
	local menu = D.ui.sheets.menu
	ok(menu and menu.frame.open and menu.blocking == true, "queue block dialog opens")
	ok(texts(a):find("Block Dan?", 1, true) and texts(a):find("They won't be served again", 1, true), "same dialog title and subtitle")
	eq(menu.reason:Text(), "blocked by hand", "past customer pre-fills default reason 'blocked by hand'")
	a:clickOn(menu.frame.close)
	w:advance(1)
	eq(DR.BlockEntry(key(DAN)), nil, "closing dialog without confirming leaves customer unblocked")

	-- Re-open Dan's record, click Block, enter a custom reason, and confirm
	a:clickOn(s.pool.list[1])
	w:advance(1)
	a:clickOn(sh.block)
	w:advance(1)
	menu.reason:SetText("rude in trade")
	a:clickOn(menu.doBlock)
	w:advance(1)

	local blk = DR.BlockEntry(key(DAN))
	ok(type(blk) == "table", "stored in W.db.drive.blocklist via DR.Blacklist")
	eq(blk.reason, "rude in trade", "stored reason matches dialog field")
	ok(type(blk.at) == "string" and blk.at ~= "", "stored date stamp matches queue block entry")

	-- Compare entry structure against a queue block (D.RowAction on a live queue rider)
	local qCal = rider("Cal Brown")
	DR.customers[qCal.key] = qCal
	ok(D.RowAction(qCal, "block", "rude in trade"), "queue D.RowAction block succeeds")
	local qBlk = DR.BlockEntry(qCal.key)
	eq(blk.reason, qBlk.reason, "reason field identical to queue block")
	eq(blk.at, qBlk.at, "date field identical to queue block")
	DR.Unblock(qCal.name)

	-- Customers list row now shows Blocked tag and tooltip reason; Eve stays unblocked
	D.RefreshNow()
	w:advance(1)
	r1, r2 = s.pool.list[1], s.pool.list[2]
	ok(r1.blocked and H.visible(r1.blocked), "Blocked tag shows on Dan's row in Customers")
	eq(r1.blocked.label:GetText(), "Blocked", "tag reads Blocked")
	ok(tipOf(a, r1):find("Blocked: rude in trade", 1, true), "row tooltip shows blocked reason")
	ok(not (r2.blocked and H.visible(r2.blocked)), "Eve's row still has no Blocked tag")

	-- Blocked list screen shows the same entry
	D.ShowScreen("blocked")
	w:advance(1)
	ok(texts(a):find("Dan Rider", 1, true) and texts(a):find("rude in trade", 1, true), "Blocked list shows Dan and the reason")

	-- Back on Customers: open Dan's record -> Blocked tag shows, button reads Unblock; clicking Unblock clears both
	D.ShowScreen("customers")
	w:advance(1)
	a:clickOn(s.pool.list[1])
	w:advance(1)
	ok(sh.blocked and H.visible(sh.blocked), "Blocked tag shows on Dan's opened record")
	eq(sh.blocked.label:GetText(), "Blocked", "record tag reads Blocked")
	ok(tipOf(a, sh.blocked):find("Blocked: rude in trade", 1, true), "record tag tooltip shows reason")
	eq(sh.block.label:GetText(), "Unblock", "blocked customer shows Unblock")
	eq(sh.block.style, "dark", "Unblock button uses dark style")

	a:clickOn(sh.block)
	w:advance(1)
	eq(DR.BlockEntry(key(DAN)), nil, "Unblock removes the blocklist entry")
	ok(not (sh.blocked and H.visible(sh.blocked)), "record Blocked tag hides after Unblock")
	eq(sh.block.label:GetText(), "Block", "record button returns to Block")
	eq(sh.block.style, "danger", "record button style returns to danger")
	ok(not (s.pool.list[1].blocked and H.visible(s.pool.list[1].blocked)), "list row Blocked tag hides after Unblock")

	sh.frame:Close(true)
	D.ShowScreen("blocked")
	w:advance(1)
	ok(texts(a):find("Nobody blocked", 1, true), "Blocked list is empty after unblocking from Customers")
	T.clean(w)
end)

test("ui.driver.customers: (#757) unfolded right pane Block/Unblock, Blocked list sync both ways, crew guard, and unpaid queue default reason", function()
	local BEA = "Bea Jones"
	local w, a, W, DR = console({ wide = true })
	local D = W.Driver
	local t0 = a.env.time()
	local l = DR.Log()
	l.rides[#l.rides + 1] = table.concat({ t0 - 300, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
	DR.SetNote(EVE, "zero rides note")
	DR.SetNote(BEA, "my crew helper")
	local realIsCrew = DR.IsCrewKey
	DR.IsCrewKey = function(k) return k == key(BEA) or (realIsCrew and realIsCrew(k)) or false end

	D.ShowScreen("customers")
	w:advance(2)
	local s = D.ui.subs.customers

	local function sideButton(lbl)
		for _, f in ipairs(a.frames) do
			if f.SetLabel and f.label and H.visible(f) and f.label:GetText() == lbl then return f end
		end
	end
	local function sideBadges()
		local out = {}
		for _, f in ipairs(a.frames) do
			if f.SetBadge and f.label and H.visible(f) and f.label:GetText() == "Blocked" then out[#out + 1] = f end
		end
		return out
	end

	-- Dan picked on unfolded right pane: Block visible, no Blocked badge
	local blkBtn = sideButton("Block")
	ok(blkBtn, "unfolded right pane shows Block button for Dan")
	eq(#sideBadges(), 0, "no Blocked badges initially")

	-- Block Dan with empty reason input -> falls back to 'blocked by hand'
	a:clickOn(blkBtn)
	w:advance(1)
	local menu = D.ui.sheets.menu
	ok(menu and menu.frame.open and menu.blocking == true, "block dialog opens from unfolded right pane")
	menu.reason:SetText("")
	a:clickOn(menu.doBlock)
	w:advance(1)
	D.RefreshNow()
	w:advance(1)

	eq(DR.BlockEntry(key(DAN)).reason, "blocked by hand", "empty dialog field falls back to 'blocked by hand'")
	ok(sideButton("Unblock") ~= nil, "unfolded right pane switches to Unblock")
	eq(#sideBadges(), 2, "Blocked badge shows on both left list row and right pane header")

	-- Unblocking from the Blocked list updates Customers (both ways sync)
	D.ShowScreen("blocked")
	w:advance(1)
	local bScr = D.ui.subs.blocked
	ok(bScr and bScr.rows.list[1] and H.visible(bScr.rows.list[1].btn), "Unblock button on Blocked screen")
	a:clickOn(bScr.rows.list[1].btn)
	w:advance(1)
	D.ShowScreen("customers")
	w:advance(1)
	eq(DR.BlockEntry(key(DAN)), nil, "unblocked via Blocked screen")
	ok(sideButton("Block") ~= nil and sideButton("Unblock") == nil, "Customers right pane reflects unblock from Blocked screen")
	eq(#sideBadges(), 0, "Blocked badges cleared on Customers after Blocked screen unblock")

	-- 0-ride customer (Eve) blocked directly with empty stored reason -> 0-ride row badge + 'no reason given' tooltip
	DR.db.blocklist[key(EVE)] = { reason = "", at = "" }
	D.RefreshNow()
	w:advance(1)
	local eveRow
	for i = 1, 3 do
		local r = s.pool.list[i]
		if r and H.visible(r) and r.e and r.e.name == EVE then eveRow = r end
	end
	ok(eveRow and eveRow.blocked and H.visible(eveRow.blocked), "0-ride blocked customer row shows Blocked badge")
	eq(eveRow.rides:GetText(), "", "0-ride row has empty rides label beside Blocked badge")
	ok(tipOf(a, eveRow):find("Blocked: no reason given", 1, true), "empty stored reason shows 'Blocked: no reason given' in tooltip")

	-- Crew member (Bea) when unblocked hides Block button (DR.Blacklist refuses crew keys); if somehow in blocklist, Unblock still shows
	local beaRow
	for i = 1, 3 do
		local r = s.pool.list[i]
		if r and H.visible(r) and r.e and r.e.name == BEA then beaRow = r end
	end
	ok(beaRow, "crew member with note is in list")
	a:clickOn(beaRow)
	w:advance(1)
	eq(sideButton("Block"), nil, "unblocked crew member does not offer Block button")
	DR.db.blocklist[key(BEA)] = { reason = "old", at = "" }
	D.RefreshNow()
	w:advance(1)
	local beaUnblock = sideButton("Unblock")
	ok(beaUnblock ~= nil, "if a crew key had a stale block entry, Unblock is still offered")
	a:clickOn(beaUnblock)
	w:advance(1)
	eq(DR.BlockEntry(key(BEA)), nil, "clicking Unblock clears stale crew block entry")

	-- Live unpaid arrived queue customer pre-fills 'didn't pay' in the block dialog
	a:clickOn(s.pool.list[1])
	w:advance(1)
	local liveDan = rider(DAN, { state = "arrived", paid = 0 })
	DR.customers[liveDan.key] = liveDan
	a:clickOn(sideButton("Block"))
	w:advance(1)
	eq(D.ui.sheets.menu.reason:Text(), "didn't pay", "live unpaid arrived customer pre-fills 'didn't pay'")
	T.clean(w)
end)

test("ui.driver.customers: (#757) a player blocked from Customers is ignored by the live queue identically to one blocked from a queue row", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", shards = 10 })
	w:addBot(EVE, { spot = "Orgrimmar", acceptsInvites = false })
	w:addBot(DAN, { spot = "Orgrimmar", acceptsInvites = false })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	local t0 = a.env.time()
	DR.Log().rides[1] = table.concat({ t0 - 3600, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")

	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)

	-- Eve asks first so she is in the live queue, then we block Eve via queue D.RowAction
	w:botWhisper(EVE, a, "summon undercity please")
	w:advance(1)
	ok(DR.customers[key(EVE)] ~= nil, "control: unblocked Eve enters the queue on whisper")
	ok(D.RowAction(DR.customers[key(EVE)], "block", "left unpaid"), "block Eve from the queue")
	eq(DR.customers[key(EVE)], nil, "queue block removes Eve from DR.customers")

	-- Dan is NOT in the queue; block Dan from his record in the Customers list
	D.ShowScreen("customers")
	w:advance(1)
	a:clickOn(D.ui.subs.customers.pool.list[1])
	w:advance(1)
	a:clickOn(D.ui.sheets.note.block)
	w:advance(1)
	D.ui.sheets.menu.reason:SetText("left unpaid")
	a:clickOn(D.ui.sheets.menu.doBlock)
	w:advance(1)

	-- Both Dan (blocked from Customers) and Eve (blocked from queue) have identical blocklist entries and are ignored on whisper & REQ
	local bDan, bEve = DR.BlockEntry(key(DAN)), DR.BlockEntry(key(EVE))
	ok(bDan ~= nil and bEve ~= nil, "both are in DR.db.blocklist")
	eq(bDan.reason, bEve.reason, "same stored reason")
	eq(bDan.at, bEve.at, "same stored date")

	w:botWhisper(DAN, a, "summon undercity please")
	w:botWhisper(EVE, a, "summon undercity please")
	w:advance(1)
	eq(DR.customers[key(DAN)], nil, "Dan blocked from Customers is ignored by whisper queue handler")
	eq(DR.customers[key(EVE)], nil, "Eve blocked from queue is ignored by whisper queue handler")

	-- Unblock Dan from Customers -> Dan's whisper is accepted again while Eve stays ignored
	a:clickOn(D.ui.subs.customers.pool.list[1])
	w:advance(1)
	a:clickOn(D.ui.sheets.note.block)
	w:advance(1)
	w:botWhisper(DAN, a, "summon undercity please")
	w:botWhisper(EVE, a, "summon undercity please")
	w:advance(1)
	ok(DR.customers[key(DAN)] ~= nil, "unblocked from Customers: Dan can request a summon again")
	eq(DR.customers[key(EVE)], nil, "still blocked: Eve remains ignored")
	T.clean(w)
end)

test("ui.driver.customers: (#757) text fit and no overlap on Customers and Note with blocked and unblocked records across languages", function()
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
	local LOCS = { false, "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

	local function over(a, b)
		return a and b and a.l < b.l + b.w - 0.5 and a.l + a.w > b.l + 0.5 and a.b < b.b + b.h - 0.5 and a.b + a.h > b.b + 0.5
	end
	local function checkCut(fs, where)
		local okT, isT = pcall(fs.IsTruncated, fs)
		ok(not (okT and isT and not rawget(fs, "wuberEllipsis")), where .. ": text truncated ('" .. tostring(fs:GetText()) .. "')")
	end

	for _, loc in ipairs(LOCS) do
		local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
		H.textMetrics = TL
		TL.PX = 1080 / 768
		TL.SNAP, TL.SIZE_SNAP = "round", "round"
		TL.STRETCH = loc and FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
		if loc then TL.LF.installCaseModel() end

		local w = T.newWorld()
		local opts = { spot = "Undercity", class = "WARLOCK", money = 100000, shards = 12,
			saved = { Wuber = { coach = true } }, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080,
			locale = loc or nil, languageOn = loc ~= false }
		local c = w:addClient(T.ANITA, opts)
		T.settle(w)
		local W, DR, D = c.W, c.W.Drive, c.W.Driver
		local t0 = c.env.time()
		local LONG = "Wolfgangbert"
		local rides = DR.Log().rides
		rides = {}
		DR.Log().rides = rides
		for i = 1, 10 do
			rides[#rides + 1] = table.concat({ t0 - i * 3600, 5000, LONG, "Orgrimmar", "t", 5000 }, ",")
			rides[#rides + 1] = table.concat({ t0 - 50000 - i * 3600, 5000, EVE, "Undercity", "t", 5000 }, ",")
		end
		DR.Blacklist(LONG, "blocked by hand")

		-- 1. Customers screen: open while window is already open AND W.FONT_WAIT has already completed at login,
		-- with TL caches reset as in tools/layout-check.lua's tour: newly built custRow FontStrings are inside TL.LOADING
		-- (0.05s) on first paint; check immediately AND after TL.LOADING expires without a Drive refresh (as when Photo.lua
		-- stubs DR.Tick during the tour: reproduces deDE "10 Fahrten" & zhCN "10次行程" truncation!)
		if TL.resetCache then TL.resetCache() end
		W.UI.WindowWide(false)
		T.openDrive(c)
		w:advance(35)
		local realTick = DR.Tick
		DR.Tick = function() return false end -- as lab/WuberLab/Photo.lua DR_SINKS stubs DR.Tick during the tour
		D.ShowScreen("customers")
		local s = D.ui.subs.customers
		local tag = (loc or "enUS")
		checkCut(s.pool.list[1].rides, tag .. " fresh folded blocked row 10 rides")
		checkCut(s.pool.list[2].rides, tag .. " fresh folded unblocked row 10 rides")
		w:advance(2)
		checkCut(s.pool.list[1].rides, tag .. " settled folded blocked row 10 rides")
		checkCut(s.pool.list[2].rides, tag .. " settled folded unblocked row 10 rides")
		DR.Tick = realTick
		W.UI.WindowWide(true)
		w:advance(2)
		local r1, r2 = s.pool.list[1], s.pool.list[2]
		ok(r1 and r1.blocked and H.visible(r1.blocked), tag .. ": blocked row badge shown")
		ok(r2 and not (r2.blocked and H.visible(r2.blocked)), tag .. ": unblocked row badge hidden")
		checkCut(r1.blocked.label, tag .. " row Blocked badge")
		checkCut(r1.rides, tag .. " blocked row 10 rides")
		checkCut(r2.rides, tag .. " unblocked row 10 rides")
		ok(not over(H.rect(r1.name), H.rect(r1.blocked)), tag .. ": row name and Blocked badge do not overlap")
		ok(not over(H.rect(r1.blocked), H.rect(r1.rides)), tag .. ": row Blocked badge and rides do not overlap")
		-- Repaint pooled row 1 from 1 ride -> 10 rides
		rides[#rides + 1] = table.concat({ t0 - 50, 5000, DAN, "Orgrimmar", "t", 5000 }, ",")
		D.RefreshNow()
		w:advance(1)
		checkCut(s.pool.list[1].rides, tag .. " row 1 (1 ride)")
		table.remove(rides, #rides)
		D.RefreshNow()
		w:advance(1)
		checkCut(s.pool.list[1].rides, tag .. " repainted blocked row 10 rides")
		for _, f in ipairs(c.frames) do
			if f.SetBadge and f.label and H.visible(f) and f ~= s.pool.list[1].blocked then
				checkCut(f.label, tag .. " right pane Blocked badge")
			end
		end

		-- 2. Folded Note sheet: blocked record (Unblock + Blocked badge + Gifted) and unblocked record (Block + Gifted)
		W.UI.WindowWide(false)
		w:advance(1)
		D.ShowSheet("note", { name = LONG })
		w:advance(1)
		local sh = D.ui.sheets.note
		ok(sh.blocked and H.visible(sh.blocked) and sh.block and H.visible(sh.block), tag .. ": Note blocked controls visible")
		checkCut(sh.blocked.label, tag .. " Note Blocked badge")
		checkCut(sh.block.label, tag .. " Note Unblock button")
		local title = H.rect(sh.frame.title)
		title.w = math.min(title.w, sh.frame.title:GetStringWidth() * H.effScale(sh.frame.title)) -- (the words themselves: their frame goes on under the badge)
		ok(not over(title, H.rect(sh.blocked)), tag .. ": Note title and Blocked badge do not overlap")
		ok(not over(H.rect(sh.blocked), H.rect(sh.frame.close)), tag .. ": Note Blocked badge and close button do not overlap")
		ok(not H.visible(sh.gift), tag .. ": no ride, no Gift ride beside Unblock")
		ok(not over(H.rect(sh.block), H.rect(sh.save)), tag .. ": Note Unblock and Save do not overlap")

		D.ShowSheet("note", { name = EVE })
		w:advance(1)
		checkCut(sh.block.label, tag .. " Note Block button")
		ok(not H.visible(sh.gift), tag .. ": nor beside Block")

		T.clean(w)
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end)

-- (3.0.0: "Blocked" stands beside the name, or on a line under it when the name needs the room: clear of it either way)
local function clear(a, b, sc) return a.l + a.w <= b.l - 4 * sc or a.b >= b.b + b.h or b.b >= a.b + a.h end
test("ui.driver.customers: (#757, review 2) high ride counts in wide locales never overlap long customer names on unblocked or blocked rows", function()
	local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
	local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
	local WIDE_NAME = "Wolfgangbert-Everlook"
	local BLOCKED_NAME = "Maximilianus-Everlook"

	-- 1. Late-font / default harness measure in deDE with 125 and high ride counts (rw > 94)
	for _, nRides in ipairs({ 125, 125000 }) do
		local w = T.newWorld()
		local c = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK", money = 100000, shards = 12,
			saved = { Wuber = { coach = true } }, locale = "deDE", languageOn = true })
		T.settle(w)
		local W, DR, D = c.W, c.W.Drive, c.W.Driver
		local realCust = DR.Customers
		local t0 = c.env.time()
		DR.Customers = function()
			return {
				{ name = WIDE_NAME, key = key(WIDE_NAME), rides = nRides, last = t0 - 60, place = "Orgrimmar" },
				{ name = BLOCKED_NAME, key = key(BLOCKED_NAME), rides = nRides, last = t0 - 120, place = "Undercity" },
			}
		end
		DR.Blacklist(BLOCKED_NAME, "blocked by hand")
		W.UI.WindowWide(false)
		T.openDrive(c)
		w:advance(5)
		D.ShowScreen("customers")
		w:advance(1)

		local s = D.ui.subs.customers
		local rU, rB = s.pool.list[1], s.pool.list[2]
		Fit.expect(T, c, rU.rides, { kinds = { "truncated" } })
		local sc = H.effScale(rU)
		local nr, rr = H.rect(rU.name), H.rect(rU.rides)
		ok(nr.l + nr.w <= rr.l - 4 * sc,
			"deDE(" .. nRides .. ") late-font: unblocked r.name right (" .. tostring(nr.l + nr.w) .. ") stays clear of r.rides left (" .. tostring(rr.l) .. ")")
		local drawnNameRight = nr.l + math.min(rU.name:GetWidth(), rU.name:GetStringWidth()) * sc
		local drawnRidesLeft = rr.l + rr.w - rU.rides:GetStringWidth() * sc
		ok(drawnNameRight <= drawnRidesLeft - 4 * sc,
			"deDE(" .. nRides .. ") late-font: unblocked drawn name right (" .. tostring(drawnNameRight) .. ") stays clear of drawn rides left (" .. tostring(drawnRidesLeft) .. ")")
		local bnr, bbr, brr = H.rect(rB.name), H.rect(rB.blocked), H.rect(rB.rides)
		ok(clear(bnr, bbr, sc),
			"deDE(" .. nRides .. ") late-font: blocked r.name right (" .. tostring(bnr.l + bnr.w) .. ") stays clear of Blocked badge left (" .. tostring(bbr.l) .. ")")
		ok(clear(bbr, brr, sc),
			"deDE(" .. nRides .. ") late-font: blocked badge right (" .. tostring(bbr.l + bbr.w) .. ") stays clear of r.rides left (" .. tostring(brr.l) .. ")")
		DR.Customers = realCust
		T.clean(w)
	end

	-- 2. Shipped font metrics (TL) with 125 and high ride counts in deDE, ruRU, zhTW, enUS (including rw > 94)
	for _, case in ipairs({ { loc = "ruRU", n = 125 }, { loc = "deDE", n = 125 }, { loc = "zhTW", n = 125 }, { loc = "ruRU", n = 125000 }, { loc = "deDE", n = 125000 }, { loc = false, n = 125 } }) do
		local loc, nRides = case.loc, case.n
		local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
		H.textMetrics = TL
		TL.PX = 1080 / 768
		TL.SNAP, TL.SIZE_SNAP = "round", "round"
		TL.STRETCH = loc and FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
		if loc then TL.LF.installCaseModel() end
		if TL.resetCache then TL.resetCache() end

		local w = T.newWorld()
		local c = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK", money = 100000, shards = 12,
			saved = { Wuber = { coach = true } }, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080,
			locale = loc or nil, languageOn = loc ~= false })
		T.settle(w)
		local W, DR, D = c.W, c.W.Drive, c.W.Driver
		local realCustomers = DR.Customers
		local t0 = c.env.time()
		DR.Customers = function()
			return {
				{ name = WIDE_NAME, key = key(WIDE_NAME), rides = nRides, last = t0 - 60, place = "Orgrimmar" },
				{ name = BLOCKED_NAME, key = key(BLOCKED_NAME), rides = nRides, last = t0 - 120, place = "Undercity" },
				{ name = EVE, key = key(EVE), rides = 0, note = "note only" },
			}
		end
		DR.Blacklist(BLOCKED_NAME, "blocked by hand")

		W.UI.WindowWide(false)
		T.openDrive(c)
		w:advance(35)
		D.ShowScreen("customers")
		w:advance(2)
		D.RefreshNow()
		w:advance(1)

		local tag = (loc or "enUS") .. "(" .. tostring(nRides) .. ")"
		local s = D.ui.subs.customers
		local rUnblocked, rBlocked, rZero = s.pool.list[1], s.pool.list[2], s.pool.list[3]
		eq(rUnblocked.e.name, WIDE_NAME, tag .. ": row 1 is unblocked customer")
		eq(rBlocked.e.name, BLOCKED_NAME, tag .. ": row 2 is blocked customer")
		eq(rZero.e.name, EVE, tag .. ": row 3 is 0-ride unblocked customer")
		ok(not H.visible(rZero.rides), tag .. ": 0-ride row hides r.rides")
		Fit.expect(T, c, rUnblocked.rides, { kinds = { "truncated" } })
		Fit.expect(T, c, rBlocked.rides, { kinds = { "truncated" } })

		local nr, rr = H.rect(rUnblocked.name), H.rect(rUnblocked.rides)
		local sc = H.effScale(rUnblocked)
		ok(nr.l + nr.w <= rr.l - 4 * sc,
			tag .. ": unblocked r.name right edge (" .. tostring(nr.l + nr.w) .. ") stays clear of r.rides left edge (" .. tostring(rr.l) .. ")")
		local drawnNameRight = nr.l + math.min(rUnblocked.name:GetWidth(), rUnblocked.name:GetStringWidth()) * sc
		local drawnRidesLeft = rr.l + rr.w - rUnblocked.rides:GetStringWidth() * sc
		ok(drawnNameRight <= drawnRidesLeft - 4 * sc,
			tag .. ": unblocked drawn name right (" .. tostring(drawnNameRight) .. ") stays clear of drawn rides left (" .. tostring(drawnRidesLeft) .. ")")

		local bnr, bbr, brr = H.rect(rBlocked.name), H.rect(rBlocked.blocked), H.rect(rBlocked.rides)
		ok(clear(bnr, bbr, sc),
			tag .. ": blocked r.name right edge (" .. tostring(bnr.l + bnr.w) .. ") stays clear of Blocked badge left edge (" .. tostring(bbr.l) .. ")")
		ok(clear(bbr, brr, sc),
			tag .. ": blocked badge right edge (" .. tostring(bbr.l + bbr.w) .. ") stays clear of r.rides left edge (" .. tostring(brr.l) .. ")")

		DR.Customers = realCustomers
		T.clean(w)
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end)

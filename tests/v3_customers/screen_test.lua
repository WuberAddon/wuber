-- Version 3, the driver's Customers page, the card beside it and the Note sheet, as a hand uses them: a click goes to the person who
-- was shown when it began, a double click never does a second thing, typing is never lost, and a long list stays quick.
-- Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local Made = assert(loadfile(T.dir .. "/v3_customers/scene.lua"))()
local GAPS = { 0.05, 0.2, 0.4 }
local DAN, EVE, CAL = "Dan Rider", "Eve Night", "Cal Brown"

-- a driver with the page open; o.list as in scene.lua; o.wide; o.sheet = whose Note sheet lies over it
local function open(o)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	W.db.coach, W.db.sizeAsked = true, true
	if o.wide then a.wide = true end
	W.UI.WindowWide(o.wide == true)
	T.openDrive(a)
	Made.set({ W = W, env = a.env }, o)
	W.Driver.ShowScreen("customers")
	w:advance(2)
	local p = { w = w, a = a, W = W, DR = DR, D = W.Driver, Mod = W.Mod("UI.Driver.Customers"), page = W.Driver.ui.subs.customers, toasts = {} }
	local real = W.UI.Toast
	W.UI.Toast = function(text, ...) p.toasts[#p.toasts + 1] = text return real(text, ...) end
	if o.sheet then
		W.Driver.ShowSheet("note", { name = o.sheet })
		w:advance(1.5)
	end
	p.sheet = W.Driver.ui.sheets.note
	p.rec = o.sheet and p.sheet or p.Mod.side
	return p
end
local function done(p)
	eq(#p.w.errors, 0, "no Lua errors: " .. tostring(p.w.errors[1]))
	T.clean(p.w)
end
local function mid(f) local r = H.rect(f) return r.l + r.w / 2, r.b + r.h / 2 end
-- a double click: both at one place of the screen, whatever lies there by the second
local function double(p, f, gap)
	if not p.a:onScreen(f) then p.a:scrollIntoView(f) end
	p.w:advance(0.6)
	local x, y = mid(f)
	p.a:moveMouse(x, y)
	p.a:clickAt(x, y) p.w:advance(gap)
	p.a:clickAt(x, y) p.w:advance(1)
end
local function names(p)
	local out = {}
	for i, row in ipairs(p.page.pool.list) do out[i] = row.name:GetText() end
	return table.concat(out, ", ")
end
local function rode(p, name, ago)
	local l = p.DR.Log().rides
	l[#l + 1] = table.concat({ p.a.env.time() - (ago or 0), 5000, name, "Orgrimmar", "t", 5000 }, ",")
	p.D.RefreshNow()
end
local function three() return { { name = DAN, rides = 3, ago = 600, note = "Tips well" }, { name = EVE }, { name = CAL } } end

test("v3 customers screen: a double click on a row opens the sheet and touches nothing on it", function()
	for _, wide in ipairs({ false }) do
		for _, gap in ipairs(GAPS) do
			for i = 1, 3 do
				local p = open({ list = three(), wide = wide })
				local row = p.page.pool.list[i]
				local name = row.name:GetText()
				double(p, row, gap)
				local s = p.D.ui.sheets.note
				ok(s and s.frame.open, "the sheet stays open: row " .. i .. ", " .. gap)
				eq(s.name, name)
				eq(#p.toasts, 0, "nothing was done: " .. tostring(p.toasts[1]))
				eq(p.DR.BlockEntry(p.W.Key(name)), nil)
				done(p)
			end
		end
	end
end)

test("v3 customers screen: another customer comes to the top under a still mouse, and the click waits until that can be read", function()
	local p = open({ list = three() })
	eq(names(p), "Dan Rider, Eve Night, Cal Brown")
	local x, y = mid(p.page.pool.list[1])
	p.a:moveMouse(x, y)
	rode(p, CAL)
	eq(names(p), "Cal Brown, Dan Rider, Eve Night")
	p.w:advance(0.1)
	p.a:clickAt(x, y) p.w:advance(1)
	ok(not (p.D.ui.sheets.note and p.D.ui.sheets.note.frame.open), "too soon to have read it")
	p.a:clickAt(x, y) p.w:advance(1)
	eq(p.D.ui.sheets.note.name, CAL, "now it is the one that is read there")
	done(p)
end)

test("v3 customers screen: a press on a row that serves another customer when the button is let go does nothing", function()
	local p = open({ list = three() })
	local row = p.page.pool.list[1]
	local S = H.state
	p.w:advance(1)
	S[row].scripts.OnMouseDown(row, "LeftButton")
	-- Dan goes from the list, and his row serves somebody else
	p.page.search:SetText("Eve") p.D.RefreshNow()
	p.page.search:SetText("Cal") p.D.RefreshNow()
	p.page.search:SetText("") p.D.RefreshNow()
	p.w:advance(1)
	local now
	for _, r in ipairs(p.page.pool.list) do if r == row then now = r.name:GetText() end end
	ok(now, "the row is in use again")
	S[row].scripts.OnClick(row, "LeftButton")
	p.w:advance(1)
	ok(not (p.D.ui.sheets.note and p.D.ui.sheets.note.frame.open), "nothing opened for " .. now)
	p.a:clickOn(row) p.w:advance(1)
	eq(p.D.ui.sheets.note.name, now, "a whole click on it does")
	done(p)
end)

test("v3 customers screen: double clicks on the record's buttons do one thing", function()
	for _, wide in ipairs({ false, true }) do
		for _, gap in ipairs(GAPS) do
			local at = (wide and "pane" or "sheet") .. ", " .. gap
			local function rec(o) return open({ list = { o }, wide = wide, sheet = not wide and DAN or nil }) end
			local p = rec({ name = DAN, note = "Tips well" })
			p.rec.field:SetText("")
			double(p, p.rec.save, gap)
			eq(p.DR.BookEntry(DAN).note, "Tips well", "asked, not removed: " .. at)
			done(p)
			p = rec({ name = DAN, blocked = "rude" })
			double(p, p.rec.block, gap)
			eq(p.DR.BlockEntry("dan rider"), nil, "unblocked: " .. at)
			ok(not (p.D.ui.sheets.menu and p.D.ui.sheets.menu.frame.open), "and nobody is asked to block him: " .. at)
			done(p)
			p = rec({ name = DAN, owes = true })
			double(p, p.rec.serve, gap)
			ok(p.DR.ServeHold(DAN), "held, and not let go with it: " .. at)
			done(p)
		end
	end
end)

test("v3 customers screen: a double click on Block opens the reason once and blocks nobody", function()
	for _, wide in ipairs({ false, true }) do
		for _, gap in ipairs(GAPS) do
			local at = (wide and "pane" or "sheet") .. ", " .. gap
			local p = open({ list = { { name = DAN } }, wide = wide, sheet = not wide and DAN or nil })
			double(p, p.rec.block, gap)
			local menu = p.D.ui.sheets.menu
			eq(p.DR.BlockEntry("dan rider"), nil, "nobody is blocked: " .. at)
			ok(menu.frame.open and menu.blocking, "asked first: " .. at)
			done(p)
		end
	end
end)

test("v3 customers screen: wide - the pane stays on the picked one while others ride, and its buttons are for them", function()
	local p = open({ list = three(), wide = true })
	eq(p.rec.title:GetText(), DAN, "the first by default")
	p.a:clickOn(p.page.pool.list[2]) p.w:advance(1)
	eq(p.rec.title:GetText(), EVE)
	rode(p, CAL) p.w:advance(1)
	eq(names(p), "Cal Brown, Dan Rider, Eve Night")
	eq(p.rec.title:GetText(), EVE, "still her")
	ok(not p.rec.gift:IsVisible(), "no ride of hers to give away")
	p.DR.SyncRoster = function() end -- (nobody is in this group: the queue would drop them)
	for _, name in ipairs({ EVE, CAL }) do
		p.DR.customers[name:lower()] = { name = name, key = name:lower(), state = "joined", source = "whisper", at = 0, price = 10000, paid = 0, order = 1 }
	end
	p.D.RefreshNow() p.w:advance(1)
	p.a:clickOn(p.rec.gift) p.w:advance(7)
	ok(p.DR.BookEntry(EVE).gift, "given to her") eq(p.DR.BookEntry(CAL), nil, "not to who came to the top")
	p.DR.customers = {}
	done(p)
end)

test("v3 customers screen: wide - words typed for one are never saved for another", function()
	local p = open({ list = three(), wide = true })
	p.a:clickOn(p.page.pool.list[2]) p.w:advance(1)
	p.rec.field.edit:SetFocus()
	p.rec.field:SetText("Pays at the gate")
	rode(p, CAL) p.w:advance(1)
	eq(p.rec.field:Text(), "Pays at the gate", "a redraw keeps them")
	eq(p.rec.title:GetText(), EVE)
	eq(p.rec.save.style, "primary", "there is something to save")
	p.a:clickOn(p.page.pool.list[2]) p.w:advance(1) -- (Dan)
	eq(p.rec.title:GetText(), DAN) eq(p.rec.field:Text(), "Tips well", "his own note")
	eq(p.rec.field.edit:HasFocus(), false, "and the keys no longer write there")
	eq(p.rec.save.style, "dark")
	p.a:clickOn(p.rec.save) p.w:advance(1)
	eq(p.DR.BookEntry(DAN).note, "Tips well") eq(p.DR.BookEntry(EVE), nil)
	done(p)
end)

test("v3 customers screen: opened wide and folded again, the search, the pick and the note stay", function()
	local p = open({ list = three(), wide = true })
	p.page.search:SetText("a") p.D.RefreshNow()
	eq(names(p), "Dan Rider, Cal Brown")
	p.w:advance(1)
	p.a:clickOn(p.page.pool.list[2]) p.w:advance(1)
	p.rec.field:SetText("words") p.D.RefreshNow()
	p.W.UI.WindowWide(false) p.w:advance(2)
	eq(names(p), "Dan Rider, Cal Brown") eq(p.page.search:Text(), "a")
	p.W.UI.WindowWide(true) p.w:advance(2)
	eq(p.rec.title:GetText(), CAL) eq(p.rec.field:Text(), "words")
	p.a:clickOn(p.page.search.clear) p.w:advance(1)
	eq(names(p), "Dan Rider, Eve Night, Cal Brown", "the cross empties the search") eq(p.page.search:Text(), "")
	ok(not H.visible(p.page.search.clear), "and goes")
	done(p)
end)

test("v3 customers screen: a hundred and twenty customers - the first look makes one screen of rows, the rest follow, the end says how to find more", function()
	local list = {}
	for i = 1, 120 do list[i] = { name = ("Rider %s%s"):format(string.char(64 + math.ceil(i / 26)), string.char(97 + (i - 1) % 26)), ago = i * 900 } end
	local p = open({ list = {} })
	eq(#p.page.pool.list, 0) ok(H.visible(p.page.empty), "nobody yet")
	Made.set({ W = p.W, env = p.a.env }, { list = list })
	p.D.RefreshNow()
	eq(#p.page.pool.list <= 12 and #p.page.pool.list > 0, true, "one screen of rows at once: " .. #p.page.pool.list)
	ok((tonumber(p.page.cue:GetText():match("^Scroll for (%d+) more$")) or 0) >= 108, "the line counts them all: " .. p.page.cue:GetText())
	p.w:advance(2)
	eq(#p.page.pool.list, 100, "the rest, some at a time")
	eq(p.page.small:GetText(), "120 customers")
	local s = p.page.list.scroll
	s:ScrollTo(s.max, true)
	p.w:advance(1)
	eq(p.page.cue:GetText(), "20 more: search by name")
	ok(p.a:onScreen(p.page.pool.list[100]), "the last row is whole over it")
	-- a new ride while he reads further down: the rows in view stay where they are
	s:ScrollTo(s.max / 2, true) p.w:advance(1)
	local seen
	for _, row in ipairs(p.page.pool.list) do if p.a:onScreen(row) then seen = row break end end
	local name, top = seen.name:GetText(), seen:GetTop()
	rode(p, "Rider Aa") p.w:advance(1)
	eq(seen.name:GetText(), name) ok(math.abs(seen:GetTop() - top) < 1, "no jump: " .. top .. " -> " .. seen:GetTop())
	done(p)
end)

test("v3 customers screen: the words of a row are the data's, whole, in every state", function()
	local p = open({ list = { { name = DAN, rides = 14, note = "Tips well", gift = true, blocked = "rude", ago = 60 }, { name = EVE, rides = 0, note = "asked twice" }, { name = CAL } } })
	local d = p.Mod.Data({ view = "customers" })
	for i, row in ipairs(p.page.pool.list) do
		local it = d.rows[i]
		eq(row.name:GetText(), it.title) eq(row.sub:GetText(), it.sub)
		eq(H.visible(row.rides) and row.rides:GetText() or nil, it.rides, it.name)
		eq(H.visible(row.words) and row.words:GetText() or nil, it.note, it.name)
		eq(H.visible(row.note), it.note ~= nil)
		local on = {}
		for _, c in ipairs(it.chips) do on[c.id] = c.text or true end
		eq(row.blocked and H.visible(row.blocked) and row.blocked.label:GetText() or nil, on.blocked, it.name)
		eq(H.visible(row.gift), on.gift ~= nil, it.name)
	end
	done(p)
end)

test("v3 customers screen: 'Blocked' that does not fit beside a long name stands under the last ride, before the note", function()
	local p = open({ list = { { name = "Constantinex-Everlook", rides = 125, place = "Light's Hope Chapel", blocked = "didn't pay", note = "Asked about the raid on Thursday night and pays for everybody." } } })
	local row = p.page.pool.list[1]
	local badge, sub, note = H.rect(row.blocked), H.rect(row.sub), H.rect(row.words)
	ok(badge.b + badge.h <= sub.b + 0.5, "under the last ride")
	ok(note.b + note.h <= badge.b + 0.5, "and the note under it")
	done(p)
end)

test("v3 customers screen: wide - the card begins as high as the search box, with a count under the heading and without; with nobody its words stand in the middle", function()
	for _, list in ipairs({ three(), {} }) do
		local p = open({ list = list, wide = true })
		local card, search = H.rect(p.Mod.side.frame), H.rect(p.page.search)
		ok(math.abs(card.b + card.h - search.b - search.h) <= 0.75, ("%d customers: the card's top %.1f, the box's %.1f"):format(#list, card.b + card.h, search.b + search.h))
		if #list == 0 then
			local x, y = mid(card.l and p.Mod.side.none)
			ok(math.abs(x - card.l - card.w / 2) <= 1 and math.abs(y - card.b - card.h / 2) <= 1, "in the middle")
			eq(p.Mod.side.none:GetJustifyH(), "CENTER")
			ok(p.Mod.side.none:GetWidth() <= card.w - 24 and p.Mod.side.none:GetWidth() > card.w / 2, "inside the card, and on more lines when it is longer")
		end
		done(p)
	end
end)

test("v3 customers screen: the facts of a record break only between two of them, and no line ends in a dot", function()
	local p = open({ list = { { name = DAN, rides = 14, copper = 6500, note = "Tips well", gift = true } }, wide = true })
	local whole, said = p.Mod.side.wuberShown.facts, p.Mod.side.facts:GetText()
	ok(said:find("\n", 1, true), "control: they take more than one line: " .. said)
	eq((said:gsub("\n", " · ")), whole, "the same words")
	for line in said:gmatch("[^\n]+") do ok(p.W.Theme.FitWidth(p.Mod.side.facts, line) <= p.Mod.side.facts:GetWidth() + 0.5, "it fits: " .. line) end
	done(p)
end)

test("v3 customers screen: Block alone on the sheet is as wide as the box over it; beside 'Gift ride' both fill the line", function()
	for _, gifted in ipairs({ true, false }) do
		local p = open({ list = { { name = DAN, rides = 2, gift = gifted, state = not gifted and "joined" or nil } }, sheet = DAN })
		local field, block = H.rect(p.sheet.field), H.rect(p.sheet.block)
		eq(p.sheet.gift:IsShown(), not gifted, "control: the gift")
		local last = gifted and block or H.rect(p.sheet.gift)
		ok(math.abs(block.l - field.l) <= 1 and math.abs(last.l + last.w - field.l - field.w) <= 1, "from edge to edge")
		done(p)
	end
end)

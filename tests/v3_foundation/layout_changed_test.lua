-- tests/v3_foundation/layout_changed_test.lua: the redraw rule (Theme/Stack.lua): T.Changed and T.Forget.
-- What a part shows, and what a click on it carries, is the copy T.Changed keeps. A change it does not see leaves an old
-- price or driver on screen, a table it does not copy lets the next redraw change what a click means.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local allocKB = dofile(T.dir .. "/lib/alloc.lua")(H)

local function world()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	return w, c.W, c.W.Theme
end

local FIELDS = { "key", "name", "price", "note", "offer", "chips" }
local function data()
	return { key = "a-1", name = "Bob", price = 5, offer = { label = "Request", act = "ask", arg = { key = "a-1", price = 5 } },
		chips = { { id = "hour", text = "HOUR", tone = "gold" }, { id = "raid", text = "Raid", icon = "skull" } } }
end

test("v3 layout: T.Changed is true at the first draw and for each field that differs, false when nothing did", function()
	local w, _, Th = world()
	local part, d = {}, data()
	eq(Th.Changed(part, d, FIELDS), true, "never drawn")
	eq(Th.Changed(part, d, FIELDS), false, "the same table")
	eq(Th.Changed(part, data(), FIELDS), false, "other tables with the same in them")
	for _, change in ipairs({
		{ "price", function(x) x.price = 6 end }, { "note", function(x) x.note = "late" end },
		{ "the offer's words", function(x) x.offer.label = "Ask" end }, { "the offer's small line", function(x) x.offer.foot = "5g" end },
		{ "the offer's action", function(x) x.offer.act = "book" end }, { "why it is off", function(x) x.offer.off = "In a fight" end },
		{ "its tooltip", function(x) x.offer.tip = "tip" end }, { "a second click", function(x) x.offer.sure = "Sure?" end },
		-- (what the controls read of an offer too: Theme/Widgets.lua b:Offer, Theme/Forms.lua)
		{ "its tooltip's own title", function(x) x.offer.tipTitle = "Places right now" end }, { "the same by its short name", function(x) x.offer.title = "Places" end },
		{ "how strong it looks", function(x) x.offer.style = "danger" end }, { "a switch that is on", function(x) x.offer.on = true end },
		{ "a value its click carries", function(x) x.offer.arg.price = 6 end }, { "a value more in it", function(x) x.offer.arg.max = 9 end },
		{ "a value less in it", function(x) x.offer.arg.price = nil end }, { "a plain arg", function(x) x.offer.arg = "a-1" end },
		{ "no offer", function(x) x.offer = nil end }, { "a chip's words", function(x) x.chips[2].text = "Boss" end },
		{ "a chip's tone", function(x) x.chips[1].tone = nil end }, { "a chip more", function(x) x.chips[3] = { id = "new" } end },
		{ "a chip less", function(x) x.chips[2] = nil end }, { "no chips", function(x) x.chips = {} end },
		{ "the chips' order", function(x) x.chips[1], x.chips[2] = x.chips[2], x.chips[1] end },
	}) do
		local x = data()
		change[2](x)
		eq(Th.Changed(part, x, FIELDS), true, change[1])
		eq(Th.Changed(part, x, FIELDS), false, change[1] .. ", drawn")
		eq(Th.Changed(part, data(), FIELDS), true, change[1] .. ", back again")
		eq(Th.Changed(part, data(), FIELDS), false, change[1] .. ", back again and drawn")
	end
	T.clean(w)
end)

test("v3 layout: nil and false are values of their own for T.Changed, and not-a-number equals itself", function()
	local w, _, Th = world()
	local part, F = {}, { "v" }
	Th.Changed(part, {}, F)
	eq(Th.Changed(part, {}, F), false, "nil stays nil")
	eq(Th.Changed(part, { v = false }, F), true, "nil to false")
	eq(Th.Changed(part, { v = false }, F), false, "false stays false")
	eq(Th.Changed(part, {}, F), true, "false to nil")
	eq(rawget(part.wuberShown, "v"), nil, "and nil is what it shows")
	eq(Th.Changed(part, { v = 0 / 0 }, F), true, "not a number")
	eq(Th.Changed(part, { v = 0 / 0 }, F), false, "a part must not be painted for ever because of it")
	T.clean(w)
end)

test("v3 layout: part.wuberShown is a copy: a table filled again never changes what a click carries", function()
	local w, _, Th = world()
	local part, d = {}, data()
	Th.Changed(part, d, FIELDS)
	local shown = part.wuberShown
	ok(shown.offer ~= d.offer and shown.offer.arg ~= d.offer.arg and shown.chips ~= d.chips and shown.chips[1] ~= d.chips[1], "copies")
	-- the redraw's table is used again for the next driver, before anything is drawn
	d.key, d.offer.label, d.offer.arg.key, d.offer.arg.price, d.chips[1].text = "b-2", "Book", "b-2", 99, "x"
	eq(shown.key .. shown.offer.label .. shown.offer.arg.key .. shown.offer.arg.price .. shown.chips[1].text, "a-1Requesta-15HOUR", "still the first one")
	eq(Th.Changed(part, d, FIELDS), true, "now it is drawn")
	eq(part.wuberShown, shown, "the same table")
	eq(shown.key .. shown.offer.arg.key .. shown.offer.arg.price .. shown.chips[1].text, "b-2b-299x", "the second one")
	T.clean(w)
end)

test("v3 layout: T.Changed refuses a table that is no offer and no list of chips, and keeps nothing then", function()
	local w, _, Th = world()
	local part = {}
	Th.Changed(part, data(), FIELDS)
	for why, bad in pairs({
		["a plain table"] = { price = 7, chips = { gold = 5 } },
		["a list of numbers"] = { price = 7, chips = { 1, 2 } },
		["a chip with a strange field"] = { price = 7, chips = { { id = "a", colour = "red" } } },
		["an offer with a strange field"] = { price = 7, offer = { label = "a", fn = 1 } },
		["an offer with a table deep in it"] = { price = 7, offer = { label = "a", arg = { d = {} } } },
		["a list with a hole"] = { price = 7, chips = { { id = "a" }, [3] = { id = "b" } } },
	}) do
		local went, err = pcall(Th.Changed, part, bad, FIELDS)
		eq(went, false, why .. " is an error")
		ok(tostring(err):find("T.Changed: chips", 1, true) or tostring(err):find("T.Changed: offer", 1, true), why .. ": it names the field: " .. tostring(err))
		eq(part.wuberShown.price, 5, why .. ": the price is still the one drawn")
		eq(part.wuberShown.offer.label, "Request", why .. ": and so is the offer")
	end
	eq(Th.Changed(part, data(), FIELDS), false, "and nothing was forgotten")
	T.clean(w)
end)

test("v3 layout: T.Forget, a theme, a font that arrives and another size each make T.Changed true once, for every list of fields", function()
	local w, W, Th = world()
	local part, A, B = {}, { "name" }, { "price" }
	local function both(d) return Th.Changed(part, d, A), Th.Changed(part, d, B) end
	local d = data()
	Th.Forget(part) -- (never drawn: nothing to forget)
	both(d)
	local function once(why)
		local a, b = both(d)
		ok(a and b, why .. ": drawn again")
		a, b = both(d)
		ok(not a and not b, why .. ": once")
	end
	local a, b = both(d)
	ok(not a and not b, "nothing changed")
	Th.Forget(part)
	once("T.Forget")
	eq(part.wuberShown.name, "Bob", "what it showed is still known")
	Th.ApplyTheme("daylight", true)
	once("a theme")
	W.Fire("FONT_READY")
	once("the font")
	W.Fire("TEXT_SCALE")
	once("the size")
	a = Th.Changed(part, { name = "Al", price = 5 }, A)
	b = Th.Changed(part, { name = "Al", price = 5 }, B)
	ok(a and not b, "one list's change is not the other's")
	T.clean(w)
end)

test("v3 layout: a part may be drawn again from what it shows: part.wuberShown, or an offer out of it, loses nothing", function()
	local w, _, Th = world()
	local part = {}
	Th.Changed(part, data(), FIELDS)
	local function whole(why)
		local s = part.wuberShown
		eq(s.offer.label .. " " .. s.offer.act .. " " .. tostring(s.offer.arg.key) .. " " .. tostring(s.offer.arg.price), "Request ask a-1 5", why .. ": the offer")
		eq(#s.chips .. " " .. s.chips[1].text .. " " .. s.chips[2].text, "2 HOUR Raid", why .. ": the chips")
	end
	Th.Forget(part)
	eq(Th.Changed(part, part.wuberShown, FIELDS), true, "forgotten: painted")
	whole("after T.Forget")
	-- the usual handler of a theme: the page is painted from what it shows
	local painted = 0
	Th.OnTheme(part, function() if Th.Changed(part, part.wuberShown, FIELDS) then painted = painted + 1 end end)
	Th.ApplyTheme("daylight", true)
	ok(painted > 0, "a theme: painted")
	whole("after a theme")
	eq(Th.Changed(part, { key = "a-1", name = "Al", price = 5, offer = part.wuberShown.offer, chips = part.wuberShown.chips }, FIELDS), true, "another name")
	whole("with the drawn offer and chips in the data")
	eq(Th.Changed(part, { offer = { label = "Request", act = "ask", foot = "5g", arg = part.wuberShown.offer.arg }, chips = part.wuberShown.chips }, FIELDS), true, "a small line more")
	whole("with only the drawn arg in the data")
	T.clean(w)
end)

test("v3 layout: what a click handed on stays what it was when the part is drawn for somebody else", function()
	local w, _, Th = world()
	local row, d = {}, data()
	d.offer.arg = { key = "Bob", price = 5 }
	Th.Changed(row, d, FIELDS)
	local opened = row.wuberShown.offer.arg -- (a row's click opens a page with it, and the page keeps it)
	d.offer.label = "Ask"
	Th.Changed(row, d, FIELDS)
	eq(row.wuberShown.offer.arg, opened, "another label: no new table")
	d.offer.arg.key, d.offer.arg.price = "Ann", 90
	eq(Th.Changed(row, d, FIELDS), true, "the list is drawn again")
	eq(row.wuberShown.offer.arg.key .. row.wuberShown.offer.arg.price, "Ann90", "the row is Ann's")
	eq(opened.key .. opened.price, "Bob5", "the page that was opened is still Bob's")
	T.clean(w)
end)

test("v3 layout: T.Changed makes no table after the first call, changed or not, but one for an arg that is another", function()
	local w, _, Th = world()
	local part, a, b = {}, data(), data()
	b.name, b.offer.label, b.offer.off, b.chips[1].text = "Al", "Ask", "In a fight", "VIP"
	b.chips[2] = nil
	Th.Changed(part, a, FIELDS)
	Th.Changed(part, b, FIELDS)
	Th.Changed(part, a, FIELDS)
	local kb = allocKB(function()
		for _ = 1, 200 do Th.Changed(part, a, FIELDS) end
	end)
	ok(kb < 0.5, "200 calls with nothing changed left " .. kb .. " KB")
	local function turns()
		for _ = 1, 100 do
			Th.Changed(part, b, FIELDS)
			Th.Changed(part, a, FIELDS)
		end
	end
	kb = allocKB(turns)
	ok(kb < 0.5, "200 changes left " .. kb .. " KB")
	b.offer.arg.price = 7
	kb = allocKB(turns)
	ok(kb < 200 * 0.25, "200 other args left " .. kb .. " KB: one small table each")
	T.clean(w)
end)

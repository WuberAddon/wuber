-- Version 3, Messages and Blocked as a driver uses them: every click is a click on the drawn button. What the pages say in each state is
-- checked in data_test, how it looks in tests/gallery/screens/messages*.lua. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function open(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.db.advanced = not o.simple
	W.db.coach, W.db.sizeAsked, W.Char().wizard = true, true, true
	for kind, words in pairs(o.own or {}) do W.Drive.SetTemplate(kind, words) end
	for i, name in ipairs(o.blocked or {}) do W.Drive.db.blocklist[name:lower()] = { name = name, reason = "didn't pay", at = a.env.time() - i * 1000 } end
	a.wide = o.wide == true
	W.db.fold = not o.wide and { v = 1, pages = {}, narrow = true } or nil
	T.openDrive(a)
	W.UI.Fold.Apply()
	w:advance(1)
	W.Driver.ShowScreen(o.page or "messages", o.arg)
	w:advance(1.5)
	return w, a, W, W.Drive, W.Driver.ui.subs[o.page or "messages"]
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function row(v, kind) -- scrolled into view, as a player does
	for i, r in ipairs(v.rows) do
		if r.id == kind then
			if H.visible(v.cards) then v.cards.scroll:ScrollTo(v.spans[i].top, true) end
			return r
		end
	end
end
local function chip(v, code) for _, b in ipairs(v.editor.chips) do if b.code == code then return b end end end
local function typed(v, words)
	v.editor.field.edit:SetText(words)
	H.state[v.editor.field.edit].scripts.OnTextChanged(v.editor.field.edit, true)
end
local function preview(v) return v.editor.prev:GetText() end

test("v3 messages page: a driver opens a message, writes it, sees it as it will go out, and saves it", function()
	local w, a, _, DR, v = open()
	a:clickOn(row(v, "greet")) w:advance(1)
	eq(v.title:GetText(), "Greeting") ok(not H.visible(v.cards), "the list has gone")
	eq(v.editor.field:Text(), DR.OwnTemplate("greet", { name = "Dan", key = "dan" })) -- (3.0.0: Wuber's own words name who is paid once that is known)
	ok(v.editor.field:Text():find("{payto}", 1, true), "it says whom to pay: " .. v.editor.field:Text())
	typed(v, "Hop in, {name}!")
	eq(preview(v), "Hop in, Dan!")
	eq(v.editor.meter:GetText(), "12 / 190")
	eq(DR.db.templates.greet, nil, "nothing is saved by typing")
	a:clickOn(v.editor.save) w:advance(1)
	eq(DR.db.templates.greet, "Hop in, {name}!") eq(v.title:GetText(), "Messages") ok(H.visible(v.cards), "back on the list")
	ok(not H.visible(v.editor.save) and not H.visible(v.editor.reset))
	done(w)
end)

test("v3 messages page: every chip can be reached and puts its word in the box, narrow and wide", function()
	for _, wide in ipairs({ false, true }) do
		local w, a, _, _, v = open({ arg = "greet", wide = wide })
		eq(#v.editor.chips, 13)
		for _, b in ipairs(v.editor.chips) do
			typed(v, "Hi ") w:advance(0.1)
			v.editor:Reveal(b) w:advance(1)
			a:clickOn(b) w:advance(0.1)
			eq(v.editor.field:Text(), "Hi " .. b.code)
		end
		done(w)
	end
end)

test("v3 messages page: nothing on it whispers", function()
	local w, a, _, _, v = open({ own = { greet = "Mine" } })
	local sent = {}
	local send = a.env.SendChatMessage
	a.env.SendChatMessage = function(...) sent[#sent + 1] = (...) return send and send(...) end
	a:clickOn(row(v, "greet")) w:advance(1)
	typed(v, "Hello {name}") a:clickOn(v.editor.save) w:advance(1)
	a:clickOn(row(v, "advert")) w:advance(1) a:clickOn(v.editor.save) w:advance(1)
	a:clickOn(row(v, "greet")) w:advance(1) a:clickOn(v.editor.reset) w:advance(5)
	eq(#sent, 0, "first: " .. tostring(sent[1]))
	done(w)
end)

test("v3 messages page: a double click on a message presses nothing in the editor that slid under the mouse", function()
	local w, a, W, DR, v = open({ own = { greet = "Mine", thanks = "Mine too", busy = "And mine" } })
	for _, kind in ipairs({ "greet", "price", "offer", "next", "pay", "thanks", "tip", "short", "busy" }) do
		local r = row(v, kind)
		local at = H.rect(r)
		a:clickOn(r) w:advance(0.2)
		-- the second click falls on whatever stands there now: every part of the editor that takes one is tried
		for _, part in ipairs({ v.editor.reset, v.editor.save, chip(v, "{name}") }) do if H.visible(part) then a:clickOn(part) end end
		if v.editor.auto:IsShown() then W.UI.Act(W.Mod("UI.Driver.Messages"), "byItself", { kind = kind, on = true }) end
		w:advance(1)
		eq(v.kind, kind, "still open: " .. kind .. " at " .. math.floor(at.b))
		eq(v.editor.field:Text(), DR.db.templates[kind] or DR.OwnTemplate(kind, { name = "Dan", key = "dan" }), "no word was put in")
		eq(DR.LineOn(kind), false)
		a:clickOn(v.back) w:advance(1)
	end
	eq(DR.db.templates.greet, "Mine") eq(DR.db.templates.thanks, "Mine too") eq(DR.db.templates.busy, "And mine")
	done(w)
end)

test("v3 messages page: a double click on Save does not open the message that came under it", function()
	local w, a, _, DR, v = open()
	a:clickOn(row(v, "thanks")) w:advance(1)
	typed(v, "Ta {name}")
	local at = H.rect(v.editor.save)
	a:clickOn(v.editor.save) w:advance(0.2)
	for _, r in ipairs(v.rows) do
		local b = H.visible(r) and H.rect(r)
		if b and b.b < at.b + at.h and b.b + b.h > at.b and b.b > at.b - 20 then a:clickOn(r) end
	end
	w:advance(0.1)
	eq(v.kind, nil, "the list") eq(DR.db.templates.thanks, "Ta {name}")
	w:advance(1)
	a:clickOn(row(v, "greet")) w:advance(1)
	eq(v.kind, "greet", "a click a moment later opens it")
	done(w)
end)

test("v3 messages page: Reset asks nothing and can be undone with one click", function()
	local own = "Cheers {name}, mind the {dest} guards"
	local w, a, W, DR, v = open({ own = { thanks = own } })
	a:clickOn(row(v, "thanks")) w:advance(1)
	eq(v.editor.field:Text(), own)
	local undo
	W.UI.UndoToast = function(_, fn) undo = fn end
	a:clickOn(v.editor.reset) w:advance(1)
	eq(DR.db.templates.thanks, nil) eq(v.editor.field:Text(), DR.TEMPLATES.thanks)
	undo() w:advance(0.5)
	eq(DR.db.templates.thanks, own) eq(v.editor.field:Text(), own)
	done(w)
end)

test("v3 messages page: a chip goes in where the cursor is; a full box takes no more and loses nothing", function()
	local w, a, _, _, v = open()
	a:clickOn(row(v, "greet")) w:advance(1)
	typed(v, "")
	v.editor:Reveal(chip(v, "{price}")) w:advance(1)
	a:clickOn(chip(v, "{price}")) w:advance(0.2)
	eq(v.editor.field:Text(), "{price}") ok(preview(v) ~= "{price}" and #preview(v) > 0, preview(v))
	local full = ("abcd "):rep(50)
	typed(v, full)
	a:clickOn(chip(v, "{price}")) w:advance(0.2)
	eq(v.editor.field:Text(), full, "250 letters and 7 more are too many")
	done(w)
end)

test("v3 messages page: refused words keep Save off and say why; a Save the engine refuses keeps the words", function()
	local w, a, _, DR, v = open()
	a:clickOn(row(v, "offer")) w:advance(1)
	typed(v, "see www.example.com") w:advance(0.2)
	ok(H.visible(v.editor.why)) ok(v.editor.save.inactive)
	a:clickOn(v.editor.save) w:advance(1)
	eq(DR.db.templates.offer, nil) eq(v.kind, "offer")
	local long = ("your summon is on its way "):rep(9)
	typed(v, long) w:advance(0.2)
	a:clickOn(v.editor.save) w:advance(1)
	eq(DR.db.templates.offer, nil) eq(v.editor.field:Text(), long)
	ok(v.editor.why:GetText():find("Not saved: ", 1, true) and H.visible(v.editor.why), "it says why")
	typed(v, "short") w:advance(0.2)
	ok(not v.editor.why:IsShown())
	done(w)
end)

test("v3 messages page: the switch turns the message on and off, and a refresh of the page moves nothing", function()
	local w, a, W, DR, v = open()
	a:clickOn(row(v, "pay")) w:advance(1)
	v.editor:Reveal(v.editor.auto) w:advance(1)
	a:clickOn(v.editor.auto.toggle) w:advance(0.5)
	eq(DR.LineOn("pay"), true)
	a:clickOn(v.editor.auto.toggle) w:advance(0.5)
	eq(DR.LineOn("pay"), false)
	typed(v, "Half a sent")
	local off = v.scroll.offset
	W.Driver.Refresh(true) w:advance(3)
	eq(v.editor.field:Text(), "Half a sent", "what is typed stays") eq(v.scroll.offset, off)
	done(w)
end)

test("v3 messages page: wide, list and editor side by side; half a sentence survives folding both ways", function()
	local w, a, W, _, v = open({ wide = true })
	ok(v.isWide(), "the window has unfolded")
	ok(H.visible(v.cards) and H.visible(v.editor.field), "both show")
	eq(v.kind, "greet") eq(v.title:GetText(), "Messages") eq(v.editor.title:GetText(), "Greeting")
	a:clickOn(row(v, "thanks")) w:advance(0.1)
	a:clickOn(row(v, "price")) w:advance(0.5)
	eq(v.kind, "price") eq(row(v, "price").picked, true) eq(row(v, "thanks").picked, false)
	typed(v, "It costs {pri")
	W.db.fold = { v = 1, pages = {}, narrow = true }
	W.UI.Fold.Apply() w:advance(1)
	ok(not v.isWide()) eq(v.editor.field:Text(), "It costs {pri") eq(v.title:GetText(), "Price") ok(not H.visible(v.cards))
	W.db.fold = nil
	W.UI.Fold.Apply() w:advance(1)
	ok(v.isWide()) eq(v.editor.field:Text(), "It costs {pri") ok(H.visible(v.cards) and H.visible(v.editor.save))
	done(w)
end)

test("v3 messages page: Simple mode has the advert alone, and Back and Save leave it", function()
	local w, a, W, _, v = open({ simple = true, arg = "advert" })
	eq(v.title:GetText(), "My advert line")
	a:clickOn(v.back) w:advance(1)
	eq(W.Driver.CurrentScreen(), "console")
	W.Driver.ShowScreen("messages", "advert") w:advance(1)
	a:clickOn(v.editor.save) w:advance(1)
	eq(W.Driver.CurrentScreen(), "console")
	done(w)
end)

-- (a one-word name is the first word of other names: Unblock once let all of those go too)
test("v3 blocked page: Unblock beside a one-word name lets that player go alone; a crew window's word too; a first name typed frees all", function()
	local w, a, W, DR, v = open({ page = "blocked", blocked = { "Mia", "Mia Runner", "Mia Stone", "Eve Night" } })
	local list = DR.db.blocklist
	a:clickOn(v.rows:Row("mia").btn)
	w:advance(1)
	ok(not list["mia"], "Mia is free")
	ok(list["mia runner"] and list["mia stone"] and list["eve night"], "nobody else is")
	eq(DR.Unblacklist("mia", true), 0, "a crew window frees Mia: nobody here has that name")
	ok(list["mia runner"] and list["mia stone"], "and nobody else goes")
	eq(DR.Unblacklist("Mia"), 2, "typed into the command, a first name nobody has: all who start with it, as before")
	ok(not list["mia runner"] and not list["mia stone"] and list["eve night"])
	done(w)
end)

test("v3 blocked page: a double click on Unblock lets one player go, not the next one too", function()
	local w, a, W, DR, v = open({ page = "blocked", blocked = { "Dan Rider", "Eve Night", "Cal Brown" } })
	eq(v.small:GetText(), "3 players")
	local r = v.rows:Row("dan rider")
	eq(r.name:GetText(), "Dan Rider")
	a:clickOn(r.btn) w:advance(0.2)
	eq(DR.BlockEntry("dan rider"), nil)
	a:clickOn(v.rows:Row("eve night").btn) w:advance(0.2)
	ok(DR.BlockEntry("eve night"), "the second click of the two")
	w:advance(1)
	a:clickOn(v.rows:Row("eve night").btn) w:advance(1)
	eq(DR.BlockEntry("eve night"), nil) ok(DR.BlockEntry("cal brown"))
	-- somebody is blocked just now and comes in over the row under the mouse
	W.Drive.Blacklist("Bad Rider", "rude") W.Driver.Refresh(true) w:advance(0.3)
	ok(v.rows:Row("bad rider"), "the new one is listed")
	a:clickOn(v.rows:Row("bad rider").btn) w:advance(0.1)
	ok(DR.BlockEntry("bad rider"), "a click meant for the row that stood there does nothing")
	w:advance(0.5)
	a:clickOn(v.back) w:advance(1)
	eq(W.Driver.CurrentScreen(), "console")
	-- and the click that opened the page presses nothing on it
	W.Driver.ShowScreen("blocked") w:advance(0.3)
	a:clickOn(v.rows:Row("cal brown").btn) w:advance(0.1)
	ok(DR.BlockEntry("cal brown"))
	done(w)
end)

test("v3 blocked page: search, no hit, nobody left; the box stays where it is", function()
	local w, a, _, DR, v = open({ page = "blocked", blocked = { "Dan Rider", "Eve Night" } })
	local box = v.search.edit
	local at = H.rect(v.search).b
	box:SetText("eve") H.state[box].scripts.OnTextChanged(box, true) w:advance(0.5)
	eq(#v.rows.order, 1) eq(v.rows.order[1].name:GetText(), "Eve Night")
	box:SetText("zed") H.state[box].scripts.OnTextChanged(box, true) w:advance(0.5)
	ok(H.visible(v.noMatch) and not H.visible(v.hold)) eq(H.rect(v.search).b, at)
	box:SetText("") H.state[box].scripts.OnTextChanged(box, true) w:advance(0.5)
	a:clickOn(v.rows:Row("dan rider").btn) w:advance(1)
	a:clickOn(v.rows:Row("eve night").btn) w:advance(1)
	ok(H.visible(v.empty)) eq(v.empty.title:GetText(), "Nobody blocked")
	eq(next(DR.db.blocklist), nil)
	done(w)
end)

test("v3 messages page: wide, the editor's card begins as high as the first card of the list", function()
	local w, _, W, _, v = open({ arg = "greet", wide = true })
	local card = v.editor:GetParent()
	local column = card
	while column and not (column.ScrollTo and column.max) do column = column:GetParent() end
	card = column:GetParent():GetParent():GetParent()
	local a, b = H.rect(card), H.rect(v.cards)
	ok(math.abs(a.b + a.h - b.b - b.h) <= 0.6, ("the card's top %.1f, the list's %.1f"):format(a.b + a.h, b.b + b.h))
	done(w)
end)

test("v3 messages page: scrolled to its end, the advert's note has room under its last line", function()
	local w, _, _, _, v = open({ arg = "advert" })
	local e, scroll = v.editor, v.column.scroll
	scroll:ScrollTo(scroll.max, true) w:advance(0.5)
	ok(H.visible(e.tip), "it is there")
	local tip, page = H.rect(e.tip), H.rect(scroll)
	ok(tip.b >= page.b + 4, ("%.1f under it"):format(tip.b - page.b))
	done(w)
end)

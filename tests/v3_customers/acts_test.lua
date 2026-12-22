-- Version 3, UI.Driver.Customers: Mod.Acts, what each named click does and when it refuses because the drawing is out of
-- date. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local DAN, EVE = "Dan Rider", "Eve Night"

local function rider(name, o)
	local c = { name = name, key = name:lower(), state = "lead", source = "whisper", at = 0, price = 5000, paid = 0, order = 1 }
	for k, v in pairs(o or {}) do c[k] = v end
	return c
end

-- a driver; o.queue = the riders in the queue, o.window = the Drive page is open. toasts: every toast's words, in order.
local function driver(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	local cs = o.queue or {}
	DR.Sorted = function() return cs end
	DR.customers = {}
	for _, c in ipairs(cs) do DR.customers[c.key] = c end
	if o.window then
		DR.IsOpen = function() return true end
		T.openDrive(a)
		W.UI.ShowDrive("console")
		w:advance(1)
	end
	local toasts, real = {}, W.UI.Toast
	W.UI.Toast = function(text, ...)
		toasts[#toasts + 1] = text
		return real(text, ...)
	end
	return { w = w, a = a, W = W, DR = DR, Mod = W.Mod("UI.Driver.Customers"), toasts = toasts,
		last = function() return toasts[#toasts] end }
end

local function ride(p, name, ago)
	local l = p.DR.Log()
	l.rides[#l.rides + 1] = table.concat({ p.a.env.time() - ago, 5000, name, "Orgrimmar", "t", 5000 }, ",")
end

-- what the player does: types in the box, clicks the offer as it was drawn
local function open(p, name)
	p.Mod.Acts.enter({ view = "note", name = name })
	return p.Mod.Data(p.Mod.Kept.note)
end
local function typed(p, name, text) return p.Mod.Acts.type({ view = "note", name = name, text = text }) end
local function click(p, offer) return p.Mod.Acts[offer.act](offer.arg) end
local function sheet(p) return p.Mod.Data(p.Mod.Kept.note) end

test("v3 customers acts: Save keeps the note, says Saved, and the sheet is over a moment later", function()
	local p = driver()
	open(p, DAN)
	eq(typed(p, DAN, "Likes  the zeppelin"), true)
	eq(sheet(p).box.text, "Likes  the zeppelin")
	local done, how = click(p, sheet(p).save)
	eq(done, true) eq(how, "saved")
	eq(p.DR.BookEntry(DAN).note, "Likes the zeppelin") eq(p.last(), "Note saved for Dan")
	local d = sheet(p)
	eq(d.save.label, "Saved") eq(d.box.text, "Likes the zeppelin", "the box shows what was kept") eq(d.over, false)
	p.w:advance(1.4)
	eq(sheet(p).over, true, "the sheet closes itself")
	p.w:advance(1)
	eq(sheet(p).save.label, "Save", "after two seconds")
	T.clean(p.w)
end)

test("v3 customers acts: typing after Save, or the sheet opened for someone else, stops the closing", function()
	local p = driver()
	open(p, DAN)
	typed(p, DAN, "one")
	click(p, sheet(p).save)
	typed(p, DAN, "one two")
	p.w:advance(3)
	eq(sheet(p).over, false) eq(sheet(p).box.text, "one two", "the new words are still there")
	click(p, sheet(p).save)
	open(p, EVE)
	p.w:advance(3)
	eq(sheet(p).over, false, "Eve's sheet stays open") eq(sheet(p).box.text, "")
	T.clean(p.w)
end)

test("v3 customers acts: Save tells the truth: nothing to save, no change", function()
	local p = driver()
	local done, how = click(p, open(p, DAN).save)
	eq(done, false) eq(how, "empty") eq(p.last(), "Nothing to save: the note is empty") eq(sheet(p).over, false)
	eq(p.DR.BookEntry(DAN), nil, "nothing written")
	p.DR.SetNote(DAN, "regular")
	done, how = click(p, sheet(p).save)
	eq(done, false) eq(how, "same") eq(p.last(), "No changes to save") eq(sheet(p).over, true)
	T.clean(p.w)
end)

test("v3 customers acts: an emptied box removes the note only on Remove note?", function()
	local p = driver()
	p.DR.SetNote(DAN, "regular")
	local first = open(p, DAN).save
	typed(p, DAN, "")
	local done, how = click(p, sheet(p).save)
	eq(done, false) eq(how, "ask") eq(p.DR.BookEntry(DAN).note, "regular")
	eq(p.last(), "The box is empty: click again to remove the note for Dan")
	local ask = sheet(p).save
	eq(ask.label, "Remove note?")
	-- a second click on a button still drawn as Save does not remove it
	done, how = p.Mod.Acts.save({ view = "note", name = DAN })
	eq(how, "ask") eq(p.DR.BookEntry(DAN).note, "regular") eq(first.act, "save")
	-- it stops asking by itself after 5 seconds, and a late click only asks again
	p.w:advance(5.5)
	eq(sheet(p).save.label, "Save")
	done, how = click(p, ask)
	eq(how, "ask") eq(p.DR.BookEntry(DAN).note, "regular")
	done, how = click(p, sheet(p).save)
	eq(done, true) eq(how, "removed") eq(p.DR.BookEntry(DAN).note, nil)
	eq(p.last(), "Note removed for Dan") eq(sheet(p).over, true)
	T.clean(p.w)
end)

test("v3 customers acts: the box holds 200 bytes, cut at a whole letter", function()
	local p = driver()
	open(p, DAN)
	typed(p, DAN, ("a"):rep(199) .. "\195\169\195\169")
	eq(sheet(p).box.text, ("a"):rep(199), "half a letter is never kept")
	typed(p, DAN, ("a"):rep(198) .. "\195\169\195\169")
	eq(#sheet(p).box.text, 200)
	T.clean(p.w)
end)

test("v3 customers acts: the typing of one rider is never saved for another", function()
	local p = driver()
	ride(p, DAN, 600)
	ride(p, EVE, 900)
	p.DR.SetNote(EVE, "quiet")
	local A = p.Mod.Acts
	A.enter({ view = "customers" })
	A.wide(true)
	A.type({ view = "customers", name = DAN, text = "for Dan" })
	A.pick(EVE)
	local d = p.Mod.Data(p.Mod.Kept.customers)
	eq(d.side.name, EVE) eq(d.side.box.text, "quiet")
	local _, how = click(p, d.side.save)
	eq(how, "same") eq(p.DR.BookEntry(EVE).note, "quiet") eq(p.DR.BookEntry(DAN), nil)
	eq(p.Mod.Data(p.Mod.Kept.customers).side.over, false, "the pane has no sheet to close")
	T.clean(p.w)
end)

-- as the page draws itself: the customer it shows by default is kept (the drawing runs the act with d.keep)
local function page(p)
	local m = p.Mod.Kept.customers
	local d = p.Mod.Data(m)
	if d.keep then
		eq(p.Mod.Acts.keep(d.keep), true)
		d = p.Mod.Data(m)
		eq(d.keep, nil, "kept: asked for once")
	end
	return d
end

test("v3 customers acts: the customer shown by default stays when another rider pays, and so does the typing", function()
	local p = driver()
	local A = p.Mod.Acts
	A.enter({ view = "customers" })
	A.wide(true)
	eq(page(p).keep, nil, "nobody to keep")
	ride(p, DAN, 600)
	eq(page(p).side.name, DAN, "the first one, by default")
	ride(p, EVE, 60)
	local d = page(p)
	eq(d.rows[1].name, EVE) eq(d.side.name, DAN, "the pane does not jump") eq(d.rows[2].picked, true)
	-- found by a search, and still there after it
	A.search("eve")
	eq(page(p).side.name, EVE)
	A.search("")
	ride(p, DAN, 30)
	eq(page(p).side.name, EVE)
	T.clean(p.w)
end)

test("v3 customers acts: the first letter typed keeps the pane on that rider, whatever the drawing did", function()
	local p = driver()
	local A = p.Mod.Acts
	ride(p, DAN, 600)
	A.enter({ view = "customers" })
	A.wide(true)
	local d = p.Mod.Data(p.Mod.Kept.customers)
	A.type({ view = "customers", name = d.side.name, text = "note about Dan" })
	ride(p, EVE, 60)
	d = p.Mod.Data(p.Mod.Kept.customers)
	eq(d.side.name, DAN) eq(d.side.box.text, "note about Dan") eq(d.side.save.arg.name, DAN)
	eq(d.side.box.id, "dan rider", "whose words the box holds")
	A.type({ view = "customers", name = d.side.name, text = "note about Dan!" })
	eq(click(p, p.Mod.Data(p.Mod.Kept.customers).side.save), true)
	eq(p.DR.BookEntry(DAN).note, "note about Dan!") eq(p.DR.BookEntry(EVE), nil, "nothing for the other rider")
	T.clean(p.w)
end)

test("v3 customers acts: the page keeps its search and its pick when it is opened again", function()
	local p = driver()
	ride(p, DAN, 600)
	ride(p, EVE, 900)
	local A = p.Mod.Acts
	A.enter({ view = "customers" })
	A.wide(true)
	A.search("e")
	A.pick(EVE)
	A.enter({ view = "customers" })
	local d = p.Mod.Data(p.Mod.Kept.customers)
	eq(d.search.text, "e") eq(d.side.name, EVE)
	A.search("")
	eq(p.Mod.Data(p.Mod.Kept.customers).search.text, "")
	T.clean(p.w)
end)

test("v3 customers acts: the Gifted stamp, once; it refuses when it would take a fare off that was not there when drawn", function()
	local p = driver()
	local drawn = open(p, DAN).gift
	p.DR.customers["dan rider"] = rider(DAN, { state = "joined" })
	local done, why = click(p, drawn)
	eq(done, false) eq(why, "changed") eq(p.DR.BookEntry(DAN), nil) eq(p.DR.customers["dan rider"].gifted, nil)
	eq(click(p, sheet(p).gift), true, "drawn again, the click counts")
	eq(p.DR.customers["dan rider"].gifted, true) ok(p.last():find("Dan stamped gifted ", 1, true), p.last())
	done, why = click(p, sheet(p).gift)
	eq(done, false) eq(why, "already") ok(p.last():find("Dan was already gifted on ", 1, true), p.last())
	T.clean(p.w)
end)

test("v3 customers acts: a request that came after the drawing keeps its fare: the stamp drawn before it is refused", function()
	local p = driver()
	local drawn = open(p, DAN).gift
	eq(drawn.arg.ride, false)
	local lead = rider(DAN)
	p.DR.customers["dan rider"] = lead
	local done, why = click(p, drawn)
	eq(done, false) eq(why, "changed") eq(lead.gifted, nil) eq(p.DR.Due(lead), 5000) eq(p.DR.BookEntry(DAN), nil)
	-- the row menu's stamp was drawn with the request there: it counts at once
	local item = p.Mod.Data({ view = "menu", key = "dan rider" }).gift
	eq(item.act, "gift") eq(item.arg.ride, true)
	eq(click(p, item), true) eq(lead.gifted, true) eq(p.DR.Due(lead), 0)
	T.clean(p.w)
end)

test("v3 customers acts: opening the row menu or a row's tooltip remembers that a rider has Wuber; painting does not", function()
	for _, view in ipairs({ "menu", "row" }) do
		local dan = rider(DAN, { source = "wuber", wuberRide = "abcdef" })
		local p = driver({ queue = { dan } })
		p.DR.SetNote(DAN, "regular")
		p.Mod.Data({ view = view, key = "dan rider" })
		eq(p.DR.BookEntry(DAN).wuber, nil, view .. ": painting writes nothing")
		eq(p.Mod.Acts.enter({ view = view, key = "dan rider" }), true)
		ok(p.DR.BookEntry(DAN).wuber, view .. ": the book remembers")
		eq(p.Mod.Kept[view], nil, "nothing for a page to remember")
		-- the same rider in a later session, whispering by hand
		eq(p.DR.GetAppState(rider(DAN), true), "app")
		eq(p.Mod.Acts.enter({ view = view, key = "nobody" }), true)
		T.clean(p.w)
	end
end)

test("v3 customers acts: Gift ride takes this fare off and stamps; a ride paid meanwhile is left alone", function()
	local dan = rider(DAN, { state = "joined" })
	local p = driver({ queue = { dan } })
	local drawn = p.Mod.Data({ view = "menu", key = "dan rider" }).gift
	eq(drawn.act, "giftRide")
	dan.state = "paid"
	local done, why = click(p, drawn)
	eq(done, false) eq(why, "changed") eq(dan.gifted, nil) eq(p.DR.BookEntry(DAN), nil)
	dan.state = "joined"
	eq(click(p, drawn), true) eq(dan.gifted, true) ok(p.DR.BookEntry(DAN).gift) eq(p.last(), "Dan's ride is a gift")
	T.clean(p.w)
end)

test("v3 customers acts: Get Wuber waits for the big button, and a click on an old drawing never turns it round", function()
	local dan = rider(DAN)
	local p = driver({ queue = { dan } })
	ride(p, DAN, 600)
	local page = { view = "customers", wide = true }
	local ask = p.Mod.Data(page).side.invite
	eq(click(p, ask), true) eq(dan.getapp, true) eq(p.DR.BookEntry(DAN), nil, "nothing is said yet: no sent stamp")
	local done, why = click(p, ask)
	eq(done, false) eq(why, "changed") eq(dan.getapp, true, "still asked for")
	local cancel = p.Mod.Data(page).side.invite
	eq(cancel.label, "Next click sends") eq(click(p, cancel), true) eq(dan.getapp, nil)
	p.DR.customers = {}
	done, why = click(p, ask)
	eq(done, false) eq(why, "changed", "gone from the queue")
	T.clean(p.w)
end)

test("v3 customers acts: coupons - issue, redeem on a live ride, cancel, a typed name", function()
	local dan = rider(DAN, { state = "joined" })
	local p = driver({ queue = { dan } })
	local issue = open(p, DAN).couponMain
	eq(click(p, issue), true) eq(p.DR.CouponState(DAN), "available") eq(p.last(), "Dan · Coupon available")
	eq(dan.price, 5000, "a coupon given during a ride is for the next one")
	local kept = p.DR.CouponEntry(DAN)
	local done, why = click(p, issue)
	eq(done, false) eq(why, "changed") ok(p.DR.CouponEntry(DAN) == kept, "the coupon is not made anew")
	local d = sheet(p)
	local redeem, cancel = d.couponMain, d.couponCancel
	eq(click(p, redeem), true) eq(dan.price, 0) eq(dan.coupon, "redeemed") eq(p.DR.CouponState(DAN), "redeemed")
	done, why = p.Mod.Acts.couponRedeem(DAN)
	eq(done, false) eq(why, "changed", "once only")
	done, why = p.Mod.Acts.couponCancel(cancel and cancel.arg or DAN)
	eq(done, false) eq(why, "changed", "nothing left to cancel")
	-- a typed name: issued and picked
	local A = p.Mod.Acts
	A.enter({ view = "customers" })
	A.wide(true)
	A.search("Zed Newman")
	eq(click(p, p.Mod.Data(p.Mod.Kept.customers).fresh.offer), true)
	d = p.Mod.Data(p.Mod.Kept.customers)
	eq(d.fresh, nil) eq(d.side.name, "Zed Newman") eq(d.rows[1].chips[1].id, "coupon")
	eq(click(p, d.side.couponCancel), true) eq(p.DR.CouponState("Zed Newman"), nil)
	T.clean(p.w)
end)

test("v3 customers acts: Don't serve again is set and lifted, and not for a rider who paid meanwhile", function()
	local p = driver()
	p.DR.MailOwes({ name = DAN, key = "dan rider" }, 50000)
	local set = open(p, DAN).serve
	eq(click(p, set), true) ok(p.DR.ServeHold(DAN), "held")
	local done, why = p.Mod.Acts.serve({ name = DAN, on = true })
	eq(done, false) eq(why, "changed", "a second click does not lift it")
	eq(click(p, sheet(p).serve), true) eq(p.DR.ServeHold(DAN), nil)
	p.DR.OwesFare = function() return false end
	done, why = p.Mod.Acts.serve({ name = DAN, on = true })
	eq(done, false) eq(why, "changed") eq(p.DR.ServeHold(DAN), nil)
	T.clean(p.w)
end)

test("v3 customers acts: Block opens the menu's block step and blocks nobody by itself; Unblock at once", function()
	local p = driver({ window = true })
	local D = p.W.Driver
	local block = open(p, DAN).block
	eq(click(p, block), true)
	p.w:advance(1)
	local menu = D.ui.sheets.menu
	ok(menu.frame.open and menu.blocking, "the block step") eq(menu.reason:Text(), "blocked by hand")
	eq(p.DR.BlockEntry("dan rider"), nil)
	p.DR.customers["eve night"] = rider(EVE, { state = "arrived" })
	eq(p.Mod.Acts.block(EVE), true)
	eq(menu.reason:Text(), "didn't pay", "landed and not paid")
	p.DR.Blacklist(DAN, "rude")
	local done, why = click(p, block)
	eq(done, false) eq(why, "changed")
	local unblock = sheet(p).block
	eq(unblock.act, "unblock") eq(click(p, unblock), true)
	eq(p.DR.BlockEntry("dan rider"), nil) ok(p.last():find("can ride with you again", 1, true), p.last())
	done, why = click(p, unblock)
	eq(done, false) eq(why, "changed")
	p.w:advance(1)
	T.clean(p.w)
end)

test("v3 customers acts: a row opens the Note sheet, Back goes to the console", function()
	local p = driver({ window = true })
	ride(p, DAN, 600)
	p.W.Driver.ShowScreen("customers")
	p.w:advance(1)
	local row = p.Mod.Data().rows[1]
	eq(p.Mod.Acts[row.act](row.name), true)
	p.w:advance(1)
	ok(p.W.Driver.ui.sheets.note.frame.open, "the sheet") eq(p.W.Driver.ui.sheets.note.name, DAN)
	eq(p.Mod.Acts.back(), true) eq(p.W.Driver.CurrentScreen(), "console")
	p.w:advance(1)
	T.clean(p.w)
end)

test("v3 customers acts: my window is marked, unmarked, and refused when the engine refuses", function()
	local p = driver()
	local A = p.Mod.Acts
	eq(A.own({ key = "bea jones", name = "Bea Jones", on = true }), true)
	eq(p.DR.BookOwn("bea jones"), true) eq(p.last(), "Notes go to Bea Jones once it marks this window too")
	eq(A.own({ key = "bea jones", name = "Bea Jones", on = false }), true)
	eq(p.last(), "Notes no longer go to Bea Jones")
	p.DR.SetBookOwn = function() return false end
	local n = #p.toasts
	eq(A.own({ key = "bea jones", name = "Bea Jones", on = true }), false) eq(#p.toasts, n, "nothing is claimed")
	T.clean(p.w)
end)

test("v3 customers acts: every offer of every view names an act that exists", function()
	local dan = rider(DAN, { state = "joined" })
	local p = driver({ queue = { dan } })
	ride(p, DAN, 600)
	p.DR.MailOwes({ name = DAN, key = "dan rider" }, 5000)
	p.DR.IssueCoupon(DAN)
	local seen = {}
	local function walk(t)
		for _, v in pairs(t) do
			if type(v) == "table" then
				if v.act then
					ok(type(p.Mod.Acts[v.act]) == "function", tostring(v.act))
					seen[v.act] = true
				end
				walk(v)
			end
		end
	end
	for _, arg in ipairs({ { view = "customers", wide = true, query = "da" }, { view = "customers" }, { view = "note", name = DAN },
		{ view = "menu", key = "dan rider" } }) do walk(p.Mod.Data(arg)) end
	for _, act in ipairs({ "save", "gift", "giftRide", "invite", "couponNew", "couponRedeem", "couponCancel", "serve", "block", "openNote", "pick" }) do
		ok(seen[act], act .. " is offered somewhere")
	end
	T.clean(p.w)
end)

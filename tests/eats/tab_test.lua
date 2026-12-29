-- The Eats tab (#1282, Wuber/UI/Eats/Tab.lua): there while Wuber Eats is on, gone when it is off or its card is hidden;
-- the working card on it; a Mage's earnings and deliveries, a buyer's spending and orders; the switch between them only
-- for a player with both; Show more; every line whole in every language.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats tab"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function open(c, w)
	c.W.db.coach = true
	c.W.UI.Show("Eats")
	w:advance(2)
	return c.W.Eats.Tab()
end

local function button(c)
	for _, tab in ipairs(c.W.UI.state.tabs) do if tab.name == "Eats" then return tab.button end end
end

-- n deliveries of a side in the book, one a day back from today
local function fill(c, side, n, fee)
	local W = c.W
	local now = c.env.time()
	local today = W.DayInfo(now)
	local b = W.db.eatsBook or { log = {}, days = {}, all = {} }
	W.db.eatsBook = b
	for i = n, 1, -1 do
		local rows = i % 3 == 0 and { { item = "f", stacks = 1 } } or i % 3 == 1 and { { item = "w", stacks = 2 }, { item = "f", stacks = 1 } }
			or { { item = "w", stacks = 2 } }
		b.log[#b.log + 1] = { at = now - (i - 1) * 86400, side = side, who = "Rockbiter", rows = rows, fee = fee * i, stars = i % 5 + 1 }
		b.days[today - i + 1] = b.days[today - i + 1] or {}
		b.days[today - i + 1][side] = { n = 1, fee = fee * i }
		b.all[side] = { n = ((b.all[side] or {}).n or 0) + 1, fee = ((b.all[side] or {}).fee or 0) + fee * i }
	end
end

test("eats tab: contract (registered, deps, header, public names)", function()
	local _, w = T.contract("UI.Eats.Tab", "tests/eats/tab_test.lua", {
		["W.Eats.TabOn"] = "function", ["W.Eats.UpdateTab"] = "function", ["W.Eats.Tab"] = "function",
	})
	T.clean(w)
end)

test("eats tab: shown while Wuber Eats is on; off or hidden, it goes and Ride takes over", function()
	local w = T.newWorld()
	local c = E.mage(w)
	w:advance(5)
	local t = open(c, w)
	ok(t and H.visible(t.money), "the tab draws")
	ok(H.visible(button(c)), "its button shows")
	c.W.db.eatsOff = true
	c.W.Fire("SETTINGS", "eatsOff")
	w:advance(1)
	ok(not H.visible(button(c)), "off: no button")
	eq(c.W.UI.state.tab, "Ride", "off: back on Ride")
	c.W.db.eatsOff = nil
	c.W.Fire("SETTINGS", "eatsOff")
	w:advance(1)
	ok(H.visible(button(c)), "on again: the button is back")
	c.W.db.eatsCard = false
	c.W.Fire("SETTINGS", "eatsCard")
	w:advance(1)
	ok(not H.visible(button(c)), "the card hidden: no button")
	eq(#w.errors, 0, "no error (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("eats tab: a real delivery shows on both sides while the tab is open", function()
	local w, m, b = E.accepted()
	local tm, tb = open(m, w), open(b, w)
	ok(E.says(tm.c, m.W.L["No deliveries yet. Your first one shows up here."]), "the Mage: empty at first")
	ok(E.says(tb.c, b.W.L["No orders yet. Your first one shows up here."]), "the buyer: empty at first")
	E.trade(w, m, b)
	w:advance(1)
	eq(E.text(tm.money.week), m.W.L["Earned in 7 days"], "the Mage earned")
	eq(E.text(tm.money.big), m.W.Money(5000), "the fee")
	eq(E.text(tb.money.week), b.W.L["Spent in 7 days"], "the buyer spent")
	eq(E.text(tb.money.big), b.W.Money(5000), "the fee")
	ok(H.visible(tm.rows[1]) and H.visible(tb.rows[1]), "a row on both")
	ok(not H.visible(tm.empty) and not H.visible(tb.empty), "no empty line")
	ok(tm.seg == nil and tb.seg == nil, "one side each: no switch")
	eq(#w.errors, 0, "no error (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("eats tab: both sides in the book: the switch; Show more draws the rest", function()
	local w = T.newWorld()
	local c = E.mage(w)
	w:advance(5)
	fill(c, "mage", 27, 1000)
	fill(c, "buyer", 2, 500)
	local t = open(c, w)
	ok(t.seg and H.visible(t.seg), "the switch shows")
	eq(t.who, "mage", "a Mage starts on Delivered")
	local function rows() local n = 0 for _, r in ipairs(t.rows) do if r:IsShown() then n = n + 1 end end return n end
	eq(rows(), 20, "twenty at first")
	t.more:GetScript("OnClick")(t.more) -- direct-click: the pill lies below the scrolled view
	eq(rows(), 27, "then all")
	ok(not t.more:IsShown(), "nothing more")
	t.seg.buttons[2]:GetScript("OnClick")(t.seg.buttons[2]) -- direct-click: the switch's own handler
	eq(t.who, "buyer", "Ordered")
	eq(rows(), 2, "the orders")
	eq(E.text(t.money.big), c.W.Money(1500), "the money spent")
	eq(#w.errors, 0, "no error (" .. table.concat(w.errors, "; ") .. ")")
	T.clean(w)
end)

test("eats tab: deliveries from before the book are told, not shown as none", function()
	local w = T.newWorld()
	local c = E.mage(w, nil, { saved = { Wuber = { eats = { delivered = 12, stars = 9, rated = 2 } } } })
	w:advance(5)
	local t = open(c, w)
	ok(E.says(t.c, c.W.Plural(12, "Your history starts now. %d delivery before it had no fee saved.", "Your history starts now. %d deliveries before it had no fee saved.")), "the count is told")
	ok(E.says(t.money, "4.5"), "the rating so far")
	T.clean(w)
end)

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("eats tab: every line is whole and inside the page, " .. loc, function()
		local w = T.newWorld()
		local opts = { saved = { Wuber = { eats = { delivered = 12, stars = 9, rated = 2 } } } }
		if loc ~= "enUS" then
			w:setLocale(loc)
			opts.locale = loc
			opts.saved.Wuber.languageTest = true
			opts.prepare = function(env) env.GetLocale = function() return loc end end
		end
		local c = E.mage(w, nil, opts)
		w:advance(5)
		fill(c, "mage", 6, 123456)
		fill(c, "buyer", 2, 500)
		local t = open(c, w)
		local page = H.rect(t.c)
		local n = 0
		local function look(f)
			for _, r in ipairs({ f:GetRegions() }) do
				if r.GetText and r:IsShown() and E.text(r) ~= "" then
					n = n + 1
					ok(not r:IsTruncated(), loc .. " cut: " .. E.text(r))
					local b = H.rect(r)
					ok(b and b.l >= page.l - 0.5 and b.l + b.w <= page.l + page.w + 0.5, loc .. " outside: " .. E.text(r))
				end
			end
			for _, k in ipairs({ f:GetChildren() }) do if k:IsShown() then look(k) end end
		end
		look(t.c)
		ok(n > 30, "lines looked at: " .. n)
		eq(#w.errors, 0, "no error (" .. table.concat(w.errors, "; ") .. ")")
		T.clean(w)
	end)
end

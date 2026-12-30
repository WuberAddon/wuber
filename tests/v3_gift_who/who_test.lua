-- 3.0.0: whom Skip and Gift ride are about. A rider was summoned, the next one waits, and both buttons were about the next one: a gift or a
-- skip went to somebody the driver did not mean. With one rider a click does it, as before. With several it shows their names beside the
-- button (WuberNames, D.ShowNames), and a click on a name does it. Whole rides, the driver's window shut and the small bar under the big button.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN, EVE, FAY = "Dan Miller", "Eve Moss", "Fay Long"

local function bar(d)
	local m = d.env.WuberDriveMini
	m.dirty = true
	d.W.Driver.UpdateMini()
	return m
end
local function toasts(d)
	local said, was = {}, d.W.UI.Toast
	d.W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return was(text, ...) end
	return said
end
-- the list as the driver sees it: "Dan · owes 1g | Eve · ready to summon"; nil: it is not open
local function open(d)
	local f = d.env.WuberNames
	if not (f and f:IsVisible() and f:GetAlpha() > 0.5) then return nil end
	local out = {}
	for _, r in ipairs(f.rows) do if r:IsVisible() then out[#out + 1] = r.label:GetText() .. ": " .. r.sub:GetText() end end
	return table.concat(out, " | ")
end
local function row(d, word)
	for _, r in ipairs(d.env.WuberNames.rows) do if r:IsVisible() and r.label:GetText():find(word, 1, true) then return r end end
	error("no " .. word .. " on the list: " .. tostring(open(d)), 2)
end
-- these words are on the screen
local function reads(d, words)
	for _, text in ipairs(d:visibleTexts()) do if text == words then return true end end
	return false
end
local function clean(w)
	eq(#(w.violations or {}), 0, "nothing blocked")
	T.clean(w)
end

-- a driver in Ratchet with two clickers, open, the window shut
local function driving(o)
	o = o or {}
	local w = T.newWorld()
	local d = P.driver(w, nil, o)
	T.settle(w)
	d.W.db.dragTipSeen = true
	d.W.SetAdvanced(o.simple ~= true)
	P.open(w, d)
	d.W.Drive.SetOpt("autoTrade", false)
	w:advance(2)
	ok(not (d.env.WuberFrame and d.env.WuberFrame:IsShown()), "control: the window is shut")
	return w, d, d.W.Drive
end
-- a rider without Wuber asks, and is invited while the group has a seat
local function asks(w, d, name, seat)
	w:addBot(name, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
	w:botWhisper(name, d, "summon to Ratchet pls")
	if seat ~= false then P.wait(w, 40, name .. " joins", function() return P.rowState(d, name) == "joined" end) else w:advance(4) end
	return assert(P.row(d, name), name .. " is on the list")
end
local function summons(w, d, name)
	P.cast(w, d, name)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, name .. " lands", function() return P.rowState(d, name) == "arrived" end)
end
-- Dan was summoned, landed and owes his fare; Eve is in the group and waits for her summon
local function danAndEve(o)
	local w, d, DR = driving(o)
	local dan = asks(w, d, DAN)
	summons(w, d, DAN)
	local eve = asks(w, d, EVE)
	eq(dan.state, "arrived", "control: Dan landed")
	return w, d, DR, dan, eve
end

---------------------------------------------------------------------------
-- What went wrong
---------------------------------------------------------------------------

for _, simple in ipairs({ false, true }) do
	test("gift who: Dan landed, Eve is next: Gift ride shows both names, and Dan's name gives Dan's ride away" .. (simple and " (Simple)" or ""), function()
		local w, d, DR, dan, eve = danAndEve({ simple = simple })
		local price = eve.price
		d:clickOn(bar(d).gift)
		w:advance(0.3)
		ok(not eve.gifted, "the click on the button gives nobody's ride away: not Eve's")
		ok(not dan.gifted, "nor Dan's")
		eq(open(d), "Dan: landed · owes 1g | Eve: ready to summon", "both names, the ride under way first")
		eq(d.env.WuberNames.title:GetText(), "Gift this ride", "what a click on a name does")
		local said = toasts(d)
		d:clickOn(row(d, "Dan"))
		w:advance(1)
		eq(dan.gifted, true, "Dan's ride is the gift")
		eq(DR.Due(dan), 0, "he owes nothing")
		ok(not eve.gifted and eve.price == price and DR.Due(eve) == price and price > 0, "Eve pays what she did")
		eq(said[1], "Dan's ride is a gift", "and it says whose")
		eq(open(d), nil, "the list is gone")
		ok(DR.customers[dan.key] == dan and DR.customers[eve.key] == eve, "both are still on the list")
		clean(w)
	end)
end

test("skip who: Dan landed, Eve is next: Skip shows both names, and Eve's name takes Eve off the list", function()
	local w, d, DR, dan, eve = danAndEve()
	d:clickOn(bar(d).skip)
	w:advance(0.3)
	ok(DR.customers[eve.key] == eve and DR.customers[dan.key] == dan, "the click on the button skips nobody")
	eq(open(d), "Dan: landed · owes 1g | Eve: ready to summon", "both names")
	eq(d.env.WuberNames.title:GetText(), "Skip this rider", "what a click on a name does")
	local said = toasts(d)
	d:clickOn(row(d, "Eve"))
	w:advance(1)
	eq(DR.customers[eve.key], nil, "Eve is off the list")
	eq(DR.BlockEntry(eve.key), nil, "and not blocked")
	ok(DR.customers[dan.key] == dan and DR.Due(dan) == 10000, "Dan is on it and owes what he owed")
	eq(said[1], "Eve is skipped", "said")
	eq(open(d), nil, "the list is gone")
	clean(w)
end)

test("skip who: a name takes a rider whose ride is under way off the list, as a right click on their row does", function()
	local w, d, DR, dan, eve = danAndEve()
	eq(DR.CanSkip(), true, "control: Eve is the one the button could skip")
	d:clickOn(bar(d).skip)
	d:clickOn(row(d, "Dan"))
	w:advance(1)
	eq(DR.customers[dan.key], nil, "Dan is off the list")
	ok(DR.customers[eve.key] == eve, "Eve is not")
	-- the engine takes nobody who is not among them
	eq(DR.Skip(false, dan), nil, "Dan is gone: nothing")
	eq(DR.Skip(false, { key = "ann hill", name = "Ann Hill", state = "queued" }), nil, "nor a stranger")
	ok(DR.customers[eve.key] == eve, "and Eve is still there")
	clean(w)
end)

test("gift who: Dan's portal is up while Eve waits: both names, and Dan's name is Dan's gift; the summon goes on", function()
	local w, d, DR = driving()
	local dan, eve = asks(w, d, DAN), asks(w, d, EVE)
	P.cast(w, d, DAN)
	w:advance(1)
	eq(dan.state, "summoning", "control: the portal is up")
	d:clickOn(bar(d).gift)
	eq(open(d), "Dan: summoning (you) | Eve: ready to summon", "both")
	d:clickOn(row(d, "Dan"))
	eq(dan.gifted, true, "Dan's gift")
	ok(not eve.gifted, "not Eve's")
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
	eq(DR.Due(dan), 0, "and he owes nothing")
	clean(w)
end)

test("gift who: three riders: the one summoned last on top, then the other who landed, then who waits", function()
	local w, d, DR = driving()
	local dan, eve = asks(w, d, DAN), asks(w, d, EVE)
	summons(w, d, DAN)
	summons(w, d, EVE)
	local fay = asks(w, d, FAY, false)
	local waits = " | Fay: " .. assert(({ queued = "in the queue", invited = "invited" })[fay.state], "control: the group is full, Fay waits: " .. fay.state)
	d:clickOn(bar(d).gift)
	eq(open(d), "Eve: landed · owes 1g | Dan: landed · owes 1g" .. waits, "the order")
	d:clickOn(row(d, "Dan"))
	w:advance(1)
	ok(dan.gifted and not eve.gifted and not fay.gifted, "Dan's alone")
	d:clickOn(bar(d).gift)
	eq(open(d), "Eve: landed · owes 1g" .. waits, "a ride that is a gift is not asked about again")
	d:clickOn(row(d, "Fay"))
	w:advance(1)
	d:clickOn(bar(d).gift)
	eq(open(d), nil, "one is left: no list")
	ok(eve.gifted and fay.gifted, "one click, her ride")
	d:clickOn(bar(d).skip)
	eq(open(d), "Eve: Gifted | Dan: Gifted" .. waits, "Skip can still be about each of them")
	clean(w)
end)

---------------------------------------------------------------------------
-- One rider: as before
---------------------------------------------------------------------------

test("gift who: one rider only: one click gives the ride away, one click skips, and no list comes", function()
	local w, d, DR = driving()
	local dan = asks(w, d, DAN)
	local m = bar(d)
	d:hoverOn(m.gift)
	ok(reads(d, "Dan pays no fare for this ride."), "the tooltip says the name")
	w:advance(1)
	d:clickOn(m.gift)
	eq(dan.gifted, true, "a gift")
	eq(open(d), nil, "no list")
	d:clickOn(m.skip)
	eq(DR.customers[dan.key], nil, "skipped")
	eq(open(d), nil, "no list")
	clean(w)
end)

test("gift who: several riders: the tooltip says that the click shows the names, each name's says whose ride it is", function()
	local w, d = danAndEve()
	local m = bar(d)
	for _, which in ipairs({ "gift", "skip" }) do
		d:hoverOn(m[which])
		ok(reads(d, "Click to see the names, then click the one you mean."), which)
		ok(not reads(d, "Eve pays no fare for this ride.") and not reads(d, "Takes Eve off your list."), which .. ": and names nobody")
	end
	d:clickOn(m.gift)
	d:hoverOn(row(d, "Dan"))
	ok(reads(d, "Dan pays no fare for this ride."), "a name's tooltip")
	d:hoverOn(row(d, "Eve"))
	ok(reads(d, "Eve pays no fare for this ride."), "the other's")
	clean(w)
end)

test("gift who: one of two is a gift already: the click is about the other one, waiting or not", function()
	local w, d, DR, dan, eve = danAndEve()
	ok(DR.GiftRide(eve), "control: Eve's ride is a gift")
	w:advance(1)
	d:clickOn(bar(d).gift)
	eq(open(d), nil, "one rider is left for it: no list")
	eq(dan.gifted, true, "Dan's ride")
	clean(w)
end)

---------------------------------------------------------------------------
-- The list while it is open
---------------------------------------------------------------------------

test("gift who: a rider pays, one leaves and one asks while the list is open: no name moves; the names that are over do nothing", function()
	local w, d, DR = driving()
	local dan, eve = asks(w, d, DAN), asks(w, d, EVE)
	summons(w, d, DAN)
	d:clickOn(bar(d).gift)
	local was = open(d)
	eq(was, "Dan: landed · owes 1g | Eve: ready to summon", "control")
	local top, left = row(d, "Eve"):GetTop(), row(d, "Eve"):GetLeft()
	DR.MarkPaid(dan)
	local fay = asks(w, d, FAY, false)
	d.W.Driver.UpdateMini()
	w:advance(3)
	eq(open(d), was, "the names stand as they stood")
	ok(row(d, "Eve"):GetTop() == top and row(d, "Eve"):GetLeft() == left, "where they stood")
	local said = toasts(d)
	d:clickOn(row(d, "Dan"))
	w:advance(1)
	eq(said[1], "That has just changed. Look again.", "he has paid: it says so")
	ok(not dan.gifted and not eve.gifted and not fay.gifted, "and nobody's ride is a gift")
	-- and one who left
	d:clickOn(bar(d).skip)
	ok(open(d):find("Eve", 1, true) and open(d):find("Fay", 1, true), "control: " .. open(d))
	w:leave(EVE)
	w:advance(0.5)
	d:clickOn(row(d, "Eve"))
	w:advance(1)
	eq(said[#said], "That has just changed. Look again.", "she is gone: it says so")
	ok(DR.customers[fay.key] == fay, "and nobody else was skipped for her")
	clean(w)
end)

test("skip who: a double click on the button opens the list and leaves it open; one on a name takes that rider alone", function()
	local w, d, DR = driving()
	local dan, eve = asks(w, d, DAN), asks(w, d, EVE)
	local fay = asks(w, d, FAY, false)
	local m = bar(d)
	d:clickOn(m.skip)
	w:advance(0.15)
	d:clickOn(m.skip)
	w:advance(0.3)
	eq(select(2, open(d):gsub("|", "")), 2, "open, with three names")
	ok(DR.customers[dan.key] and DR.customers[eve.key] and DR.customers[fay.key], "nobody was skipped")
	local r = row(d, "Dan")
	local x, y = (r:GetLeft() + r:GetRight()) / 2 * r:GetEffectiveScale(), (r:GetTop() + r:GetBottom()) / 2 * r:GetEffectiveScale()
	d:clickOn(r)
	for _, pause in ipairs({ 0.05, 0.1, 0.15 }) do
		w:advance(pause)
		d:clickAt(x, y)
	end
	w:advance(1)
	eq(DR.customers[dan.key], nil, "Dan is skipped")
	ok(DR.customers[eve.key] == eve and DR.customers[fay.key] == fay, "and nobody else")
	eq(d.env.WuberNames:IsShown(), false, "the list is gone")
	clean(w)
end)

test("skip who: after a name the button is about the one who is left: her fare is safe, and nobody goes by a click that came too soon", function()
	local w, d, DR, dan, eve = danAndEve()
	d:clickOn(bar(d).skip)
	d:clickOn(row(d, "Eve"))
	w:advance(0.1)
	local m = d.env.WuberDriveMini
	d:clickOn(m.skip)
	w:advance(3)
	d:clickOn(bar(d).skip)
	ok(DR.customers[dan.key] == dan and DR.Due(dan) == 10000, "Dan owes: Skip leaves him")
	eq(m.skip.inactive, true, "and is off")
	clean(w)
end)

test("skip who: Shift and a click on a name: skipped and blocked, that one alone", function()
	local w, d, DR, dan, eve = danAndEve()
	d:clickOn(bar(d).skip)
	d.mods.shift = true
	d:clickOn(row(d, "Eve"))
	d.mods.shift = false
	w:advance(1)
	eq(DR.customers[eve.key], nil, "off the list")
	ok(DR.BlockEntry(eve.key), "and blocked")
	eq(DR.BlockEntry(dan.key), nil, "Dan is not")
	ok(DR.customers[dan.key] == dan, "and stays")
	clean(w)
end)

test("gift who: a click elsewhere, Escape and the button again close the list, and nobody is meant by it", function()
	local w, d, DR, dan, eve = danAndEve()
	local function opens()
		w:advance(1)
		d:clickOn(bar(d).gift)
		w:advance(0.6)
		ok(open(d), "open")
	end
	opens()
	d:clickOn(d.env.WuberDriveMini.gift)
	eq(open(d), nil, "the button again")
	opens()
	eq(d:pressEscape(), true, "Escape has something to close")
	eq(open(d), nil, "Escape")
	opens()
	d:clickOn(d.env.WuberDriveMini.rows[1])
	eq(open(d), nil, "a click on something else")
	opens()
	d:clickOn(d.env.WuberDriveMini.skip)
	eq(d.env.WuberNames.title:GetText(), "Skip this rider", "the other button: its own list")
	ok(open(d), "open")
	d:clickOn(d.env.WuberNames.title)
	ok(open(d), "a click beside the names does nothing")
	d.env.WuberDriveMini:Hide()
	eq(open(d), nil, "the bar goes: the list goes with it")
	ok(not dan.gifted and not eve.gifted and DR.customers[dan.key] and DR.customers[eve.key], "nobody got or lost anything")
	w:advance(0.1)
	local n = 0
	for _, name in ipairs(d.env.UISpecialFrames) do if name == "WuberNames" then n = n + 1 end end
	eq(n, 1, "one place among what Escape closes")
	clean(w)
end)

test("gift who: the button that is about one rider by now still only closes the list that is open", function()
	local w, d, DR, dan, eve = danAndEve()
	d:clickOn(bar(d).gift)
	DR.MarkPaid(dan)
	w:advance(1)
	d:clickOn(bar(d).gift)
	eq(open(d), nil, "closed")
	ok(not eve.gifted, "and Eve's ride is no gift by it")
	w:advance(1)
	d:clickOn(bar(d).gift)
	eq(eve.gifted, true, "the next click is about her, the only one")
	clean(w)
end)

---------------------------------------------------------------------------
-- Where it stands
---------------------------------------------------------------------------

local function rect(f)
	local s = f:GetEffectiveScale()
	return f:GetLeft() * s, f:GetBottom() * s, f:GetRight() * s, f:GetTop() * s
end
local function apart(a, b)
	local al, ab, ar, at = rect(a)
	local bl, bb, br, bt = rect(b)
	return al >= br - 0.6 or ar <= bl + 0.6 or ab >= bt - 0.6 or at <= bb + 0.6
end

test("gift who: the list is on the screen and clear of the big button wherever that stands, and the bar never moves for it", function()
	local w, d, DR = danAndEve()
	local b, m = d.env.WuberDriveButton, d.env.WuberDriveMini
	local wide, high = d.env.UIParent:GetWidth(), d.env.UIParent:GetHeight()
	for _, at in ipairs({ { 0.5, 0.9 }, { 0.5, 0.5 }, { 0, 1 }, { 1, 1 }, { 0, 0.3 }, { 1, 0.3 }, { 0.5, 0.26 } }) do
		b:ClearAllPoints()
		b:SetPoint("CENTER", d.env.UIParent, "BOTTOMLEFT", 160 + (wide - 320) * at[1], 40 + (high - 80) * at[2])
		bar(d)
		w:advance(1.5)
		for _, which in ipairs({ "gift", "skip" }) do
			bar(d)
			local was = { rect(m) }
			local says = "at " .. at[1] .. ", " .. at[2] .. ", " .. which
			d:clickOn(m[which])
			w:advance(0.6)
			ok(open(d), "open " .. says)
			local f = d.env.WuberNames
			ok(apart(f, b), "clear of the big button " .. says)
			ok(apart(f, m[which]), "and of its own " .. says)
			local l, bt, r, t = rect(f)
			local s = d.env.UIParent:GetEffectiveScale()
			ok(l >= -0.6 and bt >= -0.6 and r <= wide * s + 0.6 and t <= high * s + 0.6, "on the screen " .. says)
			local is = { rect(m) }
			for i = 1, 4 do ok(math.abs(is[i] - was[i]) < 0.01, "the bar stays as it is " .. says) end
			d:clickOn(m[which])
			w:advance(0.6)
		end
	end
	clean(w)
end)

-- Large windows on a small screen: the list ran off the top, or lay over the small bar's own Pause and Main window. In every corner and in the
-- middle, for two riders and for ten, at sizes up to the largest: whole on the screen, clear of the bar and of the big button, no name less.
test("gift who: at a large size in every corner the list is whole on the screen and covers neither the bar nor the big button", function()
	local w, d, DR = danAndEve()
	local D, b, m = d.W.Driver, d.env.WuberDriveButton, d.env.WuberDriveMini
	local wide, high = d.env.UIParent:GetWidth(), d.env.UIParent:GetHeight()
	local two = D.Whom("gift")
	eq(#two, 2, "control: two riders")
	local ten = {}
	for i = 1, 10 do ten[i] = two[i % 2 + 1] end
	local size = b:GetScale()
	local bad, seen = {}, 0
	for _, large in ipairs({ 1, 1.5, 2.2 }) do
		for _, bar125 in ipairs({ false, true }) do
			b:SetScale(size * large)
			d.W.db.miniScale = bar125 and 1.25 or nil
			for _, at in ipairs({ { 0, 1 }, { 1, 1 }, { 0, 0 }, { 1, 0 }, { 0.5, 0.5 }, { 0.5, 1 } }) do
				b:ClearAllPoints()
				local s = b:GetScale()
				local bw, bh = b:GetWidth() * s, b:GetHeight() * s
				b:SetPoint("CENTER", d.env.UIParent, "BOTTOMLEFT", (bw / 2 + (wide - bw) * at[1]) / s, (bh / 2 + (high - bh) * at[2]) / s)
				bar(d)
				w:advance(1.5)
				bar(d)
				local says = ("x%s%s at %s, %s"):format(large, bar125 and " Large" or "", at[1], at[2])
				for _, whom in ipairs({ two, ten }) do
					local was = D.Whom
					D.Whom = function() return whom end
					ok(D.ShowNames("gift", "mini"), "open " .. says)
					D.Whom = was
					local f = d.env.WuberNames
					local l, bt, r, t = rect(f)
					local e = d.env.UIParent:GetEffectiveScale()
					local names = 0
					for _, x in ipairs(f.rows) do if x:IsShown() then names = names + 1 end end
					seen = seen + 1
					local says = says .. ", " .. #whom .. " riders"
					if not (l >= -0.6 and bt >= -0.6 and r <= wide * e + 0.6 and t <= high * e + 0.6) then bad[#bad + 1] = "off the screen " .. says end
					if m:IsShown() and not apart(f, m) then bad[#bad + 1] = "over the bar " .. says end
					if not apart(f, b) then bad[#bad + 1] = "over the big button " .. says end
					if names ~= math.min(8, #whom) then bad[#bad + 1] = names .. " names " .. says end
					f:Hide()
					w:advance(0.1)
				end
			end
		end
	end
	eq(table.concat(bad, "\n"), "", "of " .. seen .. " places")
	clean(w)
end)

test("gift who: no side has room for all the names: fewer of them, whole, and the rest counted in the same words", function()
	local w, d, DR = danAndEve()
	local D, b, m = d.W.Driver, d.env.WuberDriveButton, d.env.WuberDriveMini
	local wide, high = d.env.UIParent:GetWidth(), d.env.UIParent:GetHeight()
	local two, ten = D.Whom("gift"), {}
	for i = 1, 10 do ten[i] = two[i % 2 + 1] end
	b:SetWidth((wide - 300) / b:GetScale()) -- (stub: so wide a bar in the middle leaves too little beside, over and under it)
	b:ClearAllPoints()
	b:SetPoint("CENTER", d.env.UIParent, "CENTER", 0, 112)
	bar(d)
	w:advance(1.5)
	bar(d)
	D.Whom = function() return ten end
	ok(D.ShowNames("gift", "mini"), "it opens")
	local f, names = d.env.WuberNames, 0
	for _, x in ipairs(f.rows) do if x:IsShown() then names = names + 1 end end
	ok(names >= 2 and names < 8, "fewer names: " .. names)
	eq(f.more:GetText(), d.W.Lf("+%d more in Wuber's Drive tab", 10 - names), "the rest is counted")
	local l, bt, r, t = rect(f)
	local e = d.env.UIParent:GetEffectiveScale()
	ok(l >= -0.6 and bt >= -0.6 and r <= wide * e + 0.6 and t <= high * e + 0.6, "on the screen")
	ok(apart(f, m) and apart(f, b), "clear of the bar and the big button")
	f:Hide()
	clean(w)
end)

test("gift who: the button at the end of the Drive tab's status line shows the names too; Escape closes them first, then the window", function()
	local w, d, DR = driving()
	T.openDrive(d)
	w:advance(2)
	local dan, eve = asks(w, d, DAN), asks(w, d, EVE)
	summons(w, d, DAN)
	summons(w, d, EVE)
	w:advance(1)
	d.W.Driver.RefreshNow()
	local v = d.W.Driver.ui.console
	ok(v.skip:IsVisible(), "control: the button is there")
	eq(v.skip.label:GetText(), "Gift ride", "control: both rides are under way")
	w:advance(1)
	d:clickOn(v.skip)
	w:advance(0.3)
	eq(open(d), "Eve: landed · owes 1g | Dan: landed · owes 1g", "the names")
	ok(apart(d.env.WuberNames, d.env.WuberDriveButton), "clear of the big button")
	eq(d:pressEscape(), true, "Escape")
	eq(open(d), nil, "closes the list")
	eq(d.env.WuberFrame:IsShown(), true, "and leaves the window")
	w:advance(1)
	d:clickOn(v.skip)
	d:clickOn(row(d, "Dan"))
	w:advance(1)
	ok(dan.gifted and not eve.gifted, "Dan's ride is the gift")
	d.W.Driver.RefreshNow()
	eq(v.skip.label:GetText(), "Gift ride", "Eve's can still be one")
	w:advance(1)
	d:clickOn(v.skip)
	eq(open(d), nil, "she is the only one: no list")
	eq(eve.gifted, true, "one click")
	w:advance(1)
	d:pressEscape()
	eq(d.env.WuberFrame:IsShown(), false, "and Escape closes the window as ever")
	clean(w)
end)

---------------------------------------------------------------------------
-- A fight, a raid, hidden names, a crew
---------------------------------------------------------------------------

test("gift who: in a fight the list opens and works, and nothing is blocked", function()
	local w, d, DR, dan, eve = danAndEve()
	w:enterCombat(d)
	w:advance(1)
	d:clickOn(bar(d).gift)
	eq(open(d), "Dan: landed · owes 1g | Eve: ready to summon", "open")
	d:clickOn(row(d, "Dan"))
	w:advance(1)
	ok(dan.gifted and not eve.gifted, "Dan's gift")
	d:clickOn(bar(d).skip)
	d:clickOn(row(d, "Eve"))
	w:advance(1)
	eq(DR.customers[eve.key], nil, "Eve is skipped")
	w:leaveCombat(d)
	w:advance(1)
	clean(w)
end)

test("skip who: raid summons keep their Skip: one click, the next raider, no list; and no gifts", function()
	local w, d, DR = driving()
	asks(w, d, DAN)
	d.W.Driver.kit.RaidMode = function() return true end
	DR.Mode = function() return "raid" end
	local a, b = { key = "ra one", name = "Ra One", state = "joined" }, { key = "bo two", name = "Bo Two", state = "joined" }
	DR.RaidQueue = function() return { a, b } end
	DR.Button.Refresh = function() DR.button.plan = { marks = { { c = a, kind = "raidsum" } } } end -- (the raid's own next click)
	DR.Button.Refresh()
	eq(#DR.SkipList(), 1, "Skip is about one raider")
	eq(DR.SkipList()[1], a, "the next")
	eq(#d.W.Driver.Whom("gift"), 0, "and nobody gets a gift")
	local dropped
	DR.RaidDrop = function(name) dropped = name end
	local m = bar(d)
	eq(m.gift.inactive, true, "Gift ride is off")
	w.time = w.time + 1 -- (long enough to read the button)
	d:clickOn(m.skip)
	eq(dropped, "Ra One", "one click")
	eq(open(d), nil, "no list")
	T.clean(w)
end)

test("gift who: with names hidden the list shows none", function()
	local w, d, DR, dan, eve = danAndEve()
	d.W.db.streamHide = true
	d.W.Fire("SETTINGS", "streamHide")
	w:advance(1)
	d:clickOn(bar(d).gift)
	local says = open(d)
	ok(says and says:find("Rider ", 1, true), "numbers: " .. tostring(says))
	for _, word in ipairs({ "Dan", "Miller", "Eve", "Moss" }) do ok(not says:find(word, 1, true), word .. " is hidden: " .. says) end
	d:hoverOn(d.env.WuberNames.rows[1])
	for _, text in ipairs(d:visibleTexts()) do ok(not text:find("Miller", 1, true) and not text:find("Dan", 1, true), "nor in the tooltip: " .. text) end
	d:clickOn(d.env.WuberNames.rows[1])
	ok(dan.gifted and not eve.gifted, "the first is Dan")
	clean(w)
end)

test("gift who: two riders with the same first name are told apart", function()
	local w, d = driving()
	local one, two = asks(w, d, "Dan Miller"), asks(w, d, "Dan Hill")
	d:clickOn(bar(d).gift)
	local says = open(d)
	ok(says:find("Dan Miller", 1, true) and says:find("Dan Hill", 1, true), says)
	d:clickOn(row(d, "Dan Hill"))
	ok(two.gifted and not one.gifted, "the one who was clicked")
	clean(w)
end)

test("gift who: a crew with two Warlocks, each with a rider under way: both windows show both names, and the name is the ride", function()
	local w = T.newWorld()
	local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } }) -- ("-": whoever clicks casts)
	local cap, second = crew[1], crew[2]
	local dan = P.rider(w, DAN)
	T.settle(w)
	P.knows(w, dan, P.DRIVER)
	P.request(w, dan, P.DRIVER)
	P.reach(w, dan, "ingroup")
	P.cast(w, cap, DAN)
	P.portal(w, crew[3], crew[4])
	P.takeSummon(w, dan)
	local eve = P.rider(w, EVE)
	T.settle(w)
	P.knows(w, eve, P.DRIVER)
	P.request(w, eve, P.DRIVER)
	w:advance(1)
	w:answerConvert(cap, true)
	P.reach(w, eve, "ingroup")
	for _, c in ipairs({ second, cap }) do
		c.W.db.dragTipSeen = true
		if c.env.WuberFrame and c.env.WuberFrame:IsShown() then c.W.UI.Toggle(false) end
		w:advance(1)
		c:clickOn(bar(c).gift)
		local says = open(c) or "no list"
		local d, e = says:find("Dan", 1, true), says:find("Eve", 1, true)
		ok(d and e and d < e, c.player.name .. ": Dan, who landed, then Eve: " .. says)
		c:clickOn(c.env.WuberDriveMini.gift)
		w:advance(0.6)
		if open(c) then c:clickOn(c.env.WuberDriveMini.gift) end
	end
	w:advance(1)
	cap:clickOn(bar(cap).gift)
	cap:clickOn(row(cap, "Dan"))
	w:advance(10)
	for _, c in ipairs({ cap, second }) do
		local x, y = P.row(c, DAN), P.row(c, EVE)
		ok(not x or x.gifted, c.player.name .. ": Dan's ride is the gift")
		ok(y and not y.gifted and c.W.Drive.Due(y) > 0, c.player.name .. ": Eve pays")
	end
	ok(dan.W.ride and dan.W.ride.gifted, "Dan's Wuber heard it")
	ok(not (eve.W.ride and eve.W.ride.gifted), "Eve's did not")
	T.clean(w)
end)

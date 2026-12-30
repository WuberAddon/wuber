-- "Places right now", "What riders want" and what the Drive tab says of places, as they are drawn (Wuber/UI/Driver/Demand.lua,
-- [draw]): the words are the data's, a click acts on the place its button showed, and what did not change is not written again.
-- The data itself: tests/v3_places/data_test.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local WIDE, NARROW = { wide = true }, { wide = false }

-- a Warlock in Undercity, never open; o.places: the summary of the places heard, o.demand: the riders' bounties
-- o.real: the engine's own reads, no stubs
local function world(o)
	o = o or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity", simple = o.simple, locale = o.locale, languageOn = o.locale and true or nil, saved = o.saved })
	w:advance(15)
	local W = a.W
	if o.real then return w, a, W, W.Mod("UI.Driver.Demand") end
	local s = { places = o.places or {}, demand = o.demand or {}, here = "Undercity" }
	W.DriverList.PlaceSummary = function() return s.places end -- stub: the real one is made from beacons (tests/driverlist/place_board_test.lua plays it)
	W.Bounty.Demand = function() return s.demand end -- stub: the real one is made from bounties heard over the channel
	W.DestHere = function() return s.here end -- stub: the driver walks without a map
	W.BusyZones.Summary = function() return s.asked end -- stub: the riders heard in the last 10 minutes
	return w, a, W, W.Mod("UI.Driver.Demand"), s
end
local function place(name, status, o)
	local e = { place = name, status = status, drivers = 0, waiting = 0, askedHour = 0, bountyRiders = 0 }
	for k, v in pairs(o or {}) do e[k] = v end
	return e
end
-- one place of each kind, in the engine's order
local function mixed()
	return {
		place("Gadgetzan", "nodriver", { bountyRiders = 3, bountyLow = 5000, bountyHigh = 10000, bountyNewest = 120 }),
		place("Thunder Bluff", "busy", { drivers = 2, waiting = 5, lo = 20000, hi = 30000 }),
		place("Undercity", "open", { drivers = 1, askedHour = 4, lo = 7500, hi = 7500 }),
		place("Everlook", "nodriver", { askedHour = 2 }),
		place("Kargath", "crowded", { drivers = 7 }),
	}
end
-- the Drive tab with the page, the sheet or the console over it
local function opened(o, name)
	local w, a, W, Mod, s = world(o)
	if W.UI.WindowWide then W.UI.WindowWide(o.wide == true) end
	T.openDrive(a)
	if name == "demand" then W.Driver.ShowSheet(name) else W.Driver.ShowScreen(name) end
	w:advance(1)
	return w, a, W, Mod, s, W.UI.drive.screens[name]
end
local function shown(fs) return fs:IsVisible() and fs.wuberText ~= "" and fs.wuberText or nil end
local function toasts(W)
	local out, real = {}, W.UI.Toast
	W.UI.Toast = function(text, ...) out[#out + 1] = text return real(text, ...) end
	return out
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
-- a row, or the large place, says what its item says, and no more
local function says(row, it, what)
	what = what .. " " .. it.id
	local all = {}
	for _, fs in ipairs({ row.place, row.mark or false, row.asks, row.word, row.rest }) do if fs and shown(fs) then all[#all + 1] = shown(fs) end end
	local title = (not row.mark and it.mark) and it.title .. " " .. it.mark or it.title
	local want = { title }
	for _, v in ipairs({ row.mark and it.mark or false, it.asks or false, it.word or false, it.rest or false }) do if v then want[#want + 1] = v end end
	eq(table.concat(all, " | "), table.concat(want, " | "), what)
	eq(row.serve:IsVisible() and row.serve.label:GetText() or nil, it.offer and it.offer.label, what .. ": its button")
	if it.offer then eq(row.serve.style, it.offer.style, what .. ": how strong its button is") end
	-- (T.Bar: how full it is)
	local inner, full = row.bar.fill:GetWidth(), row.bar:GetWidth()
	if it.share > 0 then ok(math.abs(inner / full - it.share) < 0.08, what .. ": its bar is " .. inner .. " of " .. full .. ", for " .. it.share) end
end

local WANTED = { { place = "Gadgetzan", riders = 3, low = 5000, high = 10000, newest = 120 }, { place = "Undercity", riders = 1 } }

test("v3 places drawn: the page, the sheet and the card say what the data says, in every sort and wherever I stand", function()
	local w, a, W, Mod, s, page = opened({ places = mixed(), demand = WANTED }, "places")
	for _, sort in ipairs({ "pressure", "waiting", "nodriver" }) do
		Mod.Acts.sort(sort)
		page.update()
		local d = Mod.Data({ sort = sort })
		eq(#page.rows, d.count, sort)
		for i, it in ipairs(d.items) do says(page.rows[i], it, sort) end
		for i, ch in ipairs(d.sorts) do
			eq(page.chips[i].label:GetText(), ch.offer.label)
			eq(page.chips[i].style, ch.offer.style, "the chosen one is violet")
		end
	end
	W.Driver.ShowScreen("console")
	W.Driver.ShowSheet("demand")
	w:advance(1)
	local sheet, d = W.UI.drive.screens.demand, Mod.SheetData()
	eq(#sheet.rows, d.count)
	for i, it in ipairs(d.items) do says(sheet.rows[i], it, "sheet") end
	local host = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	host:SetSize(360, 544) host:SetPoint("CENTER") host:SetFrameStrata("TOOLTIP")
	local card = W.Driver.DemandCard(host, 340)
	card:SetPoint("TOPLEFT")
	for _, here in ipairs({ "Undercity", "Thunder Bluff", "mine" }) do
		if here == "mine" then s.places[2].mine = true else s.here = here end
		local high = card:Update()
		eq(#card.rows, 2)
		for i, it in ipairs(Mod.CardData(WIDE).items) do says(card.rows[i], it, "card, " .. here) end
		-- (the console puts the crew right under it by this number)
		ok(high >= card:GetTop() - card.rows[2]:GetBottom() - 0.5, "its height holds both rows: " .. high)
	end
	done(w)
end)

test("v3 places drawn: the console's lines and its pill say what the data says", function()
	local w, a, W, Mod, s = world({ places = mixed() })
	local D = W.Driver
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	local wanted = { { place = "Gadgetzan", riders = 2, newest = 240 }, { place = "Ratchet", riders = 1 } }
	local asked = { riders = 4, asking = 3, checking = 1, zones = { { zone = "Orgrimmar", riders = 2 } }, capped = false }
	local function said(f) return f and f:IsShown() and f.text:GetText() .. " / " .. f.sub:GetText() or nil end
	local function offered(d) return d and d.offer.label .. " / " .. (d.offer.foot or "") or nil end
	local function same(what)
		D.RefreshNow()
		eq(D.Wide("console"), false, "one pane")
		local v = D.ui.console
		local line, hint = Mod.LineData(NARROW), Mod.HintData(NARROW)
		eq(said(v.demand), offered(line), what .. ": the bounty line")
		eq(said(v.placesPill), offered(Mod.PillData(NARROW)), what .. ": the pill")
		local kind = hint and hint.kind
		local words = hint and hint.text .. " / " .. (hint.third and hint.second .. "\n" .. hint.third or hint.second or "")
		eq(said(v.whereLine), kind == "where" and words or nil, what .. ": where to drive")
		eq(said(v.busy), kind == "looking" and words or nil, what .. ": riders looking")
		return kind or line and line.where and "both in one line"
	end
	local kinds = {}
	for _, adv in ipairs({ true, false }) do
		W.SetAdvanced(adv)
		D.Mode = function() return "console" end -- stub: the console, not the welcome page of the Simple view
		for i, sc in ipairs({ {}, { wanted }, { nil, asked }, { wanted, asked } }) do
			s.demand, s.asked = sc[1] or {}, sc[2]
			kinds[same((adv and "Advanced " or "Simple ") .. i) or "none"] = true
		end
	end
	s.places = {}
	same("no places")
	ok(kinds.none and kinds.where and kinds.looking and kinds["both in one line"], "all four were drawn")
	done(w)
end)

test("v3 places drawn: a redraw that changes nothing writes and moves nothing", function()
	local CC = dofile(T.dir .. "/lib/callcount.lua")
	local w, a, W, Mod, s, page = opened({ places = mixed(), demand = WANTED }, "places")
	page.update()
	local function steady(what, frame, update, most)
		local n = CC.count(CC.collect(frame))
		n.on = true
		update()
		n.on = false
		ok((n.SetPoint or 0) == 0 and (n.ClearAllPoints or 0) == 0, what .. ": nothing is placed again: " .. (n.SetPoint or 0) .. ", " .. (n.ClearAllPoints or 0))
		ok(n.all <= most, what .. ": " .. n.all .. " calls, at most " .. most)
	end
	steady("the page", page.frame, page.update, 20)
	W.Driver.ShowScreen("console")
	W.Driver.ShowSheet("demand")
	w:advance(1)
	local sheet = W.UI.drive.screens.demand
	sheet.update()
	steady("the sheet", sheet.frame, sheet.update, 20)
	done(w)
end)

test("v3 places drawn: a double click on Go there says it once and leaves the page as it is", function()
	local w, a, W, Mod, s, page = opened({ places = mixed() }, "places")
	local row = page.rows[2]
	eq(row.wuberShown.place, "Thunder Bluff")
	a:clickOn(row.serve)
	a:clickOn(row.serve)
	w:advance(0.5)
	eq(page.travelNote:IsVisible(), true)
	eq(page.travelNote.text.wuberText, "Travel to Thunder Bluff first. Wuber summons riders to where you stand.")
	eq(row.wuberShown.picked, true, "its row stands out")
	eq(W.Driver.CurrentScreen(), "places")
	-- the note stands in the page's foot: it covers no row and pushes none away
	ok(page.travelNote:GetTop() <= page.column.scroll:GetBottom() + 0.5, "under the list, not over it")
	done(w)
end)

test("v3 places drawn: when the places change under the mouse, the click that was on its way does nothing", function()
	local w, a, W, Mod, s, page = opened({ places = mixed() }, "places")
	local first = page.rows[1]
	eq(first.wuberShown.place, "Gadgetzan")
	table.remove(s.places, 1)
	page.update()
	eq(first.wuberShown.place, "Thunder Bluff", "another place stands there now")
	a:clickOn(first.serve)
	eq(Mod.page.note, nil, "not for a place nobody chose")
	w:advance(0.6)
	a:clickOn(first.serve)
	eq(Mod.page.note, "Thunder Bluff", "half a second later it is")
	done(w)
end)

test("v3 places drawn: the button does what it said when I walked off since", function()
	local w, a, W, Mod, s, page = opened({ places = mixed() }, "places")
	local row
	for _, r in ipairs(page.rows) do if r.wuberShown.place == "Undercity" then row = r end end
	eq(row.serve.label:GetText(), "Serve it")
	local said = toasts(W)
	s.here = "Orgrimmar" -- (the page has not heard of it yet)
	ok(a:scrollIntoView(row.serve))
	a:clickOn(row.serve)
	w:advance(0.5)
	local price = W.UI.drive.screens.sheet
	ok(not (price and price.frame.open), "no price sheet for a place I am not at")
	ok(#said == 1 and said[1]:find("Undercity", 1, true), "it says why: " .. tostring(said[1]))
	done(w)
end)

test("v3 places drawn: another part of the zone redraws the page that is open, and nothing when the window is shut", function()
	local w, a, W, Mod, s, page = opened({ places = mixed() }, "places")
	local function buttonAt(id)
		for _, r in ipairs(page.rows) do if r.wuberShown.place == id then return r.serve.label:GetText() end end
	end
	eq(buttonAt("Undercity"), "Serve it")
	for _, ev in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
		s.here = s.here == "Undercity" and "Thunder Bluff" or "Undercity"
		a:fire(ev)
		w:advance(0.5)
		eq(buttonAt("Undercity"), s.here == "Undercity" and "Serve it" or "Go there", ev)
	end
	W.UI.Toggle(false)
	w:advance(1)
	local asked, real = 0, W.DriverList.PlaceSummary
	W.DriverList.PlaceSummary = function(...) asked = asked + 1 return real(...) end
	local refresh, times = W.Driver.Refresh, 0
	W.Driver.Refresh = function(...) times = times + 1 return refresh(...) end
	a:fire("ZONE_CHANGED")
	eq(times, 0, "no redraw is asked for")
	done(w)
end)

test("v3 places drawn: nothing heard shows the sleeping portal and one line, and no row, bar or button is left", function()
	local w, a, W, Mod, s, page = opened({ places = mixed() }, "places")
	ok(page.first:IsVisible() and page.list:IsVisible() and not page.none:IsShown())
	s.places = {}
	page.update()
	eq(#page.rows, 0)
	ok(not page.first:IsVisible() and not page.list:IsVisible(), "no place")
	ok(page.none:IsVisible() and shown(page.empty), "the portal and the line")
	s.places = { mixed()[2] }
	page.update()
	ok(page.first:IsVisible() and not page.list:IsVisible() and not page.none:IsShown() and not page.empty:IsShown(), "one place: the large one alone")
	done(w)
end)

test("v3 places drawn: the back button goes to the console, and the pages are made only when they are opened", function()
	local w, a, W, Mod = world({ places = mixed(), demand = WANTED })
	T.openDrive(a)
	W.Driver.ShowScreen("console")
	w:advance(1)
	local screens = W.UI.drive.screens
	ok(not rawget(screens, "places") and not rawget(screens, "demand"), "not made yet")
	W.Driver.ShowScreen("places")
	w:advance(1)
	a:clickOn(screens.places.back)
	w:advance(1)
	eq(W.Driver.CurrentScreen(), "console")
	done(w)
end)

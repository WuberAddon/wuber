-- Version 3, summons first: on every page a rider sees, all that is about getting a summon stands above Wuber Eats and Explore (Stowaways,
-- the flight map), which end the page. Read from what is drawn, by its words, not from the order in the code. And the bell of a searched
-- place, which is offered only while nobody there is open. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Made = dofile(T.dir .. "/v3_explore/made_up.lua")

local WHO = { { "Mia", "Undercity", "open" }, { "Bob", "Ratchet", "busy" }, { "Nia", "Undercity", "open" }, { "Vex", "Booty Bay", "open" }, { "Ola", "Gadgetzan", "open" },
	{ "Una", "Everlook", "open" }, { "Tal", "Thunder Bluff", "open" }, { "Kit", "Camp Mojache", "open" }, { "Ada", "Stonard", "open" }, { "Rex", "Kargath", "open" } }

-- a rider in Orgrimmar with the window open; Mages deliver, a Stowaway stands there, the flight map is counted. S.state(o) puts the page in a
-- state: n (drivers listed) or who; find; simple; view "where"; order; seen, heard, finder, raid, own, bounty, restart, ride; mages
local function open(wide)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "PRIEST", screenW = 1920, screenH = 1080,
		saved = { Wuber = { coach = true, sizeAsked = true, advanced = true, suggestions = false, openMapHint = true, tipsOn = true } } })
	r.wide = wide
	T.settle(w)
	w:advance(20)
	local W = r.W
	local UI, S = W.UI, { w = w, r = r, W = W }
	W.db.eatsOff, W.db.stowOff, W.db.flightMapCard = false, false, true
	W.Booking.ON, W.db.bookMaxGold = true, 10
	Made.flights(W, 3)
	Made.spots(W, { { creature = "s2", place = "Orgrimmar", kind = "city", here = Made.HERE } })
	local o, order = {}, nil
	W.Usual = function() return nil end
	W.Eats.Couriers = function()
		local list = {}
		for i = 1, o.mages or 1 do list[i] = { key = "mage" .. i, name = ({ "Ida", "Tal", "Bram" })[i], map = 1454, sameZone = true, water = 20, food = 20, fee = 1500, rank = i, age = 2 } end
		return list
	end
	W.Eats.MyOrder = function() return order end
	local SEEN = { { place = "Undercity", count = 3, ago = 1500 }, { place = "Ratchet", count = 1, ago = 9000 }, { place = "Booty Bay", count = 2, ago = 12000 } }
	W.DriverList.SeenToday = function() return o.seen and { unpack(SEEN, 1, o.seen == true and 1 or o.seen) } or nil end
	W.Heard.List = function()
		return o.heard and { { key = "seller", name = "Seller", place = "Undercity", price = 10000, at = W.Now() - 40, where = "Trade", text = "WTS summons" } } or {}
	end
	W.GroupFinder.On = function() return o.finder == true end
	W.GroupFinder.SearchCategory = function() return 10 end
	W.Drive.RaidHere = function() return o.raid end
	W.DriverBeacon = function() return o.own and { place = "Undercity", dest = "Undercity", price = 10000, state = "open", crew = 3, team = 3, queue = 0 } or nil end
	W.Bounty.Mine = function() return o.bounty and { place = "Everlook", copper = 5000, at = r.env.time() - 240, sends = 1 } or nil end
	W.RestartWords = function() return o.restart and W.L["Restart the game to finish updating Wuber."] or nil end
	UI.Toggle(true)
	w:advance(2)
	function S.row(name) return UI.state.cards[name:lower()] end -- (a driver's row in the list)
	function S.state(new)
		o = new
		order = o.order and { id = "o", role = "buyer", state = "accepted", mage = "mage1", mageName = "Ida", rows = {}, fee = 1500, at = 0, acceptedAt = 0 } or nil
		W.db.heardSellers = o.heard == true
		W.SetAdvanced(o.simple ~= true)
		W.drivers = {}
		for i = 1, o.who and #o.who or o.n or 0 do
			local d = (o.who or WHO)[i]
			W.drivers[d[1]:lower()] = { name = d[1], key = d[1]:lower(), dest = d[2], price = 10000 + i * 100, state = d[3], team = 3, crew = 3, queue = 0, service = d[1] .. "'s Rides",
				heard = r.env.GetTime() }
		end
		W.ride = o.ride and { id = "r1", driver = "Mia", driverKey = "mia", dest = "Undercity", price = 10000, state = "accepted", at = r.env.GetTime() } or nil
		UI.state.peek = o.ride and "r1" or nil
		W.Fire("DRIVERS")
		UI.HomeView(o.simple and o.view ~= "where" and "list" or nil)
		UI.Show("home")
		UI.SetSearch(o.find or "")
		UI.Refresh(true)
		w:advance(1.5)
		UI.RefreshNow()
		w:advance(0.5)
		S.home = UI.state.screens.home
		return S.home
	end
	return S
end
local function done(S)
	eq(#S.w.errors, 0, table.concat(S.w.errors, "\n"))
	T.clean(S.w)
end

-- the words drawn in a frame and in all it holds (IsVisible: also what is scrolled out of sight)
local function words(f, out)
	out = out or {}
	for _, one in ipairs({ f:GetRegions() }) do
		if type(one.GetText) == "function" and one:IsShown() and (one:GetText() or "") ~= "" then out[#out + 1] = one:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
	end
	for _, kid in ipairs({ f:GetChildren() }) do if kid:IsShown() then words(kid, out) end end
	return out
end
-- what a text belongs to: "Eats", "Explore", or nil: the rest, which is the summon's
local function kind(text)
	if text:find("Wuber Eats", 1, true) or text:find("Mages? ") or text:find("Ida", 1, true) then return "Eats" end
	if text:find("Stowaway", 1, true) or text:find("STOWAWAYS", 1, true) or text:find("FLIGHT MAP", 1, true) or text:find("[Ff]light paths?") then return "Explore" end
end
-- the page's parts, each with its first words, kind and place: every frame that stands on the page itself, and its own lines
local function parts(page)
	local out = {}
	local function add(f, list)
		local top, bottom = f:GetTop(), f:GetBottom()
		if not (top and bottom) or #list == 0 then return end
		local k
		for _, text in ipairs(list) do k = k or kind(text) end
		out[#out + 1] = { kind = k, words = list[1], top = top, bottom = bottom }
	end
	for _, one in ipairs({ page:GetRegions() }) do
		if type(one.GetText) == "function" and one:IsShown() and (one:GetText() or "") ~= "" then add(one, { one:GetText() }) end
	end
	for _, kid in ipairs({ page:GetChildren() }) do if kid:IsShown() then add(kid, words(kid)) end end
	table.sort(out, function(a, b) return a.top > b.top end)
	return out
end
local function said(list)
	local out = {}
	for i, p in ipairs(list) do out[i] = (p.kind and p.kind:upper() .. ": " or "") .. p.words end
	return table.concat(out, " / ")
end
-- wanted: how many of each there have to be: { Eats = 1, Explore = 1 }; least: how many parts of a summon at least
local function summonsFirst(name, page, wanted, least)
	local list, n, summons, low = parts(page), { Eats = 0, Explore = 0 }, 0, nil
	for _, p in ipairs(list) do
		if p.kind then
			n[p.kind] = n[p.kind] + 1
			low = low or p
		else
			summons = summons + 1
			ok(not low, ("%s: \"%s\" stands under \"%s\". From the top: %s"):format(name, p.words, low and low.words or "", said(list)))
			for _, q in ipairs(list) do ok(not q.kind or p.bottom >= q.top - 0.5, name .. ": \"" .. p.words .. "\" lies on \"" .. q.words .. "\"") end
		end
	end
	for k, count in pairs(wanted) do eq(n[k], count, name .. ": " .. k .. " is on the page. From the top: " .. said(list)) end
	ok(summons >= (least or 1), name .. ": the summon's parts are there: " .. said(list))
	return list
end

local BOTH = { Eats = 0, Explore = 1 } -- (24 Dec: Wuber Eats has its own tab; here it has a row for an order on its way, and nothing else)
local RAID = { runner = "Rae Holt", place = "Molten Core" }
local QUEUED = { runner = "Rae Holt", place = "Molten Core", queued = true, position = 2, pos = 2 }
-- every state of the list page: its name, the state, and how many parts of a summon it has at least
local LIST = {
	{ "one driver", { n = 1 }, 1 },
	{ "a few drivers", { n = 3 }, 1 },
	{ "a few drivers, three Mages", { n = 4, mages = 3 }, 1 },
	{ "many drivers", { n = 10 }, 1 },
	{ "drivers, the Group Finder, a bounty", { n = 3, finder = true, bounty = true }, 3 },
	{ "drivers, the player drives too", { n = 3, own = true }, 2 },
	{ "drivers, the raid's summons", { n = 3, raid = RAID }, 2 },
	{ "drivers, waiting in the raid's line", { n = 3, raid = QUEUED }, 2 },
	{ "drivers, an update waits", { n = 3, restart = true }, 2 },
	{ "a busy driver, sellers heard in chat", { who = { { "Bob", "Ratchet", "busy" } }, heard = true, finder = true }, 3 },
	{ "a place with an open driver", { n = 5, find = "Gadgetzan" }, 1 },
	{ "a place with a busy driver", { n = 5, find = "Ratchet" }, 2 },
	{ "a place nobody goes to", { n = 5, find = "Stonard" }, 2 },
	{ "words that match nothing", { n = 5, find = "zzzz" }, 1 },
	{ "nobody", {}, 2 },
	{ "nobody: seen earlier, heard, Group Finder", { seen = true, heard = true, finder = true }, 5 },
	{ "nobody, a bounty", { bounty = true }, 2 },
	{ "nobody, the player drives", { own = true }, 1 },
	{ "nobody, the raid's summons", { raid = RAID }, 1 },
}

for _, wide in ipairs({ false, true }) do
	test("v3 summons first: Ride home's list, " .. (wide and "wide" or "narrow") .. ": every state ends with Explore, and no Wuber Eats without an order", function()
		local S = open(wide)
		for _, simple in ipairs({ false, true }) do
			for _, it in ipairs(LIST) do
				local o = { simple = simple }
				for k, v in pairs(it[2]) do o[k] = v end
				local s = S.state(o)
				if not simple then eq(S.W.UI.Fold.IsUnfolded(), wide, "control: the window's width") end
				ok(s.view:IsVisible(), "control: the list shows")
				summonsFirst((simple and "Simple, " or "Advanced, ") .. it[1], s.content, BOTH, it[3])
			end
		end
		done(S)
	end)
end

test("v3 summons first: Where to? has the places, the gold button and See all drivers above Explore, in every state", function()
	local S = open()
	for _, it in ipairs({
		{ "drivers", { n = 4 } }, { "three Mages", { n = 4, mages = 3 } }, { "nobody", {} }, { "an update waits", { n = 4, restart = true } },
		{ "no Mage", { n = 4, mages = 0 } },
	}) do
		it[2].simple, it[2].view = true, "where"
		local s = S.state(it[2])
		ok(s.where and s.where:IsVisible(), "control: Where to? shows")
		local list = summonsFirst("Where to?, " .. it[1], s.where, BOTH, 4)
		local all
		for i, p in ipairs(list) do if p.words == "See all drivers" then all = i end end
		eq(all, #list - 1, it[1] .. ": See all drivers is the last of a summon's parts: " .. said(list))
		eq(parts(s.where)[1].words, "Where to?", "nothing beside the page's name or over it")
	end
	-- a ride under way: the way back to it, no Eats
	local s = S.state({ n = 4, simple = true, view = "where", ride = true })
	summonsFirst("Where to?, a ride under way", s.where, { Eats = 0, Explore = 1 }, 5)
	ok(H.visible(s.shelf.way), "with the way back to the ride")
	done(S)
end)

test("v3 summons first: a ride's own pages, a driver's, a place's and Trips have neither Wuber Eats nor Explore", function()
	local R = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
	local S = open()
	local UI, w = S.W.UI, S.w
	local function none(name)
		local seen
		for _, tab in ipairs(UI.state.tabs) do
			if tab.body:IsVisible() then
				for _, text in ipairs(words(tab.body)) do seen = seen or kind(text) and text end
			end
		end
		eq(seen, nil, name)
	end
	S.state({ n = 5 })
	UI.Show("confirm", "mia") w:advance(1)
	ok(H.visible(UI.state.screens.confirm.frame), "control: a driver's page")
	none("a driver's page")
	UI.Show("place", "Undercity") w:advance(1)
	none("a place's page")
	UI.SelectTab("Trips") w:advance(1)
	none("Trips")
	UI.SelectTab("Ride")
	for _, id in ipairs({ "booking", "accepted", "portal", "arrived" }) do
		R.put(w, S.r, id)
		none("the ride, " .. id)
	end
	UI.state.peek = nil
	done(S)
end)

test("v3 summons first: an order on its way keeps its line where it was, also over a few drivers; when it is over the line goes", function()
	local S = open()
	local function at(o)
		local order = S.state(o).data.order
		local eats, rows, foryou
		for i, id in ipairs(order) do if id == "eats" then eats = i elseif id == "rows" then rows = i elseif id == "foryou" then foryou = i end end
		return eats, rows, foryou, #order
	end
	local eats, rows = at({ n = 3, order = true })
	ok(eats < rows, "a few drivers: over them")
	local s = S.home
	ok(s.content.wuberEatsCard.live:IsVisible() and s.content.wuberEatsCard:GetBottom() >= S.row("Mia"):GetTop(), "and so it is drawn")
	local _, foryou, last
	for name, o in pairs({ ["many drivers"] = { n = 10, order = true }, ["a search"] = { n = 3, find = "Undercity", order = true }, nobody = { order = true } }) do
		eats, _, foryou, last = at(o)
		eq(eats, foryou + 1, name .. ": after what Wuber proposes")
		ok(eats < last - 1, name .. ": not at the bottom")
	end
	s = S.state({ n = 4, simple = true, view = "where", order = true })
	ok(s.content.wuberEatsCard:IsVisible() and s.content.wuberEatsCard:GetBottom() >= s.where.allBtn:GetTop(), "Where to?: over See all drivers")
	s = S.state({ n = 4, simple = true, view = "where" })
	ok(not s.content.wuberEatsCard:IsVisible(), "no order: no line")
	summonsFirst("the order is over", S.state({ n = 3 }).content, BOTH, 1)
	done(S)
end)

test("v3 place bell: Tell me when one opens is offered while no driver to the place is open, and to switch it off", function()
	for _, wide in ipairs({ false, true }) do
		local S = open(wide)
		local r, w = S.r, S.w
		local OFF, ON = "^Tell me when one opens$", "^We'll tell you when one's online$"
		local function look(who, place)
			local s = S.state({ who = who, find = place or "Ratchet" })
			summonsFirst((wide and "wide, " or "narrow, ") .. #who .. " drivers", s.content, BOTH, 1)
			return s, r:findText(OFF)[1], r:findText(ON)[1]
		end
		local OPEN, BUSY = { "Mia", "Ratchet", "open" }, { "Bob", "Ratchet", "busy" }
		local s, off, on = look({ OPEN })
		eq(s.count:GetText(), "1 open · 1 online")
		ok(not off and not on, "one driver there is open: nothing to wait for")
		_, off, on = look({ OPEN, BUSY })
		ok(not off and not on, "one open, one busy: the same")
		s, off = look({ BUSY })
		ok(off, "the one driver there is busy: offered")
		ok(off:GetParent():GetTop() <= S.row("Bob"):GetBottom(), "under the driver")
		r:clickOn(off:GetParent())
		w:advance(0.5)
		s, off, on = look({ OPEN })
		ok(on and not off, "switched on, and one is open: it stays")
		r:clickOn(on:GetParent())
		w:advance(0.5)
		S.W.UI.RefreshNow()
		ok(not r:findText(ON)[1] and not r:findText(OFF)[1], "so that it can be switched off, and then it goes")
		s = look({}, "Ratchet")
		ok(s.data.ask and not s.data.bell or s.data.main and s.data.main.mode == "tell", "nobody goes there: a price can be offered, or the page's own bell")
		done(S)
	end
end)

test("v3 place bell: a driver listed for their name, and one who goes elsewhere, is none who opens there", function()
	local S = open()
	-- ("Gadget" is Gadgetzan, and the beginning of a name)
	local s = S.state({ who = { { "Gadgetfan", "Undercity", "open" }, { "Ola", "Gadgetzan", "busy" } }, find = "Gadget" })
	eq(#s.data.list, 2, "control: both are listed")
	eq(s.data.byName, true, "control: one for the name")
	ok(s.data.bell, "nobody who goes to Gadgetzan is open: offered")
	s = S.state({ who = { { "Gadgetfan", "Undercity", "open" }, { "Ola", "Gadgetzan", "open" } }, find = "Gadget" })
	eq(s.data.bell, nil, "one who goes there is open")
	done(S)
end)

-- (24 Dec) a page with "Seen earlier today" and sellers heard in chat moved by itself until the first seller's Whisper button was whole, and the
-- title went out of sight in French, Spanish, Portuguese and Korean (every language in pictures: the gallery's home.allnone)
test("v3 summons first: nobody online: with sellers heard in chat fewer places seen earlier, and the title stays in sight", function()
	local S = open()
	local UI = S.W.UI
	local function rows()
		local n = 0
		for _, row in ipairs(UI.state.screens.home.parts.seen.rows) do if H.visible(row) then n = n + 1 end end
		return n
	end
	S.state({ seen = 3 })
	eq(rows(), 3, "nobody heard: three places")
	S.state({ seen = 3, heard = true })
	eq(rows(), 1, "a seller heard: one, the last seen")
	S.w:advance(3)
	eq(UI.state.scroll or 0, 0, "the page has not moved")
	local s = UI.state.screens.home
	ok(H.visible(s.parts.empty.title) and s.parts.empty.title:GetEffectiveAlpha() > 0.9, "the title is there at full strength")
	S.state({ seen = 3 })
	eq(rows(), 3, "the seller is gone: three again")
	S.state({ seen = 1, heard = true })
	eq(rows(), 1)
	T.clean(S.w)
end)

-- (24 Dec) the wide page in Spanish: the head over the list got 19 lower after the redraw, and the Stowaway row, which had stood out of sight
-- under the list, was seen cut in half at the edge (tools/layout-check.lua, home_gf_busy/unfolded in esES and esMX)
test("v3 summons first: a head that gets lower or higher after the redraw leaves nothing cut in half at the list's lower edge", function()
	local S = open()
	S.state({ n = 10 })
	S.w:advance(1)
	local s = S.W.UI.state.screens.home
	local c, high, cuts = s.column, s.head:GetHeight(), 0
	ok(c.scroll.max > 40, "control: the list is longer than its view")
	for more = 0, 60, 4 do
		s.top:onHeight(high + 60 - more)
		S.w:advance(0.1)
		for _, part in ipairs(c.soft) do
			local cut = part:IsVisible() and part:GetBottom() and c.scroll:GetBottom() - part:GetBottom() or 0
			if cut > 1 and cut < part:GetHeight() - 1 then
				cuts = cuts + 1
				eq(part:GetAlpha(), 0, ("the head is %d lower, a part is cut by %.0f"):format(more, cut))
			end
		end
	end
	ok(cuts > 5, "control: parts lay across the edge")
	T.clean(S.w)
end)

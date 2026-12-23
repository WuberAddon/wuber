-- Module: UI.Rider.FlightMap
-- Purpose: Explore: its page (today's Stowaways, then the flight paths this character lacks and who can summon the player there), its
--   row on the Ride page and on "Where to?", the chip beside "Where to?" and the once-per-account card beside the flight map. A
--   lacked flight path in the same place or zone as one of today's spots says so. Reads only: nothing is sent, nothing is clicked
--   for the player; a row opens the place page or the driver's page Wuber already has.
--   (3.0.0) Mod.Data says what is shown, Mod.Acts what a click does, the rest only draws. The row and the chip are also blocks
--   (UI.Block): home/explore_top, home/explore_under, home/explore_tail, where/explore_row, where/explore_chip.
-- API: Mod.Data, Mod.Acts, Mod.Scroller, W.UI.FlightMap, W.UI.FlightMap.State, W.UI.FlightMap.HomeSlot, W.UI.FlightMap.EmptySlot,
--   W.UI.FlightMap.Yield, W.UI.FlightMap.DropEmpty, W.UI.FlightMap.TailSlot, W.UI.FlightMap.Settle, W.UI.FlightMap.WhereSlot, W.UI.FlightMap.WhereChip, W.UI.FlightMap.ChipState, W.UI.FlightMap.Build,
--   W.UI.FlightMap.Card, W.UI.FlightMap.TryCard, W.UI.FlightMap.HideCard, W.UI.FlightMap.StandIn
-- Internals: summary, stow, isNew, flightLine, rowLine, rowData, chipData, todaysSpots, zoneOf, double, pathItem, pageData, cardData,
--   buildRow, paintRow, rowHigh, buildChip, paintChip, buildGoal, paintGoals, buildPath, paintPath, buildNames, arrange, paint, rises
-- Uses: UI.Kit, Core.Places, Core.FlightKnown, Net.Explore
-- Later: UI.Rider.Home (the row's places), UI.Window (UI.Page, UI.AddPage), UI.Secure (UI.Picked), UI.Rider.Trips (Scrolling), UI.Bird
--   (the card), UI.Stow.Card (through W.Stow, only while Stowaways is built: the part above the flight map, a creature's picture, the
--   row's count and reason, today's spots)
-- Events: listens Listen STOW, Listen SETTINGS, On TAXIMAP_CLOSED, On PLAYER_REGEN_DISABLED, OnLogin
-- Standalone: no
-- Test: tests/ui/rider/flightmap_test.lua
-- From: new in Wuber 2.7.0
--
-- Saved: W.db.flightMapCard (the Settings switch, default on); W.db.explore = { fresh, since, opened } for the
-- row's "New" tag; W.db.hints.flightPaths (the card was seen); W.Char().fly.doneShown (all learned was shown).

local _, W = ...
local Mod = W.Module("UI.Rider.FlightMap", { "UI.Kit", "Core.Places", "Core.FlightKnown", "Net.Explore" })
local KitMod = W.Mod("UI.Kit")
local T = W.Theme
local Try = T.Try
local UI = W.UI
local N, S = W.Num, W.Str

local PAD = 14
local WIN_W = KitMod.WIN_W
local INNER = WIN_W - PAD * 2
local NEW_DAYS = 7
-- the game's continent numbers (W.TAXI) and their world maps, in the order the page lists them
local CONTINENTS = { { id = 1, map = 1414, name = "Kalimdor" }, { id = 0, map = 1415, name = "Eastern Kingdoms" } }

local FM = {}
UI.FlightMap = FM

local st = { rows = {}, shownDone = false, cardShown = false }

local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error("flight map", err) end
	end)
end

-- [data]
local function db() return W.db end

local function on()
	return W.FLIGHTMAP_ON == true and type(db()) == "table" and db().flightMapCard ~= false
end

local function continentName(c)
	local info = type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" and W.Plain(select(2, pcall(C_Map.GetMapInfo, c.map))) or nil
	return (type(info) == "table" and S(info.name)) or c.name
end

-- what the row and the page read: { total, known, checked = { continent rows }, unchecked = { ... }, complete }
local function summary()
	local g = W.FlightKnown.Gaps()
	local out = { total = g.total, known = g.known, checked = {}, unchecked = {} }
	for _, c in ipairs(CONTINENTS) do
		local p = g.perContinent[c.id]
		if p then
			local into = p.checked and out.checked or out.unchecked
			into[#into + 1] = { c = c, name = continentName(c), known = p.known, total = p.total, missing = p.missing }
		end
	end
	out.complete = out.total > 0 and out.known >= out.total and #out.unchecked == 0
	return out
end

-- Stowaways, while it is built and on: the public table, else nil
local function stow()
	local S = W.Stow
	if type(S) == "table" and type(S.IsOn) == "function" and S.IsOn() then return S end
	return nil
end

-- The row's state, or nil when neither part has something to say. s.flight: the flight map's part (not when it is off,
-- no continent is counted yet, or all learned was said once); s.stow: spots still out today; s.reason: what is true
-- right now (Stow.RowReason: a spot where you stand, the rare one).
function FM.State()
	local s = on() and summary() or { checked = {}, unchecked = {} }
	local flight = #s.checked > 0
	if flight and s.complete then
		local f = W.Char().fly
		if f and f.doneShown and not st.shownDone then flight = false end
	end
	local S, left, reason = stow(), 0, nil
	if S then
		left = S.Left()
		local ok, r = S.Safe("row reason", S.RowReason)
		if ok then reason = r end
	end
	if not (flight or left > 0 or reason) then return nil end
	s.flight, s.stow, s.reason = flight, left, reason
	return s
end

-- "New" on the row: a player who had Wuber before this, until the page was opened once, 7 days at most
local function isNew()
	local d = db()
	local e = type(d) == "table" and d.explore or nil
	if type(e) ~= "table" or e.fresh or e.opened then return false end
	local now = N(time and time()) or 0
	return now - (e.since or now) < NEW_DAYS * 86400
end

local function flightLine(s)
	if s.complete then return W.Lf("All %d flight paths. Nice one!", s.total) end
	local one, other = s.checked[1], s.unchecked[1]
	if other then
		return W.Lf("%s: %d of %d. %s: open a flight map there to count it.", one.name, one.known, one.total, other.name)
	end
	return W.Lf("%d of %d flight paths", s.known, s.total)
end

local function rowLine(s)
	if s.reason then return s.reason.text end
	if s.stow == 0 then return flightLine(s) end
	local out = W.Plural(s.stow, "%d Stowaway out today", "%d Stowaways out today")
	if not s.flight then return out end
	if s.complete then return flightLine(s) end -- (said once)
	-- a continent not counted yet is left out of the two numbers: the page says to open a flight map there
	local counted = s.unchecked[1] and s.checked[1] or s
	return W.Lf("Flight map %d of %d", counted.known, counted.total) .. " \194\183 " .. out
end

-- the row stands above the drivers while something is true right now, or while a row with the flight map in it is "New"
local function rises(s) return s.reason ~= nil or (s.flight and isNew()) end

-- What the chip says, from Stowaways alone: "here" (a spot where the rider stands, gold), "count" (spots still out today)
-- or "done" (every spot of today picked up, muted), then its words, then its short form for a window too narrow for the
-- words on one line (the count alone; nothing for "here", the colour says it). "done" is always the dot alone: its
-- words are the tooltip's. nil: no chip (Stowaways off, nothing out or picked up today).
function FM.ChipState()
	local S = stow()
	if not S then return nil end
	local ok, got = S.Safe("chip", function()
		local reason = S.RowReason()
		if reason and reason.kind == "here" then return { "here", reason.text, "" } end
		local left = S.Left()
		if left > 0 then return { "count", W.Plural(left, "%d Stowaway out today", "%d Stowaways out today"), tostring(left) } end
		local spots, _, now = S.Today()
		if spots and #S.Visible(spots, now) > 0 then return { "done", "", "" } end -- (its words are the chip's tip: buildChip)
		return nil
	end)
	if ok and type(got) == "table" then return got[1], got[2], got[3] end
	return nil
end

-- today's spots of this side that a trip could still take in: not picked up, not over, no surprise still hidden; the
-- rare one first, then the earliest. nil with Stowaways off.
local function todaysSpots()
	local S = stow()
	if not S then return nil end
	local ok, list = S.Safe("double value", function()
		local spots, _, now = S.Today()
		if not spots then return nil end
		local out = {}
		for i, sp in ipairs(spots.slots) do
			if sp.to > now and not S.Got(spots.day, sp.id) and (not sp.surprise or S.Got(spots.day, sp.after)) then
				out[#out + 1] = { spot = sp, at = i }
			end
		end
		table.sort(out, function(a, b)
			local ra, rb = a.spot.rarity == "rare", b.spot.rarity == "rare"
			if ra ~= rb then return ra end
			if a.spot.from ~= b.spot.from then return a.spot.from < b.spot.from end
			return a.at < b.at
		end)
		return out
	end)
	return ok and list or nil
end

local function zoneOf(name)
	local p = name and W.ExactPlace(name)
	if not p then return nil end
	return p.kind == "zone" and p.name or p.zone
end


-- "one summon, two wins": for a lacked flight path that shares its place, else its zone, with a spot of today: the words (with the
-- place only where the row's own name is another one), and the creature; or nil
local function double(id, town, title, spots)
	if not spots then return nil end
	local master = W.FlightMasterPlace(id)
	local own = master and master.name
	local zone = zoneOf(own or town)
	local hit, where
	for _, e in ipairs(spots) do
		if e.spot.place == town or e.spot.place == own then hit, where = e.spot, e.spot.place break end
	end
	if not hit and zone then
		for _, e in ipairs(spots) do
			if zoneOf(e.spot.place) == zone then hit, where = e.spot, zone break end
		end
	end
	local built = stow()
	local creature = hit and built and built.BY_ID[hit.creature]
	if not creature then return nil end
	local hours = hit.to - hit.from >= built.TIMES.day and "24h" or (built.Clock(hit.from) .. "-" .. built.Clock(hit.to))
	local at = W.PlaceLabel(where)
	if at == title then return W.Lf("Flight path and %s, %s", creature.name, hours), creature end
	return W.Lf("%s: flight path and %s, %s", at, creature.name, hours), creature
end

-- one missing flight path: { id, title, sub, price, creature, place or key (what a click opens), tipTitle, tip }
local function pathItem(id, spots)
	local n = W.FLY.TaxiData().nodes[id]
	local town = W.Explore.PlaceOf(id)
	local e = W.Explore.For(id)
	local it = { id = id, title = town and W.PlaceLabel(town) or n[1] }
	it.tipTitle = it.title
	local tip, best = {}, e.drivers[1]
	if best then
		local d = best.d
		local who = S(d.short) or (S(d.name) and W.ShowName(S(d.name), "driver")) or ""
		it.sub = e.tier == 2 and W.Lf("%s, %d yards away", who, math.floor((best.yards or 0) + 0.5)) or W.Lf("with %s", who)
		it.price = KitMod.money(N(d.price) or 0)
		tip[1] = it.sub .. " \194\183 " .. it.price
		if e.tier == 1 and best.byPlace and town then it.place = town else it.key = d.key end
	else
		local nobodyTip = W.L["Nobody summons there right now"]
		tip[1] = nobodyTip
	end
	local both, creature = double(id, town, it.title, spots)
	if both then
		tip[#tip + 1] = both
		it.sub, it.both, it.creature, it.face = both, true, creature, creature.id
	end
	local minutes, from = W.Explore.Floor(id)
	if minutes then
		tip[#tip + 1] = W.Lf("From %s, your nearest flight path: a ride of at least %d min", from, minutes)
	end
	it.tip = table.concat(tip, "\n")
	return it
end

-- The row on Home and on "Where to?": { label, words, new, creature (its picture), here, done (all learned: said once), rises }
local function rowData()
	local s = FM.State()
	if not s then return nil end
	local built = stow()
	local d = { label = (s.reason or not s.flight) and W.L["STOWAWAYS"] or W.L["FLIGHT MAP"], words = rowLine(s), newWord = W.L["New"], isNew = isNew(),
		here = s.reason ~= nil and s.reason.kind == "here", done = s.complete and s.flight and not s.reason, rises = rises(s),
		live = s.reason ~= nil, flight = s.flight, state = s }
	if built and (s.reason or s.stow > 0) then
		built.Safe("row picture", function()
			local spots, _, now = built.Today()
			for _, sp in ipairs(spots and spots.slots or {}) do
				local key = s.reason and s.reason.key or nil
				local mine = key and (key .. ":"):find(":" .. sp.id .. ":", 1, true)
				if mine or not key and sp.from <= now and sp.to > now and not sp.surprise and not built.Got(spots.day, sp.id) then
					d.creature = built.BY_ID[sp.creature]
					break
				end
			end
		end)
	end
	return d
end

-- The chip beside "Where to?": { kind, words, short, tipTitle, tip }, or nil
local function chipData()
	local kind, words, short = FM.ChipState()
	if not kind then return nil end
	local doneTip = kind == "done" and W.L["All of today's Stowaways picked up."] or nil
	return { kind = kind, words = words, short = short, tipTitle = W.L["Stowaways"], tip = doneTip or words }
end

-- The page: { title, stow (Stowaways has its part), heading, count, big, small, goals = { { id, title, count, share } }, note (the continent not counted), open, openTitle,
-- none, noneTitle, names, foot }. open: paths with a driver, best first, then none: those without one that share a place with a
-- creature; names: the rest, a name each.
local function pageData()
	local sum, spots = summary(), todaysSpots()
	local d = { title = W.L["Explore"], stow = stow() ~= nil, heading = W.L["Flight map"], goals = {}, open = {}, none = {}, names = {} }
	for _, c in ipairs(sum.checked) do
		d.goals[#d.goals + 1] = { id = c.c.id, title = c.name, count = W.Lf("%d of %d", c.known, c.total), share = c.total > 0 and c.known / c.total or 0 }
		for _, id in ipairs(c.missing) do
			local it = pathItem(id, spots)
			local into = (it.place or it.key) and d.open or it.both and d.none or d.names
			into[#into + 1] = it
		end
	end
	for _, list in ipairs({ d.open, d.none }) do
		for i, it in ipairs(list) do it.first = i == 1 end
	end
	local open, all = #d.open, #d.open + #d.none + #d.names
	if sum.complete then
		d.big = W.Lf("All %d flight paths. Nice one!", sum.total)
	elseif #sum.checked > 0 then
		if all > 0 then d.small = W.Lf("%d to go \194\183 %d with a driver open now", all, open) end
		if sum.unchecked[1] then d.note = W.Lf("%s: not counted yet", sum.unchecked[1].name) end
	else
		local bigPara = W.L["Open any flight map once."] -- (Para: a part of the page that wraps and grows)
		local smallPara = W.L["Wuber then lists the flight paths this character still lacks, and who can summon you there."]
		d.big, d.small = bigPara, smallPara
	end
	d.complete = sum.complete
	d.openTitle, d.noneTitle = W.L["Driver open now"], W.L["No driver right now"]
	local footPara = W.L["Wuber counts your flight paths when you open a flight map. Nothing is sent."]
	local gotPara = W.L["Got one of these already? Open the flight map there and it's ticked off."]
	d.foot = all > 0 and footPara .. " " .. gotPara or footPara
	return d
end

-- The card beside the flight map: { title, big, small }, or nil when the continent of that map (map: its number, nil: any) lacks nothing
local function cardData(map)
	for _, c in ipairs(summary().checked) do
		if (not map or c.c.map == map) and #c.missing > 0 then
			return { title = W.L["FLIGHT PATHS NOTED"], big = W.Lf("%d of %d in %s", c.known, c.total, c.name),
				small = W.Lf("Wuber can show the %d you lack and who summons there.", #c.missing) }
		end
	end
	return nil
end

-- Mod.Data(arg) -> "row", "chip", "card", or the page (no arg)
function Mod.Data(arg)
	if arg == "row" then return rowData() end
	if arg == "chip" then return chipData() end
	if type(arg) == "table" and arg.card then return cardData(arg.map) end
	return pageData()
end

-- [acts]
local function mark(name, key)
	local d = W.db
	if type(d) ~= "table" then return end
	if type(d[name]) ~= "table" then d[name] = {} end
	d[name][key] = true
end

Mod.Acts = {
	open = function() UI.Show("flightmap") return true end,
	back = function() UI.Show("home") return true end,
	-- the Stowaways page
	shelf = function()
		local built = W.Stow
		if type(built) == "table" and type(built.OpenShelf) == "function" then return (built.Safe("chip", built.OpenShelf)) end
		return false, "closed"
	end,
	-- a flight path with a driver: the town's page, or that driver's (the player's own click: the page's button may be pressed at once)
	place = function(town)
		if UI.Picked then UI.Picked("request") end
		UI.Show("place", town)
		return true
	end,
	driver = function(key)
		if UI.Picked then UI.Picked("request") end
		UI.Show("confirm", key)
		return true
	end,
	-- the page was opened: no "New" on the row, no card beside the flight map any more
	opened = function()
		UI.state.manual = "flightmap"
		mark("explore", "opened")
		mark("hints", "flightPaths")
		return true
	end,
	-- the card was seen
	seen = function() mark("hints", "flightPaths") return true end,
	-- "all learned" was said
	told = function()
		st.shownDone = true
		local f = W.Char().fly
		if f then f.doneShown = true end
		return true
	end,
	show = function() -- the card's button
		Mod.Acts.seen()
		FM.HideCard()
		UI.Show("flightmap")
		return true
	end,
}

-- [draw]
-- Mod.Scroller(view) -> a page's column on glass (UI.Rider.Trips' soft edges), which says when more lies below. After each redraw
-- c:Redrawn(parts): the frames that go soft at its edges. c.sleeper = { portal, spot }: a portal that rests while it is out of view.
local function rouse(c)
	local s = c.sleeper
	local seen = s and s.portal and c:InView(s.spot) and true or false
	if not (s and s.portal) or s.awake == seen then return end
	s.awake = seen
	if seen then s.portal:Play() else s.portal:Stop() end
end
function Mod.Scroller(view)
	local c = W.Mod("UI.Rider.Trips").Scrolling(view, { scroll = true, cue = true })
	local soften = c.onScroll
	function c.onScroll(...)
		soften(...)
		rouse(c)
	end
	function c.Redrawn(self, parts)
		self:Layout()
		for i = 1, math.max(#parts, #self.soft) do self.soft[i] = parts[i] end
		self:Soften()
		rouse(self)
	end
	return c
end

local function washed(f, radius)
	-- ("late": no pictures before the first hover. The game takes no strength for a picture while its window fades in, so one made or
	-- shown then stays solid, and hides the words: it waits until the fade is over)
	f.wash = T.Rounded(f, T.ROW.clear, radius, "BACKGROUND", 0, nil, "late")
	local function paint() f.wash:SetColor("white", f.washOn and 0.06 or 0) end
	local function wash(on)
		f.washOn = on
		if on and T.Fades(f) then T.AfterFade(f, f.wash, paint) else paint() end
	end
	f:HookScript("OnEnter", function() wash(true) end)
	f:HookScript("OnLeave", function() wash(false) end)
	f:HookScript("OnHide", function() wash(false) end)
end

---------------------------------------------------------------------------
-- The row on Home and on "Where to?"
---------------------------------------------------------------------------

local ROW = { face = 34, gap = 10, top = 7, edge = 5, under = 2, chevron = 12, line = 6 } -- (no taller than the row of 2.9.5: an empty Ride page has room for that, not more)

-- how tall the row is with words this tall; compact: the words alone
local function rowHigh(words, compact)
	if compact then return math.ceil(ROW.line + words + ROW.line) end
	return math.ceil(math.max(ROW.face + 2 * ROW.edge, ROW.top + T.DrawnSize("caption") + 4 + words + ROW.top))
end

local function buildRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(INNER, 56)
	r:RegisterForClicks("LeftButtonUp")
	T.Surface(r, "plain")
	washed(r, 14)
	r.disc = T.Circle(r, 32, "accent", "ARTWORK")
	r.pin = T.Icon(r, "pin", 16, "accent", "OVERLAY")
	r.pin:SetPoint("CENTER", r.disc, "CENTER")
	r.label = T.Text(r, "caption", "quiet", "LEFT", "bold")
	r.tag = T.Text(r, "caption", "link", "LEFT", "bold")
	r.tag:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
	r.line = T.Text(r, "sub", "white", "LEFT", "medium")
	r.chevron = T.Icon(r, "chevron", ROW.chevron, "offText", "ARTWORK")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", -PAD, 0)
	T.Press(r)
	safeScript(r, "OnClick", function() UI.Act(Mod, "open") end)
	T.Tip(r, W.L["Explore"])
	function r.Fit(self, width)
		local x = PAD + ROW.face + ROW.gap
		local words = T.FitPart(self.line, width - x - ROW.gap - ROW.chevron - PAD)
		local high = rowHigh(words, self.compact)
		local top = self.compact and ROW.line or math.floor((high - T.DrawnSize("caption") - 4 - words) / 2)
		T.PlaceOnce(self.label, "TOPLEFT", self, "TOPLEFT", x, -top)
		T.PlaceOnce(self.line, "TOPLEFT", self, "TOPLEFT", x, -(self.compact and top or top + T.DrawnSize("caption") + 4))
		T.PlaceOnce(self.disc, "CENTER", self, "LEFT", PAD + ROW.face / 2, 0)
		self:SetSize(width, high)
		self.words = words
		return high
	end
	return r
end

local function paintRow(r, d, compact)
	r.compact = compact and true or false
	-- (the row's label is as wide as its words)
	r.label:SetText(d.label)
	r.tag:SetText(d.newWord)
	r.label:SetShown(not compact)
	r.tag:SetShown(d.isNew and not compact)
	r.line:SetText(d.words)
	r.line:SetTextColor(T.RGB(d.here and "fare" or "white"))
	local face = d.creature
	if face and not r.creature and Mod.Creature then
		r.creature = Mod.Creature(r, ROW.face)
		r.creature:SetPoint("CENTER", r.disc, "CENTER")
	end
	if r.creature then
		r.creature:SetShown(face ~= nil and not compact)
		if face then r.creature:Set(face, "calm") end
	end
	local pin = not (face and r.creature) and not compact
	r.disc:SetShown(pin)
	r.disc:SetVertexColor(T.RGB("accent", 0.18))
	r.pin:SetShown(pin)
	local h = r:Fit(r.wide or INNER)
	st.lineH = r.words
	if d.done then UI.Act(Mod, "told") end
	return h
end

local function rowFor(key, parent)
	local r = st.rows[key]
	if not r or r:GetParent() ~= parent then
		if r then r:Hide() end
		r = buildRow(parent)
		st.rows[key] = r
	end
	return r
end

local function hideRow(key)
	local r = st.rows[key]
	if r then r:Hide() end
end

-- The driver list's row. Home asks "top" first (there while it rises and drivers are listed), then, with an
-- empty list, "empty" as the last card above the empty state (Home hides it again when that leaves no room), or
-- "under" the driver rows (its standing place). tight (said with "top", kept for "under"): the folded list with "Your
-- usual" or "For you" in it has no room above the drivers, so the row stays under them. Returns the room used and the
-- row; never throws (0 on any error).
function FM.HomeSlot(content, x, y, where, empty, tight)
	local ok, h, row = pcall(function()
		if where == "top" then st.live, st.topUsed, st.tight, st.tail = false, 0, tight, nil end
		local s = Mod.Data("row")
		if not s then hideRow("list") return 0 end
		local up = s.rises and not st.tight
		-- (2.7.0) something true right now (a Stowaway where you stand) lifts the row above the drivers only while that
		-- leaves the page as it was: FM.Settle counts the room after the layout and says "compact" (one line) or "tail"
		-- (the very end of the page, gone when it alone would start the scroll); the layout is run again once
		st.live = s.live and up
		local held = st.live and st.mode == "tail"
		if held then up = false end
		if where == "top" then
			if empty or not up then hideRow("list") return 0 end
		elseif where == "under" and (empty or up) then
			return 0
		end
		-- (2.7.0) Stowaways alone with nothing live, drivers listed: not between the list and what is under it, but at the
		-- very end of the page (FM.TailSlot)
		if where == "under" and ((not s.flight and not s.live) or held) then
			st.tail, st.tailX = s, x
			hideRow("list")
			return 0
		end
		local r = rowFor("list", content)
		local small = where == "top" and st.live and st.mode == "compact"
		local rh = paintRow(r, s, small)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
		r:Show()
		if where == "top" then st.topUsed = rh + 8 end
		return rh + 8, r
	end)
	if not ok then W.Error("flight map", h) return 0 end
	return h or 0, row
end

--- The Stowaways-only row, at the very end of the page (content, height tall, in a view that tall): HomeSlot "under"
--- kept it back. It pushes nothing down, and it stays off when it alone would make a page that fits start to scroll.
--- Returns the room used; never throws (0 on any error).
function FM.TailSlot(content, height, view)
	local s = st.tail
	st.tail = nil
	if not s then return 0 end
	local ok, h = pcall(function()
		local r = rowFor("list", content)
		local rh = paintRow(r, s) + 8
		if height <= view + 1 and height + rh > view + 1 then r:Hide() return 0 end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", content, "TOPLEFT", st.tailX, -height)
		r:Show()
		return rh
	end)
	if not ok then W.Error("flight map", h) return 0 end
	return h or 0
end

--- After a layout of a page with drivers (content tall, in a view that tall; before TailSlot): does the row that stands
--- above the drivers for something live keep the page as it was? Whole (a label and a line) when the page still fits with
--- it, or when the end of the page is out of sight by more than the row is tall (nothing the player sees is pushed away);
--- one line when only that keeps a page that fits from scrolling; else held to the end of the page (where it is gone if
--- it alone would start the scroll), so the controls under the drivers (Show, the Group Finder button) stay where they
--- were. True when that changed, so Home lays the page out again once.
function FM.Settle(height, view)
	local ok, changed = pcall(function()
		if not st.live or not st.lineH then st.mode = nil return false end
		local base = height - (st.topUsed or 0)
		local whole, one = rowHigh(st.lineH) + 8, rowHigh(st.lineH, true) + 8
		local want
		if base + whole <= view + 1 or base > view + 1 + whole then want = nil
		elseif base + one <= view + 1 then want = "compact"
		else want = "tail" end
		if want == st.mode then return false end
		st.mode = want
		return true
	end)
	if not ok then W.Error("flight map", changed) return false end
	return changed == true
end

--- The empty list's place for the row: the last card above the empty state.
function FM.EmptySlot(s, content, x)
	local h, row = FM.HomeSlot(content, x, s.listTop, "empty")
	if not row then return end
	s.flightRow, s.flightH, s.flightPrev = row, h, s.emptyUnder
	s.listTop, s.emptyUnder = s.listTop + h, row
end

-- The empty list with the Group Finder card under the row: the row steps aside before the card would have to move
-- below the empty state (the card gets a ride now; the row does not).
function FM.Yield(s, content, pad)
	local h = s.flightH
	s.flightRow:Hide()
	s.flightRow = nil
	local y = s.listTop - (s.gfBlockH or 0) - 8 - h
	s.gfFirst:ClearAllPoints()
	if s.flightPrev then
		s.gfFirst:SetPoint("TOPLEFT", s.flightPrev, "BOTTOMLEFT", 0, -8)
	else
		s.gfFirst:SetPoint("TOPLEFT", content, "TOPLEFT", pad, -y)
	end
	s.listTop, s.preGfTop, s.preGfUnder = s.listTop - h, s.preGfTop - h, s.flightPrev
end

-- No room for the empty state beside it: the row steps aside and the empty state takes its old place (belowGF:
-- the Group Finder card has moved under the empty state, so the row is the last card above it). Returns the card now
-- above the empty state, and how far down the list the empty state starts.
function FM.DropEmpty(s, e, clip, gap, pad, belowGF)
	s.flightRow:Hide()
	s.flightRow = nil
	local under, top = s.flightPrev, nil
	if belowGF then
		s.preGfUnder, s.preGfTop = under, s.preGfTop - s.flightH
		top = s.preGfTop
	else
		s.emptyUnder, s.listTop = under, s.listTop - s.flightH
		top = s.listTop
	end
	e:ClearAllPoints()
	if under then
		e:SetPoint("TOPLEFT", under, "BOTTOMLEFT", -pad, -gap)
	else
		e:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
	end
	e:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", 0, 0)
	return under, under and (top - UI.LIST_PAD + 4) or 0
end

-- The row on "Where to?", right above "See all drivers". `lowest` is the last thing the page says above it: with no
-- room under that, the row drops its label and keeps its line, and with no room for that either it stays away.
-- Text is never cut or covered.
function FM.WhereSlot(parent, above, lowest)
	W.Safe("flight map", function()
		local s = Mod.Data("row")
		if not s then hideRow("where") return end
		local r = rowFor("where", parent)
		r:ClearAllPoints()
		r:SetPoint("BOTTOM", above, "TOP", 0, 6)
		r:Show()
		local function fits()
			local top, bottom = N(r:GetTop()), lowest and N(lowest:GetBottom())
			return not (top and bottom) or top <= bottom - 2
		end
		paintRow(r, s)
		if fits() then return end
		paintRow(r, s, true)
		if not fits() then r:Hide() end
	end)
end

---------------------------------------------------------------------------
-- The chip beside "Where to?"
---------------------------------------------------------------------------

local CHIP_H, CHIP_GAP, CHIP_CHROME = 24, 8, 34 -- the pill's own height, its gap to the heading, dot and padding

local function buildChip(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(120, CHIP_H)
	c:RegisterForClicks("LeftButtonUp")
	c.fill = T.PillFill(c, "raised", CHIP_H, "BACKGROUND", 0) -- (its fill and dot are painted in paintChip)
	c.dot = T.Circle(c, 8, "gold", "ARTWORK")
	c.dot:SetPoint("LEFT", c, "LEFT", 10, 0)
	-- the words: one line, or the short form when they do not fit (paintChip)
	c.label = T.Text(c, "caption", "white", "LEFT", "bold")
	c.label:SetPoint("LEFT", c.dot, "RIGHT", 6, 0)
	Try(c.label, "SetWordWrap", false)
	T.Lines(c.label, 1)
	T.Press(c, { fill = c.fill })
	safeScript(c, "OnClick", function() UI.Act(Mod, "shelf") end)
	T.Tip(c, function(f) return f.tipTitle end, function(f) return f.tipWords end)
	return c
end

-- its colours and words, in at most this much room for the words: on ONE line, or the short form (the count alone, or the dot
-- alone): it never takes two lines, whatever the language, window or size ("done" is always the dot)
local function layChip(c, d, room)
	local kind, words, w1 = d.kind, d.words, 0
	c.label:SetTextColor(T.RGB(kind == "here" and "fare" or kind == "done" and "quiet" or "white"))
	c.dot:SetVertexColor(T.RGB(kind == "done" and "accent" or "fare"))
	c.fill:SetColor(kind == "here" and "gold" or "raised", kind == "here" and 0.16 or nil)
	c.tipTitle, c.tipWords, c.kind = d.tipTitle, d.tip, kind
	c.label:SetWidth(room)
	c.label:SetText(words)
	if words ~= "" and math.ceil(T.FitWidth(c.label, words)) > room then words = d.short or "" end
	c.label:SetText(words)
	c.label:SetShown(words ~= "")
	c.dot:ClearAllPoints()
	if words ~= "" then
		w1 = math.min(room, math.ceil(T.FitWidth(c.label, words)))
		c.label:SetWidth(w1)
		c.dot:SetPoint("LEFT", c, "LEFT", 10, 0)
	else
		c.dot:SetPoint("CENTER", c, "CENTER", 0, 0)
	end
	c:SetSize(words ~= "" and (w1 + CHIP_CHROME) or CHIP_H, CHIP_H)
	c.fill:SetHeight(CHIP_H)
end

-- the heading and the line under it as they are with no chip
local function plainHeading(w)
	local head = w.heading
	if head and w.chipWide then
		w.chipWide = nil
		head:SetWidth(INNER)
		if w.count then w.count:ClearAllPoints(); w.count:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -(w.countGap or 2)) end
	end
end

local function paintChip(c, w, d)
	local head = w.heading
	local headW = math.min(INNER - 80, math.ceil(T.FitWidth(head, head:GetText() or "")) + 12)
	head:SetWidth(headW)
	local line = math.max(T.DrawnSize("heading") + 4, math.ceil(N(head:GetStringHeight()) or 0))
	layChip(c, d, INNER - headW - CHIP_GAP - CHIP_CHROME)
	local top = 8 + math.floor((line - CHIP_H) / 2)
	c:ClearAllPoints()
	c:SetPoint("TOPRIGHT", w, "TOPLEFT", PAD + INNER, -top)
	-- a chip taller than the heading line and its gap moves the line under it down, so nothing overlaps (0 unless the heading's
	-- own line is shorter than the chip)
	local extra = math.max(0, top + CHIP_H - (8 + line) - 2) -- (the 2 is the gap the line already keeps)
	if w.count then w.count:ClearAllPoints(); w.count:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -(w.countGap or 2) - extra) end
	w.chipWide = true
	c:Show()
end

--- The chip beside the heading of "Where to?": how many of today's Stowaways are still out, "A Stowaway is here!" in
--- gold when one is where the rider stands, a muted dot (its tip: "All of today's Stowaways picked up.") when none is
--- left. One line high, on the heading's line; a click opens the Stowaways page. Gone with Stowaways off. Never throws.
function FM.WhereChip(w)
	W.Safe("flight map", function()
		if type(w) ~= "table" or not w.heading then return end
		local d = Mod.Data("chip")
		local c = st.chip
		if not d then
			if c then c:Hide() end
			plainHeading(w)
			return
		end
		if not c or c:GetParent() ~= w then
			if c then c:Hide() end
			c = buildChip(w)
			st.chip = c
		end
		paintChip(c, w, d)
	end)
end


---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local PATH = { disc = 32, face = 40, gap = 10, air = 5, under = 2, chevron = 12, name = 6, bar = 5 }
local TOP = { ring = 150, icon = 84 }

-- With Stowaways off the flight map has the portal
local function buildTop(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(TOP.ring)
	f.portal = W.FX.Portal(f, TOP.ring, { ring = true })
	if f.portal then f.portal:SetPoint("CENTER", f, "CENTER") end
	f.over = CreateFrame("Frame", nil, f)
	f.over:SetAllPoints(f)
	f.over:SetFrameLevel(f:GetFrameLevel() + 6)
	f.icon = T.Icon(f.over, "ms_pin", TOP.icon, { 1, 1, 1 }, "OVERLAY")
	f.icon:SetPoint("CENTER", f, "CENTER")
	return f
end

-- A continent: its name, how many of its flight paths, and a line that fills
local function buildGoal(parent)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0, gap = PATH.name })
	f.title, f.count = T.Text(c.body, "body", "white", "LEFT", "bold"), T.Text(c.body, "sub", "quiet", "RIGHT", "medium")
	c:Row({ f.title, f.count }, { fill = f.title })
	f.bar = c:Add(T.Bar(c.body, INNER, PATH.bar, "accent"))
	return f
end
local GOAL_FIELDS = { "title", "count", "share" }
local function paintGoals(goals, list)
	for i, f in ipairs(goals) do
		local it = list[i]
		f:SetShown(it ~= nil)
		if it and T.Changed(f, it, GOAL_FIELDS) then
			f.title:SetText(it.title)
			f.count:SetText(it.count)
			f.bar:SetValue(it.share, T.MayMove(f) ~= "off")
		end
	end
end

-- A flight path: a line on the glass, no card. Where, who, the fare; a creature in place of the pin where one trip gets both.
local PATH_FIELDS = { "title", "sub", "price", "face", "both", "place", "key", "first", "tipTitle", "tip" }
local function buildPath(host)
	local r = CreateFrame("Button", nil, host)
	r:RegisterForClicks("LeftButtonUp")
	r.line = T.Line(r, "white", 0.1)
	r.line:SetHeight(1)
	r.line:SetPoint("BOTTOMLEFT", r, "TOPLEFT", PATH.face + PATH.gap, 2) -- (in the middle of the list's gap)
	r.line:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", 0, 2)
	washed(r, 12)
	r.disc = T.Circle(r, PATH.disc, "accent", "ARTWORK")
	r.disc:SetPoint("CENTER", r, "LEFT", PATH.face / 2, 0)
	r.pin = T.Icon(r, "pin", 16, "accent", "OVERLAY")
	r.pin:SetPoint("CENTER", r.disc, "CENTER")
	r.title, r.sub = T.Text(r, "body", "white", "LEFT", "bold"), T.Text(r, "sub", "quiet", "LEFT", "regular")
	r.price = T.Text(r, "body", "fare", "RIGHT", "bold")
	r.price:SetPoint("RIGHT", r, "RIGHT", -(PATH.chevron + PATH.gap), 0)
	r.chevron = T.Icon(r, "chevron", PATH.chevron, "offText", "ARTWORK")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	local function shut(self) local it = self.wuberShown return not (it and (it.place or it.key)) end
	T.Press(r, { inactive = shut })
	safeScript(r, "OnClick", function(self)
		local it = self.wuberShown
		if shut(self) then return end
		if it.place then UI.Act(Mod, "place", it.place) else UI.Act(Mod, "driver", it.key) end
	end)
	T.Tip(r, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
	function r.Natural(self, width)
		local it = self.wuberShown
		local side = it.price and PATH.chevron + 2 * PATH.gap + math.ceil(T.FitWidth(self.price, it.price)) or 0
		local room = math.max(60, width - PATH.face - PATH.gap - side)
		self.titleHigh = T.FitPart(self.title, room)
		self.wordsHigh = self.titleHigh + PATH.under + T.FitPart(self.sub, room)
		return math.ceil(math.max(PATH.face, self.wordsHigh) + 2 * PATH.air)
	end
	function r.Fit(self, width)
		local high = math.max(self:Natural(width), self.rowHigh or 0)
		local top = math.floor((high - self.wordsHigh) / 2)
		T.PlaceOnce(self.title, "TOPLEFT", self, "TOPLEFT", PATH.face + PATH.gap, -top)
		T.PlaceOnce(self.sub, "TOPLEFT", self, "TOPLEFT", PATH.face + PATH.gap, -(top + self.titleHigh + PATH.under))
		self:SetSize(width, high)
		return high
	end
	return r
end
local function paintPath(r, it)
	r.line:SetShown(not it.first)
	r.title:SetText(it.title)
	r.sub:SetText(it.sub or "")
	r.sub:SetTextColor(T.RGB(it.both and "accent" or "quiet"))
	r.price:SetText(it.price or "")
	r.chevron:SetShown(it.place ~= nil or it.key ~= nil)
	if it.creature and not r.creature and Mod.Creature then
		r.creature = Mod.Creature(r, PATH.face)
		r.creature:SetPoint("LEFT", r, "LEFT", 0, 0)
	end
	if r.creature then
		r.creature:SetShown(it.creature ~= nil)
		if it.creature then r.creature:Set(it.creature, "calm") end
	end
	local pin = not (it.creature and r.creature)
	r.disc:SetShown(pin)
	r.disc:SetVertexColor(T.RGB("accent", 0.18))
	r.pin:SetShown(pin)
end
local function buildPaths(parent)
	local l = T.List(parent, { scroll = false, gap = "gap.small", fields = PATH_FIELDS, build = buildPath, paint = paintPath })
	l.rows = {}
	local set, fit = l.Set, l.Fit
	function l.Set(self, items)
		set(self, items)
		for i = 1, math.max(#items, #self.rows) do self.rows[i] = items[i] and self:Row(items[i].id) or nil end
	end
	function l.Fit(self, width) -- (all as tall as the tallest)
		local high = 0
		for _, r in ipairs(self.rows) do high = math.max(high, r:Natural(width)) end
		for _, r in ipairs(self.rows) do r.rowHigh = high end
		return fit(self, width)
	end
	return l
end

-- The flight paths nobody drives to now: their names, in two columns; the rest is in each one's tooltip
local NAMES = { gap = 12, air = 4 }
local function buildNames(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.cells = {}
	function f.Set(self, items)
		self.n = #items
		for i = 1, math.max(#items, #self.cells) do
			local cell, it = self.cells[i], items[i]
			if it and not cell then
				cell = CreateFrame("Frame", nil, self)
				cell.name = T.Text(cell, "sub", "quiet", "LEFT", "medium")
				cell.name:SetPoint("LEFT", cell, "LEFT", 0, 0)
				cell:EnableMouse(true)
				T.Tip(cell, function(own) return own.it and own.it.tipTitle end, function(own) return own.it.tip end)
				self.cells[i] = cell
			end
			if cell then
				cell.it = it
				cell:SetShown(it ~= nil)
				if it then cell.name:SetText(it.title) end
			end
		end
	end
	function f.Fit(self, width)
		local wide, high = math.floor((width - NAMES.gap) / 2), 0
		for i = 1, self.n or 0 do high = math.max(high, T.FitPart(self.cells[i].name, wide)) end
		high = high + 2 * NAMES.air
		local rows = math.ceil((self.n or 0) / 2)
		for i = 1, self.n or 0 do -- (down the first column, then the second)
			local col, row = math.floor((i - 1) / rows), (i - 1) % rows
			self.cells[i]:SetSize(wide, high)
			T.PlaceOnce(self.cells[i], "TOPLEFT", self, "TOPLEFT", col * (wide + NAMES.gap), -row * high)
		end
		self:SetSize(width, math.max(1, rows * high))
		return rows * high
	end
	return f
end

local function buildPage(s)
	local c = Mod.Scroller(s.view)
	s.column = c
	local function line(size, tone, just, weight)
		local fs = T.Text(c.body, size, tone, just or "LEFT", weight)
		return c:Row({ fs }, { fill = fs }), fs
	end
	s.top = buildTop(c.body)
	s.headRow, s.head = line("heading", "white", "LEFT", "bold")
	s.bigRow, s.big = line("title", "white", "CENTER", "bold")
	s.goals = { buildGoal(c.body), buildGoal(c.body) }
	s.smallRow, s.small = line("sub", "quiet", "LEFT", "medium")
	s.noteRow, s.note = line("sub", "quiet", "LEFT", "regular")
	s.openRow, s.openTitle = line("heading", "white", "LEFT", "bold")
	s.open = buildPaths(c.body)
	s.noneRow, s.noneTitle = line("heading", "white", "LEFT", "bold")
	s.none, s.names = buildPaths(c.body), buildNames(c.body)
	s.footRow, s.foot = line("caption", "quiet", "LEFT", "regular")
	s.fixed = { s.top, s.headRow, s.bigRow, s.goals[1], s.goals[2], s.smallRow, s.noteRow, s.openRow, s.noneRow, s.footRow }
	s.soft = {}
end

-- what stands where: Stowaways' part over the flight map, or the flight map alone, with the portal
local function arrange(s, shelf)
	local c = s.column
	c:Clear()
	if shelf then c:Add(shelf) else c:Add(s.top) end
	c:Add(s.headRow, { gap = 28 })
	c:Add(s.bigRow, { gap = shelf and "gap.big" or 16 })
	c:Add(s.goals[1], { gap = 18 })
	c:Add(s.goals[2], { gap = 14 })
	c:Add(s.smallRow, { gap = "gap.big" })
	c:Add(s.noteRow, { gap = "gap.usual" })
	c:Add(s.openRow, { gap = 24 })
	c:Add(s.open, { gap = "gap.usual" })
	c:Add(s.noneRow, { gap = 24 })
	c:Add(s.none, { gap = "gap.usual" })
	c:Add(s.names, { gap = "gap.usual" })
	c:Add(s.footRow, { gap = 24 })
	c.sleeper = shelf and { portal = shelf.hero.portal, spot = shelf.hero.bed } or { portal = s.top.portal, spot = s.top }
	s.shelf, s.arranged = shelf, true
end

-- what goes soft at the edges: every part that is there now
local function softParts(s)
	local soft, n = s.soft, 0
	local function add(list, count) for i = 1, count or #list do n = n + 1 soft[n] = list[i] end end
	add(s.fixed)
	if s.shelf then add(s.shelf.soft) end
	add(s.open.rows)
	add(s.none.rows)
	add(s.names.cells, s.names.n)
	for i = #soft, n + 1, -1 do soft[i] = nil end
	s.column:Redrawn(soft)
end

local function paint(s, d, shelf)
	if not s.arranged or s.shelf ~= shelf then arrange(s, shelf) end
	s.top:SetShown(not shelf)
	s.frame.title:SetText(d.title)
	s.head:SetText(shelf and d.heading or "")
	s.big:SetText(d.big or "")
	paintGoals(s.goals, d.goals)
	s.small:SetText(d.small or "")
	s.note:SetText(d.note or "")
	for _, fs in ipairs({ s.big, s.small }) do fs:SetJustifyH((shelf or d.goals[1] and not d.complete) and "LEFT" or "CENTER") end
	T.SetFont(s.big, shelf and "body" or "title", "bold")
	s.openTitle:SetText(#d.open > 0 and d.openTitle or "")
	s.open:SetShown(#d.open > 0)
	s.open:Set(d.open)
	s.noneTitle:SetText(#d.none + #d.names > 0 and d.noneTitle or "")
	s.none:SetShown(#d.none > 0)
	s.none:Set(d.none)
	s.names:SetShown(#d.names > 0)
	s.names:Set(d.names)
	s.foot:SetText(d.foot)
	softParts(s)
end

---------------------------------------------------------------------------
-- The card beside the flight map (once per account)
---------------------------------------------------------------------------

local CARD_W = 250

local function buildCard()
	local c = UI.Float("WuberFlightCard", { what = "bird", near = function() return st.near end, width = CARD_W, mod = Mod,
		onClose = function(byPlayer)
			st.cardShown = false
			if byPlayer then UI.Act(Mod, "seen") end
		end })
	c.big = c.column:Add(T.Text(c.column.body, "title", "white", "LEFT", "bold"))
	c.sub = c.column:Add(T.Text(c.column.body, "sub", "quiet", "LEFT", "regular"))
	c.show = c.column:Foot(T.Pill(c.column.foot, "", "primary", 100, 34), { gap = "gap.big" })
	c.show:Offer({ label = W.L["Show me"], act = "show", style = "primary", tipTitle = W.L["Explore"] }, Mod)
	return c
end
local function paintCard(c, d)
	c:SetTitle(d.title)
	c.big:SetText(d.big)
	c.sub:SetText(d.small)
	c.column:Layout()
end

-- [end]
-- What Home and "Where to?" draw as blocks. arg.explore, when the page says it: false (no row), or the one place it wants the row in
-- ("top", "under", "tail"); arg.exploreCompact: one line, no label. Else: at the top while something is true right now or the row is
-- "New"; under the drivers with a flight map counted; at the page's end for the Stowaways alone.
local function rowBlock(at)
	return {
		Data = function(arg)
			local want = type(arg) == "table" and arg.explore
			if want == false and type(arg) == "table" and arg.explore ~= nil then return nil end
			local d = Mod.Data("row")
			if not d then return nil end
			local place = want or d.rises and "top" or d.flight and "under" or "tail"
			d.compact = type(arg) == "table" and arg.exploreCompact or nil
			return place == at and d or nil
		end,
		Build = buildRow,
		Paint = function(r, d)
			r.wide = N(r:GetWidth())
			paintRow(r, d, d.compact)
			r.wide = nil
		end,
	}
end
for _, at in ipairs({ "top", "under", "tail" }) do UI.Block("home", "explore_" .. at, rowBlock(at)) end
UI.Block("where", "explore_row", { Data = function() return Mod.Data("row") end, Build = buildRow, Paint = function(r, d) paintRow(r, d) end })
UI.Block("where", "explore_chip", { Data = function() return Mod.Data("chip") end, Build = function(parent)
	local c = buildChip(parent)
	function c.flowNeed(self) return N(self:GetWidth()) or CHIP_H end
	return c
end, Paint = function(c, d) layChip(c, d, 190) end })

-- a creature's picture, while Stowaways is built
function Mod.Creature(parent, size)
	local built = W.Stow
	return type(built) == "table" and type(built.Creature) == "function" and built.Creature(parent, size) or nil
end

local function updatePage(s)
	if not s.column then buildPage(s) end
	local d = Mod.Data()
	local shelf
	if d.stow and type(W.Stow.ExploreShelf) == "function" then
		local _, made = W.Stow.ExploreShelf(s.column.body, WIN_W - 2 * T.Look("pad.page"))
		shelf = made
		if shelf then shelf.onResize = s.shelfRedrawn end
	end
	paint(s, d, shelf)
end

-- The pushed page (UI.Window: a Ride page, UI.AddPage). Its parts are made when it is first opened.
function FM.Build(body)
	local s = {}
	local page = UI.Page(body, { plain = true, onBack = function()
		UI.Act(Mod, "back")
		return true -- (UI.Show moves the page)
	end })
	local f = page.frame
	s.frame, s.back, f.title = f, page.back, page.title
	f.title:SetPoint("LEFT", s.back, "RIGHT", 12, 0)
	f.title:SetPoint("RIGHT", f, "TOPRIGHT", -92, -30)
	s.view = CreateFrame("Frame", nil, f)
	s.view:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -UI.HEAD_ROW - 2)
	s.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	function s.update()
		if f:IsShown() then updatePage(s) end
	end
	-- (Stowaways looks again every two seconds and calls this when something in its part moved)
	function s.shelfRedrawn()
		if f:IsVisible() and s.shelf then softParts(s) end
	end
	function s.enter()
		UI.Act(Mod, "opened")
		FM.HideCard()
		updatePage(s)
		s.column.scroll:ScrollTo(0, true)
	end
	st.page = s
	UI.AddPage("flightmap", s, 2)
	return s
end

---------------------------------------------------------------------------
-- When the card may show
---------------------------------------------------------------------------

local function mapFrame()
	for _, m in ipairs({ TaxiFrame or false, FlightMapFrame or false }) do
		if m and type(m.IsShown) == "function" and W.Plain(m:IsShown()) == true then return m end
	end
	return nil
end

function FM.HideCard()
	st.cardShown = false
	if st.card then st.card:Close() end
end

function FM.Card() return st.card end

-- an empty frame where the flight map stands, for the card's screenshots
function FM.StandIn()
	st.stand = st.stand or CreateFrame("Frame", nil, UIParent)
	st.stand:SetSize(300, 340)
	st.stand:ClearAllPoints()
	st.stand:SetPoint("LEFT", UIParent, "LEFT", 40, 0)
	st.stand:Show()
	return st.stand
end

-- Called by UI.Bird when the flight map is open and it has no offer of its own. Shown once per account, the
-- first time a continent with a path missing was just counted; a moment it cannot show is dropped, not queued.
function FM.TryCard(standIn) -- (standIn: a screenshot's and the layout check's stand-in for the flight map)
	local d = W.db
	if (st.cardShown and not standIn) or not (W.FLIGHTMAP_ON == true and type(d) == "table" and d.flightMapCard ~= false) then return false end
	if d.tipsOn == false or d.birdTip == false or d.flightOffers == false then return false end
	if type(d.hints) == "table" and d.hints.flightPaths then return false end
	if not d.coach or not UI.MayOpen("bird") then return false end
	local News = W.Mod("UI.WhatsNew")
	if not standIn and type(News) == "table" and type(News.Pending) == "function" and News.Pending() then return false end
	local map = standIn or mapFrame()
	if not map then return false end
	local here = type(GetTaxiMapID) == "function" and N(select(2, pcall(GetTaxiMapID))) or nil
	local data = Mod.Data({ card = true, map = here })
	if not data then return false end
	st.card, st.near = st.card or buildCard(), map
	paintCard(st.card, data)
	st.cardShown = st.card:Open() == true
	return st.cardShown
end

-- the day's count changed (a pickup, the switch): the chip and the page say so at once
local function again()
	local c = st.chip
	if c and c:GetParent() then FM.WhereChip(c:GetParent()) end
	if st.page then W.Safe("flight map", st.page.update) end
end
W.Listen("STOW", again)
W.Listen("SETTINGS", function(key) if key == "stowOff" then again() end end)

-- the player's own close of the flight map counts as seen; a fight hiding it does not
W.On("TAXIMAP_CLOSED", function()
	if st.cardShown then
		UI.Act(Mod, "seen")
		FM.HideCard()
	end
end)
W.On("PLAYER_REGEN_DISABLED", function() FM.HideCard() end)

-- who had Wuber before this version (the row's "New" tag): told at login, while the game still knows
W.OnLogin(function()
	local d = W.db
	if type(d) ~= "table" then return end
	if type(d.explore) ~= "table" then d.explore = { fresh = W.freshInstall == true or nil } end
	if not d.explore.since then d.explore.since = N(time and time()) or nil end
end)

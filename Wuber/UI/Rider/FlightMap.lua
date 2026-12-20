-- Module: UI.Rider.FlightMap
-- Purpose: Explore (2.7.0): its row on the Ride page, its page with two shelves (the Stowaways shelf, then the flight
--   paths this character lacks and who can summon the player there) and the once-per-account card beside the flight
--   map. A lacked flight path in the same place or zone as one of today's spots says so. Reads only: nothing is sent,
--   nothing is clicked for the player; a row opens the place page or the driver's page Wuber already has.
-- API: W.UI.FlightMap, W.UI.FlightMap.State, W.UI.FlightMap.HomeSlot, W.UI.FlightMap.EmptySlot,
--   W.UI.FlightMap.Yield, W.UI.FlightMap.DropEmpty, W.UI.FlightMap.TailSlot, W.UI.FlightMap.Settle, W.UI.FlightMap.WhereSlot, W.UI.FlightMap.WhereChip, W.UI.FlightMap.ChipState, W.UI.FlightMap.Build,
--   W.UI.FlightMap.Card, W.UI.FlightMap.TryCard, W.UI.FlightMap.HideCard, W.UI.FlightMap.StandIn
-- Internals: buildRow, paintRow, buildChip, paintChip, buildPage, updatePage, buildCard, continentName
-- Uses: UI.Kit, Core.Places, Core.FlightKnown, Net.Explore
-- Later: UI.Rider.Home (the two slots), UI.Window (the page), UI.Bird (the card), UI.Stow.Card (through W.Stow, only
--   while Stowaways is built: the shelf, the row's count and reason, today's spots)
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
local A = T.Animate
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

local st = { rows = {}, shownDone = false, card = nil, cardShown = false }

local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error("flight map", err) end
	end)
end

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

---------------------------------------------------------------------------
-- The row
---------------------------------------------------------------------------

local function buildRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(INNER, 56)
	r:RegisterForClicks("LeftButtonUp")
	r.bg = T.Rounded(r, "card", 14, "BACKGROUND", 0)
	r.label = T.Text(r, "caption", "accent", "LEFT", "bold")
	r.label:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -8)
	r.tag = T.Text(r, "caption", "teal", "LEFT", "bold")
	r.tag:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
	r.line = T.Para(r, "sub", "white", INNER - PAD * 2 - 20, "medium")
	r.chevron = T.Text(r, "body", "muted", "RIGHT", "bold")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", -PAD, 0)
	r.chevron:SetText(">")
	T.Press(r, { fill = r.bg })
	safeScript(r, "OnClick", function() UI.Show("flightmap") end)
	return r
end

local function paintRow(r, s, compact)
	local row, new = r, isNew()
	-- (the row's label is as wide as its words)
	row.label:SetText((s.reason or not s.flight) and W.L["STOWAWAYS"] or W.L["FLIGHT MAP"])
	r.tag:SetText(W.L["New"])
	r.label:SetShown(not compact)
	r.tag:SetShown(new and not compact)
	local top = compact and 6 or (8 + T.DrawnSize("caption") + 4)
	local h = r.line:SetPara(rowLine(s))
	r.line:ClearAllPoints()
	r.line:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -top)
	st.lineH = h
	h = math.ceil(top + h + 6)
	r:SetHeight(h)
	if s.complete and s.flight and not s.reason then
		st.shownDone = true
		local f = W.Char().fly
		if f then f.doneShown = true end
	end
	return h
end

local function rowFor(key, parent)
	local r = st.rows[key]
	if not r or r:GetParent() ~= parent then
		if r then r:Hide() end
		r = buildRow(parent)
		T.Tip(r, W.L["Explore"])
		st.rows[key] = r
	end
	return r
end

local function hideRow(key)
	local r = st.rows[key]
	if r then r:Hide() end
end

-- the row stands above the drivers while something is true right now, or while a row with the flight map in it is "New"
local function rises(s) return s.reason ~= nil or (s.flight and isNew()) end

-- The driver list's row. Home asks "top" first (there while it rises and drivers are listed), then, with an
-- empty list, "empty" as the last card above the empty state (Home hides it again when that leaves no room), or
-- "under" the driver rows (its standing place). tight (said with "top", kept for "under"): the folded list with "Your
-- usual" or "For you" in it has no room above the drivers, so the row stays under them. Returns the room used and the
-- row; never throws (0 on any error).
function FM.HomeSlot(content, x, y, where, empty, tight)
	local ok, h, row = pcall(function()
		if where == "top" then st.live, st.topUsed = false, 0 end
		local s = FM.State()
		if not s then hideRow("list") return 0 end
		if where == "top" then st.tight, st.tail = tight, nil end
		local up = rises(s) and not st.tight
		-- (2.7.0) something true right now (a Stowaway where you stand) lifts the row above the drivers only while that
		-- leaves the page as it was: FM.Settle counts the room after the layout and says "compact" (one line) or "tail"
		-- (the very end of the page, gone when it alone would start the scroll); the layout is run again once
		st.live = s.reason ~= nil and up
		local held = st.live and st.mode == "tail"
		if held then up = false end
		if where == "top" then
			if empty or not up then hideRow("list") return 0 end
		elseif where == "under" and (empty or up) then
			return 0
		end
		-- (2.7.0) Stowaways alone with nothing live, drivers listed: not between the list and what is under it, but at the
		-- very end of the page (FM.TailSlot)
		if where == "under" and ((not s.flight and not s.reason) or held) then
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
		local whole = math.ceil(8 + T.DrawnSize("caption") + 4 + st.lineH + 6) + 8
		local one = math.ceil(6 + st.lineH + 6) + 8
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
		local s = FM.State()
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
-- The chip beside "Where to?" (2.7.0)
---------------------------------------------------------------------------

local CHIP_H, CHIP_GAP, CHIP_CHROME = 24, 8, 34 -- the pill's own height, its gap to the heading, dot and padding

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

local function buildChip(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(120, CHIP_H)
	c:RegisterForClicks("LeftButtonUp")
	c.fill = T.PillFill(c, "raised", CHIP_H, "BACKGROUND", 0)
	c.dot = T.Circle(c, 8, "gold", "ARTWORK")
	c.dot:SetPoint("LEFT", c, "LEFT", 10, 0)
	-- the words: one line, or the short form when they do not fit (paintChip)
	c.label = T.Text(c, "caption", "white", "LEFT", "bold")
	c.label:SetPoint("LEFT", c.dot, "RIGHT", 6, 0)
	Try(c.label, "SetWordWrap", false)
	T.Lines(c.label, 1)
	T.Press(c, { fill = c.fill })
	safeScript(c, "OnClick", function()
		local S = W.Stow
		if type(S) == "table" and type(S.OpenShelf) == "function" then S.Safe("chip", S.OpenShelf) end
	end)
	-- the tip carries the whole sentence: the chip shows it only when it fits on one line. "done" never shows it: its
	-- sentence is the tip's alone, so it is named here, where the tip is made (the text fit gate reads it as a tooltip's)
	T.Tip(c, W.L["Stowaways"], function(f) return f.kind == "done" and W.L["All of today's Stowaways picked up."] or f.tipWords end)
	return c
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

local function paintChip(c, w, kind, text, short)
	local head = w.heading
	local headW = math.min(INNER - 80, math.ceil(T.FitWidth(head, head:GetText() or "")) + 12)
	head:SetWidth(headW)
	local line = math.max(T.DrawnSize("heading") + 4, math.ceil(N(head:GetStringHeight()) or 0))
	local room = INNER - headW - CHIP_GAP - CHIP_CHROME
	c.label:SetTextColor(T.RGB(kind == "here" and "gold" or kind == "done" and "muted" or "white"))
	c.dot:SetVertexColor(T.RGB(kind == "done" and "glow" or "gold"))
	c.fill:SetColor(kind == "here" and "gold" or "raised", kind == "here" and 0.16 or nil)
	c.tipWords = text
	c.kind = kind
	-- the words on ONE line, or the short form (the count alone, or the dot alone): a chip never takes two lines, so it
	-- never reaches the line under the heading, whatever the language, window or size ("done" is always the dot)
	local words = text
	if kind == "done" then
		words = ""
	else
		c.label:SetWidth(room)
		c.label:SetText(text)
		if math.ceil(T.FitWidth(c.label, text)) > room then words = short or "" end
	end
	local w1 = 0
	if words ~= "" then
		c.label:SetWidth(room)
		c.label:SetText(words)
		w1 = math.min(room, math.ceil(T.FitWidth(c.label, words)))
		c.label:SetWidth(w1)
		c.label:SetText(words)
		c.label:Show()
		c.dot:ClearAllPoints()
		c.dot:SetPoint("LEFT", c, "LEFT", 10, 0)
	else
		c.label:SetText("")
		c.label:Hide()
		c.dot:ClearAllPoints()
		c.dot:SetPoint("CENTER", c, "CENTER", 0, 0)
	end
	local cw = words ~= "" and (w1 + CHIP_CHROME) or CHIP_H
	local h = CHIP_H
	c:SetSize(cw, h)
	c.fill:SetHeight(h)
	local top = 8 + math.floor((line - h) / 2)
	c:ClearAllPoints()
	c:SetPoint("TOPRIGHT", w, "TOPLEFT", PAD + INNER, -top)
	-- a chip taller than the heading line and its gap moves the line under it down, so nothing overlaps (the chip is one
	-- line high now, so this is 0 unless the heading's own line is shorter than the chip)
	local extra = math.max(0, top + h - (8 + line) - 2) -- (the 2 is the gap the line already keeps)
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
		local kind, text, short = FM.ChipState()
		local c = st.chip
		if not kind then
			if c then c:Hide() end
			plainHeading(w)
			return
		end
		if not c or c:GetParent() ~= w then
			if c then c:Hide() end
			c = buildChip(w)
			st.chip = c
		end
		paintChip(c, w, kind, text, short)
	end)
end

-- the day's count changed (a pickup, the switch): the chip says so at once
local function repaintChip()
	local c = st.chip
	if c and c:GetParent() then FM.WhereChip(c:GetParent()) end
end
W.Listen("STOW", repaintChip)
W.Listen("SETTINGS", function(key) if key == "stowOff" then repaintChip() end end)

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local money = KitMod.money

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

-- "one summon, two wins": the line for a lacked flight path that shares its place, else its zone, with a spot; or nil
local function doubleLine(id, town, spots)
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
	local S = stow()
	local creature = hit and S and S.BY_ID[hit.creature]
	if not creature then return nil end
	local hours = hit.to - hit.from >= S.TIMES.day and "24h" or (S.Clock(hit.from) .. "-" .. S.Clock(hit.to))
	return W.Lf("%s: flight path and %s, %s", W.PlaceLabel(where), creature.name, hours)
end

-- one missing flight path as the page shows it: { title, lines, open = function or nil }
local function pathRow(id, spots)
	local n = W.FLY.TaxiData().nodes[id]
	local town = W.Explore.PlaceOf(id)
	local e = W.Explore.For(id)
	local out = { title = town and W.PlaceLabel(town) or n[1], rowPara = {}, tier = e.tier }
	local best = e.drivers[1]
	if best then
		local d = best.d
		local who = S(d.short) or (S(d.name) and W.ShowName(S(d.name), "driver")) or ""
		local near = e.tier == 2 and W.Lf("%s, %d yards away", who, math.floor((best.yards or 0) + 0.5)) or W.Lf("with %s", who)
		out.rowPara[#out.rowPara + 1] = near .. " · " .. money(N(d.price) or 0)
		if e.tier == 1 and best.byPlace and town then
			out.open = function() UI.Show("place", town) end
		else
			local key = d.key
			out.open = function() UI.Show("confirm", key) end
		end
	else
		out.rowPara[#out.rowPara + 1] = W.L["Nobody summons there right now"]
	end
	out.rowPara[#out.rowPara + 1] = doubleLine(id, town, spots)
	local minutes, from = W.Explore.Floor(id)
	if minutes then
		out.rowPara[#out.rowPara + 1] = W.Lf("From %s, your nearest flight path: a ride of at least %d min", from, minutes)
	end
	return out
end

local function buildPathRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(INNER, 40)
	r:RegisterForClicks("LeftButtonUp")
	r.bg = T.Rounded(r, "card", 14, "BACKGROUND", 0)
	r.title = T.Para(r, "body", "white", INNER - PAD * 2 - 20, "bold")
	r.sub = T.Para(r, "caption", "muted", INNER - PAD * 2 - 20, "regular")
	r.chevron = T.Text(r, "body", "muted", "RIGHT", "bold")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", -PAD, 0)
	r.chevron:SetText(">")
	T.Press(r, { fill = r.bg })
	safeScript(r, "OnClick", function(self) if self.open then self.open() end end)
	return r
end

local function updatePage(s)
	local content = s.content
	local sum = summary()
	local y, nRow = 4, 0
	-- (a label keeps its own size and colour: one pool a style)
	local styles = s.styles
	local used = {}
	local function linePara(style, str, gap)
		local pool = styles[style]
		used[style] = (used[style] or 0) + 1
		local fs = pool[used[style]]
		if not fs then
			local spec = pool.spec
			fs = T.Para(content, spec[1], spec[2], INNER, spec[3])
			pool[used[style]] = fs
		end
		local h = fs:SetPara(str)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -y)
		fs:Show()
		y = y + h + (gap or 6)
	end
	-- the Stowaways shelf first (it changes every day); it takes no room while Stowaways is off
	local S = W.Stow
	if type(S) == "table" and type(S.ExploreShelf) == "function" then
		local room, shelf = S.ExploreShelf(content, INNER, PAD, y)
		if shelf then shelf.onResize = s.update end
		if room == 0 and content.wuberStowShelf then content.wuberStowShelf:Hide() end
		if room > 0 then
			y = y + room + 6
			linePara("section", W.L["FLIGHT MAP"], 6)
		end
	end
	-- the chips: one line a continent
	for _, c in ipairs(sum.checked) do linePara("chip", W.Lf("%s: counted", c.name), 2) end
	for _, c in ipairs(sum.unchecked) do linePara("chip", W.Lf("%s: not counted yet", c.name), 2) end
	y = y + 6
	local open, none = {}, {}
	local spots = todaysSpots()
	for _, c in ipairs(sum.checked) do
		for _, id in ipairs(c.missing) do
			local row = pathRow(id, spots)
			if row.open then open[#open + 1] = row else none[#none + 1] = row end
		end
	end
	if sum.complete then
		linePara("big", W.Lf("All %d flight paths. Nice one!", sum.total), 10)
	elseif #sum.checked > 0 then
		if #open + #none > 0 then linePara("big", W.Lf("%d to go · %d with a driver open now", #open + #none, #open), 10) end
		if #sum.unchecked > 0 then
			local a, b = sum.checked[1], sum.unchecked[1]
			linePara("note", W.Lf("%s: %d of %d. %s: open a flight map there to count it.", a.name, a.known, a.total, b.name), 10)
		end
	else
		linePara("big", W.L["Open any flight map once."], 4)
		linePara("note", W.L["Wuber then lists the flight paths this character still lacks, and who can summon you there."], 10)
	end
	local function section(title, list)
		if #list == 0 then return end
		linePara("section", title, 6)
		for _, row in ipairs(list) do
			nRow = nRow + 1
			local r = s.paths[nRow]
			if not r then
				r = buildPathRow(content)
				s.paths[nRow] = r
			end
			local ht = r.title:SetPara(row.title)
			r.title:ClearAllPoints()
			r.title:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -8)
			local hs = r.sub:SetPara(table.concat(row.rowPara, "\n"))
			r.sub:ClearAllPoints()
			r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -(8 + ht + 2))
			local h = math.ceil(8 + ht + 2 + hs + 8)
			r:SetHeight(h)
			r.open = row.open
			r.chevron:SetShown(row.open ~= nil)
			r:EnableMouse(row.open ~= nil)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -y)
			r:Show()
			y = y + h + 8
		end
	end
	section(W.L["Driver open now"], open)
	section(W.L["No driver right now"], none)
	linePara("foot", W.L["Wuber counts your flight paths when you open a flight map. Nothing is sent."], 6)
	linePara("foot", W.L["Got one of these already? Open the flight map there and it's ticked off."], 6)
	for name, pool in pairs(styles) do
		for i = (used[name] or 0) + 1, #pool do pool[i]:Hide() end
	end
	for i = nRow + 1, #s.paths do s.paths[i]:Hide() end
	s.scroll:SetContentHeight(y + 8)
	s.scroll:Snap()
end

-- The pushed page (UI.Window: a Ride page, UI.AddPage).
function FM.Build(body)
	local s = { frame = CreateFrame("Frame", nil, body), paths = {} }
	local f = s.frame
	f:SetAllPoints(body)
	f:Hide()
	s.back = T.RoundButton(f, "back", 36, "card")
	if UI.HeadPush then UI.HeadPush(f) end -- (a pushed page: the window's drag strip ends before its back arrow)
	s.back:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -14)
	safeScript(s.back, "OnClick", function() UI.Show("home") end)
	T.Tip(s.back, W.L["Back"])
	s.title = T.Text(f, "heading", "white", "LEFT", "bold")
	s.title:SetPoint("LEFT", s.back, "RIGHT", 12, 0)
	s.title:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -32)
	s.title:SetText(W.L["Explore"])
	s.scroll = T.Scroll(f, { snap = true }) -- (whole rows: a row is never cut at the foot)
	s.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -54)
	s.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 8)
	s.content = s.scroll.content
	s.styles = {
		chip = { spec = { "caption", "teal", "medium" } },
		big = { spec = { "body", "white", "bold" } },
		note = { spec = { "sub", "muted", "regular" } },
		section = { spec = { "caption", "accent", "bold" } },
		foot = { spec = { "caption", "muted", "regular" } },
	}
	function s.update()
		if f:IsShown() then updatePage(s) end
	end
	function s.enter()
		UI.state.manual = "flightmap"
		local d = db()
		if type(d) == "table" then
			if type(d.explore) ~= "table" then d.explore = {} end
			d.explore.opened = true
			if type(d.hints) ~= "table" then d.hints = {} end
			d.hints.flightPaths = true
		end
		FM.HideCard()
		updatePage(s)
	end
	st.page = s
	UI.AddPage("flightmap", s, 2)
	return s
end

---------------------------------------------------------------------------
-- The card beside the flight map (once per account)
---------------------------------------------------------------------------

local CARD_W = 250

local function mapFrame()
	for _, m in ipairs({ TaxiFrame or false, FlightMapFrame or false }) do
		if m and type(m.IsShown) == "function" and W.Plain(m:IsShown()) == true then return m end
	end
	return nil
end

local function markSeen()
	local d = db()
	if type(d) ~= "table" then return end
	if type(d.hints) ~= "table" then d.hints = {} end
	d.hints.flightPaths = true
end

function FM.HideCard()
	st.cardShown = false
	if st.card then st.card:Hide() end
end

local function buildCard()
	local c = CreateFrame("Frame", nil, UIParent)
	c:SetSize(CARD_W, 110)
	c:SetClampedToScreen(true)
	c:SetFrameStrata("HIGH")
	c:EnableMouse(true)
	c.card = T.Card(c, CARD_W, 110, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
	c.card:SetAllPoints(c)
	c.label = T.Text(c.card, "caption", "accent", "LEFT", "bold")
	c.label:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -10)
	c.label:SetPoint("TOPRIGHT", c, "TOPRIGHT", -28, -10) -- (short of the cross)
	c.label:SetText(W.L["FLIGHT PATHS NOTED"])
	c.big = T.Para(c.card, "body", "white", CARD_W - 24, "bold")
	c.sub = T.Para(c.card, "caption", "muted", CARD_W - 24, "regular")
	c.show = T.Pill(c.card, W.L["Show me"], "primary", 100, 24)
	T.Box(c.show.label, c.show, { min = 100, max = CARD_W - 24, pad = 24 })
	safeScript(c.show, "OnClick", function()
		markSeen()
		FM.HideCard()
		UI.Show("flightmap")
	end)
	c.x = CreateFrame("Button", nil, c.card)
	c.x:SetSize(22, 22)
	c.x:SetPoint("TOPRIGHT", c, "TOPRIGHT", -3, -3)
	c.x:RegisterForClicks("LeftButtonUp")
	c.x.glyph = T.Icon(c.x, "close", 9, "muted", "ARTWORK")
	c.x.glyph:SetPoint("CENTER", c.x, "CENTER")
	T.Press(c.x)
	safeScript(c.x, "OnClick", function()
		markSeen()
		FM.HideCard()
	end)
	c:Hide()
	return c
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

-- beside the map, never over it: right of it, else left, else below
local function place(c, map)
	local l, r, t, b = N(map:GetLeft()), N(map:GetRight()), N(map:GetTop()), N(map:GetBottom())
	if not (l and r and t and b) then return false end
	local sw = N(UIParent:GetWidth()) or 0
	local h = N(c:GetHeight()) or 110
	c:ClearAllPoints()
	if r + 8 + CARD_W <= sw then
		c:SetPoint("TOPLEFT", map, "TOPRIGHT", 8, 0)
	elseif l - 8 - CARD_W >= 0 then
		c:SetPoint("TOPRIGHT", map, "TOPLEFT", -8, 0)
	elseif b - 8 - h >= 0 then
		c:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -8)
	else
		return false
	end
	return true
end

-- Called by UI.Bird when the flight map is open and it has no offer of its own. Shown once per account, the
-- first time a continent with a path missing was just counted; a moment it cannot show is dropped, not queued.
function FM.TryCard(standIn) -- (standIn: a screenshot's and the layout check's stand-in for the flight map)
	local d = db()
	if (st.cardShown and not standIn) or not on() then return false end
	if d.tipsOn == false or d.birdTip == false or d.flightOffers == false then return false end
	if type(d.hints) == "table" and d.hints.flightPaths then return false end
	if not d.coach or not UI.MayOpen("bird") then return false end
	local News = W.Mod("UI.WhatsNew")
	if not standIn and type(News) == "table" and type(News.Pending) == "function" and News.Pending() then return false end
	local map = standIn or mapFrame()
	if not map then return false end
	local here = type(GetTaxiMapID) == "function" and N(select(2, pcall(GetTaxiMapID))) or nil
	local sum = summary()
	local row
	for _, c in ipairs(sum.checked) do
		if (not here or c.c.map == here) and #c.missing > 0 then row = c break end
	end
	if not row then return false end
	if not st.card then
		st.card = buildCard()
		T.Tip(st.card.x, W.L["Close"])
	end
	local c = st.card
	local y = 10 + T.DrawnSize("caption") + 6
	local h1 = c.big:SetPara(W.Lf("%d of %d in %s", row.known, row.total, row.name))
	c.big:ClearAllPoints()
	c.big:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -y)
	y = y + h1 + 4
	local h2 = c.sub:SetPara(W.Lf("Wuber can show the %d you lack and who summons there.", #row.missing))
	c.sub:ClearAllPoints()
	c.sub:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -y)
	y = y + h2 + 8
	c.show:ClearAllPoints()
	c.show:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -y)
	y = y + 24 + 10
	c:SetHeight(math.ceil(y))
	c.card:SetHeight(math.ceil(y))
	if not place(c, map) then return false end
	st.cardShown = true
	A.FadeIn(c, 0.2)
	return true
end

-- Stowaways turned on or off: the page lays its shelves out again
local function relayout()
	if st.page then W.Safe("flight map", st.page.update) end
end
W.Listen("STOW", relayout)
W.Listen("SETTINGS", function(key)
	if key == "stowOff" then relayout() end
end)

-- the player's own close of the flight map counts as seen; a fight hiding it does not
W.On("TAXIMAP_CLOSED", function()
	if st.cardShown then
		markSeen()
		FM.HideCard()
	end
end)
W.On("PLAYER_REGEN_DISABLED", function() FM.HideCard() end)

-- who had Wuber before this version (the row's "New" tag): told at login, while the game still knows
W.OnLogin(function()
	local d = db()
	if type(d) ~= "table" then return end
	if type(d.explore) ~= "table" then d.explore = { fresh = W.freshInstall == true or nil } end
	if not d.explore.since then d.explore.since = N(time and time()) or nil end
end)

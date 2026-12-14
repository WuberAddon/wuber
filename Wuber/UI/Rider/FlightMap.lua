-- Module: UI.Rider.FlightMap
-- Purpose: the flight map's row on the Ride page, its page (the flight paths this character lacks and who can
--   summon the player there) and the once-per-account card beside the flight map. Reads only: nothing is sent,
--   nothing is clicked for the player; a row opens the place page or the driver's page Wuber already has.
-- API: W.UI.FlightMap, W.UI.FlightMap.State, W.UI.FlightMap.HomeSlot, W.UI.FlightMap.EmptySlot,
--   W.UI.FlightMap.DropEmpty, W.UI.FlightMap.WhereSlot, W.UI.FlightMap.Build,
--   W.UI.FlightMap.Card, W.UI.FlightMap.TryCard, W.UI.FlightMap.HideCard, W.UI.FlightMap.StandIn
-- Internals: buildRow, paintRow, buildPage, updatePage, buildCard, continentName
-- Uses: UI.Kit, Core.Places, Core.FlightKnown, Net.Explore
-- Later: UI.Rider.Home (the two slots), UI.Window (the page), UI.Bird (the card)
-- Events: listens On TAXIMAP_CLOSED, On PLAYER_REGEN_DISABLED, OnLogin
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

-- The row's state, or nil when nothing is shown: off, no continent counted yet, or all learned and said once.
function FM.State()
	if not on() then return nil end
	local s = summary()
	if #s.checked == 0 then return nil end
	if s.complete then
		local f = W.Char().fly
		if f and f.doneShown and not st.shownDone then return nil end
	end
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

local function rowLine(s)
	if s.complete then return W.Lf("All %d flight paths. Nice one!", s.total) end
	local one, other = s.checked[1], s.unchecked[1]
	if other then
		return W.Lf("%s: %d of %d. %s: open a flight map there to count it.", one.name, one.known, one.total, other.name)
	end
	return W.Lf("%d of %d flight paths", s.known, s.total)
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
	r.line = T.Para(r, "sub", "white", INNER - PAD * 2 - 20, "medium")
	r.chevron = T.Text(r, "body", "muted", "RIGHT", "bold")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", -PAD, 0)
	r.chevron:SetText(">")
	T.Press(r, { fill = r.bg })
	safeScript(r, "OnClick", function() UI.Show("flightmap") end)
	return r
end

local function paintRow(r, s, compact)
	local new = isNew()
	r.label:SetText(W.L["FLIGHT MAP"])
	r.tag:SetText(W.L["New"])
	r.label:SetShown(not compact)
	r.tag:SetShown(new and not compact)
	-- (the label has the row's width, so a long translation stays inside it; the tag follows the words)
	r.label:SetPoint("RIGHT", r, "TOPRIGHT", -PAD, -(8 + T.DrawnSize("caption") / 2))
	r.tag:ClearAllPoints()
	r.tag:SetPoint("LEFT", r.label, "LEFT", (N(r.label:GetStringWidth()) or 0) + 8, 0)
	local top = compact and 6 or (8 + T.DrawnSize("caption") + 4)
	local h = r.line:SetPara(rowLine(s))
	r.line:ClearAllPoints()
	r.line:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -top)
	h = math.ceil(top + h + 6)
	r:SetHeight(h)
	if s.complete then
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
		st.rows[key] = r
	end
	return r
end

local function hideRow(key)
	local r = st.rows[key]
	if r then r:Hide() end
end

-- The driver list's row. Home asks "top" first (there while it is "New" and drivers are listed), then, with an
-- empty list, "empty" as the last card above the empty state (Home hides it again when that leaves no room), or
-- "under" the driver rows (its standing place). Returns the room used and the row; never throws (0 on any error).
function FM.HomeSlot(content, x, y, where, empty)
	local ok, h, row = pcall(function()
		local s = FM.State()
		if not s then hideRow("list") return 0 end
		if where == "top" then
			if empty or not isNew() then hideRow("list") return 0 end
		elseif where == "under" and (empty or isNew()) then
			return 0
		end
		local r = rowFor("list", content)
		local rh = paintRow(r, s)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
		r:Show()
		return rh + 8, r
	end)
	if not ok then W.Error("flight map", h) return 0 end
	return h or 0, row
end

-- The empty list's place for the row: the last card above the empty state.
function FM.EmptySlot(s, content, x)
	local h, row = FM.HomeSlot(content, x, s.listTop, "empty")
	if not row then return end
	s.flightRow, s.flightH, s.flightPrev = row, h, s.emptyUnder
	s.listTop, s.emptyUnder = s.listTop + h, row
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
-- The page
---------------------------------------------------------------------------

local money = KitMod.money

-- one missing flight path as the page shows it: { title, lines, open = function or nil }
local function pathRow(id)
	local n = W.FLY.TaxiData().nodes[id]
	local town = W.Explore.PlaceOf(id)
	local e = W.Explore.For(id)
	local out = { title = town and W.PlaceLabel(town) or n[1], rowPara = {}, tier = e.tier }
	local best = e.drivers[1]
	if best then
		local d = best.d
		local who = S(d.short) or S(d.name) or ""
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
	-- the chips: one line a continent
	for _, c in ipairs(sum.checked) do linePara("chip", W.Lf("%s: counted", c.name), 2) end
	for _, c in ipairs(sum.unchecked) do linePara("chip", W.Lf("%s: not counted yet", c.name), 2) end
	y = y + 6
	local open, none = {}, {}
	for _, c in ipairs(sum.checked) do
		for _, id in ipairs(c.missing) do
			local row = pathRow(id)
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

-- The pushed page (UI.Window: screens.flightmap).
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
	s.title:SetText(W.L["Flight map"])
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
	c.card = T.Card(c, CARD_W, 110, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent" })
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

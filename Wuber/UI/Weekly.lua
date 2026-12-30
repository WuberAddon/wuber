-- Module: UI.Weekly
-- Purpose: "Show my week" on the Trips page: a card with this week so far, its largest number, then for riders the rides taken, time saved,
--   top driver and medals earned, for drivers the summons done, riders served and title progress. (3.0.0) It comes only from that row:
--   the card that came by itself on the first login of a week, and its switch "Weekly recap", are gone.
-- API: Mod.Lines, Mod.Show, Mod.Hide, Mod.Card, Mod.Shown, Mod.Note, Mod.Data, Mod.Acts, Mod.KEEP
--   Lines(week, rank) -> the week in words (headings and rows; only what Wuber can back); Data(arg, out) -> all the card shows, made of the
--   same numbers. Show(which[, demo]) shows the card: "this" (this week so far) or "last" (the week before it); demo = { week, rank } gives
--   the numbers instead (the pictures and tests); true when it shows.
--   Note([before]) records this character's verified summon count for this week (the per-week bucket), or the given one.
-- Internals: rankFor, bucket, prune, buildTop, buildMedal, buildCard, paint
-- Uses: UI.Kit
-- Later: Core.Wrapped (the week's numbers), UI.Rider.Wrapped (the pieces it is drawn with), UI.Rider.Trips (Medal), Drive.Rank
--   (DR.RankInfo), all through W.Mod / W.Drive at run time
-- Events: listens On PLAYER_REGEN_DISABLED, Listen DRIVE_RANK, Listen RIDE, Listen MAYOPEN_CLOSED, login; fires (none) (all but the login put the card away)
-- Standalone: no
-- Test: tests/look260/weekly_recap_test.lua
-- Also tested in: tests/v3_recap/data_test.lua, tests/v3_recap/pages_test.lua
-- From: new in Wuber 2.6.0; drawn anew in 3.0.0
--
-- Saved: per character, W.Char().weeks = { ["2026-11-30"] = verified summons at the first login that week, or before the first one
-- of it }, only for a character with a verified summon, at most Mod.KEEP (8) weeks, oldest dropped first. Nothing is sent. (W.db.weekly: what the login card of 2.6 to 2.9 had shown.)

local _, W = ...
local Mod = W.Module("UI.Weekly", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local call = KitMod.call
local duration = KitMod.duration
local rideActive = KitMod.rideActive
local safeScript = KitMod.safeScript
local T, UI = W.Theme, W.UI
local N, S = W.Num, W.Str

Mod.KEEP = 8

local function now()
	if type(time) ~= "function" then return nil end
	local ok, t = pcall(time)
	return ok and N(t) or nil
end

local function core() return W.Mod("Core.Wrapped") end

---------------------------------------------------------------------------
-- The per-week bucket: this character's verified summons at its first login of each week
---------------------------------------------------------------------------

local function bucket(make)
	local ch = type(W.Char) == "function" and W.Char() or nil
	if type(ch) ~= "table" then return nil end
	if type(ch.weeks) ~= "table" then
		if not make then return nil end
		ch.weeks = {}
	end
	return ch.weeks
end

-- keeps the newest Mod.KEEP weeks ("2026-11-30" keys sort by date)
local function prune(b)
	local keys = {}
	for k in pairs(b) do
		if type(k) == "string" and k:match("^%d%d%d%d%-%d%d%-%d%d$") and N(b[k]) then keys[#keys + 1] = k else b[k] = nil end
	end
	table.sort(keys)
	for i = 1, #keys - Mod.KEEP do b[keys[i]] = nil end
end

-- this character's verified summon count, or nil when it has none (a character that never drove keeps no bucket)
local function rankCount()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.RankCount) ~= "function" then return nil end
	local n = N(call(DR.RankCount))
	if not n or n <= 0 then return nil end
	return n
end

function Mod.Note(before)
	local CW, t = core(), now()
	if type(CW) ~= "table" or not t then return nil end
	local key = CW.WeekKey(t)
	local n = N(before) or rankCount()
	if not (key and n) then return nil end
	local b = bucket(true)
	if not b then return nil end
	if N(b[key]) == nil then b[key] = n end
	prune(b)
	return b[key]
end

-- the title progress: { label, n, nextAt, nextLabel, gained } (gained: verified summons in the week, when the bucket
-- knows both ends) or nil for a character that never drove
local function rankFor(which, weekKey)
	local DR = W.Drive
	local info = type(DR) == "table" and type(DR.RankInfo) == "function" and call(DR.RankInfo) or nil
	if type(info) ~= "table" or (N(info.n) or 0) <= 0 then return nil end
	local ranks = type(W.RANKS) == "table" and W.RANKS or {}
	local rung = N(info.rung) or 1
	local out = { label = ranks[rung] and ranks[rung].label or S(info.title), n = info.n, nextAt = N(info.nextAt),
		nextLabel = ranks[rung + 1] and ranks[rung + 1].label or nil }
	local b = bucket(false)
	local CW, t = core(), now()
	if b and type(CW) == "table" and t then
		local thisKey = CW.WeekKey(t)
		local startN = N(b[weekKey])
		if which == "this" and startN then
			out.gained = math.max(0, info.n - startN)
		elseif which == "last" and startN and thisKey and N(b[thisKey]) then
			out.gained = math.max(0, N(b[thisKey]) - startN)
		end
	end
	return out
end

---------------------------------------------------------------------------
-- The words
---------------------------------------------------------------------------

-- The card's lines from a week (Core.Wrapped.Week) and the title progress (rankFor): { { text, heading = true|nil } }.
function Mod.Lines(wk, rank)
	local out = {}
	if type(wk) ~= "table" then return out end
	local rides, medals = N(wk.rides) or 0, type(wk.medals) == "table" and wk.medals or {}
	if rides > 0 or #medals > 0 then
		out[#out + 1] = { text = W.L["As a rider"], heading = true }
		out[#out + 1] = { text = W.Lf("Rides taken: %s", rides) }
		local saved = N(wk.saved) or 0
		if saved >= 60 then
			out[#out + 1] = { text = wk.about and W.Lf("Time saved: about %s", duration(saved)) or W.Lf("Time saved: %s", duration(saved)) }
		end
		if S(wk.topDriver) then out[#out + 1] = { text = W.Lf("Top driver: %s", W.ShowName(wk.topDriver, "driver", "as")) } end
		if #medals > 0 then out[#out + 1] = { text = W.Lf("Medals earned: %s", table.concat(medals, ", ")) } end
	end
	local summons = N(wk.summons) or 0
	local gold = N(wk.gold) or 0
	local gained = type(rank) == "table" and N(rank.gained) or nil
	if summons > 0 or (gained and gained > 0) then
		out[#out + 1] = { text = W.L["As a driver"], heading = true }
		out[#out + 1] = { text = W.Lf("Summons done: %s", summons) }
		if summons > 0 then out[#out + 1] = { text = W.Lf("Riders served: %s", N(wk.riders) or 0) } end
		if gold > 0 then out[#out + 1] = { text = W.Lf("Gold earned: %s", W.Money(gold)) } end
		if gained and gained > 0 then out[#out + 1] = { text = W.Lf("Verified summons: %s", gained) } end
		if type(rank) == "table" and S(rank.label) then
			if N(rank.nextAt) and S(rank.nextLabel) then
				out[#out + 1] = { text = W.Lf("Title: %s (%s of %s verified summons for %s)", rank.label, rank.n, rank.nextAt, rank.nextLabel) }
			else
				out[#out + 1] = { text = W.Lf("Title: %s (the top title)", rank.label) }
			end
		end
	end
	if #out == 0 then out[1] = { text = W.L["Nothing yet this week. Your rides, summons and medals show up here."] } end
	return out
end

local function weekFor(which)
	local CW, t = core(), now()
	if type(CW) ~= "table" or not t then return nil end
	local a = CW.WeekRange(t)
	if not a then return nil end
	local at = which == "last" and (a - 3600) or t -- an hour before this Monday is last week, whatever the clocks did
	local wk = CW.Week(at)
	if not wk then return nil end
	return wk, rankFor(which, wk.key)
end

-- [data]
-- "30 Nov - 6 Dec" as the shown language writes its days; nil for a week without its bounds (the demo weeks)
local function dayText(at)
	local ok, text = pcall(date, "%d %b", at)
	return W.Locale.ShortDate(at) or (ok and type(text) == "string" and (text:gsub("^0", ""))) or nil
end
local function rangeOf(wk)
	if not (N(wk.from) and N(wk.to)) then return nil end
	local a, b = dayText(wk.from), dayText(wk.to - 3600) -- (an hour before the next Monday is Sunday, whatever the clocks did)
	return a and b and (a .. " - " .. b) or nil
end

-- the id of a medal the week names (Core.Wrapped.Week gives names)
local function medalId(name)
	for _, m in ipairs(type(W.MILESTONES) == "table" and W.MILESTONES or {}) do if m.name == name then return m.id end end
	for i = 1, #(type(W.TIERS) == "table" and W.TIERS or {}) do
		local info = W.MilestoneInfo("tier" .. i)
		if type(info) == "table" and info.name == name then return "tier" .. i end
	end
	return nil
end

-- "Rides taken: 14" -> what stands large and the words under it (UI.Rider.Wrapped splits its own the same way)
local function split(key, value)
	local v, label = W.Mod("UI.Rider.Wrapped").Split(W.Lf(key, value), value)
	return v, label
end

-- Mod.Data({ which = "last" | "this", demo = { week, rank } }, out): the card, nil when there is no week to show:
--   which, title, range ("9 Nov - 15 Nov"), lines (Mod.Lines, the same words as ever), empty (its one sentence, or nil),
--   hero = { value, label, icon }: the week's largest number, groups = { { id, title, tiles = { { id, value, label } }, rank = { line,
--   share } | nil } }, medals = { { id, name } }, medalsTitle
function Mod.Data(arg, out)
	out = out or {}
	local which = arg.which == "last" and "last" or "this"
	local wk, rank
	if type(arg.demo) == "table" then wk, rank = arg.demo.week, arg.demo.rank else wk, rank = weekFor(which) end
	if type(wk) ~= "table" then return nil end
	out.which = which
	out.title = which == "last" and W.L["Your week on Wuber"] or W.L["This week so far"]
	out.range = rangeOf(wk)
	out.lines = Mod.Lines(wk, rank)
	local rides, summons, saved, gold = N(wk.rides) or 0, N(wk.summons) or 0, N(wk.saved) or 0, N(wk.gold) or 0
	local medals = type(wk.medals) == "table" and wk.medals or {}
	local gained = type(rank) == "table" and N(rank.gained) or 0
	out.groups, out.medals, out.hero, out.empty, out.medalsTitle = {}, {}, nil, nil, nil
	local drove, rode = summons > 0 or gained > 0, rides > 0 or #medals > 0
	if not (drove or rode) then
		out.empty = out.lines[1].text
		return out
	end
	local tiles
	local function group(id, title)
		tiles = {}
		out.groups[#out.groups + 1] = { id = id, title = title, tiles = tiles }
	end
	local function tile(id, value, label) if label then tiles[#tiles + 1] = { id = id, value = value, label = label } end end
	-- the largest number of the week stands over all, and once: not among the tiles again
	local lead = (summons >= rides and summons > 0) and "summons" or rides > 0 and "rides" or gained > 0 and "gained" or "medals"
	if rode then
		group("rider", W.L["As a rider"])
		if lead ~= "rides" and rides > 0 then tile("rides", split("Rides taken: %s", rides)) end
		if saved >= 60 then tile("saved", wk.about and W.Lf("about %s", duration(saved)) or duration(saved), W.L["Time saved"]) end
		if S(wk.topDriver) then tile("driver", split("Top driver: %s", W.ShowName(wk.topDriver, "driver", "as"))) end
		for i, name in ipairs(medals) do out.medals[i] = { id = medalId(name) or "", name = name } end
		if #medals > 0 then out.medalsTitle = select(2, split("Medals earned: %s", #medals)) end
	end
	if drove then
		group("driver", W.L["As a driver"])
		if lead ~= "summons" and summons > 0 then tile("summons", split("Summons done: %s", summons)) end
		if summons > 0 then tile("riders", split("Riders served: %s", N(wk.riders) or 0)) end
		if gold > 0 then tile("gold", split("Gold earned: %s", W.Money(gold))) end
		if gained > 0 and lead ~= "gained" then tile("gained", split("Verified summons: %s", gained)) end
		if type(rank) == "table" and S(rank.label) then
			local last = out.lines[#out.lines].text -- (the title's line is always the last)
			local share = 1
			if N(rank.nextAt) and rank.nextAt > 0 and S(rank.nextLabel) then share = math.min(1, (N(rank.n) or 0) / rank.nextAt) end
			out.groups[#out.groups].rank = { line = last, share = share }
		end
	end
	local value, label
	if lead == "summons" then value, label = split("Summons done: %s", summons)
	elseif lead == "rides" then value, label = split("Rides taken: %s", rides)
	elseif lead == "gained" then value, label = split("Verified summons: %s", gained)
	else value, label = split("Medals earned: %s", #medals) end
	out.hero = { value = value, label = label, icon = (lead == "summons" or lead == "gained") and "summon" or lead == "rides" and "ride" or "trophy" }
	return out
end

-- [acts]
Mod.Acts = {
	-- the Show my week row: this week so far
	week = function() return Mod.Show("this") end,
}
-- [draw]
-- One card (UI.Float): the week's largest number under the portal, what belongs to it in a card for the rider and one for the driver, and
-- the medals of the week.
local K = { W = 376, HIGH = 620, x = 14, medal = 34, medals = 4, word = 84 }
-- the portal: alone over the words, from least to most; or beside them, when a rider's and a driver's week both want their room
local RING = { most = 136, least = 72, step = 4, side = 104, gap = 14 }
local card
local data = {} -- Mod.Data's table

-- the portal, the title, the days, the number and what it counts
local function buildTop(c)
	local WR = W.Mod("UI.Rider.Wrapped")
	local f = CreateFrame("Frame", nil, c.column.body)
	f.ring = RING.most
	f.emblem = WR.Emblem(f)
	f.title, f.small = T.Text(f, "title", "white", "CENTER", "bold"), T.Text(f, "heading", "white", "LEFT", "bold") -- (small: beside the portal)
	f.range = T.Text(f, "sub", "quiet", "CENTER", "regular")
	f.value, f.label = T.Text(f, "hero", "white", "CENTER", "bold"), T.Text(f, "heading", "white", "CENTER", "medium")
	f.parts = { { f.title, 0 }, { f.small, 0 }, { f.range, 5 }, { f.value, 10 }, { f.label, 4 } }
	function f.Fit(self, width)
		local ring = self.beside and RING.side or self.ring
		local x, room = self.beside and ring + RING.gap or 0, width
		if self.beside then room = width - x end
		self.emblem:Size(ring)
		T.PlaceOnce(self.emblem, "TOPLEFT", self, "TOPLEFT", self.beside and 0 or math.floor((width - ring) / 2), 0)
		local high = 0
		for _, p in ipairs(self.parts) do
			if p[1]:IsShown() then
				p[1]:SetJustifyH(self.beside and "LEFT" or "CENTER")
				p.high = T.FitPart(p[1], room)
				high = high + p.high + (high > 0 and p[2] or 0)
			end
		end
		local y = self.beside and math.max(0, math.floor((ring - high) / 2)) or ring + 12
		local all = self.beside and math.max(ring, high) or y + high
		local first = true
		for _, p in ipairs(self.parts) do
			if p[1]:IsShown() then
				if not first then y = y + p[2] end
				first = false
				T.PlaceOnce(p[1], "TOPLEFT", self, "TOPLEFT", x, -y)
				y = y + p.high
			end
		end
		self:SetSize(width, all)
		return all
	end
	return f
end

-- a medal of the week and its name
local function buildMedal(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.medal = W.Mod("UI.Rider.Trips").Medal(f, K.medal)
	f.medal:SetPoint("TOP", f, "TOP", 0, 0)
	f.name = T.Text(f, "caption", "white", "CENTER", "medium")
	f.name:SetPoint("TOP", f.medal, "BOTTOM", 0, -4)
	function f.flowNeed() return K.medal end
	function f.flowMin() return K.medal end
	function f.Fit(self, width)
		local high = K.medal + 4 + T.FitPart(self.name, width)
		self:SetSize(width, high)
		return high
	end
	return f
end

local function buildCard()
	if card then return card end
	local WR = W.Mod("UI.Rider.Wrapped")
	local c = UI.Float("WuberWeeklyCard", { what = "weekly", near = "window", width = K.W, layer = "FULLSCREEN_DIALOG", closeTip = W.L["Hide this card."] })
	c.close = c.x
	c.brand = WR.Brand(c.card)
	c.brand:SetPoint("LEFT", c, "TOPLEFT", K.x, -20)
	local col = c.column
	c.top = col:Add(buildTop(c))
	c.text = col:Add(T.Text(col.body, "body", "quiet", "CENTER", "regular"), { gap = "gap.big" })
	c.groups = {}
	c.medals = {}
	for i = 1, K.medals do c.medals[i] = buildMedal(col.body) end
	c.groups[1] = col:Add(WR.Facts(col.body), { gap = "gap.big" })
	c.medalRow = col:Add(col:Grid(c.medals, { cols = K.medals, gap = 2 }), { gap = "gap.big" })
	c.groups[2] = col:Add(WR.Facts(col.body), { gap = "gap.big" })
	c.air = col:Add(CreateFrame("Frame", nil, col.body))
	c.got = col:Foot(T.MainButton(col.foot, ""), { gap = "gap.big" })
	safeScript(c.got, "OnClick", function() c:Close(true) end)
	T.Tip(c.got, W.L["Got it"], W.L["Hide this card."])
	card = c
	return c
end
function Mod.Card() return card or buildCard() end

local function say(fs, words)
	fs:SetText(words or "")
	fs:SetShown((words or "") ~= "")
end

local function paint(c, d)
	local top = c.top
	c.which, c.lines = d.which, d.lines
	-- a full week wants to be seen whole, for a picture: it may be taller than other cards
	c.column.maxHeight = math.max(c.column.maxHeight, math.min(K.HIGH, (N(UIParent:GetHeight()) or 768) - 100))
	top.beside, top.ring = #d.groups > 1, RING.most
	say(top.title, not top.beside and d.title or nil)
	say(top.small, top.beside and d.title or nil)
	c.heading = top.beside and top.small or top.title
	say(top.range, d.range)
	say(top.value, d.hero and d.hero.value or nil)
	say(top.label, d.hero and d.hero.label or nil)
	top.emblem:Say(d.hero and d.hero.icon or "crest", d.empty ~= nil)
	c.text:SetText(d.empty or "")
	c.text:SetShown(d.empty ~= nil)
	-- the rider's card, the driver's under it (a week of driving alone has only that one)
	local shown = {}
	for _, g in ipairs(d.groups) do shown[g.id] = g end
	for i, id in ipairs({ "rider", "driver" }) do
		local g, f = shown[id], c.groups[i]
		f:SetShown(g ~= nil and (#g.tiles > 0 or g.rank ~= nil))
		if g then f:Set(g.title, g.tiles, g.rank) end
	end
	-- as many medals as stand side by side (one less where a long word would lose its end); more than that: the last says how many
	local n = #d.medals
	local fit = K.medals
	for i = 1, n >= fit and fit or 0 do
		for word in d.medals[i].name:gmatch("%S+") do
			if T.MeasureText(word, "caption", "medium") * 1.12 > K.word then fit = K.medals - 1 end
		end
	end
	for i, f in ipairs(c.medals) do
		local more = i == fit and n > fit and n - fit + 1 or nil
		local m = d.medals[i]
		f:SetShown(i <= n and i <= fit)
		if more then
			f.medal:SetMedal("ms_tile_ride", "trophy", true)
			f.name:SetText(W.Lf("+%d more", more))
		elseif i <= n then
			f.medal:SetMedal(UI.MilestoneTile(m.id, true) or "ms_tile_ride", UI.MilestoneIcon(m.id), true)
			f.name:SetText(m.name)
		end
	end
	c.medalRow:SetShown(n > 0)
	c.air:SetHeight(top.beside and 1 or 8)
	c.got:SetLabel(W.L["Got it"])
	local shownH, full = c.column:Layout()
	-- a picture is never scrolled: the portal gives way first
	if full > shownH and not top.beside then
		top.ring = math.max(RING.least, top.ring - math.ceil((full - shownH) / RING.step) * RING.step)
		c.column:Layout()
	end
end
function Mod.Shown() return card ~= nil and card.open == true end

local function hideNow()
	if not card then return end
	card:Close()
	card:Hide()
end

-- Show("this" | "last"): the card for this week so far, or for the week before it (the row on the Trips page asks for "this"); true when it shows
function Mod.Show(which, demo)
	if not Mod.Data({ which = which, demo = demo }, data) then return false end
	local c, new = buildCard(), not Mod.Shown()
	paint(c, data)
	if not c:Open(true) then
		hideNow()
		return false
	end
	if new then c.top.emblem:Greet() end
	return true
end

function Mod.Hide() hideNow() end

-- the Trips page's row: this week so far
UI.Block("trips", "weekly", {
	Data = function(d) return d end,
	Build = function(parent)
		local row = T.ItemRow(parent, { left = "icon", right = { "chevron" } })
		function row.onClick(_, button) if button ~= "RightButton" then UI.Act(Mod, "week") end end
		T.Tip(row, W.L["Show my week"], W.L["Your week so far: rides, time saved, top driver and medals, and for drivers summons, riders served and title progress."])
		UI.trips.week = row
		return row
	end,
	Paint = function(row) row:Set({ kind = "raised", icon = "clock", title = W.L["Show my week"] }) end,
})
-- [end]

W.OnLogin(function() W.Safe("weekly", Mod.Note) end)
-- the first verified summon of a week nobody noted at the login (a driver's very first one, or the week began while they drove): the
-- count before it is where the week starts
W.Listen("DRIVE_RANK", function(n)
	W.Safe("weekly", function() Mod.Note(math.max(0, (N(n) or 1) - 1)) end)
end)

-- a fight, a ride or a cinematic: the card goes
local function gameHid() if Mod.Shown() then Mod.Hide() end end
W.On("PLAYER_REGEN_DISABLED", gameHid)
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then gameHid() end end)
W.Listen("RIDE", function() if Mod.Shown() and rideActive() then gameHid() end end)

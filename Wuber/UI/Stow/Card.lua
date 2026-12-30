-- Module: UI.Stow.Card
-- Purpose: Stowaways: today's little creatures. The portal with the one that matters now, a line for each spot that is out, and
--   the way to the Passenger list. The Explore page (UI.Rider.FlightMap) shows it above the flight map; it has a page of its own
--   too (Stow.OpenShelf: the Settings row, the chip on "Where to?" and the way back from the game). Also the drawing
--   of a creature that every Stowaway screen shares, and the reason the Explore row may rise.
--   (3.0.0) Mod.Data says what is shown, Mod.Acts what a click does, the rest only draws.
-- API: Mod.Data, Mod.Acts, Mod.Creature (Stow.Creature), Mod.Slot, Mod.Over, Stow.PageFrame, Stow.Clock, Stow.Today, Stow.ExploreShelf, Stow.Left, Stow.RefreshShelf,
--   Stow.OpenShelf, Stow.RowReason, Stow.Hint, Stow.Joke, Stow.Bio, Stow.PickedLine, Stow.MissLine, Stow.SettingsOpen
-- Internals: HINTS, JOKES, BIOS, PICKED, MISSED, turn, WORDS, REASON, RARITY, RARE_SOON, listOf, rareAhead, nextAt, spotTip, tall, tex,
--   shelves, buildHero, paintHero, buildSpot, paintSpot, buildCrew, paintCrew, moved, draw, build, redraw, slot, buildPage
-- Uses: Stow.Core, Stow.Data, Stow.Timetable, Stow.Here, Stow.List, UI.Kit
-- Later: UI.Window (UI.Page, UI.AddPage, UI.Show), UI.Rider.Cards (OpenPlace), UI.Rider.FlightMap (its scrolling page), Net.DriverList
--   (W.DriverList.OpenFor), UI.Stow.Stage (Stow.OpenStage), UI.Stow.List (Stow.OpenList)
-- Events: listens Listen STOW, Listen SETTINGS, Listen DRIVERS; fires (none)
-- Standalone: no
-- Test: tests/ui/stow/card_test.lua
-- From: new in Wuber 2.7.0
--
local _, W = ...
local Stow = W.Mod("Stow.Core")
local Mod = W.Module("UI.Stow.Card", { "Stow.Core", "Stow.Data", "Stow.Timetable", "Stow.Here", "Stow.List", "UI.Kit" })
if not Stow.ENABLED then return end
local T = W.Theme
local UI = W.UI
local KitMod = W.Mod("UI.Kit")

-- the best open driver who summons there, or nil
local function driverTo(place) return W.DriverList and W.DriverList.OpenFor and W.DriverList.OpenFor(place)[1] or nil end
-- what that costs me: the words and the copper (a guild ride on the house: nothing, as in the list below it)
local function fareOf(driver)
	if W.GuildRideWith(driver) == true then return W.L["On the house"], 0 end
	return W.Money(driver.price), driver.price
end

local RARE_SOON = 1800 -- seconds before a rare window when the Explore row may already say so

local WORDS = W.LWords(function() return {
	title = W.L["Stowaways"],
	here = W.L["A Stowaway is here!"],
	done = W.L["Already picked up here today"],
	another = W.L["Wait. There is another one."],
	pick = W.L["Pick it up"],
	findTip = W.L["Find a summon"],
	list = W.L["Passenger list"],
	allDone = W.L["All of today's Stowaways picked up."],
} end)
local REASON = W.LWords(function() return {
	instance = W.L["Step outside to look"],
	taxi = W.L["Land first"],
	busy = W.L["Not in a fight"],
	continent = W.L["Other continent"],
	finding = W.L["Finding you..."],
} end)
local RARITY = W.LWords(function() return {
	common = W.L["Common"],
	uncommon = W.L["Uncommon"],
	rare = W.L["Rare"],
} end)

-- each creature's two lines, as written in Stow.Data (spelled out here so the language tools find them)
local HINTS = W.LWords(function() return {
	s1 = W.L["Likes thunderstorms. Out all day."],
	s2 = W.L["Waits where the roads meet."],
	s3 = W.L["Knows a quicker way. Always."],
	s4 = W.L["Has a map. Has opinions."],
	s5 = W.L["Goes round and round the hills."],
	s6 = W.L["Never takes the straight road."],
	s7 = W.L["Naps wherever it lands."],
	s8 = W.L["Only out when it should be asleep."],
} end)
local JOKES = W.LWords(function() return {
	s1 = W.L["\"Did someone order a spark?\""],
	s2 = W.L["\"Going my way?\""],
	s3 = W.L["\"Trust me, it's faster.\""],
	s4 = W.L["\"You missed the turn.\""],
	s5 = W.L["\"Wheee. Again!\""],
	s6 = W.L["\"Scenic route it is.\""],
	s7 = W.L["\"Five more minutes.\""],
	s8 = W.L["\"What day is it?\""],
} end)

-- the bio (Passenger list, once picked up) and two lines each for a pickup and a miss in its game, which take turns
local BIOS = W.LWords(function() return {
	s1 = W.L["Fell out of a summon in a thunderstorm and kept the spark."],
	s2 = W.L["Has had its thumb out since the very first summon. Not fussy where to."],
	s3 = W.L["Knows a quicker way to everywhere. Has never once timed it."],
	s4 = W.L["Holds the map upside down and still tells you where to turn."],
	s5 = W.L["Took a roundabout once and never looked for the way off."],
	s6 = W.L["Wears a cone so it can close any road it likes. Usually the short one."],
	s7 = W.L["Missed its connection long ago and got comfy instead."],
	s8 = W.L["Came from somewhere it was already tomorrow. Hasn't slept since."],
} end)
local PICKED = W.LWords(function() return {
	s1 = { W.L["\"Zap! Going up!\""], W.L["\"Ooh, do that again!\""] },
	s2 = { W.L["\"A lift! Knew you'd stop.\""], W.L["\"Thumbs up! Let's go.\""] },
	s3 = { W.L["\"Correct. I'm impressed.\""], W.L["\"See? Quicker than walking.\""] },
	s4 = { W.L["\"Finally, someone who listens!\""], W.L["\"Left, left, right. Perfect.\""] },
	s5 = { W.L["\"Wheee! Up we go!\""], W.L["\"Round and up! Again?\""] },
	s6 = { W.L["\"Oh! The long way worked.\""], W.L["\"Lovely route. Shall we?\""] },
	s7 = { W.L["\"Mmm. Carry me.\""], W.L["\"Wake me when we land.\""] },
	s8 = { W.L["\"Is it morning? Let's go!\""], W.L["\"At last. I was wide awake.\""] },
} end)
local MISSED = W.LWords(function() return {
	s1 = { W.L["\"Too quick for you!\""], W.L["\"Whoops. Static.\""] },
	s2 = { W.L["\"No rush. I can wait.\""], W.L["\"Next one, maybe.\""] },
	s3 = { W.L["\"Not that one. Think.\""], W.L["\"Wrong turn. I'd know.\""] },
	s4 = { W.L["\"No, no. The OTHER one.\""], W.L["\"I did say second rune.\""] },
	s5 = { W.L["\"Whoops! Round again!\""], W.L["\"Dizzy? Me too!\""] },
	s6 = { W.L["\"Hmm. Road closed. Again?\""], W.L["\"Wrong turning. Nice view, though.\""] },
	s7 = { W.L["\"Zzz... huh? Again?\""], W.L["\"Too bumpy. Gently...\""] },
	s8 = { W.L["\"No... or was that yesterday?\""], W.L["\"Too early. Or too late.\""] },
} end)

local function turn(lines, n) return lines and lines[((n or 1) - 1) % #lines + 1] end

function Stow.Hint(id) return HINTS[id] end
function Stow.Joke(id) return JOKES[id] end
function Stow.Bio(id) return BIOS[id] end
-- [data]
-- Stow.PickedLine(id, n), Stow.MissLine(id, n): the line for the n-th time (first, second, first, ...)
function Stow.PickedLine(id, n) return turn(PICKED[id], n) end
function Stow.MissLine(id, n) return turn(MISSED[id], n) end

-- the clock time of a server time, in the player's own time
function Stow.Clock(t)
	local ok, s = pcall(date, "%H:%M", t)
	return ok and s or "?"
end

-- today's timetable for this side and the day number, or nil while the game has not said
function Stow.Today()
	local now = Stow.Now()
	local day = now and Stow.Day(now)
	local side = Stow.Side()
	if not (day and side) then return nil end
	return Stow.Spots(day, side), day, now
end

-- today's open spots: the ones you stand at first, then the rare one, then the rest, the picked up ones last; and how many
-- are still to pick up
local function listOf(spots, now)
	local list, left = {}, 0
	for i, s in ipairs(Stow.Visible(spots, now)) do
		local done, here = Stow.Got(spots.day, s.id), Stow.Here(s)
		if not done then left = left + 1 end
		local rank = (not done and here.here) and 1 or (not done and s.rarity == "rare") and 2 or done and 4 or 3
		list[i] = { spot = s, here = here, done = done, rank = rank, at = i }
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.at < b.at
	end)
	return list, left
end

-- Stow.Left() -> how many of today's open spots are still to pick up (the Explore row's count; 0 with Stowaways off)
function Stow.Left()
	if not Stow.IsOn() then return 0 end
	local ok, n = Stow.Safe("left", function()
		local spots, _, now = Stow.Today()
		if not spots then return 0 end
		local left = 0
		for _, s in ipairs(Stow.Visible(spots, now)) do
			if not Stow.Got(spots.day, s.id) then left = left + 1 end
		end
		return left
	end)
	return ok and n or 0
end

-- the rare slot that is open or still to come today, not picked up
local function rareAhead(spots, now)
	for _, s in ipairs(spots.slots) do
		if s.rarity == "rare" and s.to > now and not Stow.Got(spots.day, s.id) then return s end
	end
	return nil
end

-- when the next spot today (else tomorrow's first) appears
local function nextAt(spots, now)
	local best
	for _, s in ipairs(spots.slots) do
		if s.from > now and not s.surprise and not Stow.Got(spots.day, s.id) and (not best or s.from < best) then best = s.from end
	end
	return best or (spots.day + 1) * Stow.TIMES.day
end

-- Stow.RowReason() -> { kind = "here" | "rare", text, key } while something is true right now (you stand at a spot, or
-- the rare one is out or starts within half an hour), else nil. key names the thing: a row closed for it stays down.
function Stow.RowReason()
	if not Stow.IsOn() then return nil end
	local spots, day, now = Stow.Today()
	if not spots then return nil end
	for _, s in ipairs(Stow.Visible(spots, now)) do
		if not Stow.Got(day, s.id) and Stow.Here(s).here then
			return { kind = "here", text = WORDS.here, key = day .. ":" .. s.id }
		end
	end
	for _, s in ipairs(spots.slots) do
		if s.rarity == "rare" and not Stow.Got(day, s.id) and now < s.to and now >= s.from - RARE_SOON then
			return { kind = "rare", key = day .. ":" .. s.id .. ":" .. s.from,
				text = W.Lf("Rare Stowaway: %s, %s to %s", W.PlaceLabel(s.place), Stow.Clock(s.from), Stow.Clock(s.to)) }
		end
	end
	return nil
end

-- what a spot's line keeps back: when, how near, who drives there
local function spotTip(e, place, driver)
	local s, out = e.spot, {}
	out[1] = RARITY[s.rarity]
	if s.to - s.from < Stow.TIMES.day then out[#out + 1] = Stow.Clock(s.from) .. " - " .. Stow.Clock(s.to) end
	if e.done then
		out[#out + 1] = WORDS.done
	else
		if e.here.reason == nil and not e.here.here then out[#out + 1] = W.Lf("Go to %s", place) end
		out[#out + 1] = W.Lf("Signal: %d of 5", e.here.bars)
		if driver then out[#out + 1] = W.ShowName(tostring(driver.name or driver.key), "driver", "as") .. " \194\183 " .. (fareOf(driver)) end
		if not e.here.here then out[#out + 1] = WORDS.findTip end
	end
	return table.concat(out, "\n")
end

-- Mod.Data(arg, out) -> all that the Stowaways part shows, or nil with Stowaways off:
--   hero    { state = "here" | "out" | "done" | "wait" (the game has not said your side), creature, face, title, line, rare, pick (an offer), spot }
--   head    the words over the spots while the portal speaks of the one that is here
--   spots   { id, creature, title, rare, sub, price, bars, done, pick, place, first, tipTitle, tip }, best first; the one in the portal
--           that waits for its button is not among them
--   crew    { { id, creature, got } x 8 }, crewTitle, crewCount
function Mod.Data(_, out)
	if not Stow.IsOn() then return nil end
	out = out or {}
	out.title = WORDS.title
	out.spots, out.crew = out.spots or {}, out.crew or {}
	out.head = nil
	out.hero = { state = "wait", title = REASON.finding }
	local spots, day, now = Stow.Today()
	local n = 0
	if spots then
		local list, left = listOf(spots, now)
		local first = list[1]
		local count = W.Plural(left, "%d Stowaway out today", "%d Stowaways out today")
		local hero = { state = "out", title = count, face = "calm" }
		if left == 0 then
			hero.state, hero.title, hero.face, hero.line = "done", WORDS.allDone, "delighted", W.Lf("Next spot at %s.", Stow.Clock(nextAt(spots, now)))
		elseif first.here.here then
			local place = W.PlaceLabel(first.spot.place)
			hero.state, hero.title, hero.spot = "here", first.spot.surprise and WORDS.another or WORDS.here, first.spot
			hero.line = Stow.BY_ID[first.spot.creature].name .. " \194\183 " .. (first.spot.kind == "zone" and W.Lf("Anywhere in %s", place) or place)
			hero.pick = { label = WORDS.pick, act = "pick", arg = first.spot.id, style = "primary", tipTitle = WORDS.pick }
			if #list > 1 then out.head = count end
		elseif first.here.reason and first.here.reason ~= "continent" then
			hero.line = REASON[first.here.reason] -- (true of every spot: said once)
		end
		hero.creature = first and Stow.BY_ID[first.spot.creature] or nil
		local r = rareAhead(spots, now)
		if r then hero.rare = W.Lf("Rare: %s, %s to %s", W.PlaceLabel(r.place), Stow.Clock(r.from), Stow.Clock(r.to)) end
		out.hero = hero
		for _, e in ipairs(list) do
			local s = e.spot
			if s ~= hero.spot then
				n = n + 1
				local it, place = UI.ItemAt(out.spots, n, s.id), W.PlaceLabel(s.place)
				local driver = not e.done and driverTo(s.place) or nil
				it.creature, it.title = Stow.BY_ID[s.creature], Stow.BY_ID[s.creature].name
				it.face, it.rare = s.creature, s.rarity == "rare" and RARITY.rare or nil
				it.first, it.done, it.place = n == 1, e.done, s.place
				it.pick = e.here.here and not e.done
				it.far = not e.done and e.here.reason == "continent"
				it.bars = not (e.done or it.far) and e.here.bars or nil
				it.price, it.fare = nil, nil
				if driver then it.price, it.fare = fareOf(driver) end
				if it.pick then it.sub = WORDS.here
				elseif s.surprise then it.sub = WORDS.another
				elseif it.far then it.sub = place .. " \194\183 " .. REASON.continent
				else it.sub = s.kind == "zone" and W.Lf("Anywhere in %s", place) or place end
				it.tipTitle, it.tip = it.title .. " \194\183 " .. place, spotTip(e, place, driver)
				it.spot = s
			end
		end
	end
	UI.CutAfter(out.spots, n)
	out.day = day
	local got, of = Stow.Count()
	for i, c in ipairs(Stow.CREATURES) do
		local it = out.crew[i] or { id = c.id, creature = c }
		it.got = Stow.Entry(c.id) ~= nil
		out.crew[i] = it
	end
	out.crewTitle, out.crewCount = WORDS.list, W.Lf("%d of %d picked up", got, of)
	return out
end

-- [acts]
Mod.Acts = {
	-- the game of that spot
	pick = function(id)
		return (select(2, Stow.Safe("pick", function()
			local spots, day, now = Stow.Today()
			-- (asked again now: the button is up to two seconds old, and the player may have walked on)
			for _, s in ipairs(Stow.Visible(spots, now)) do
				if s.id == id and not Stow.Got(day, id) and Stow.Here(s).here and type(Stow.OpenStage) == "function" then
					return Stow.OpenStage(s, day) ~= nil
				end
			end
			return false
		end)))
	end,
	-- who summons there (the player's own click: the page's button may be pressed at once)
	-- said: the place, or what the row said: { place, fare }
	place = function(said)
		return (Stow.Safe("find", function()
			local name, fare = said, nil
			if type(said) == "table" then name, fare = said.place, said.fare end
			W.Mod("UI.Rider.Cards").OpenPlace(name, fare)
		end))
	end,
	list = function()
		return (Stow.Safe("list", function() if type(Stow.OpenList) == "function" then Stow.OpenList() end end))
	end,
	back = function()
		return (Stow.Safe("back", UI.Show, "home"))
	end,
}

-- [draw]
---------------------------------------------------------------------------
-- A creature: body, eye whites, pupils (they move), Shortcut's glasses; or one full face (blink, cheeky); or a shadow
---------------------------------------------------------------------------

local SHEET, TOPS = "stow\\stow", "stow\\stow_top"
-- row on the sheet; eyes: where the pupils look from, in 256ths of the drawn size from the top left (calm, delighted)
local ROWS = { body = 0, white = 2, pupil = 4, blink = 6, cheeky = 7 }
local EYES = {
	{ { 128, 154 }, { 128, 154 } }, { { 116, 146 }, { 116, 146 } }, { { 151, 137 }, { 151, 137 } }, { { 127, 125 }, { 127, 125 } },
	{ { 128, 157 }, { 128, 157 } }, { { 128, 155 }, { 128, 155 } }, { { 116.5, 119 }, { 117, 116 } }, { { 128, 151 }, { 128, 151 } },
}

-- a region's height as a number, or nil while the game has none
local function tall(f) return tonumber((f:GetHeight())) end

local function tex(f, file, sub)
	local t = f:CreateTexture(nil, "ARTWORK", nil, sub)
	t:SetTexture(T.MEDIA .. file)
	t:SetAllPoints(f)
	return t
end

local Creature = {}

local function cell(t, col, row) t:SetTexCoord(col / 8, (col + 1) / 8, row / 8, (row + 1) / 8) end

-- the layers for the face now: "calm", "delighted", "blink", "cheeky", "shadow"
function Creature.paint(self)
	local c, face = self.creature, self.face
	if not c then return end
	local col = c.col - 1
	local layered = face == "calm" or face == "delighted"
	local glad = face == "delighted" and 1 or 0
	self.body:SetShown(layered or face == "shadow")
	self.white:SetShown(layered)
	self.pupil:SetShown(layered)
	self.full:SetShown(face == "blink" or face == "cheeky")
	self.top:SetShown(layered and c.id == "s3")
	if face == "blink" or face == "cheeky" then
		cell(self.full, col, ROWS[face])
		return
	end
	cell(self.body, col, ROWS.body + glad)
	if face == "shadow" then
		self.body:SetVertexColor(0.10, 0.08, 0.18)
		return
	end
	self.body:SetVertexColor(1, 1, 1)
	cell(self.white, col, ROWS.white + glad)
	cell(self.pupil, col, ROWS.pupil + glad)
	if c.id == "s3" then self.top:SetTexCoord(glad * 0.5, glad * 0.5 + 0.5, 0, 1) end
end

function Creature.Set(self, creature, face)
	self.creature, self.face = creature, face or "calm"
	self:paint()
	self:Look(0, 0)
end

function Creature.Face(self, face)
	if face == self.face then return end
	self.face = face
	self:paint()
end

-- the pupils, moved (ox, oy) from where they are drawn
function Creature.Look(self, ox, oy)
	self.ox, self.oy = ox, oy
	self.pupil:ClearAllPoints()
	self.pupil:SetPoint("TOPLEFT", self, "TOPLEFT", ox, oy)
	self.pupil:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", ox, oy)
end

-- where the eyes look from, in the frame's own units from its centre; and how far a pupil may go
function Creature.Eyes(self)
	local c = self.creature
	local e = EYES[c and c.col or 1][self.face == "delighted" and 2 or 1]
	local size = self.size
	return (e[1] / 256 - 0.5) * size, (0.5 - e[2] / 256) * size, size / 64
end

function Creature.Size(self, size)
	self.size = size
	self:SetSize(size, size)
end

-- newCreature(parent, size) (Stow.Creature) -> a frame that draws one creature (:Set(creature, face), :Face, :Look, :Size)
local function newCreature(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	for k, v in pairs(Creature) do f[k] = v end
	f.body, f.white, f.pupil = tex(f, SHEET, 0), tex(f, SHEET, 1), tex(f, SHEET, 2)
	f.top, f.full = tex(f, TOPS, 3), tex(f, SHEET, 4)
	f.face = "calm"
	f:Size(size)
	return f
end

-- newSlot(parent, size) (Mod.Slot) -> a place in the album: a round bed with the creature on it, its shadow while it is missing
-- (:Put(creature, got, face))
-- (a missing one steps back: its bed is fainter than one you own. Its shadow is dark: on a light theme that would be the strongest
-- thing in the album, so there it is thinner)
local SLOT = { got = 0.24, missing = 0.14, shadow = 0.5 }
local function paintBed(f)
	f.bed:SetVertexColor(T.RGB(T.IsLight() and "quiet" or "white", f.got and SLOT.got or SLOT.missing))
	f.creature:SetAlpha(T.IsLight() and not f.got and SLOT.shadow or 1)
end
local function newSlot(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.bed = T.Circle(f, size, "white", "BACKGROUND")
	f.bed:SetPoint("CENTER", f, "CENTER")
	f.creature = newCreature(f, math.floor(size * 0.86))
	f.creature:SetPoint("CENTER", f, "CENTER", 0, 1)
	function f.Put(self, creature, got, face)
		self.got = got
		self.creature:Set(creature, got and (face or "calm") or "shadow")
		paintBed(self)
	end
	T.OnTheme(f, paintBed)
	return f
end

---------------------------------------------------------------------------
-- The Stowaways part
---------------------------------------------------------------------------

-- Mod.Over(part, spot): what a page says or offers beside its portal stands over it: whatever light the portal throws goes behind
-- the words. spot: the frame the portal stands on (the portal and all its lights are one frame, one level above it).
function Mod.Over(part, spot)
	part:SetFrameLevel(spot:GetFrameLevel() + 2)
	return part
end

local HERO = { ring = 152, creature = 84 }
local SPOT = { face = 44, gap = 10, air = 5, under = 2, right = 60, chevron = 12, pick = 30, bars = 5 }
local shelves = {} -- every one made (one per holder)

-- The portal and the creature in it, the words under it, and its button while you stand at a spot
local function buildHero(parent)
	local h = CreateFrame("Frame", nil, parent)
	local c = T.Column(h, { pad = 0, gap = "gap.small" })
	h.column, h.rows = c, {}
	local bed = CreateFrame("Frame", nil, c.body)
	bed:SetHeight(HERO.ring)
	h.bed = c:Add(bed)
	h.portal = W.FX.Portal(bed, HERO.ring, { ring = true })
	if h.portal then h.portal:SetPoint("CENTER", bed, "CENTER") end
	h.creature = newCreature(bed, HERO.creature)
	h.creature:SetPoint("CENTER", bed, "CENTER", 0, 2)
	Mod.Over(h.creature, bed)
	local function line(size, tone, weight, gap)
		local fs = T.Text(c.body, size, tone, "CENTER", weight)
		h.rows[#h.rows + 1] = c:Add(c:Row({ fs }, { fill = fs }), { gap = gap })
		return fs
	end
	h.title = line("title", "white", "bold", "gap.usual")
	h.line = line("body", "quiet", "medium", 6)
	h.rare = line("sub", "fare", "bold", 6)
	h.pick = c:Add(T.Pill(c.body, "", "primary", 200, T.Look("main.h")), { gap = "gap.big" })
	h.rows[#h.rows + 1] = h.pick
	for _, part in ipairs(h.rows) do Mod.Over(part, bed) end
	return h
end

local POWER = { here = 1, out = 0.85, done = 0.45, wait = 0.35 }
local function paintHero(h, d)
	h.spot = d.spot -- (tests find the button of a spot by it)
	h.title:SetText(d.title)
	h.title:SetTextColor(T.RGB(d.state == "here" and "fare" or "white"))
	h.line:SetText(d.line or "")
	h.rare:SetText(d.rare or "")
	h.creature:SetShown(d.creature ~= nil)
	if d.creature and (h.creature.creature ~= d.creature or h.creature.face ~= d.face) then h.creature:Set(d.creature, d.face) end
	h.pick:SetShown(d.pick ~= nil)
	h.pick:Offer(d.pick, Mod)
	if h.portal then h.portal:Set({ power = POWER[d.state], hot = d.state == "here" and 1 or 0 }) end
end

-- The soft light under the mouse. The game takes no strength for a picture while its window fades in, so one made or shown then stays
-- solid and hides the words: "late" makes none before the first hover, and that one waits until the fade is over (as in UI/Rider/FlightMap.lua).
-- dull(f): nothing to click there now
local function washed(f, radius, dull)
	f.wash = T.Rounded(f, T.ROW.clear, radius, "BACKGROUND", 0, nil, "late")
	local function paint() f.wash:SetColor("white", f.washOn and 0.06 or 0) end
	local function wash(on)
		f.washOn = on
		if on and T.Fades(f) then T.AfterFade(f, f.wash, paint) else paint() end
	end
	f:HookScript("OnEnter", function() wash(not (dull and dull(f))) end)
	f:HookScript("OnLeave", function() wash(false) end)
	f:HookScript("OnHide", function() wash(false) end)
end

-- One spot: its creature, its name and where; at the right the fare of the best driver over the signal. A line on the glass, no card.
local SPOT_FIELDS = { "face", "title", "rare", "sub", "price", "fare", "bars", "done", "pick", "far", "place", "first", "tipTitle", "tip" }
local function paintBars(r)
	for i, seg in ipairs(r.signal.seg) do -- (one that is not lit is as faint as those at the top of the phone)
		if i <= (r.lit or 0) then seg:SetColorTexture(T.RGB("accent")) else seg:SetColorTexture(T.RGB("white", 0.28)) end
	end
end
local function buildSpot(host)
	local r = CreateFrame("Button", nil, host)
	r:RegisterForClicks("LeftButtonUp")
	r.line = T.Line(r, "hair")
	r.line:SetPoint("BOTTOMLEFT", r, "TOPLEFT", SPOT.face + SPOT.gap, 2) -- (in the middle of the list's gap)
	r.line:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", 0, 2)
	r.creature = newCreature(r, SPOT.face)
	r.creature:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.check = T.Icon(r, "check", 16, "good", "OVERLAY")
	r.check:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	r.chevron = T.Icon(r, "chevron", SPOT.chevron, "offText", "ARTWORK")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	r.title, r.rare = T.Text(r, "body", "white", "LEFT", "bold"), T.Text(r, "caption", "fare", "LEFT", "bold")
	r.sub = T.Text(r, "sub", "quiet", "LEFT", "regular")
	r.price = T.Text(r, "body", "fare", "RIGHT", "bold")
	r.signal = CreateFrame("Frame", nil, r)
	r.signal:SetSize(28, 13)
	r.signal.seg = {}
	for i = 1, SPOT.bars do
		local t = r.signal:CreateTexture(nil, "ARTWORK")
		t:SetSize(4, 2 * i + 3)
		t:SetPoint("BOTTOMLEFT", r.signal, "BOTTOMLEFT", (i - 1) * 6, 0)
		r.signal.seg[i] = t
	end
	T.OnTheme(r, paintBars)
	r.pick = T.Pill(r, "", "dark", 90, SPOT.pick) -- (the gold one is the portal's, for the first that is here)
	r.pick:Stands() -- (it is as wide as its words ask)
	r.pick:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	r.pick:Hide()
	T.Press(r, { inactive = function(self) return self.wuberShown == nil or self.wuberShown.done end })
	r:SetScript("OnClick", function(self)
		local it = self.wuberShown
		if not it or it.done then return end
		if it.pick then UI.Act(Mod, "pick", self.id) else UI.Act(Mod, "place", it) end
	end)
	T.Tip(r, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
	washed(r, 12, function(self) return self.wuberShown and self.wuberShown.done end)
	-- how tall its words are at this width
	function r.Natural(self, width)
		local it = self.wuberShown
		local side = it.pick and T.FlowNeed(self.pick) or it.done and 16 or SPOT.chevron + SPOT.gap
			+ math.max(it.price and math.ceil(T.FitWidth(self.price, it.price)) or 0, it.bars and 28 or 0)
		self.side = side
		local room = math.max(60, width - SPOT.face - 2 * SPOT.gap - side)
		local rare = it.rare and math.ceil(T.FitWidth(self.rare, it.rare)) + 8 or 0
		self.nameWide = math.min(math.max(40, room - rare), math.ceil(T.FitWidth(self.title, it.title)) + 2)
		self.titleHigh = T.FitPart(self.title, self.nameWide)
		-- (with both at the right the fare stands beside the name, and only the signal beside where it is)
		if it.price and it.bars and not it.pick and not it.done then room = width - SPOT.face - 3 * SPOT.gap - SPOT.chevron - 28 end
		self.wordsHigh = self.titleHigh + SPOT.under + T.FitPart(self.sub, room)
		return math.ceil(math.max(SPOT.face, self.wordsHigh, it.pick and SPOT.pick or 0) + 2 * SPOT.air)
	end
	function r.Fit(self, width)
		local it = self.wuberShown
		local high = math.max(self:Natural(width), self.rowHigh or 0)
		local x, top = SPOT.face + SPOT.gap, math.floor((high - self.wordsHigh) / 2)
		T.PlaceOnce(self.title, "TOPLEFT", self, "TOPLEFT", x, -top)
		T.PlaceOnce(self.rare, "LEFT", self.title, "LEFT", self.nameWide + 6, 0)
		T.PlaceOnce(self.sub, "TOPLEFT", self, "TOPLEFT", x, -(top + self.titleHigh + SPOT.under))
		if it.pick then self.pick:SetSize(self.side, SPOT.pick) end
		local right, both = -(SPOT.chevron + SPOT.gap), it.price and it.bars
		-- (the fare over the signal, 3 clear of its tallest bar under the letters as they are drawn: a Chinese g reaches further down)
		local fare, bars = both and T.FitPart(self.price, math.ceil(T.FitWidth(self.price, it.price)) + 1) or 0, self.signal:GetHeight()
		local apart = both and (fare + 3 + bars) / 2 or 0
		T.PlaceOnce(self.price, "RIGHT", self, "RIGHT", right, both and apart - fare / 2 or 0)
		T.PlaceOnce(self.signal, "RIGHT", self, "RIGHT", right, both and bars / 2 - apart or 0)
		self:SetSize(width, high)
		return high
	end
	return r
end
local function paintSpot(r, it)
	r.id, r.spot = it.id, it.spot
	r.line:SetShown(not it.first)
	r.creature:Set(it.creature, it.done and "delighted" or "calm")
	r.creature:SetAlpha(it.done and 0.55 or 1)
	r.title:SetText(it.title)
	r.title:SetTextColor(T.RGB(it.done and "quiet" or "white"))
	r.rare:SetText(it.rare or "")
	r.sub:SetText(it.sub)
	r.sub:SetTextColor(T.RGB(it.pick and "fare" or "quiet"))
	local open = not (it.done or it.pick)
	r.price:SetText(open and it.price or "")
	r.signal:SetShown(open and it.bars ~= nil)
	r.lit = it.bars
	paintBars(r)
	r.chevron:SetShown(open)
	r.check:SetShown(it.done and true or false)
	r.pick:SetShown(it.pick and true or false)
	r.pick:Offer(it.pick and { label = WORDS.pick, act = "pick", arg = it.id, style = "dark", tipTitle = WORDS.pick } or nil, Mod)
end

-- The Passenger list, as a strip of its eight places
local CREW = { slot = 34, pad = 12 }
local function buildCrew(parent)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	T.Surface(b, "plain")
	b.title, b.count = T.Text(b, "body", "white", "LEFT", "bold"), T.Text(b, "sub", "quiet", "RIGHT", "regular")
	b.chevron = T.Icon(b, "chevron", SPOT.chevron, "offText", "ARTWORK")
	b.slots = {}
	T.Press(b)
	b:SetScript("OnClick", function() UI.Act(Mod, "list") end)
	T.Tip(b, function(self) return self.title.wuberText end, function(self) return self.count.wuberText end)
	washed(b, 14)
	function b.Fit(self, width)
		local pad, room = CREW.pad, width - 2 * CREW.pad - SPOT.chevron - 8
		local count = math.min(math.ceil(T.FitWidth(self.count, self.count.wuberText or "")) + 2, math.floor(room * 0.6))
		local high = math.max(T.FitPart(self.title, room - count - 8), T.FitPart(self.count, count))
		T.PlaceOnce(self.title, "LEFT", self, "TOPLEFT", pad, -(pad + high / 2))
		T.PlaceOnce(self.count, "RIGHT", self, "TOPRIGHT", -(pad + SPOT.chevron + 8), -(pad + high / 2))
		T.PlaceOnce(self.chevron, "RIGHT", self, "TOPRIGHT", -pad, -(pad + high / 2))
		local n = #self.slots
		local step = (width - 2 * pad - CREW.slot) / math.max(1, n - 1)
		for i, slot in ipairs(self.slots) do
			T.PlaceOnce(slot, "TOPLEFT", self, "TOPLEFT", pad + (i - 1) * step, -(pad + high + 8))
		end
		high = math.ceil(pad + high + 8 + CREW.slot + pad)
		self:SetSize(width, high)
		return high
	end
	return b
end
local function paintCrew(b, d)
	b.title:SetText(d.crewTitle)
	b.count:SetText(d.crewCount)
	for i, it in ipairs(d.crew) do
		local slot = b.slots[i]
		if not slot then
			slot = newSlot(b, CREW.slot)
			b.slots[i] = slot
		end
		slot:Put(it.creature, it.got)
	end
end

-- is one of its parts another one, taller or lower, or gone, since this was last asked? (Where each stands follows from that. shelf.soft:
-- the part, and beside it how tall it was; 0: hidden)
local function moved(shelf)
	local was, now, n = shelf.stood, false, #shelf.soft
	for i = 1, math.max(n, #was / 2) do
		local part = shelf.soft[i]
		local high = part and (part:IsShown() and tall(part) or 0) or nil
		if was[2 * i - 1] ~= part or was[2 * i] ~= high then
			was[2 * i - 1], was[2 * i], now = part, high, true
		end
	end
	return now
end

-- -> did anything move in it: only then the page has to be laid out again
local function draw(shelf)
	local d = Mod.Data(nil, shelf.data)
	if not d then return end
	shelf.data = d
	paintHero(shelf.hero, d.hero)
	shelf.head:SetText(d.head or "")
	shelf.list:SetShown(#d.spots > 0)
	shelf.list:Set(d.spots)
	paintCrew(shelf.crew, d)
	-- (the layout check reads the rows: the portal's own first)
	local rows, soft = shelf.rows, shelf.soft
	rows[1] = shelf.hero
	for i, it in ipairs(d.spots) do rows[i + 1] = shelf.list:Row(it.id) end
	for i = #rows, #d.spots + 2, -1 do rows[i] = nil end
	local n = shelf.fixed
	for i = 2, #rows do soft[n + i - 1] = rows[i] end
	for i = #soft, n + #rows, -1 do soft[i] = nil end
	shelf:Fit(shelf.width)
	return moved(shelf)
end

local function build(holder, width)
	local shelf = CreateFrame("Frame", nil, holder)
	shelf.width = width
	shelf:SetSize(width, 10)
	shelf:Hide()
	local c = T.Column(shelf, { pad = 0, gap = "gap.big" })
	shelf.column, shelf.rows = c, {}
	shelf.hero = c:Add(buildHero(c.body))
	shelf.head = T.Text(c.body, "heading", "white", "LEFT", "bold")
	shelf.headRow = c:Add(c:Row({ shelf.head }, { fill = shelf.head }), { gap = 20 })
	shelf.list = c:Add(T.List(c.body, { scroll = false, gap = "gap.small", fields = SPOT_FIELDS, build = buildSpot, paint = paintSpot }))
	local fit = shelf.list.Fit
	function shelf.list.Fit(self, w) -- (all as tall as the tallest)
		local high = 0
		for i = 2, #shelf.rows do high = math.max(high, shelf.rows[i]:Natural(w)) end
		for i = 2, #shelf.rows do shelf.rows[i].rowHigh = high end
		return fit(self, w)
	end
	shelf.crew = c:Add(buildCrew(c.body), { gap = 16 })
	-- what goes soft at the page's edges, part by part: these, then the spots
	shelf.soft = { shelf.hero.bed, shelf.headRow, shelf.crew }
	for _, part in ipairs(shelf.hero.rows) do shelf.soft[#shelf.soft + 1] = part end
	shelf.fixed, shelf.stood = #shelf.soft, {}
	return shelf
end

-- [end]
Mod.Creature, Mod.Slot = newCreature, newSlot
-- Stowaways goes off (the switch, or its errors) while one of its pages (id) is the Ride tab's: seen, Home takes its place; under Settings or
-- in a shut window nothing opens or closes for it, and Home stands there when the tab is next seen.
function Mod.Leave(frame, id)
	if frame:IsVisible() then return W.Safe("stow off", UI.Show, "home", nil, true) end
	if UI.state and UI.state.manual == id then UI.state.manual = "home" end
end
Stow.Creature = newCreature

-- Stow.PageFrame(body, title, onBack, small) -> the frame of a page pushed over the Ride tab, hidden: f.back, f.title, f.small (quiet
-- words under the title; small = true leaves them room) and f.view, the room under the header (the page's own column or play area goes in it)
function Stow.PageFrame(body, title, onBack, small)
	local p = UI.Page(body, { plain = true, onBack = function()
		Stow.Safe("back", onBack)
		return true -- (UI.Show moves the page)
	end })
	local f = p.frame
	f.back, f.title = p.back, p.title
	f.title:SetPoint("LEFT", f.back, "RIGHT", 12, small and 8 or 0)
	f.title:SetWidth(360 - 16 - 36 - 12 - 92)
	f.title:SetText(title)
	f.small = p.small
	f.small:SetPoint("LEFT", f.back, "RIGHT", 12, -9)
	f.small:SetWidth(360 - 16 - 36 - 12 - 92)
	f.view = CreateFrame("Frame", nil, f)
	f.view:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -UI.HEAD_ROW - 2)
	f.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	return f
end

local function redraw(shelf)
	local _, other = Stow.Safe("shelf", draw, shelf)
	if other and shelf.onResize then Stow.Safe("shelf size", shelf.onResize) end
end

local function slot(content, width, x, y)
	local shelf = content.wuberStowShelf
	if not Stow.IsOn() then
		if shelf then shelf:Hide() end
		return 0, nil
	end
	if not shelf then
		shelf = build(content, tonumber(width) or KitMod.INNER)
		content.wuberStowShelf = shelf
		-- the look every two seconds and on a zone change, only while the shelf is on screen
		shelf:SetScript("OnShow", function()
			if shelf.stop then shelf.stop() end
			shelf.stop = Stow.Watch(function() redraw(shelf) end)
		end)
		shelf:SetScript("OnHide", function()
			if shelf.stop then shelf.stop() shelf.stop = nil end
		end)
		shelves[#shelves + 1] = shelf
	end
	draw(shelf)
	if x then
		shelf:ClearAllPoints()
		shelf:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
	end
	shelf:Show()
	return (tall(shelf) or 0) + 8, shelf
end

-- Stow.ExploreShelf(content, width, x, y) -> room, shelf (never throws: 0 on any error or with Stowaways off). Without x and y
-- it is not placed: the page's column does that. shelf.soft: its parts for the soft edges; shelf.hero.portal sleeps by the page.
function Stow.ExploreShelf(content, width, x, y)
	local ok, room, shelf = Stow.Safe("explore shelf", slot, content, width, tonumber(x), tonumber(y) or 0)
	if not ok then return 0, nil end
	return room or 0, shelf
end

function Stow.RefreshShelf()
	for _, shelf in ipairs(shelves) do
		if shelf:IsVisible() then redraw(shelf) end
	end
end

---------------------------------------------------------------------------
-- The page of its own
---------------------------------------------------------------------------

local page

local function fill()
	local _, shelf = Stow.ExploreShelf(page.column.body, KitMod.WIN_W - 2 * T.Look("pad.page"))
	if not shelf then return end
	if page.shelf ~= shelf then
		page.shelf = shelf
		page.column:Add(shelf)
		page.column.sleeper = { portal = shelf.hero.portal, spot = shelf.hero.bed }
		shelf.onResize = function() page.column:Redrawn(shelf.soft) end
	end
	page.column:Redrawn(shelf.soft)
end

local function buildPage()
	if page then return page end
	local body = UI.GetTab and UI.GetTab("Ride")
	if not (body and UI.AddPage) then return nil end
	local f = Stow.PageFrame(body, WORDS.title, function() UI.Act(Mod, "back") end)
	page = { frame = f, column = W.Mod("UI.Rider.FlightMap").Scroller(f.view) }
	page.enter = function()
		Stow.Safe("page", fill)
		page.column.scroll:ScrollTo(0, true)
	end
	UI.AddPage("stow", page, 2)
	return page
end

-- Stow.OpenShelf(): Wuber opens on the Stowaways page. False when Stowaways is off.
function Stow.OpenShelf()
	if not Stow.IsOn() then return false end
	if UI.CloseSettings and UI.state and UI.state.settingsOpen then UI.CloseSettings(true) end
	UI.Toggle(true)
	if not buildPage() then return false end
	UI.Show("stow")
	return true
end

-- Stow.SettingsOpen(row) -> the room added and the button: "Show" under the Settings row "Stowaways" (until the Explore
-- page holds the shelf); dimmed while Stowaways is off
function Stow.SettingsOpen(r)
	if not (r and r.group and not r.below) then return 0, nil end
	local f = CreateFrame("Frame", nil, r)
	f:SetSize(KitMod.INNER - 28, 30)
	local label = W.L["Show"] -- (never the driver's "Open": in some languages that is "open for business")
	local Rows = W.Mod("UI.Settings.Rows")
	local open = T.Pill(f, label, "dark", Rows.pillW(label, 90, 30), 30)
	open:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	open:SetScript("OnClick", function() Stow.Safe("open", Stow.OpenShelf) end)
	T.Tip(open, W.L["Stowaways"])
	local function dim() open:SetAlpha(Stow.State() == "off" and 0.4 or 1) end
	W.Listen("SETTINGS", dim)
	dim()
	local before = tall(r) or 0
	r.below = f
	r.group:Layout()
	local extra = (tall(r) or before) - before
	r.group.nextY = r.group.nextY + extra
	return extra, open
end

local function off()
	for _, shelf in ipairs(shelves) do shelf:Hide() end
	if page and page.frame:IsShown() then Mod.Leave(page.frame, "stow") end
end
W.Listen("STOW", function(what)
	if what == "off" then W.Safe("stow off", off) else Stow.Safe("shelf", Stow.RefreshShelf) end
end)
local shelfSoon = KitMod.Calm(1, function() if page and page.frame:IsVisible() then Stow.Safe("shelf", Stow.RefreshShelf) end end) -- (3.0.3) once a second at most
W.Listen("DRIVERS", function() if page and page.frame:IsVisible() then shelfSoon() end end)
W.Listen("SETTINGS", function(key) if key == "stowOff" and not Stow.IsOn() then W.Safe("stow off", off) end end)

-- Module: UI.Stow.Card
-- Purpose: Stowaways (2.7.0): the Stowaways shelf (today's spots, their signal bars and the open driver for each), the
--   drawing of a creature that the three Stow screens share, the reason the Explore row may rise, and the one toast, once
--   per account, when a Stowaway's zone is entered with Wuber shut. Stow.ExploreShelf has the shape of Eats.HomeSlot:
--   the Explore page (UI.Rider.FlightMap) places it above the flight map; it also has a page of its own (Stow.OpenShelf:
--   the Settings row, the toast and the way back from the stage).
-- API: Stow.Creature, Stow.PageFrame, Stow.Clock, Stow.Today, Stow.ExploreShelf, Stow.Left, Stow.RefreshShelf, Stow.OpenShelf,
--   Stow.RowReason, Stow.MaybeToast, Stow.Hint, Stow.Joke, Stow.Bio, Stow.PickedLine, Stow.MissLine, Stow.SettingsOpen
-- Internals: HINTS, JOKES, BIOS, PICKED, MISSED, turn, PAD, GAP, FACE_ROW, RARE_SOON, WORDS, REASON, RARITY, shelves, tall, tex, para, bars, spotRow, listOf, draw, redraw, slot, buildPage
-- Uses: Stow.Core, Stow.Data, Stow.Timetable, Stow.Here, Stow.List, UI.Kit
-- Later: UI.Window (UI.AddPage, UI.Show), Net.DriverList (W.DriverList.OpenFor), UI.Toasts (UI.Toast), UI.Stow.Stage
--   (Stow.OpenStage), UI.Stow.List (Stow.OpenList)
-- Events: listens On ZONE_CHANGED_NEW_AREA, Listen STOW, Listen SETTINGS, Listen DRIVERS; fires (none)
-- Standalone: no
-- Test: tests/ui/stow/card_test.lua
-- From: new in Wuber 2.7.0
--
local _, W = ...
local Stow = W.Mod("Stow.Core")
W.Module("UI.Stow.Card", { "Stow.Core", "Stow.Data", "Stow.Timetable", "Stow.Here", "Stow.List", "UI.Kit" })
if not Stow.ENABLED then return end
local T = W.Theme
local KitMod = W.Mod("UI.Kit")

local PAD, GAP, FACE_ROW = 12, 6, 56
local RARE_SOON = 1800 -- seconds before a rare window when the Explore row may already say so

local WORDS = W.LWords(function() return {
	title = W.L["Stowaways"],
	shelf = W.L["STOWAWAYS"],
	here = W.L["A Stowaway is here!"],
	done = W.L["Already picked up here today"],
	another = W.L["Wait. There is another one."],
	pick = W.L["Pick it up"],
	find = W.L["Find a summon"],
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
-- Stow.PickedLine(id, n), Stow.MissLine(id, n): the line for the n-th time (first, second, first, ...)
function Stow.PickedLine(id, n) return turn(PICKED[id], n) end
function Stow.MissLine(id, n) return turn(MISSED[id], n) end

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

-- Stow.Creature(parent, size) -> a frame that draws one creature (:Set(creature, face), :Face, :Look, :Size)
function Stow.Creature(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	for k, v in pairs(Creature) do f[k] = v end
	f.body, f.white, f.pupil = tex(f, SHEET, 0), tex(f, SHEET, 1), tex(f, SHEET, 2)
	f.top, f.full = tex(f, TOPS, 3), tex(f, SHEET, 4)
	f.face = "calm"
	f:Size(size)
	return f
end

---------------------------------------------------------------------------
-- Shared
---------------------------------------------------------------------------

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

-- Stow.PageFrame(body, title, onBack) -> a pushed page on the Ride tab: the back chevron, the title, hidden
function Stow.PageFrame(body, title, onBack)
	local f = CreateFrame("Frame", nil, body)
	f:SetAllPoints(body)
	f:Hide()
	local UI = W.UI
	if UI.HeadPush then
		UI.HeadPush(f)
		f:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		f:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	f.back = T.RoundButton(f, "back", 36, "card")
	f.back:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -10)
	f.back:SetScript("OnClick", function() Stow.Safe("back", onBack) end)
	T.Tip(f.back, W.L["Back"])
	f.title = T.Text(f, "heading", "white", "LEFT", "bold")
	f.title:SetPoint("LEFT", f.back, "RIGHT", 12, 0)
	f.title:SetWidth(360 - 16 - 36 - 12 - 92)
	f.title:SetText(title)
	return f
end

---------------------------------------------------------------------------
-- The shelf
---------------------------------------------------------------------------

local shelves = {} -- every shelf made (one per holder)

local function para(parent, px, colour, width, weight) return T.Para(parent, px, colour, width, weight) end

-- shows a wrapped line at y under the parent's left edge x, or hides it; returns the y below
local function put(fs, parent, x, y, text)
	if not text or text == "" then
		fs:Hide()
		return y
	end
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	local h = fs:SetPara(text)
	fs:Show()
	return y + h + GAP
end

local function spotRow(shelf, w)
	local r = T.Card(shelf, w, 120, { shadow = false })
	r.creature = Stow.Creature(r, FACE_ROW)
	r.creature:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -PAD)
	local tw = w - FACE_ROW - PAD * 2 - 10
	r.name = para(r, "body", "white", tw, "bold")
	r.place = para(r, "caption", "muted", tw)
	r.rarity = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.bars = CreateFrame("Frame", nil, r)
	r.bars:SetSize(40, 16)
	r.bars:EnableMouse(true)
	r.bars.seg = {}
	for i = 1, 5 do
		local t = r.bars:CreateTexture(nil, "ARTWORK")
		t:SetSize(5, 3 * i + 1)
		t:SetPoint("BOTTOMLEFT", r.bars, "BOTTOMLEFT", (i - 1) * 8, 0)
		r.bars.seg[i] = t
	end
	r.status = para(r, "sub", "muted", w - PAD * 2, "medium")
	r.surprise = para(r, "sub", "glow", w - PAD * 2)
	r.driver = para(r, "caption", "white", w - PAD * 2)
	r.pick = T.Pill(r, WORDS.pick, "primary", w - PAD * 2, 34)
	r.pick:SetScript("OnClick", function()
		Stow.Safe("pick", function()
			if r.spot and type(Stow.OpenStage) == "function" then Stow.OpenStage(r.spot, r.day) end
		end)
	end)
	T.Tip(r.pick, WORDS.pick)
	r.find = T.Pill(r, WORDS.find, "dark", w - PAD * 2, 34)
	r.find:SetScript("OnClick", function()
		Stow.Safe("find", function()
			local spot = r.spot
			if not spot then return end
			-- a zone has no place page (a wish for a zone is refused): it goes to "Where to?" with the zone in the box,
			-- as "/wuber <zone>" does
			if spot.kind == "zone" and type(W.UI.SetSearch) == "function" then
				W.UI.Show("book")
				W.UI.SetSearch(spot.place, not (type(W.ExactPlace) == "function" and W.ExactPlace(spot.place)))
			else
				W.UI.Show("place", spot.place)
			end
		end)
	end)
	T.Tip(r.find, WORDS.find)
	return r
end

local function drawRow(r, e, day, w)
	local spot, here = e.spot, e.here
	r.spot, r.day = spot, day
	local c = Stow.BY_ID[spot.creature]
	r.creature:Set(c, "calm")
	local x = PAD + FACE_ROW + 10
	local y = put(r.name, r, x, PAD, c.name)
	local place = W.PlaceLabel(spot.place)
	y = put(r.place, r, x, y - GAP + 2, spot.kind == "zone" and W.Lf("Anywhere in %s", place) or place)
	r.rarity:ClearAllPoints()
	r.rarity:SetPoint("TOPLEFT", r, "TOPLEFT", x, -(y))
	r.rarity:SetText(RARITY[spot.rarity] or "")
	r.rarity:SetTextColor(T.RGB(spot.rarity == "rare" and "gold" or "muted"))
	r.bars:ClearAllPoints()
	r.bars:SetPoint("LEFT", r.rarity, "RIGHT", 10, 1)
	for i = 1, 5 do
		if i <= here.bars then r.bars.seg[i]:SetColorTexture(T.RGB("glow"))
		else r.bars.seg[i]:SetColorTexture(T.RGB("line")) end
	end
	T.Tip(r.bars, W.Lf("Signal: %d of 5", here.bars))
	r.bars:SetShown(not e.done)
	y = math.max(y + 18, PAD + FACE_ROW) + GAP
	local status = ""
	if e.done then status = WORDS.done
	elseif here.here then status = WORDS.here
	elseif here.reason then status = REASON[here.reason] end
	r.status:SetTextColor(T.RGB((here.here and not e.done) and "gold" or "muted"))
	y = put(r.status, r, PAD, y, status)
	y = put(r.surprise, r, PAD, y, spot.surprise and WORDS.another or nil)
	local driver
	if not e.done and W.DriverList and W.DriverList.OpenFor then
		local d = W.DriverList.OpenFor(spot.place)[1]
		if d then driver = tostring(d.name or d.key) .. " \194\183 " .. W.Money(d.price) end
	end
	y = put(r.driver, r, PAD, y, driver)
	local button = nil
	if not e.done then button = here.here and r.pick or r.find end
	r.pick:SetShown(button == r.pick)
	r.find:SetShown(button == r.find)
	if button then
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -y)
		y = y + (tall(button) or 34) + GAP
	end
	local h = y - GAP + PAD
	r:SetSize(w, h)
	return h
end

-- today's open spots for the shelf: the ones you stand at first, then the rare one, then the rest; and how many are
-- still to pick up
local function listOf(spots, now)
	local out, left = {}, 0
	for i, s in ipairs(Stow.Visible(spots, now)) do
		local done = Stow.Got(spots.day, s.id)
		local here = Stow.Here(s)
		if not done then left = left + 1 end
		local rank = (not done and here.here) and 1 or (not done and s.rarity == "rare") and 2 or done and 4 or 3
		out[#out + 1] = { spot = s, here = here, done = done, rank = rank, at = i }
	end
	table.sort(out, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.at < b.at
	end)
	return out, left
end

-- Stow.Left() -> how many of today's open spots are still to pick up (the Explore row's count; 0 with Stowaways off)
function Stow.Left()
	if not Stow.IsOn() then return 0 end
	local ok, n = Stow.Safe("left", function()
		local spots, _, now = Stow.Today()
		if not spots then return 0 end
		local _, left = listOf(spots, now)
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

local function draw(shelf)
	local w = shelf.width
	local spots, day, now = Stow.Today()
	local y = 0
	y = put(shelf.label, shelf, 0, y, WORDS.shelf)
	local list, left = {}, 0
	if spots then list, left = listOf(spots, now) end
	local big, rare, nextLine = nil, nil, nil
	if spots and left > 0 then
		big = W.Plural(left, "%d Stowaway out today", "%d Stowaways out today")
	elseif spots then
		big, nextLine = WORDS.allDone, W.Lf("Next spot at %s.", Stow.Clock(nextAt(spots, now)))
	end
	if spots then
		local r = rareAhead(spots, now)
		if r then rare = W.Lf("Rare: %s, %s to %s", W.PlaceLabel(r.place), Stow.Clock(r.from), Stow.Clock(r.to)) end
	end
	y = put(shelf.big, shelf, 0, y, big)
	y = put(shelf.rare, shelf, 0, y, rare)
	y = put(shelf.next, shelf, 0, y, nextLine)
	for i, e in ipairs(list) do
		local r = shelf.rows[i]
		if not r then
			r = spotRow(shelf, w)
			shelf.rows[i] = r
		end
		local h = drawRow(r, e, day, w)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", shelf, "TOPLEFT", 0, -y)
		r:Show()
		y = y + h + 8
	end
	for i = #list + 1, #shelf.rows do shelf.rows[i]:Hide() end
	shelf.listBtn:ClearAllPoints()
	shelf.listBtn:SetPoint("TOPLEFT", shelf, "TOPLEFT", 0, -y)
	y = y + (tall(shelf.listBtn) or 36) + 4
	shelf:SetSize(w, y)
end

local function redraw(shelf)
	local was = tall(shelf) or 0
	Stow.Safe("shelf", draw, shelf)
	if math.abs((tall(shelf) or 0) - was) > 0.5 and shelf.onResize then Stow.Safe("shelf size", shelf.onResize) end
end

local function build(holder, width)
	local shelf = CreateFrame("Frame", nil, holder)
	shelf.width = width
	shelf:SetSize(width, 10)
	shelf:Hide()
	shelf.label = para(shelf, "caption", "muted", width, "bold")
	shelf.big = para(shelf, "heading", "white", width, "bold")
	shelf.rare = para(shelf, "sub", "gold", width, "medium")
	shelf.next = para(shelf, "sub", "muted", width)
	shelf.rows = {}
	shelf.listBtn = T.Pill(shelf, WORDS.list, "ghost", width, 36)
	shelf.listBtn:SetScript("OnClick", function()
		Stow.Safe("list", function() if type(Stow.OpenList) == "function" then Stow.OpenList() end end)
	end)
	T.Tip(shelf.listBtn, WORDS.list)
	-- the look every two seconds and on a zone change, only while the shelf is on screen
	shelf:SetScript("OnShow", function()
		if shelf.stop then shelf.stop() end
		shelf.stop = Stow.Watch(function() redraw(shelf) end)
	end)
	shelf:SetScript("OnHide", function()
		if shelf.stop then shelf.stop() shelf.stop = nil end
	end)
	return shelf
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
		shelves[#shelves + 1] = shelf
	end
	draw(shelf)
	shelf:ClearAllPoints()
	shelf:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
	shelf:Show()
	return (tall(shelf) or 0) + 8, shelf
end

-- Stow.ExploreShelf(content, width, x, y) -> room, shelf (never throws: 0 on any error or with Stowaways off)
function Stow.ExploreShelf(content, width, x, y)
	local ok, room, shelf = Stow.Safe("explore shelf", slot, content, width, tonumber(x) or 0, tonumber(y) or 0)
	if not ok then return 0, nil end
	return room or 0, shelf
end

function Stow.RefreshShelf()
	for _, shelf in ipairs(shelves) do
		if shelf:IsVisible() then redraw(shelf) end
	end
end

---------------------------------------------------------------------------
-- The shelf's own page
---------------------------------------------------------------------------

local page

local function fill()
	local room = Stow.ExploreShelf(page.scroll.content, KitMod.INNER, KitMod.PAD, 4)
	page.scroll:SetContentHeight(room + 8)
end

local function buildPage()
	if page then return page end
	local UI = W.UI
	local body = UI.GetTab and UI.GetTab("Ride")
	if not (body and UI.AddPage) then return nil end
	local f = Stow.PageFrame(body, WORDS.title, function() UI.Show("home") end)
	local s = { frame = f }
	s.scroll = T.Scroll(f, { lift = 8 })
	s.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -56)
	s.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 6)
	s.enter = function()
		fill()
		local shelf = s.scroll.content.wuberStowShelf
		if shelf then
			shelf.onResize = function() s.scroll:SetContentHeight((tall(shelf) or 0) + 16) end
		end
		s.scroll:ScrollTo(0, true)
	end
	page = s
	UI.AddPage("stow", s, 2)
	return page
end

-- Stow.OpenShelf(): Wuber opens on the Stowaways page. False when Stowaways is off.
function Stow.OpenShelf()
	if not Stow.IsOn() then return false end
	local UI = W.UI
	if UI.CloseSettings and UI.state and UI.state.settingsOpen then UI.CloseSettings(true) end
	UI.Toggle(true)
	if not buildPage() then return false end
	UI.Show("stow")
	return true
end

-- Stow.SettingsOpen(row) -> the room added and the button: "Open" under the Settings row "Stowaways" (until the Explore
-- page holds the shelf); dimmed while Stowaways is off
function Stow.SettingsOpen(r)
	if not (r and r.group and not r.below) then return 0, nil end
	local f = CreateFrame("Frame", nil, r)
	f:SetSize(KitMod.INNER - 28, 30)
	local label = W.LC("button", "Open")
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

---------------------------------------------------------------------------
-- The reason for the Explore row to rise, and the one toast
---------------------------------------------------------------------------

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

-- Once per account, ever: the character enters a zone where a zone spot is out, Wuber shut. Dropped (never queued) in a
-- fight, a dungeon, on a flight, dead, on a ride, under another card, or with the login tips switched off.
function Stow.MaybeToast()
	local db = W.db
	if not (Stow.IsOn() and type(db) == "table") then return false end
	if type(db.stow) == "table" and db.stow.toast then return false end
	if db.tipsOn == false or db.coach ~= true then return false end
	local UI = W.UI
	if not (UI.Toast and UI.MayOpen) or UI.IsShown() or Stow.Blocked() then return false end
	local rv = KitMod.rideView()
	if rv and KitMod.rideActive(rv) then return false end
	local spots, day, now = Stow.Today()
	if not spots then return false end
	for _, s in ipairs(Stow.Visible(spots, now)) do
		if not Stow.Got(day, s.id) and Stow.InZone(s) then
			if not UI.MayOpen("toast") then return false end
			local text = W.Lf("A Stowaway is hiding somewhere in %s.", W.PlaceLabel(s.place)) .. " " .. W.L["Open Wuber to find it."]
			if not UI.Toast(text, "info", function() Stow.Safe("toast click", Stow.OpenShelf) end) then return false end
			if type(db.stow) ~= "table" then db.stow = {} end
			db.stow.toast = true
			return true
		end
	end
	return false
end

W.On("ZONE_CHANGED_NEW_AREA", function()
	local db = W.db
	if type(db) == "table" and type(db.stow) == "table" and db.stow.toast then return end
	-- a second later: the map has caught up with the zone
	W.After(1, function() Stow.Safe("toast", Stow.MaybeToast) end)
end)

W.Listen("STOW", function() Stow.Safe("shelf", Stow.RefreshShelf) end)
W.Listen("DRIVERS", function() if page and page.frame:IsVisible() then Stow.Safe("shelf", Stow.RefreshShelf) end end)
W.Listen("SETTINGS", function(key)
	if key ~= "stowOff" then return end
	if not Stow.IsOn() then
		for _, shelf in ipairs(shelves) do shelf:Hide() end
		if page and page.frame:IsShown() then Stow.Safe("off", W.UI.Show, "home") end
	end
end)

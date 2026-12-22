-- Module: UI.Rider.Wrapped
-- Purpose: Azeroth Wrapped on the Trips tab: the "Your October in Azeroth" card, the 5-slide story
--   (tap or 6 s, progress bars, paused on hover), the share pill and the last 6 months' chip.
-- API: Mod.Due, Mod.Months, Mod.Card, Mod.Chip, Mod.Open, Mod.Close, Mod.Shown, Mod.Next, Mod.Prev,
--   Mod.Slides, Mod.ShareText, Mod.Split, Mod.Data, Mod.Acts, Mod.Story, Mod.SyncSummary
-- Internals: buildStory, showSlide, slideLines, buildSummary, summary
-- Uses: UI.Kit
-- Later: Core.Wrapped (the numbers, through W.Mod at run time), UI.Share (the share pill), UI.Rider.Trips (Cover)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/rider/wrapped_test.lua
-- From: new in Wuber 2.3.0
--
-- Trips (UI.Rider.Trips) asks Core.Wrapped.Due() once when it opens: in the first 10 days of a month, the
-- month before with 3+ rides gives the card once (W.db.wrapped.seen = "2026-10"); afterwards Chip()
-- opens any of the last 6 months with rides. Open(year, month) shows the story over the Trips
-- tab: slides of the recap (Core.Wrapped.Month), the driver's slide when they drove that month,
-- and a summary with Share (UI.Share: the player's click posts to party or raid, at most once a
-- minute per month). Slides move by translation and alpha only (no scale); a time worked out,
-- not timed, says about; unknown flight savings are left out.
-- Unfolded: the slide stays on the left, the whole month is a list in
-- the Trips side pane (UI.trips.side.holder); a row's click shows that slide. Folded: no list.
-- (round 13, I1) The story and the list are solid (a reviewer saw '1h 50m', 'Bronze Rider' and the
-- milestones ghost through them): while they show, the Trips page under them is put out of sight
-- (alpha 0: its scroll area, the side pane's, the Wrapped card) and comes back on Close. Unfolded,
-- the story's x is the list's, at the window's right edge (not a second x mid-window).

local _, W = ...
local Mod = W.Module("UI.Rider.Wrapped", { "UI.Kit" })
local KitMod = W.Mod("UI.Kit")
local INNER = KitMod.INNER
local N = KitMod.N
local PAD = KitMod.PAD
local S = KitMod.S
local call = KitMod.call
local duration = KitMod.duration
local money = KitMod.money
local safeScript = KitMod.safeScript
local setShown = KitMod.setShown
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local SLIDE_SECS = 6
local story -- the overlay (built on first open)
local summary -- the unfolded month list (built the first time the story shows unfolded)
local syncSummary -- (defined below the story)
local NIGHT = { 0.06, 0.04, 0.12, 1 } -- the story's solid background

-- (I1) the Trips page under the story: out of sight while it shows (on = true), back after
local function coverTrips(on) W.Mod("UI.Rider.Trips").Cover("story", on) end

-- (3.0.0) which month is due, and which can be opened: Core.Wrapped's
function Mod.Due() return W.Mod("Core.Wrapped").Due() end
function Mod.Months() return W.Mod("Core.Wrapped").Months() end
function Mod.MarkSeen(y, m) return W.Mod("Core.Wrapped").MarkSeen(y, m) end

local SHARE_GAP = 60 -- a month is shared at most once a minute

-- "14 summons" -> "14", "summons"; "Beschwörungen: 14" -> "14", "Beschwörungen": the number alone can stand large. Words that do not
-- begin or end with it stay whole: number, nil. (Weekly's rows are "Rides taken: 14" and are split the same way.)
local ENDS = { " ", "\194\160", "\226\128\175", ":", "\239\188\154" }
function Mod.Split(words, n)
	n = tostring(n)
	if words:sub(1, #n) == n and #words > #n and not words:sub(#n + 1, #n + 1):find("[%d%.,]") then
		return n, (words:sub(#n + 1):gsub("^%s+", ""))
	end
	if words:sub(-#n) == n and #words > #n then
		local rest, cut = words:sub(1, -#n - 1), true
		while cut do
			cut = false
			for _, e in ipairs(ENDS) do
				if #rest > #e and rest:sub(-#e) == e then rest, cut = rest:sub(1, -#e - 1), true end
			end
		end
		return n, rest
	end
	return words, nil
end

local function recap(year, month)
	local m = call(W.Mod("Core.Wrapped").Month, year, month)
	return type(m) == "table" and m or nil
end

local function durationOf(r) return r.about and W.Lf("about %s", duration(r.saved)) or duration(r.saved) end
local function rideWords(n) return W.Plural(n, "%s summon", "%s summons") end
local function placeWords(n) return W.Plural(n, "%s place", "%s places") end
local function givenWords(n) return n .. (n == 1 and W.L[" ride given"] or W.L[" rides given"]) end
local function driverName(r) return W.ShowName(r.topDriver, "driver", "as") end

-- "My October on Wuber: 14 summons, 3 h 20 min saved, favourite driver Anita."
function Mod.ShareText(r)
	if type(r) ~= "table" then return nil end
	local parts = { rideWords(N(r.rides) or 0) }
	if (N(r.saved) or 0) >= 60 then parts[#parts + 1] = W.Lf("%s saved", durationOf(r)) end
	if S(r.topDriver) then parts[#parts + 1] = W.Lf("favourite driver %s", driverName(r)) end
	local joined = table.concat(parts, ", ")
	local line = S(r.name) and W.Lf("My %s on Wuber: %s.", r.name, joined) or W.Lf("My month on Wuber: %s.", joined)
	if type(W.SentenceSpam) == "function" and call(W.SentenceSpam, line) then return nil end
	return W.Clean(line, 240)
end

-- The slides of a recap, only what we can back: { id, icon, kicker, big = "14 summons", hero = "14", unit = "summons" (nil: the hero is
-- a word, not a count), lines = { ... } }. The last one (summary) also has facts = { { id, value, label } } in the place of its lines.
function Mod.Slides(r)
	local slides = {}
	local function slide(id, icon, kicker, big, count)
		local s = { id = id, icon = icon, kicker = kicker, big = big, hero = big, lines = {} }
		if count then s.hero, s.unit = Mod.Split(big, count) end
		slides[#slides + 1] = s
		return s, s.lines
	end
	local rides, saved, places = N(r.rides) or 0, N(r.saved) or 0, N(r.places) or 0
	local dr = type(r.driver) == "table" and (N(r.driver.rides) or 0) > 0 and r.driver or nil
	local title = S(r.name) and W.Lf("Your %s in Azeroth", S(r.name)) or W.L["Your month in Azeroth"]
	local onlyDrove = rides == 0 and dr ~= nil
	local _, lines
	-- (2.8.2) a month of only driving has no ride: its time saved, favourite driver and new places would be words that are not true
	-- ("A few minutes", "Lots of drivers"), so only the month, the driver's slide and the summary show. (3.0.0) It opens with the
	-- rides given, not with a large 0.
	if onlyDrove then
		_, lines = slide("month", "crest", title, givenWords(dr.rides), dr.rides)
		if (N(dr.riders) or 0) > 0 then lines[1] = W.Lf("Riders served: %s", dr.riders) end
	else
		_, lines = slide("month", "crest", title, rideWords(rides), rides)
		lines[1] = placeWords(places) .. (S(r.topPlace) and (" · " .. W.Lf("most of all %s", r.topPlace)) or "")
	end
	if rides > 0 then
		_, lines = slide("saved", "clock", W.L["Time saved"], saved >= 60 and durationOf(r) or W.L["A few minutes"])
		if (N(r.flightSaved) or 0) > 0 then lines[#lines + 1] = W.Lf("%s of flights skipped", money(r.flightSaved)) end
		lines[#lines + 1] = W.L["Flying you didn't have to do."]

		_, lines = slide("driver", "heart", W.L["Favourite driver"], S(r.topDriver) and driverName(r) or W.L["Lots of drivers"])
		if N(r.topDriverN) and r.topDriverN > 1 then lines[#lines + 1] = W.Lf("%s rides together", r.topDriverN) end
		local hop = r.longestHop
		if type(hop) == "table" and S(hop.from) and S(hop.to) then lines[#lines + 1] = W.Lf("Longest hop: %s to %s", hop.from, hop.to) end

		local new = type(r.newPlaces) == "table" and r.newPlaces or {}
		_, lines = slide("new", "pin", W.L["New this month"], W.Plural(#new, "%s new place", "%s new places"), #new)
		if #new > 0 then lines[#lines + 1] = table.concat(new, ", ", 1, math.min(3, #new)) .. (#new > 3 and W.L[" and more"] or "") end
		if (N(r.streak) or 0) >= 2 then lines[#lines + 1] = W.Lf("%s days in a row", r.streak) end
		local tier = N(r.tier) or 0
		if tier >= 1 and type(W.TierName) == "function" then lines[#lines + 1] = W.Lf("%s rider", S(call(W.TierName, tier))) end
	end
	if dr then
		local gold = (N(dr.gold) or 0) > 0 and W.Format(W.LC("gold the driver took", "%s taken"), money(dr.gold)) or nil
		local s
		s, lines = slide("drove", "summon", W.L["Behind the portal"], givenWords(dr.rides), dr.rides)
		if gold and onlyDrove then -- (the first slide has said how many)
			s.big = gold
			s.hero, s.unit = Mod.Split(gold, money(dr.gold))
		elseif gold then lines[1] = gold end
		if N(dr.bestHour) then lines[#lines + 1] = W.Lf("Best hour: %02d:00", dr.bestHour) end
		if (N(dr.helpers) or 0) > 0 then lines[#lines + 1] = dr.helpers .. (dr.helpers == 1 and W.L[" helper thanked"] or W.L[" helpers thanked"]) end
	end
	-- (a heading starts with a capital: French and Spanish months are written lower case, "novembre en bref")
	local sum
	sum, lines = slide("summary", "crest", S(r.name) and (W.Lf("%s in short", S(r.name)):gsub("^[a-z]", string.upper)) or W.L["Month in short"], W.L["That's a wrap"])
	sum.summary, sum.facts = true, {}
	local function fact(id, value, label) sum.facts[#sum.facts + 1] = { id = id, value = value, label = label } end
	if onlyDrove then
		sum.hero, sum.unit = Mod.Split(givenWords(dr.rides), dr.rides)
		lines[1] = givenWords(dr.rides)
		if (N(dr.gold) or 0) > 0 then
			local v, label = Mod.Split(W.Lf("Gold earned: %s", money(dr.gold)), money(dr.gold))
			fact("gold", v, label)
			lines[#lines + 1] = W.Lf("Gold earned: %s", money(dr.gold))
		end
		if (N(dr.riders) or 0) > 0 then fact("riders", Mod.Split(W.Lf("Riders served: %s", dr.riders), dr.riders)) end
	else
		sum.hero, sum.unit = Mod.Split(rideWords(rides), rides)
		lines[1] = rideWords(rides) .. " · " .. placeWords(places)
		fact("places", Mod.Split(placeWords(places), places))
		if saved >= 60 then
			lines[#lines + 1] = r.about and W.Lf("About %s saved", duration(saved)) or W.Lf("%s saved", duration(saved))
			fact("saved", durationOf(r), W.L["Time saved"])
		end
		if S(r.topDriver) then
			lines[#lines + 1] = W.Lf("Favourite driver: %s", driverName(r))
			fact("driver", driverName(r), W.L["Favourite driver"])
		end
		if dr then fact("drove", Mod.Split(givenWords(dr.rides), dr.rides)) end
	end
	if r.capped then
		sum.note = W.L["From your last 100 rides"]
		lines[#lines + 1] = sum.note
	end
	return slides
end

-- [data]
local function clock() return type(time) == "function" and time() or 0 end

-- Mod.Data({ year, month }, out): the story of that month, nil when nothing is saved about it:
--   key ("2026-10"), name, listTitle ("Your October in short"), slides, shareLine (nil: a month of only driving, whose rider's line
--   would not be true, a line the spam check refuses, or shared less than a minute ago)
-- without arg: out.months = how many months can be opened (the Wrapped tag on the Trips page)
function Mod.Data(arg, out)
	out = out or {}
	if not arg then
		out.months = #Mod.Months()
		return out
	end
	local r = recap(arg.year, arg.month)
	if not r then return nil end
	local d = W.Mod("Core.Wrapped").Kept()
	out.key, out.name = r.key, S(r.name)
	out.listTitle = out.name and W.Lf("Your %s in short", out.name) or W.L["Your month in short"]
	out.slides = Mod.Slides(r)
	local last = d and N(d.shared[r.key]) or nil
	local again = last and clock() - last < SHARE_GAP
	out.shareLine = (N(r.rides) or 0) > 0 and not again and Mod.ShareText(r) or nil
	return out
end

-- [acts]
Mod.Acts = {
	-- a month's story: arg { year, month }
	open = function(arg) return Mod.Open(arg.year, arg.month) end,
	-- the Wrapped tag: the newest month that can be opened, or the one before `back` of them (0 is the newest)
	month = function(back)
		local list = Mod.Months()
		if #list == 0 then return false end
		local e = list[back % #list + 1]
		return Mod.Open(e.year, e.month)
	end,
	-- the player's click has posted the line of this month
	shared = function(key)
		local d = W.Mod("Core.Wrapped").Kept()
		if not d then return false end
		d.shared[key] = clock()
		return true
	end,
}

-- [end]
local function wdb() return W.Mod("Core.Wrapped").Kept() end

---------------------------------------------------------------------------
-- The card, the chip
---------------------------------------------------------------------------

-- "Your October in Azeroth is ready" (324 x 96); card:SetMonth(y, m) fills it.
function Mod.Card(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(INNER, 96)
	c.bg = T.Rounded(c, { 0.24, 0.13, 0.42, 1 }, 18, "BACKGROUND", 0)
	c.art = T.Tex(c, "gradient", "BACKGROUND", 1)
	c.art:SetPoint("TOPLEFT", c, "TOPLEFT", 4, -4)
	c.art:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -4, 4)
	c.art:SetVertexColor(T.RGB("glow", 0.25))
	c.kicker = T.Text(c, "caption", "muted", "LEFT", "bold")
	c.kicker:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -14)
	c.kicker:SetText(W.L["Azeroth Wrapped"]) -- the feature's name keeps its capitals
	c.title = T.Text(c, "heading", "white", "LEFT", "bold")
	c.title:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -32)
	c.title:SetWidth(INNER - 32)
	c.sub = T.Text(c, "sub", "muted", "LEFT", "regular")
	c.sub:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -58)
	c.sub:SetWidth(INNER - 32)
	c.sub:SetText(W.L["Tap to see your month"])
	c:RegisterForClicks("LeftButtonUp")
	T.Press(c, { fill = c.bg })
	safeScript(c, "OnClick", function(self) if self.year then Mod.Open(self.year, self.month) end end)
	T.Tip(c, W.L["Azeroth Wrapped"], W.L["Your month in summons: places, time saved, your favourite driver. Tap to play it."])
	function c.SetMonth(self, y, m)
		self.year, self.month = y, m
		self.title:SetText(W.Lf("Your %s in Azeroth is ready", W.Mod("Core.Wrapped").MonthName(m)))
	end
	c:Hide()
	return c
end

-- the small "Wrapped" chip: opens the newest of the last 6 months (right-click: the one before)
function Mod.Chip(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(86, 26)
	c.tag = T.Tag(c, W.L["Wrapped"], { fill = { 0.24, 0.13, 0.42, 1 }, text = "white", h = 26, size = "caption", pad = 12, icon = "star", iconColour = "glow", iconSize = 12 })
	c.tag:SetPoint("RIGHT", c, "RIGHT", 0, 0)
	c.tag:EnableMouse(false)
	-- the button is as wide as the tag, so the whole chip (star end too) clicks and shows its tip
	c:SetWidth(N(c.tag:GetWidth()) or 86)
	c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	T.Press(c, { fill = c.tag.fill })
	safeScript(c, "OnClick", function(self, button)
		local list = Mod.Months()
		if #list == 0 then return end
		self.pick = button == "RightButton" and ((self.pick or 1) % #list) + 1 or 1
		local e = list[self.pick]
		Mod.Open(e.year, e.month)
	end)
	T.Tip(c, W.L["Azeroth Wrapped"], W.L["Your months in summons. Click: the last month. Right-click: the months before (up to 6)."])
	c:Hide()
	return c
end

---------------------------------------------------------------------------
-- The story
---------------------------------------------------------------------------

local function buildStory(host)
	local st = CreateFrame("Frame", nil, host)
	st:SetAllPoints(host)
	st:SetFrameLevel((N(host:GetFrameLevel()) or 0) + 30)
	st:EnableMouse(true)
	st.bg = st:CreateTexture(nil, "BACKGROUND")
	st.bg:SetColorTexture(NIGHT[1], NIGHT[2], NIGHT[3], NIGHT[4])
	st.bg:SetAllPoints(st)
	st.bars = {}
	st.close = T.RoundButton(st, "close", 30, "card")
	-- (design 2, C) the story is a pushed page: the cog hides, and its own x stands where the window's x does
	st.close:SetPoint("TOPRIGHT", st, "TOPRIGHT", -16, -13)
	if UI.HeadPush then
		UI.HeadPush(st)
		st:HookScript("OnShow", function() pcall(UI.HeadPush) end)
		st:HookScript("OnHide", function() pcall(UI.HeadPush) end)
	end
	st.close:SetFrameLevel((N(st:GetFrameLevel()) or 0) + 6)
	-- (#288) the x lies in the header zone, under the window's drag strip: the strip ends left of it (UI.HeadHit)
	if UI.HeadControl then
		UI.HeadControl(st.close, "right")
		st.close:HookScript("OnShow", function() pcall(UI.HeadHit) end)
		st.close:HookScript("OnHide", function() pcall(UI.HeadHit) end)
	end
	safeScript(st.close, "OnClick", function() Mod.Close() end)
	T.Tip(st.close, W.L["Close"], W.L["Back to your trips."])
	-- the slide (moved by translation and alpha only)
	local sl = CreateFrame("Frame", nil, st)
	sl:SetPoint("TOPLEFT", st, "TOPLEFT", PAD, -70)
	sl:SetSize(INNER, 400)
	sl.kicker = T.Text(sl, "caption", "muted", "LEFT", "bold")
	sl.kicker:SetPoint("TOPLEFT", sl, "TOPLEFT", 0, -40)
	sl.kicker:SetWidth(INNER)
	sl.big = T.Text(sl, "display", "white", "LEFT", "bold")
	sl.big:SetPoint("TOPLEFT", sl, "TOPLEFT", 0, -62)
	sl.big:SetWidth(INNER)
	T.Lines(sl.big, 2)
	sl.lines = {}
	for i = 1, 5 do
		local l = T.Text(sl, "body", "muted", "LEFT", "medium")
		l:SetPoint("TOPLEFT", sl, "TOPLEFT", 0, -130 - (i - 1) * 26)
		l:SetWidth(INNER)
		sl.lines[i] = l
	end
	st.slide = sl
	-- tap halves: left = back, right = next; hovering pauses the clock
	local function half(side)
		local b = CreateFrame("Button", nil, st)
		b:SetPoint("TOP" .. side, st, "TOP" .. side, 0, -60)
		b:SetSize(180, 420)
		b:SetFrameLevel((N(st:GetFrameLevel()) or 0) + 2)
		b:RegisterForClicks("LeftButtonUp")
		safeScript(b, "OnEnter", function() st.paused = true end)
		safeScript(b, "OnLeave", function() st.paused = false end)
		safeScript(b, "OnClick", function() if side == "LEFT" then Mod.Prev() else Mod.Next() end end)
		T.Press(b)
		T.Tip(b, side == "LEFT" and W.L["Back"] or W.L["Next"], W.L["Tap the left or right half to move through your month. Hover to pause."])
		return b
	end
	st.left, st.right = half("LEFT"), half("RIGHT")
	-- the share pill on the summary (UI.Share's secure button posts it on your click)
	st.share = T.Pill(st, W.L["Share"], "primary", INNER, 46)
	st.share:SetPoint("BOTTOMLEFT", st, "BOTTOMLEFT", PAD, PAD)
	-- (text fit) the secure share overlay lies on it: sized once for both its words and locked (T.Reserve)
	if type(T.Reserve) == "function" then T.Reserve(st.share, { W.L["Share"], W.L["Share after combat"] }) end
	st.share:SetFrameLevel((N(st:GetFrameLevel()) or 0) + 6)
	safeScript(st.share, "OnClick", function()
		UI.Toast(KitMod.inCombat() and W.L["Share after combat"] or W.L["Join a group to share"], "info")
	end)
	T.Tip(st.share, W.L["Share"], function() return st.shareLine and W.Lf("Posts to your group: \"%s\"", st.shareLine) or W.L["Posts one line to your party."] end, "ANCHOR_TOP")
	st.share:Hide()
	if UI.Share and type(UI.Share.Register) == "function" then
		pcall(UI.Share.Register, st.share, function() return st:IsShown() and st.shareLine or nil end, { label = W.L["Share"], onShared = function()
			local d = wdb()
			if d and st.key then d.shared[st.key] = type(time) == "function" and time() or 0 end
			st.shareLine = nil
		end })
	end
	-- the clock (only while the story is shown)
	safeScript(st, "OnUpdate", function(_, elapsed)
		if st.paused or not st.slides then return end
		st.t = (st.t or 0) + (elapsed or 0)
		local bar = st.bars[st.index]
		if bar then bar.fill:SetWidth(math.max(1, bar.w * math.min(1, st.t / SLIDE_SECS))) end
		if st.t >= SLIDE_SECS and st.index < #st.slides then Mod.Next() end
	end)
	st:Hide()
	return st
end

local function showSlide(i, dir)
	local st = story
	local sl = st.slide
	st.index, st.t = i, 0
	local e = st.slides[i]
	sl.kicker:SetText(e.kicker)
	sl.big:SetText(e.big)
	for k, l in ipairs(sl.lines) do
		local text = e.lines[k]
		l:SetText(text or "")
		setShown(l, text ~= nil)
	end
	for k, bar in ipairs(st.bars) do
		bar.fill:SetWidth(k < i and bar.w or 1)
		bar.fill:SetAlpha(k <= i and 1 or 0)
	end
	-- the share pill on the summary: once a minute per month, in a group
	local d = wdb()
	local last = d and N(d.shared[st.key]) or nil
	local t = type(time) == "function" and time() or 0
	-- (AUD-183) a month of only driving has no rides as a rider: no line to share, so no Share pill
	local rode = (N(st.recap and st.recap.rides) or 0) > 0
	st.shareLine = (e.summary and rode and not (last and t - last < SHARE_GAP)) and Mod.ShareText(st.recap) or nil
	if UI.Share and UI.Share.Sync then W.Safe("share", UI.Share.Sync) end
	-- (round 9, C9) dock the secure share button now, not on the window's next tick
	if UI.SyncSecure then W.Safe("share", UI.SyncSecure) end
	if T.FxLevel() ~= "off" then A.SlideIn(sl, (dir or 1) * 30, 0.25) end
	syncSummary()
end

---------------------------------------------------------------------------
-- Unfolded: the month as a list in the Trips side pane, the current slide lit
---------------------------------------------------------------------------

local ROW = { h = 72, gap = 6, top = 60, max = 6 }

local function buildSummary(holder)
	local f = CreateFrame("Frame", nil, holder)
	f:SetAllPoints(holder)
	f:SetFrameLevel((N(holder:GetFrameLevel()) or 0) + 40)
	f:EnableMouse(true)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetColorTexture(NIGHT[1], NIGHT[2], NIGHT[3], NIGHT[4])
	f.bg:SetAllPoints(f)
	f.head = T.Text(f, "heading", "white", "LEFT", "bold")
	f.head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -22)
	f.head:SetWidth(INNER - 44)
	-- (I1) unfolded, the story's one x: here, at the window's right edge
	f.close = T.RoundButton(f, "close", 30, "card")
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -16)
	f.close:SetFrameLevel((N(f:GetFrameLevel()) or 0) + 6)
	safeScript(f.close, "OnClick", function() Mod.Close() end)
	T.Tip(f.close, W.L["Close"], W.L["Back to your trips."])
	f.rows = {}
	for i = 1, ROW.max do
		local r = CreateFrame("Button", nil, f)
		r:SetSize(INNER, ROW.h)
		r:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(ROW.top + (i - 1) * (ROW.h + ROW.gap)))
		r.bg = T.Rounded(r, "card", 14, "BACKGROUND", 0)
		r.kicker = T.Text(r, "caption", "muted", "LEFT", "bold")
		r.kicker:SetPoint("TOPLEFT", r, "TOPLEFT", 14, -10)
		r.big = T.Text(r, "heading", "white", "LEFT", "bold")
		r.big:SetPoint("TOPLEFT", r, "TOPLEFT", 14, -26)
		r.big:SetWidth(INNER - 28)
		r.line = T.Text(r, "caption", "muted", "LEFT", "regular")
		r.line:SetPoint("TOPLEFT", r, "TOPLEFT", 14, -50)
		r.line:SetWidth(INNER - 28)
		r:RegisterForClicks("LeftButtonUp")
		T.Press(r, { fill = r.bg })
		safeScript(r, "OnClick", function(self)
			if story and story:IsShown() and self.index then showSlide(self.index, self.index >= (story.index or 1) and 1 or -1) end
		end)
		T.Tip(r, W.L["Your month"], W.L["Shows this part of your month on the left."])
		r:Hide()
		f.rows[i] = r
	end
	f:Hide()
	return f
end

-- Shows the list while the story shows on an unfolded Trips page; hides it otherwise.
syncSummary = function()
	local tr = UI.trips
	local holder = tr and tr.wide and tr.side and tr.side.holder
	if not (holder and story and story:IsShown() and story.slides) then
		if summary then summary:Hide() end
		if story and story.close then story.close:SetShown(story:IsShown()) end
		coverTrips(story ~= nil and story:IsShown())
		return
	end
	story.close:Hide()
	coverTrips(true)
	summary = summary or buildSummary(holder)
	local name = story.recap and S(story.recap.name)
	local head = summary.head
	local headText = name and W.Lf("Your %s in short", name) or W.L["Your month in short"]
	-- (language rounds) a heading longer than the room left of the window's fold button ("Dein November kurz gefasst"
	-- ran under "Schmal") ends before the button and wraps to a second line; the rows move down under it. A heading
	-- that fits keeps its width and rows.
	head.wuberLines = nil
	Try(head, "SetWordWrap", false)
	head:SetWidth(INNER - 44)
	local rowsTop = ROW.top
	local ui = KitMod.ui
	local fold = ui and ui.phone and ui.phone.fold
	local fl = fold and fold:IsShown() and N(fold:GetLeft())
	local hl = N(head:GetLeft())
	local room = fl and hl and math.floor(fl - 8 - hl)
	if room and room > 40 and room < INNER - 44 and (N(T.MeasureText(headText, "heading", "bold")) or 0) * 1.06 > room then
		head:SetWidth(room)
		T.Lines(head, 2)
	end
	head:SetText(headText)
	-- (2.6.0, text fit F5) the rows start under the head's real bottom (its lines at its drawn size), however many it takes
	-- (a /reload with an older file list has no Theme/Stack.lua: two lines when it wrapped, by hand)
	local px = head.wuberPx or "heading"
	local headH = T.TextHeight and T.TextHeight(head)
		or (head.wuberWrapped and (2 * T.DrawnSize(px) + T.Spacing(px)) or 0)
	rowsTop = math.max(ROW.top, math.ceil(22 + headH + 6))
	for i, row in ipairs(summary.rows) do
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", summary, "TOPLEFT", PAD, -(rowsTop + (i - 1) * (ROW.h + ROW.gap)))
		local e = story.slides[i]
		if e then
			row.index = i
			row.kicker:SetText(e.kicker)
			row.big:SetText(e.big)
			row.line:SetText(e.lines and e.lines[1] or "")
			row.bg:SetColor(i == story.index and "raised" or "card")
			row:Show()
		else
			row:Hide()
		end
	end
	summary:Show()
end
function Mod.SyncSummary() syncSummary() end
-- (tests) the list, or nil before it was needed
function Mod.Summary() return summary end

-- Opens the story for a month over the Trips tab.
function Mod.Open(year, month)
	if not (UI.trips and UI.trips.body) and type(UI.EnsureTab) == "function" then UI.EnsureTab("Trips") end
	local tr = UI.trips
	local host = tr and tr.body
	if not host then return false end
	local r = recap(year, month)
	if not r then return false end
	story = story or buildStory(host)
	local st = story
	st.recap, st.key = r, string.format("%04d-%02d", year, month)
	st.slides = Mod.Slides(r)
	-- one progress bar per slide
	local n = #st.slides
	local gap = 4
	local w = (INNER - 40 - (n - 1) * gap) / n
	for i = 1, math.max(n, #st.bars) do
		local bar = st.bars[i]
		if not bar and i <= n then
			bar = CreateFrame("Frame", nil, st)
			bar:SetHeight(3)
			bar.track = T.PillFill(bar, "line", 3, "BACKGROUND", 0)
			bar.fill = CreateFrame("Frame", nil, bar)
			bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
			bar.fill:SetHeight(3)
			T.PillFill(bar.fill, "white", 3, "ARTWORK", 0)
			st.bars[i] = bar
		end
		if bar then
			if i <= n then
				bar.w = w
				bar:SetWidth(w)
				bar:ClearAllPoints()
				bar:SetPoint("TOPLEFT", st, "TOPLEFT", PAD + (i - 1) * (w + gap), -5) -- above the header's buttons
				bar:Show()
			else
				bar:Hide()
			end
		end
	end
	st.paused = false
	st.close:Show()
	st:Show()
	if UI.SyncClose then UI.SyncClose() end -- (design 1, K) one x: the window's steps aside
	coverTrips(true)
	A.FadeIn(st, 0.2)
	showSlide(1)
	if UI.SyncSecure then UI.SyncSecure() end
	return true
end

function Mod.Close()
	if summary then summary:Hide() end
	coverTrips(false)
	if story then
		story.shareLine = nil
		story:Hide()
		if UI.Share and UI.Share.Sync then W.Safe("share", UI.Share.Sync) end
	end
	if UI.SyncClose then UI.SyncClose() end
	if UI.SyncSecure then UI.SyncSecure() end
end

function Mod.Shown() return story ~= nil and story:IsShown() end

function Mod.Next()
	if not Mod.Shown() then return end
	if story.index < #story.slides then showSlide(story.index + 1, 1) end
end

function Mod.Prev()
	if not Mod.Shown() then return end
	if story.index > 1 then showSlide(story.index - 1, -1) end
end

-- the open story (tests, the Fold's trips page): the overlay frame or nil
function Mod.Story() return story end

-- Module: UI.Rider.Wrapped
-- Purpose: Azeroth Wrapped: the month's story over the Trips page (one large number a slide, tap or 6 s), its share pill, the month as
--   a list beside it when the window is wide, and its two blocks on the Trips page (the card once a month, the Wrapped tag).
-- API: Mod.Due, Mod.Months, Mod.MarkSeen, Mod.Slides, Mod.ShareText, Mod.LineNow, Mod.Split, Mod.ChipData, Mod.Data, Mod.Acts, Mod.Brand,
--   Mod.Emblem, Mod.Words, Mod.Number, Mod.Facts (UI.Weekly's card is made of them too), Mod.Open, Mod.Close, Mod.Shown, Mod.Next,
--   Mod.Prev, Mod.Story, Mod.Summary, Mod.SyncSummary
-- Internals: buildSlide, paintSlide, place, buildStory, layBars, showSlide, buildList, syncList
-- Uses: UI.Kit
-- Later: Core.Wrapped (the numbers, through W.Mod at run time), UI.Share (the share pill), UI.Rider.Trips (Cover)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/ui/rider/wrapped_test.lua
-- Also tested in: tests/v3_recap/data_test.lua, tests/v3_recap/pages_test.lua
-- From: new in Wuber 2.3.0; drawn anew in 3.0.0
--
-- Trips asks Core.Wrapped.Due() when it opens: in the first 10 days of a month, the month before with 3+ rides gives the card once
-- (W.db.wrapped.seen = "2026-10"); afterwards the tag opens any of the last 6 months. Open(year, month) shows the story: the recap's
-- slides, the driver's slide when they drove that month, and a summary with Share (UI.Share: the player's click posts to party or raid,
-- at most once a minute per month). A time worked out, not timed, says about; unknown flight savings are left out.
-- (round 13, I1) While the story shows, the Trips page under it is out of sight (alpha 0) and comes back on Close: nothing ghosts
-- through. Slides move by translation and alpha only. Unfolded, the one x stands over the list, at the window's right edge.

local _, W = ...
local Mod = W.Module("UI.Rider.Wrapped", { "UI.Kit" })
local KitMod, FlowMod = W.Mod("UI.Kit"), W.Mod("Theme.Flow")
local N, S, call, duration, money, safeScript = KitMod.N, KitMod.S, KitMod.call, KitMod.duration, KitMod.money, KitMod.safeScript
local T, UI = W.Theme, W.UI
local A = T.Animate

-- [data]
-- which month is due, and which can be opened: Core.Wrapped's
function Mod.Due() return W.Mod("Core.Wrapped").Due() end
function Mod.Months() return W.Mod("Core.Wrapped").Months() end

local SHARE_GAP = 60 -- a month is shared at most once a minute

-- "14 summons" -> "14", "summons"; "Beschwörungen: 14" -> "14", "Beschwörungen": the number alone can stand large. Words that do not
-- begin or end with it stay whole: number, nil. (Weekly's rows are "Rides taken: 14" and are split the same way.)
local ENDS = { " ", "\194\160", "\226\128\175", ":", string.char(239, 188, 154) } -- (the last: the colon of a Chinese line, looked for and cut off, never drawn)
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

-- a count's words as the label of a fact begin with a capital ("places" -> "Places"), Russian ones too
local function capital(words)
	return (words:gsub("^%l", string.upper):gsub("^\208([\176-\191])", function(c) return "\208" .. string.char(c:byte() - 32) end)
		:gsub("^\209([\128-\143])", function(c) return "\208" .. string.char(c:byte() + 32) end))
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
		lines[1] = placeWords(places) .. (S(r.topPlace) and (" · " .. W.Lf("most of all %s", W.PlaceLabel(r.topPlace))) or "")
	end
	if rides > 0 then
		_, lines = slide("saved", "clock", W.L["Time saved"], saved >= 60 and durationOf(r) or W.L["A few minutes"])
		if (N(r.flightSaved) or 0) > 0 then lines[#lines + 1] = W.Lf("%s of flights skipped", money(r.flightSaved)) end
		lines[#lines + 1] = W.L["Flying you didn't have to do."]

		_, lines = slide("driver", "heart", W.L["Favourite driver"], S(r.topDriver) and driverName(r) or W.L["Lots of drivers"])
		if N(r.topDriverN) and r.topDriverN > 1 then lines[#lines + 1] = W.Lf("%s rides together", r.topDriverN) end
		local hop = r.longestHop
		if type(hop) == "table" and S(hop.from) and S(hop.to) then lines[#lines + 1] = W.Lf("Longest hop: %s to %s", W.PlaceLabel(hop.from), W.PlaceLabel(hop.to)) end

		local new = type(r.newPlaces) == "table" and r.newPlaces or {}
		_, lines = slide("new", "pin", W.L["New this month"], W.Plural(#new, "%s new place", "%s new places"), #new)
		if #new > 0 then
			local names = {}
			for i = 1, math.min(3, #new) do names[i] = W.PlaceLabel(new[i]) end
			lines[#lines + 1] = table.concat(names, ", ") .. (#new > 3 and W.L[" and more"] or "")
		end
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
		if (N(dr.helpers) or 0) > 0 then lines[#lines + 1] = dr.helpers .. (dr.helpers == 1 and W.L[" clicker thanked"] or W.L[" clickers thanked"]) end
	end
	-- (a heading starts with a capital: French and Spanish months are written lower case, "novembre en bref")
	local sum
	sum, lines = slide("summary", "crest", S(r.name) and (W.Lf("%s in short", S(r.name)):gsub("^[a-z]", string.upper)) or W.L["Month in short"], W.L["That's a wrap"])
	sum.summary, sum.facts = true, {}
	local function fact(id, value, label) sum.facts[#sum.facts + 1] = { id = id, value = value, label = label and capital(label) } end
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
		sum.note = W.L["Your last 100 trips"]
		lines[#lines + 1] = sum.note
	end
	return slides
end

local function clock() return type(time) == "function" and time() or 0 end

-- the line this story may share now, nil when it was shared less than a minute ago
function Mod.LineNow(d)
	local kept = W.Mod("Core.Wrapped").Kept()
	local last = kept and N(kept.shared[d.key]) or nil
	return not (last and clock() - last < SHARE_GAP) and d.line or nil
end

-- the Trips page's block of the Wrapped tag: there while a month can be opened and its card is not (d: that page's Data)
function Mod.ChipData(d) return not d.simple and not d.recap and #Mod.Months() > 0 and d or nil end

-- Mod.Data({ year, month }, out): the story of that month, nil when nothing is saved about it: key ("2026-10"), name, listTitle ("Your
-- October in short"), slides, line (what it shares; nil for a month of only driving, whose rider's line would not be true, and for one
-- the spam check refuses)
function Mod.Data(arg, out)
	out = out or {}
	local r = recap(arg.year, arg.month)
	if not r then return nil end
	out.key, out.name = W.Mod("Core.Wrapped").Key(arg.year, arg.month), S(r.name)
	out.listTitle = out.name and W.Lf("Your %s in short", out.name) or W.L["Your month in short"]
	out.slides = Mod.Slides(r)
	out.line = (N(r.rides) or 0) > 0 and Mod.ShareText(r) or nil
	return out
end

-- [acts]
-- the month's card was shown: never again for that month
function Mod.MarkSeen(y, m) return W.Mod("Core.Wrapped").MarkSeen(y, m) end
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

-- [draw]
-- The page people take a picture of. All of the glass is the story's (Trips steps out of sight under it): Wuber's name at the top, a
-- portal with a medal in it, one large number and the words that belong to it, everything in the middle. UI.Weekly's card is made of the
-- same pieces: Mod.Brand, Mod.Emblem, Mod.Number, Mod.Words and Mod.Facts.
local SITE = "wuber.io"
local BRAND = { crest = 26, wordW = 60, wordH = 15, gap = 7, site = 10 }
-- the portal: its size, from least to most in steps; the medal in it and the crest, as parts of that size; the medal's glyph
local RING = { least = 72, most = 220, step = 4, medal = 0.44, crest = 0.56, glyph = 0.5 }
local OPEN, SHUT = { open = 0.9, rune = 0.85, spin = 0.8, dim = 0 }, { open = 0, rune = 0.5, spin = 0.15, dim = 0.5 }

-- Wuber's name as it stands on everything: the crest, the word in the theme's own colour of words, and where to get it
function Mod.Brand(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.crest, f.word = T.Tex(f, "crest", "ARTWORK"), T.Tex(f, "wordmark", "ARTWORK")
	f.crest:SetSize(BRAND.crest, BRAND.crest)
	f.crest:SetPoint("LEFT", f, "LEFT", 0, 0)
	f.word:SetSize(BRAND.wordW, BRAND.wordH)
	f.word:SetTexCoord(1 / 256, 178 / 256, 10 / 64, 54 / 64) -- (the letters alone: the picture has its room at the right)
	f.word:SetPoint("LEFT", f.crest, "RIGHT", BRAND.gap, 0)
	f.site = T.Text(f, "caption", "fare", "LEFT", "bold")
	f.site:SetPoint("LEFT", f.word, "RIGHT", BRAND.site, 0)
	f.site:SetText(SITE)
	local function paint() f.word:SetVertexColor(T.RGB("white")) end
	paint()
	T.OnTheme(f, paint)
	f:SetSize(BRAND.crest + BRAND.gap + BRAND.wordW + BRAND.site + T.FitWidth(f.site, SITE), BRAND.crest)
	return f
end

-- The portal with a medal in it. e:Size(ring); e:Say(icon, shut): a glyph on a disc, or "crest", Wuber's own; shut: it is dark.
function Mod.Emblem(parent)
	local e = CreateFrame("Frame", nil, parent)
	e.portal = W.FX.Portal(e, RING.least, { ring = true })
	if e.portal then e.portal:SetPoint("CENTER", e, "CENTER", 0, 0) end
	e.medal = CreateFrame("Frame", nil, e)
	e.medal:SetPoint("CENTER", e, "CENTER", 0, 0)
	e.medal:SetFrameLevel((N(e:GetFrameLevel()) or 0) + 6) -- (over the portal's own lights)
	e.disc, e.glyph = T.Circle(e.medal, 10, "accent", "ARTWORK"), T.Icon(e.medal, "star", 10, "ink", "OVERLAY")
	e.crest = T.Tex(e.medal, "crest", "OVERLAY")
	for _, part in ipairs({ e.disc, e.glyph, e.crest }) do part:SetPoint("CENTER", e.medal, "CENTER") end
	function e.Size(self, ring)
		if self.ring == ring then return end
		self.ring = ring
		self:SetSize(ring, ring)
		if self.portal then self.portal:SetSize(ring, ring) end
		local disc, crest = math.floor(ring * RING.medal / 2) * 2, math.floor(ring * RING.crest / 2) * 2
		local glyph = math.floor(disc * RING.glyph / 2) * 2
		self.medal:SetSize(crest, crest)
		self.disc:SetSize(disc, disc)
		self.glyph:SetSize(glyph, glyph)
		self.crest:SetSize(crest, crest)
	end
	function e.Say(self, icon, shut)
		self.icon, self.shut = icon, shut and true or false
		local own = icon == "crest"
		self.crest:SetShown(own)
		self.disc:SetShown(not own)
		self.glyph:SetShown(not own)
		if not own then T.SetIcon(self.glyph, icon) end
		self.disc:SetVertexColor(T.RGB("accent"))
		self.glyph:SetVertexColor(T.RGB("ink"))
		if self.portal then self.portal:Set(shut and SHUT or OPEN) end
	end
	-- it opens in front of the player
	function e.Greet(self)
		if self.portal and not self.shut then
			self.portal:Set({ open = 0 })
			self.portal:Set(OPEN)
		end
		A.Pop(self.medal, 0.45)
	end
	T.OnTheme(e, function() if e.icon then e:Say(e.icon, e.shut) end end)
	e:Size(RING.least)
	return e
end

-- Words in the middle of a column, in a row of their own that can slide: two lines are about as long as each other, never one word alone.
-- Words that are not there take no room, nor their row's gap: fs:Say(words or nil)
local EVEN = 1.16
function Mod.Words(c, size, tone, weight, gap)
	local row = CreateFrame("Frame", nil, c.body)
	local fs = T.Text(row, size, tone, "CENTER", weight)
	fs:SetPoint("TOP", row, "TOP", 0, 0)
	function row.Fit(self, width)
		local need, room = T.FitWidth(fs, fs.wuberText or ""), width
		if need > width then room = math.min(width, math.ceil(need / math.ceil(need / width) * EVEN)) end
		local high = T.FitPart(fs, room)
		self:SetSize(width, high)
		return high
	end
	function fs.Say(self, words)
		self:SetText(words or "")
		row:SetShown((words or "") ~= "")
	end
	fs.row = c:Add(row, { gap = gap })
	return fs
end

-- the large number: a word too long for one line of it is drawn a size smaller. n:Say(words); n.fs: what is shown
function Mod.Number(c, gap)
	local n = { sizes = { Mod.Words(c, "hero", "white", "bold", gap), Mod.Words(c, "display", "white", "bold", gap) } }
	n.fs = n.sizes[1]
	function n.Say(self, words, width)
		local big = T.FitWidth(self.sizes[1], words or "") <= width
		self.fs = self.sizes[big and 1 or 2]
		self.sizes[big and 2 or 1]:Say(nil)
		self.fs:Say(words)
	end
	return n
end

-- A card of facts: a small picture, what it is, and at the right how much. f:Set(title or nil, { { id, value, label } }, rank or nil):
-- rank = { line, share }: under them a bar and what it says.
local FACT = { icon = 14, x = 22, gap = 10, air = 4, value = 0.62 }
local FACT_ICON = { places = "pin", saved = "clock", driver = "heart", drove = "wheel", gold = "coin", riders = "check", rides = "ride", summons = "summon" } -- (any other: a star)
local function factRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r.icon = T.Icon(r, "star", FACT.icon, "quiet", "ARTWORK")
	r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.label, r.value = T.Text(r, "sub", "quiet", "LEFT", "regular"), T.Text(r, "body", "white", "RIGHT", "bold")
	r.label:SetPoint("LEFT", r, "LEFT", FACT.x, 0)
	r.value:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	function r.Fit(self, width)
		local room = width - FACT.x - FACT.gap
		local value = math.ceil(math.min(T.FitWidth(self.value, self.value.wuberText or "") + 1, room * FACT.value))
		local high = math.max(FACT.icon, T.FitPart(self.value, value), T.FitPart(self.label, room - value)) + 2 * FACT.air
		self:SetSize(width, high)
		return high
	end
	return r
end
function Mod.Facts(parent)
	local f = CreateFrame("Frame", nil, parent)
	T.Surface(f, "plain")
	f.column = T.Column(f, { pad = "pad.card", gap = 0 })
	f.title = f.column:Add(T.Text(f.column.body, "sub", "white", "LEFT", "bold"))
	f.list = f.column:Add(CreateFrame("Frame", nil, f.column.body), { gap = 4 })
	f.stack = T.Column(f.list, { pad = 0, gap = 0 })
	f.rows = {}
	f.bar = f.column:Add(T.Bar(f.column.body, 200, 6, "accent"), { gap = 6 })
	f.rank = f.column:Add(T.Text(f.column.body, "caption", "quiet", "LEFT", "regular"), { gap = 6 })
	function f.Set(self, title, facts, rank)
		self.title:SetText(title or "")
		self.title:SetShown(title ~= nil)
		for i = 1, math.max(#facts, #self.rows) do
			local it, r = facts[i], self.rows[i]
			if it and not r then
				r = self.stack:Add(factRow(self.stack.body))
				self.rows[i] = r
			end
			r:SetShown(it ~= nil)
			if it then
				r.id = it.id
				T.SetIcon(r.icon, FACT_ICON[it.id] or "star")
				r.label:SetText(it.label or "")
				r.value:SetText(it.value)
			end
		end
		self.list:SetShown(#facts > 0)
		self.bar:SetShown(rank ~= nil)
		self.rank:SetShown(rank ~= nil)
		if rank then
			self.rank:SetText(rank.line)
			self.bar.share = rank.share
		end
	end
	-- (the bar is as long as the card is wide)
	function f.bar.Fit(self, width)
		self:SetWidth(width)
		self.fill:SetWidth(math.max(6, width * (self.share or 0)))
		self.fill:SetShown((self.share or 0) > 0)
		return 6
	end
	return f
end

---------------------------------------------------------------------------
-- The story
---------------------------------------------------------------------------
local SLIDE_SECS = 6
local STRAY = 0.35 -- the second click of a double click: whatever has just come under the mouse does not take it
local ROOM = { bars = 5, bar = 3, barGap = 4, top = 8, share = 46, foot = 16, air = 0.35, side = 12, x = 32 }
local story -- the overlay (built on first open)
local list -- the month's slides as a card in the side pane (built the first time the story shows unfolded)
local out = {} -- Mod.Data's table

-- the Trips page under the story: out of sight while it shows (on = true), back after
local function coverTrips(on) W.Mod("UI.Rider.Trips").Cover("story", on) end
local function clockNow() return type(GetTime) == "function" and N(GetTime()) or 0 end

-- the x stands where the window's own x does (that one steps aside, UI.SyncClose)
local function ownX(parent)
	local x = T.RoundButton(parent, "close", ROOM.x, "card")
	x:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -16, -(UI.HEAD_H - ROOM.x) / 2)
	x:SetFrameLevel((N(parent:GetFrameLevel()) or 0) + 6)
	UI.HeadControl(x, "right") -- (#288: the window's drag strip ends left of it)
	x:HookScript("OnShow", function() pcall(UI.HeadHit) end)
	x:HookScript("OnHide", function() pcall(UI.HeadHit) end)
	safeScript(x, "OnClick", function() Mod.Close() end)
	T.Tip(x, W.L["Close"], W.L["Back to your trips."])
	return x
end

local showSlide, syncList

local function buildSlide(st)
	local sl = CreateFrame("Frame", nil, st)
	sl:SetPoint("TOPLEFT", st, "TOPLEFT", 0, -UI.HEAD_ROW - ROOM.top)
	sl:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT", 0, 0)
	local c = T.Column(sl, { gap = "gap.usual" })
	sl.column = c
	-- the portal, with the air that is left over it
	local spot = CreateFrame("Frame", nil, c.body)
	spot.high = 0
	function spot.Fit(self, width)
		self:SetSize(width, self.high)
		return math.max(1, self.high)
	end
	c:Add(spot)
	sl.spot, sl.emblem = spot, Mod.Emblem(spot)
	sl.emblem:SetPoint("BOTTOM", spot, "BOTTOM", 0, 0)
	sl.kicker = Mod.Words(c, "heading", "quiet", "medium", 18)
	sl.number = Mod.Number(c, 8)
	sl.unit = Mod.Words(c, "heading", "white", "bold", 4)
	sl.lines = {}
	for i = 1, 4 do sl.lines[i] = Mod.Words(c, "body", "quiet", "medium", i == 1 and 16 or 8) end
	sl.facts = c:Add(Mod.Facts(c.body), { gap = 18 })
	sl.note = Mod.Words(c, "caption", "quiet", "regular", "gap.usual")
	sl.rows = { sl.kicker.row, sl.number.sizes[1].row, sl.number.sizes[2].row, sl.unit.row }
	for _, l in ipairs(sl.lines) do sl.rows[#sl.rows + 1] = l.row end
	sl.rows[#sl.rows + 1], sl.rows[#sl.rows + 2] = sl.facts, sl.note.row
	return sl
end

local function paintSlide(sl, e)
	local width = (N(sl:GetWidth()) or 0) - 2 * T.Look("pad.page")
	sl.kicker:Say(e.kicker)
	sl.number:Say(e.hero, width)
	sl.big = sl.number.fs
	sl.unit:Say(e.unit)
	for i, l in ipairs(sl.lines) do l:Say(not e.facts and e.lines[i] or nil) end
	sl.facts:SetShown(e.facts ~= nil and #e.facts > 0)
	if e.facts then sl.facts:Set(nil, e.facts) end
	sl.note:Say(e.note)
end

-- The portal stands still while the words change under it: as large as the longest of the slides lets it be. The last one, with its card,
-- has a size of its own. st.sizes[summary] = { ring, high }
local function place(st)
	local sl = st.slide
	local wide, room = N(sl:GetWidth()) or 0, (N(sl:GetHeight()) or 0) - ROOM.share - 2 * ROOM.foot
	if wide < 1 or room < 1 then return end
	local mark = FlowMod.mark
	if st.placed == st.key and st.placedMark == mark and st.placedW == wide and st.placedH == room then return end
	st.placed, st.placedMark, st.placedW, st.placedH = st.key, mark, wide, room
	sl.spot.high = 0
	local tallest = { [true] = 0, [false] = 0 }
	for _, e in ipairs(st.slides) do
		paintSlide(sl, e)
		local _, full = sl.column:Layout()
		local last = e.summary == true
		tallest[last] = math.max(tallest[last], full)
	end
	for last, high in pairs(tallest) do
		local left = room + (last and 0 or ROOM.share) - high
		local ring = math.max(RING.least, math.min(RING.most, math.floor(left / RING.step) * RING.step))
		st.sizes[last] = { ring = ring, high = ring + math.max(0, math.floor((left - ring) * ROOM.air)) }
	end
end

local function buildStory(host)
	local st = CreateFrame("Frame", nil, host)
	st:Hide()
	st:SetAllPoints(host)
	st:SetFrameLevel((N(host:GetFrameLevel()) or 0) + 30)
	st:EnableMouse(true)
	st:EnableMouseWheel(true) -- (the page out of sight under it does not scroll)
	safeScript(st, "OnMouseWheel", function() end)
	st.bars, st.sizes = {}, {}
	st.brand = Mod.Brand(st)
	st.brand:SetPoint("LEFT", st, "TOPLEFT", T.Look("pad.page"), -UI.HEAD_H / 2)
	st.close = ownX(st)
	UI.HeadPush(st) -- (design 2, C) a pushed page: the cog hides
	-- it goes and comes with its tab: the window's own x steps aside only while the story is really there
	for _, script in ipairs({ "OnShow", "OnHide" }) do
		st:HookScript(script, function()
			pcall(UI.HeadPush)
			pcall(UI.SyncClose)
		end)
	end
	st.slide = buildSlide(st)
	-- tap halves: left = back, right = next; a pointer on one stops the clock
	local function half(side)
		local b = CreateFrame("Button", nil, st)
		b:SetPoint("TOP" .. side, st, "TOP" .. side, 0, -UI.HEAD_H - ROOM.top)
		b:SetPoint("BOTTOM" .. (side == "LEFT" and "RIGHT" or "LEFT"), st, "BOTTOM", 0, ROOM.share + 2 * ROOM.foot)
		b:SetFrameLevel((N(st:GetFrameLevel()) or 0) + 20)
		b.arrow = T.Icon(b, side == "LEFT" and "back" or "chevron", 18, "white", "OVERLAY")
		b.arrow:SetPoint(side, b, side, side == "LEFT" and 10 or -10, 0)
		b.arrow:SetAlpha(0)
		b:RegisterForClicks("LeftButtonUp")
		-- its arrow shows under the pointer, while there is a page that way (each new page asks again)
		function b.Light() b.arrow:SetAlpha(b.under and st.slides and st.slides[st.index + (side == "LEFT" and -1 or 1)] and 0.8 or 0) end
		safeScript(b, "OnEnter", function()
			st.paused, b.under = true, true
			b.Light()
		end)
		safeScript(b, "OnLeave", function()
			st.paused, b.under = false, nil
			b.Light()
		end)
		safeScript(b, "OnClick", function()
			if clockNow() - (st.openedAt or 0) < STRAY then return end
			if side == "LEFT" then Mod.Prev() else Mod.Next() end
		end)
		T.Press(b)
		T.Tip(b, side == "LEFT" and W.L["Back"] or W.L["Next"], W.L["Click the left or right half to move through your month. Hover to pause."])
		return b
	end
	st.left, st.right = half("LEFT"), half("RIGHT")
	-- the share pill on the summary (UI.Share's secure button posts it on the player's click; UI.Share shows and names it). Its room
	-- under the words is kept on every slide.
	st.share = T.Pill(st, W.L["Share"], "primary", KitMod.INNER, ROOM.share)
	st.share:SetPoint("BOTTOM", st, "BOTTOM", 0, ROOM.foot)
	-- (text fit) the secure share overlay lies on it: sized once for both its words and locked
	T.Reserve(st.share, { W.L["Share"], W.L["Share after combat"] })
	st.share:SetFrameLevel((N(st:GetFrameLevel()) or 0) + 6)
	safeScript(st.share, "OnClick", function()
		UI.Toast(KitMod.inCombat() and W.L["Share after combat"] or W.L["Join a group to share"], "info")
	end)
	T.Tip(st.share, W.L["Share"], function() return st.shareLine and W.Lf("Posts to your group: \"%s\"", st.shareLine) or W.L["Posts one line to your party."] end, "ANCHOR_TOP")
	st.share:Hide()
	UI.Share.Register(st.share, function() return st:IsShown() and st.shareLine or nil end, { label = W.L["Share"], onShared = function()
		UI.Act(Mod, "shared", st.key)
		st.shareLine = nil
	end })
	-- the clock (it runs only while the story is on the screen)
	safeScript(st, "OnUpdate", function(_, elapsed)
		if st.paused or not st.slides or st.t >= SLIDE_SECS then return end
		st.t = st.t + (elapsed or 0)
		local bar = st.bars[st.index]
		if bar then bar.fill:SetWidth(math.max(ROOM.bar, bar.w * math.min(1, st.t / SLIDE_SECS))) end
		if st.t >= SLIDE_SECS and st.index < #st.slides then Mod.Next() end
	end)
	T.OnTheme(st, function() if st:IsVisible() and st.slides then showSlide(st.index, 0) end end)
	return st
end

-- a bar for each slide, over the header's buttons
local function layBars(st)
	local n, wide = #st.slides, (N(st:GetWidth()) or 0) - 2 * T.Look("pad.page")
	local w = (wide - (n - 1) * ROOM.barGap) / n
	for i = 1, math.max(n, #st.bars) do
		local bar = st.bars[i]
		if not bar then
			bar = CreateFrame("Frame", nil, st)
			bar:SetHeight(ROOM.bar)
			bar.track = T.PillFill(bar, "line", ROOM.bar, "BACKGROUND", 0)
			bar.fill = CreateFrame("Frame", nil, bar)
			bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
			bar.fill:SetHeight(ROOM.bar)
			T.PillFill(bar.fill, "white", ROOM.bar, "ARTWORK", 0)
			st.bars[i] = bar
		end
		bar.w = w
		bar:SetWidth(math.max(1, w))
		T.PlaceOnce(bar, "TOPLEFT", st, "TOPLEFT", T.Look("pad.page") + (i - 1) * (w + ROOM.barGap), -ROOM.bars)
		bar:SetShown(i <= n)
	end
end

-- dir: the words come from the right (1) or the left (-1); 0: they stand there at once
function showSlide(i, dir)
	local st, sl = story, story.slide
	local e = st.slides[i]
	if dir ~= 0 then st.t = 0 end
	st.index = i
	st.left.Light()
	st.right.Light()
	place(st)
	layBars(st)
	local size = st.sizes[e.summary == true]
	if size then
		sl.emblem:Size(size.ring)
		sl.spot.high = size.high
	end
	paintSlide(sl, e)
	sl.column:Layout()
	local icon = sl.emblem.icon
	sl.emblem:Say(e.icon)
	for k, bar in ipairs(st.bars) do
		bar.fill:SetWidth(k < i and bar.w or k == i and math.max(ROOM.bar, bar.w * st.t / SLIDE_SECS) or ROOM.bar) -- (a dot at first: less is no round end)
		bar.fill:SetAlpha(k <= i and 1 or 0)
	end
	st.shareLine = e.summary and Mod.LineNow(st.data) or nil
	W.Safe("share", UI.Share.Sync)
	W.Safe("share", UI.SyncSecure) -- (round 9, C9: the secure share button is there now, not on the window's next tick)
	if dir ~= 0 and T.MayMove(st) ~= "off" then
		local n = 0
		for _, row in ipairs(sl.rows) do
			if row:IsShown() then
				A.SlideIn(row, dir * 24, 0.25, n * 0.03)
				n = n + 1
			end
		end
		if icon ~= e.icon then A.Pop(sl.emblem.medal, 0.35) end
	end
	syncList()
end

---------------------------------------------------------------------------
-- Unfolded: the month's slides as a card in the Trips side pane, the one on show lit
---------------------------------------------------------------------------
local LIST_ICON = { crest = "star" } -- (Wuber's own is a picture, a row takes a glyph)

local function buildList(holder)
	local f = CreateFrame("Frame", nil, holder)
	f:Hide()
	f:SetAllPoints(holder)
	f:SetFrameLevel((N(holder:GetFrameLevel()) or 0) + 40)
	f.close = ownX(f)
	-- (where the milestones' card stands on the page under it; its foot in one line with the Share button's)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -UI.HEAD_ROW - ROOM.side)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -T.Look("pad.page"), ROOM.foot)
	T.Surface(f.card, "plain")
	f.card:EnableMouse(true) -- (the card alone, not the header's buttons beside it: what is out of sight under it takes no click)
	local c = T.Column(f.card, { scroll = true, pad = "pad.card", gap = "gap.small" })
	f.column = c
	f.head = c:Add(T.Text(c.body, "heading", "white", "LEFT", "bold"))
	f.rows = {}
	return f
end
local function listRow(i)
	local c = list.column
	local row = T.ItemRow(c.body, { left = "icon" })
	function row.onClick(self, button)
		if button ~= "RightButton" and Mod.Shown() and story.slides[self.index] then showSlide(self.index, self.index >= story.index and 1 or -1) end
	end
	T.Tip(row, W.L["Your month"], W.L["Shows this part of your month on the left."])
	list.rows[i] = c:Add(row, i == 1 and { gap = "gap.big" } or nil)
	return row
end

function syncList()
	local tr = UI.trips
	local holder = tr.wide and tr.side and tr.side.holder
	local up = story ~= nil and story:IsShown() and story.slides ~= nil
	coverTrips(up)
	if story then story.close:SetShown(not holder) end -- (one x, at the window's right edge)
	if not (holder and up) then
		if list then list:Hide() end
		return
	end
	list = list or buildList(holder)
	list.head:SetText(story.data.listTitle)
	for i = 1, math.max(#story.slides, #list.rows) do
		local e, row = story.slides[i], list.rows[i] or listRow(i)
		row.index = i
		row:SetShown(e ~= nil)
		if e then
			row:Set({ kind = i == story.index and "picked" or "plain", icon = LIST_ICON[e.icon] or e.icon, title = e.big, sub = e.kicker })
		end
	end
	list:Show()
	list.column:Layout()
end
-- (the page was folded or unfolded: the slide stands in another room)
function Mod.SyncSummary()
	if Mod.Shown() then showSlide(story.index, 0) else syncList() end
end
-- (tests) the list, or nil before it was needed
function Mod.Summary() return list end

-- Opens the story for a month over the Trips tab.
function Mod.Open(year, month)
	if not UI.trips.body then UI.EnsureTab("Trips") end
	local host = UI.trips.body
	if not host then return false end
	local d = Mod.Data({ year = year, month = month }, out)
	if not d then return false end
	story = story or buildStory(host)
	local st = story
	st.data, st.key, st.slides = d, d.key, d.slides
	st.paused, st.openedAt, st.placed = false, clockNow(), nil
	st:Show()
	UI.SyncClose() -- (design 1, K) one x: the window's steps aside
	coverTrips(true)
	A.FadeIn(st, 0.2)
	showSlide(1, 1)
	st.slide.emblem:Greet()
	return true
end

function Mod.Close()
	if list then list:Hide() end
	coverTrips(false)
	if story then
		story.shareLine = nil
		story:Hide()
		W.Safe("share", UI.Share.Sync)
	end
	UI.SyncClose()
	W.Safe("share", UI.SyncSecure)
end

-- on the screen now (its tab may have gone, and the story with it, still open)
function Mod.Shown() return story ~= nil and story:IsShown() and story:IsVisible() == true end

function Mod.Next()
	if Mod.Shown() and story.index < #story.slides then showSlide(story.index + 1, 1) end
end

function Mod.Prev()
	if Mod.Shown() and story.index > 1 then showSlide(story.index - 1, -1) end
end

-- the open story (tests, the Fold's trips page): the overlay frame or nil
function Mod.Story() return story end

---------------------------------------------------------------------------
-- On the Trips page: "Your October in Azeroth is ready", and the Wrapped tag beside the portal
---------------------------------------------------------------------------
UI.Block("trips", "wrapped_card", {
	Data = function(d) return d.recap end,
	Build = function(parent)
		local row = T.ItemRow(parent, { left = "icon", right = { "chevron" } })
		function row.onClick(self, button) if button ~= "RightButton" then UI.Act(Mod, "open", { year = self.year, month = self.month }) end end
		T.Tip(row, W.L["Azeroth Wrapped"], W.L["Your month in summons: places, time saved, your favourite driver. Click to play it."])
		-- one step smaller where the last word would stand alone in a second line
		local fit, last = row.Fit, {}
		function row.Fit(self, width)
			local title, mark = self.title.wuberText, FlowMod.mark
			if last.title ~= title or last.mark ~= mark or last.width ~= width then
				last.title, last.mark, last.width = title, mark, width
				for _, size in ipairs({ T.ROW.title, "sub", T.ROW.title }) do -- (it takes two lines that way too: large again)
					T.SetFont(self.title, size, "bold")
					self.layout = self.layout + 1
					fit(self, width)
					if T.LineExtra(self.title) == 0 then break end
				end
			end
			return fit(self, width)
		end
		UI.trips.wrapCard = row
		return row
	end,
	Paint = function(row, recap)
		row.year, row.month = recap.year, recap.month
		row:Set({ kind = "raised", icon = "star", iconTone = "gold", title = W.Lf("Your %s in Azeroth is ready", recap.name), sub = W.L["Click to see your month"] })
	end,
})

UI.Block("trips", "wrapped_chip", {
	Data = Mod.ChipData,
	Build = function(parent)
		local c = CreateFrame("Button", nil, parent)
		c.tag = T.Tag(c, W.L["Wrapped"], { fill = "accent", text = "ink", h = 26, size = "caption", pad = 12, icon = "star", iconColour = "ink", iconSize = 12 })
		c.tag:SetPoint("RIGHT", c, "RIGHT", 0, 0)
		c.tag:EnableMouse(false)
		-- the button is as wide as the tag, so the whole chip (star end too) clicks and shows its tip
		c:SetSize(N(c.tag:GetWidth()) or 86, 26)
		c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		T.Press(c, { fill = c.tag.fill })
		safeScript(c, "OnClick", function(self, button)
			self.back = button == "RightButton" and (self.back or 0) + 1 or 0
			UI.Act(Mod, "month", self.back)
		end)
		T.Tip(c, W.L["Azeroth Wrapped"], W.L["Your months in summons. Click: the last month. Right-click: the months before (up to 6)."])
		UI.trips.wrapChip = c
		return c
	end,
	Paint = function() end,
})
-- [end]

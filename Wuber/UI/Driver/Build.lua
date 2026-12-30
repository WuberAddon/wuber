-- Module: UI.Driver.Build
-- Purpose: The Drive tab's own parts, built and painted: the shard gauge, the open header, tonight's goal, ten more minutes, the
--   waiting room, the Pioneer line and the welcome page (3.0: laid out by T.Column, in the look's own cards).
--   Mod.Data({ view = ... }, out) and Mod.Acts: what they say and do, as plain data and named actions (their list stands at [data]).
--   They are blocks of the page "drive" (UI.Block; T.Column's Blocks("drive", ids)): "open" the header, "goal", "tenmore",
--   "stay" the waiting room, "pioneer". The page only says where they stand.
--   Under [end]: the same parts at a y of their own for UI.Driver.Draw and UI.Driver.Mini, and the frames that UI.Driver.Draw paints:
--   the console's middle list (v.qcards), crew chips, "Your business" (v.business, v.links), the provider page; their flat cards (Mod.FLAT).
-- API: D.FuelGauge, D.FuelInfo, D.PaintFuel, D.HeroFill, D.HERO_LOOK, D.BuildOpenHeader, D.OpenHeaderState, D.PaintOpenHeader,
--   D.GoalCopper, D.SetGoalCopper, D.CycleGoalCopper, D.ShiftGoalState, D.ShiftGoalText, D.BuildGoalBar, D.PaintGoalBar, Mod.Data, Mod.Acts
-- Internals: buildConsole, buildProvider, buildWelcome, paintWelcome, crewChip, stand, bring, drawOpenHeader, FLAT, HERO
-- Uses: UI.Driver.State, UI.Driver.Rows
-- Later: UI.Driver.Console (buildSlot, buildControls, D.Refresh, D.ShowScreen, D.WrapLines, D.SheetOpen), UI.Driver.Raid (D.RaidSummoners),
--   UI.Driver.Reach (D.ReachSheetUp; v.reachMark: what the header says beside its "!"), UI.Rider.Trips (Scrolling: a page whose parts go soft at its edges)
-- Events: (none)
-- Standalone: no
-- Test: tests/ui/driver/build_test.lua
-- From: Driver.lua 856-1488 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Build", { "UI.Driver.State", "UI.Driver.Rows" })

local StateMod = W.Mod("UI.Driver.State")
local RowsMod = W.Mod("UI.Driver.Rows")
local ConsoleMod = W.Mod("UI.Driver.Console")
local Char, Crew, Dest, IsOpen = StateMod.Char, StateMod.Crew, StateMod.Dest, StateMod.IsOpen
local IsPaused, IsWarlock, List, LivePrice, N = StateMod.IsPaused, StateMod.IsWarlock, StateMod.List, StateMod.LivePrice, StateMod.N
local MAX_ROWS, PAD, QROW_H, RaidMode = StateMod.MAX_ROWS, StateMod.PAD, StateMod.QROW_H, StateMod.RaidMode
local S, SLOT_W, TOP_FIXED, call, dr = StateMod.S, StateMod.SLOT_W, StateMod.TOP_FIXED, StateMod.call, StateMod.dr
local money, safeScript, short = StateMod.money, StateMod.safeScript, StateMod.short
local toast = StateMod.toast
local buildStatus, buildModeBar = StateMod.buildStatus, StateMod.buildModeBar
-- (the redraw counter is StateMod.drawEpoch, read each time: it counts up)
local ensureDrawHooks, placeAt = StateMod.ensureDrawHooks, StateMod.placeAt
local textW = RowsMod.textW
local FlowMod = W.Mod("Theme.Flow")
local T = W.Theme
local A = T.Animate
local Try = T.Try

local DR = W.Drive

local D = W.Driver

---------------------------------------------------------------------------
-- Building the console
---------------------------------------------------------------------------

-- (2.6.0 look) the console's flat cards (T.FlatCard). The scroll content lies straight on the window's own art (UI.Window's
-- winbg on Classic; on the other themes a black-to-nightTop gradient, T.RegisterBackdrop), which no one token matches: a
-- token fill would show as a lighter or darker panel somewhere on that gradient. So the fill is see-through (alpha 0):
-- the card is exactly the surface behind it, and its 1 px "line" edge draws it. (The red, gold and goldDeep bordered
-- alert cards keep their own look.)
local FLAT = { surface = "panel", alpha = 0 }

-- The hero card's fill (the author's pick "06 v2"): a filled portal-violet card, bright at the top
-- left and deepening to night at the bottom right. Two rounded 9-slices lie over the dark
-- card: a violet one that fades left to right and a dark one that deepens top to bottom
-- (vertex gradients: SetGradient, or SetGradientAlpha on older clients, or a flat middle
-- shade). Shared with the floating big button (Drive_Button.lua's face).
-- D.HeroFill(frame, w, h, radius, sub) -> fill; fill:Paint(lit 0..1); fill:SetShown(on)
do
	local COL = { TL = 1, L = 1, BL = 1, T = 2, M = 2, B = 2, TR = 3, R = 3, BR = 3 }
	local ROW = { TL = 1, T = 1, TR = 1, L = 2, M = 2, R = 2, BL = 3, B = 3, BR = 3 }
	-- orient HORIZONTAL: a1 left, a2 right; VERTICAL: a1 bottom, a2 top (as the game has it)
	local function ramp(t, orient, c, a1, a2)
		local r, g, b = T.RGB(c)
		local ok = false
		if type(CreateColor) == "function" and t.SetGradient then
			ok = pcall(t.SetGradient, t, orient, CreateColor(r, g, b, a1), CreateColor(r, g, b, a2))
		end
		if not ok and t.SetGradientAlpha then
			ok = pcall(t.SetGradientAlpha, t, orient, r, g, b, a1, r, g, b, a2)
		end
		if not ok then t:SetVertexColor(r, g, b, (a1 + a2) / 2) end
	end
	local Fill = {}
	Fill.__index = Fill
	-- (3.0.0) The violet is as bright as the words on it allow (4.5 to 1), else mixed with the card's own colour: a theme with dark words, or
	-- with a pale colour in the violet's place (fel, ocean), had small lines of 2.8 to 3.9 to 1 on it. A light theme darkens nothing at the
	-- foot either.
	local LEFT, FADES, FOOT = 0.95, 0.78, 0.6 -- how solid at the left, how much less at the right, how dark at the foot
	local function toward(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end
	local function violetNow()
		local C, tone = T.C, nil
		local worst = T.IsLight() and { 0, 0, 0 } or { 1, 1, 1 } -- (what shines through the last bit of it)
		for n = 100, 0, -5 do
			tone = toward(C.raised, C.accent, n / 100)
			if T.Contrast(C.white, toward(worst, tone, LEFT)) >= 4.6 then break end
		end
		return tone
	end
	function Fill:Paint(lit)
		lit = math.max(0, math.min(1, N(lit) or 1))
		if self.lit == lit then return end
		self.lit = lit
		local w, h, r = self.w, self.h, self.r
		local xs = { 0, r / w, 1 - r / w, 1 }
		local ys = { 0, r / h, 1 - r / h, 1 }
		self.tone = self.tone or violetNow()
		local foot = T.IsLight() and 0 or FOOT
		local function violet(x) return lit * (LEFT - FADES * x) end -- across: lit to dim
		local function night(y) return foot * y end                  -- down: clear to dark
		for k, t in pairs(self.violet.parts) do
			ramp(t, "HORIZONTAL", self.tone, violet(xs[COL[k]]), violet(xs[COL[k] + 1]))
		end
		for k, t in pairs(self.night.parts) do
			ramp(t, "VERTICAL", "card", night(ys[ROW[k] + 1]), night(ys[ROW[k]]))
		end
	end
	function Fill:SetShown(on)
		self.violet:SetShown(on)
		self.night:SetShown(on)
	end
	-- another theme, look or size of the frame: painted again
	function Fill:Fit(w, h)
		self.w, self.h = N(w) or self.w, N(h) or self.h
		local r = N(self.radius) or N(T.Look(self.radius)) or 16
		if self.r ~= r then
			self.r = r
			for _, s in ipairs({ self.violet, self.night }) do
				for _, k in ipairs({ "TL", "TR", "BL", "BR" }) do s.parts[k]:SetSize(r, r) end
			end
		end
		local lit = self.lit
		self.lit, self.tone = nil, nil
		self:Paint(lit)
	end
	-- radius: a number, or the name of a look's value ("raised.radius": it follows the look)
	function D.HeroFill(frame, w, h, radius, sub)
		sub = sub or 1
		radius = radius or 16
		local f = setmetatable({ w = w, h = h, radius = radius, r = N(radius) or N(T.Look(radius)) or 16 }, Fill)
		f.violet = T.NineSlice(frame, "rounded", f.r, 0.25, "BACKGROUND", sub)
		f.night = T.NineSlice(frame, "rounded", f.r, 0.25, "BACKGROUND", sub + 1)
		f.parts = f.violet.parts -- (marks it a slice for the button's skin)
		f:Paint(1)
		T.OnTheme(f, function(self) self:Fit() end)
		return f
	end
end

-- the hero card follows the plan: lit violet for a click, an amber or red rim while waiting
-- or for the portal, dimmer while idle ({ glow, glow alpha, rim, rim alpha, how lit })
local HERO = {
	go = { "accent", 0.5, "glow", 0.95, 1 }, wait = { "amber", 0.22, "amber", 0.6, 0.75 },
	alert = { "red", 0.4, "red", 0.85, 0.7 }, off = { "accent", 0.16, "glow", 0.3, 0.42 },
}
D.HERO_LOOK = HERO -- (the floating button's face reads the same table)

---------------------------------------------------------------------------
-- What my parts say (data) and what their buttons do (acts)
---------------------------------------------------------------------------
-- [data]
-- What my parts of the Drive tab say: Mod.Data({ view = ... }, out) -> out filled again, or nil: there is nothing to show now.
--   "fuel"      count, words ("12 shards"), low (true: at or under the driver's own warning), colour, tip, share (0 .. 1)
--   "open"      kind ("open" | "crew" | "oncall"), tone ("good" | "bad" | "waiting"; beside a "!" its level), title, wrong (the "!"'s own
--               words, in place of the title), sub, invite and find (offers)
--   "goal"      title ("Goal tonight: 5g"), value ("3g 20s of 5g"), share (0 .. 1), reached, goal and earned (copper), tipTitle
--   "tenmore"   mode ("offer" | "counting" | "done"), text, share (0 .. 1, while it counts: what is left), again and close (offers)
--   "stay"      text (the waiting room's first sentence), more (the lines under it, or nil), tip (the window may be closed)
--   "pioneer"   text, sub, share (0 .. 1), close (an offer); once the place can be claimed: text and claim (an offer) only
--   "welcome"   title, sub, points { words }, needTitle, needs { words }, go and skip (offers)
-- arg.now: the clock, for "tenmore" (left out: now). The offers are in the words of UI.Act: Mod.Acts below.
-- arg.line: for "stay", what the page wants said of D.StayLine's words, when it says one of these facts itself (the block: stayLine in
-- UI.BlockArg("drive", ...)). Left out: all of them.
-- What the window shows changes nothing here. So these are for the page that draws the parts:
--   A sheet over the page (D.SheetOpen()): the header is hidden, for its buttons must not stand under the sheet. It takes no room then,
--   but under "Can riders see you?" (D.ReachSheetUp()) its room is kept as it was: no rider moves when that sheet opens or closes.
--   "tenmore": D.TenMoreTick() at every redraw, before the data is asked, ends the ten minutes. The data only reads.
local OFFERS = W.LWords(function() return {
	invite = { act = "invite", label = W.L["Invite my crew"] },
	crew = { act = "crew", label = W.L["Crew"], tip = W.L["Who summons and clicks with you. Add friends or your own other characters."] },
	tenMore = { act = "tenMore", label = W.L["Just 10 more minutes"] },
	another = { act = "tenMore", label = W.L["Another ten"] },
	stop = { act = "stop", label = W.L["Stop driving"] },
	claimPioneer = { act = "claimPioneer", label = W.L["Claim"], tip = W.L["You can claim a Pioneer Driver place."] },
	hidePioneer = { act = "hidePioneer", label = W.L["Close"], tip = W.L["Hide this Pioneer Driver progress line for this character."] },
	setup = { act = "setup", label = W.L["Set up driving"], tip = W.L["Shows who is with you and who is missing."] },
	helpOnly = { act = "helpOnly", label = W.L["Just help a friend's summons"], tip = W.L["Any class can click a Warlock's portal. When a friend adds you to their crew, a card asks you to say yes; then Wuber calls you when it's time to click."] },
} end)
local function lines(list, ...)
	list = list or {}
	local n = select("#", ...)
	for i = 1, n do list[i] = (select(i, ...)) end
	for i = #list, n + 1, -1 do list[i] = nil end
	return list
end

-- (2.3) The fuel gauge's number, colour, tip and fill (0..1). The number is my own
-- Soul Shards when I'm a Warlock selling, else the summoners' total (a runner who isn't a
-- Warlock; raid summons). Violet above 2 x lowShards, amber at or below it, red at or below
-- lowShards, grey "?" when nobody's count is known.
local function crewLocks()
	local out = {}
	for _, m in ipairs(Crew()) do
		if type(m) == "table" and m.role == "lock" and not m.me and m.key ~= W.myKey then out[#out + 1] = m end
	end
	return out
end

local function shardList(list)
	local total, known, parts = 0, false, {}
	for _, m in ipairs(list) do
		local n = N(m.shards)
		if n and n >= 0 then
			total, known = total + n, true
			parts[#parts + 1] = StateMod.crewName(m.name) .. " " .. math.floor(n)
		elseif m.app ~= false then
			parts[#parts + 1] = StateMod.crewName(m.name) .. " ?"
		end
	end
	return known and math.floor(total) or nil, parts
end

function D.FuelInfo()
	local o = dr("opts")
	local low = N(type(o) == "table" and o.lowShards) or 3
	local n, tip
	local each = W.L[" Each summon uses one."]
	if RaidMode() or not IsWarlock() then
		local list = RaidMode() and (D.RaidSummoners and D.RaidSummoners() or {}) or crewLocks()
		local parts
		n, parts = shardList(list)
		if n then
			if #parts > 1 then
				tip = W.Lf("Soul Shards: your summoners %s (%s).", n, table.concat(parts, ", ")) .. each
			else
				tip = W.Lf("Soul Shards: your summoners %s.", n) .. each
			end
		end
	else
		local mine = N(dr("Shards"))
		n = mine and mine >= 0 and math.floor(mine) or nil
		local crewN, parts = shardList(crewLocks())
		if n then
			if crewN then
				tip = W.Lf("Soul Shards: you %s · crew %s (%s).", n, crewN, table.concat(parts, ", ")) .. each
			else
				tip = W.Lf("Soul Shards: you %s.", n) .. each
			end
		end
	end
	if not n then return nil, "off", W.L["Soul Shards: not known yet."] .. each, 0 end
	local colour = (n <= low and "red") or (n <= 2 * low and "amber") or "accent"
	return n, colour, tip, math.min(1, n / 20)
end

-- (3.0) D.OpenHeaderState([out]) -> what the header says, or nil: it shows only while the driver is open for riders, or is held up by
-- the crew. tone is what it means; the colours stand in the drawing.
-- the crew is short: who stands here without being in it (Drive.Service), and the buttons that mend it
local function crewWays(out)
	local g = dr("CrewGuests")
	out.sub, out.invite, out.find = g and g.line or nil, OFFERS.invite, OFFERS.crew
	if not g or not g.label then return end
	local add = out.add or { act = "addCrew" }
	out.add = add
	add.label, add.tip, add.off, add.arg = g.label, g.tip, g.off, g.sig
	-- (beside it the one way that still helps: the crew that is not here, or the Crew page)
	if dr("CrewRefusalButtons")[2].label == OFFERS.invite.label then out.find = OFFERS.invite end
	out.invite = add
end
local function openData(out, arg)
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then return nil end
	out.wrong = nil
	local m = arg and arg.line
	local wrong = m and (m.level == "bad" or m.level == "warn") or false
	local reason = dr("AutoPauseReason")
	if reason == "crew" then
		out.kind, out.tone, out.title, out.sub = "crew", "bad", W.L["RIDERS CANNOT SEE YOU: crew not complete."], nil
		crewWays(out)
		if wrong and m.card then out.title, out.sub = nil, nil end -- (the red card right over it says so: here are the two buttons that mend it)
		return out
	end
	if IsPaused() or reason ~= nil then return nil end
	if dr("CrewOnCall") == true then
		out.kind, out.tone, out.title, out.sub, out.find = "oncall", "waiting", W.L["RIDERS SEE YOU AS BUSY: crew on call"], nil, nil
		out.invite = OFFERS.invite
		return out
	end
	if dr("CrewParked") == true or dr("LastRide") == true then return nil end
	if not IsWarlock() and #List("Summoners") == 0 then return nil end
	local BZ = W.BusyZones
	if wrong and m.card then return nil end -- (never "YOU ARE OPEN" under a card that says riders can't see the driver)
	local s = type(BZ) == "table" and call(BZ.Summary, "asking") or nil -- (the asking count is all this header shows)
	local asking = math.floor(type(s) == "table" and N(s.asking) or 0)
	out.kind, out.tone, out.invite, out.find = "open", "good", nil, nil
	out.title = W.Lf("YOU ARE OPEN in %s for %s", W.PlaceLabel(Dest()), money(LivePrice())) -- (status truth) not "riders see you": unknown here
	out.sub = asking >= 1 and W.Plural(asking, "%d rider asked for a ride in the last 10 minutes", "%d riders asked for a ride in the last 10 minutes") or nil
	-- wrong: a red or amber "!" stands there while riders are on the page, and its words are drawn in place of the title. (arg.line: the
	-- mark that this redraw has just painted, its level and line, or the card over the header, its level and card = true. The small console
	-- has neither; asking the rule itself costs 2.8 KB a time)
	out.wrong = wrong and m.line or nil
	if out.wrong then out.tone = m.level end
	return out
end
local over = {} -- what stands over the header on the console's page: { line = the mark or the card } (drawOpenHeader)
D.OpenHeaderState = function(out) return openData(out or {}, over) end

local function goalChar()
	local c = dr("char")
	if type(c) == "table" then return c end
	return Char()
end

function D.GoalCopper()
	local c = goalChar()
	local g = 0
	if type(c) == "table" then g = N(c.goal) or 0 end
	if g > 0 then return math.floor(g + 0.5) end
	return 0
end

-- D.ShiftGoalState([sum, forCard, out]) -> { goal, earned, fraction, reached, leftText, rightText }, or nil without a goal.
-- sum: a shift's own numbers (Shift complete); forCard: also when that shift ended on another day; out: filled again
function D.ShiftGoalState(sum, forCard, out)
	local goal = D.GoalCopper()
	if goal <= 0 then return nil end
	local s = sum
	if type(s) ~= "table" then
		s = dr("ShiftSummary")
		if type(s) == "table" and forCard ~= true and not IsOpen() and N(s.stop) and type(DR.ServerDay) == "function" then
			local stopDay = call(DR.ServerDay, N(s.stop))
			local curDay = call(DR.ServerDay)
			if N(stopDay) and N(curDay) and stopDay < curDay then s = nil end
		end
	end
	local earned = 0
	if type(s) == "table" then
		earned = math.max(0, math.floor((N(s.copper) or 0) + (N(s.crewCopper) or 0) + 0.5))
	end
	local reached = earned >= goal
	local fraction = 0
	if reached then
		fraction = 1
	elseif earned > 0 then
		fraction = math.min(1, earned / goal)
	end
	out = out or {}
	out.goal, out.earned, out.fraction, out.reached = goal, earned, fraction, reached
	out.leftText = W.Lf("Goal tonight: %s", money(goal))
	local goalRowReached = W.L["Goal reached"]
	out.rightText = reached and goalRowReached or W.Lf("%s of %s", earned > 0 and money(earned) or "0g", money(goal))
	return out
end

function D.ShiftGoalText(sum)
	local st = D.ShiftGoalState(sum, true)
	if not st then return nil, false end
	return st.rightText, st.reached
end

local PIONEER_TARGET = 420
local function pioneerRaceText()
	if RaidMode() or D.Role() ~= "driver" then return nil end
	local ch = Char()
	if ch and ch.pioneerRaceHidden == true then return nil end
	local left = N(W.PIONEER_LEFT) or 0
	if left <= 0 then return nil end
	if type(W.IsPioneer) == "function" then
		local me = (type(W.Me) == "function" and call(W.Me)) or W.myKey
		if me and call(W.IsPioneer, me, "driver") == true then return nil end
	end
	local life = dr("Stats")
	local paidRides = type(life) == "table" and (N(life.rides) or 0) or 0
	if paidRides < 1 then return nil end
	local info = dr("RankInfo")
	local count = type(info) == "table" and (N(info.n) or 0) or (N(dr("RankCount")) or 0)
	if count >= PIONEER_TARGET then return nil end
	local total = N(W.PIONEER_PLACES) or 100
	local first = W.Lf("Pioneer Driver: %d of %d confirmed summons.", count, PIONEER_TARGET)
	local second = W.Plural(left, "%d of %d place was left when this version came out.", "%d of %d places were left when this version came out.", total)
	return first, second, count / PIONEER_TARGET
end

-- Closed and never set up, any other class: "Run a summoning service" (a Warlock friend or your own Warlock casts). A Warlock has the
-- setup itself there (UI.Driver.Wizard).
local WELCOME = W.LWords(function() return {
	title = W.L["Run a summoning service"],
	sub = W.L["Any class can run it. A Warlock summons, you press one big button."],
	points = { W.L["A Warlock friend or your own Warlock summons"], W.L["Riders pay the Warlock who summons them"], W.L["Raid summons at no charge for your own raid too"] },
	needTitle = W.L["What you need"],
	needs = { W.L["A Warlock of level 20+ who knows the summoning spell"], W.L["Two clickers in the group"], W.L["A price"] },
} end)

local function fuelData(out)
	local n, colour, tip, share = D.FuelInfo()
	out.count, out.colour, out.tip, out.share, out.low = n, colour, tip, share, colour == "red"
	out.words = n and W.Plural(n, "%d shard", "%d shards") or ""
	return out
end

local goalNow = {}
local function goalData(out)
	if RaidMode() or D.Role() ~= "driver" then return nil end
	local st = D.ShiftGoalState(nil, nil, goalNow)
	if not st then return nil end
	out.title, out.value, out.share, out.tipTitle = st.leftText, st.rightText, st.fraction, W.L["Tonight's goal"]
	out.goal, out.earned, out.reached = st.goal, st.earned, st.reached
	return out
end

local TEN_MINUTES = 600
local function tenMoreData(out, arg)
	local info = D.TenMoreInfo(type(arg) == "table" and N(arg.now) or nil)
	if not info then return nil end
	out.mode, out.share, out.again, out.close = info.mode, nil, nil, nil
	if info.mode == "offer" then
		out.text = W.Lf("Busy hour in %d min", info.mins or 15)
		out.again = OFFERS.tenMore
	elseif info.mode == "counting" then
		out.text, out.share = W.Lf("Staying %d:%02d", math.floor(info.left / 60), info.left % 60), math.min(1, info.left / TEN_MINUTES)
	else
		local rides, copper = N(info.rides) or 0, N(info.copper) or 0
		if rides > 0 then
			out.text = W.Plural(rides, "In those ten minutes: %d rider, %s. Another ten?", "In those ten minutes: %d riders, %s. Another ten?", copper > 0 and money(copper) or "0c")
		else
			out.text = W.L["Nobody this time. Thanks for staying."]
		end
		out.again = OFFERS.another
		out.close = OFFERS.stop
	end
	return out
end

-- (2.6.4, step 02b) The waiting room, while the driver is open and nobody is there. (2.5.1) A hosting driver may close the window:
-- the big button stays on screen and keeps hosting, unless "Big button on screen" is "Only in Wuber".
local function stayData(out, arg)
	if #StateMod.Queue() > 0 then return nil end
	local line = type(arg) == "table" and S(arg.line) or D.StayLine(false, nil, true)
	if not line then return nil end
	local first, more = line:match("^(.-)\n\n(.+)$")
	out.text, out.more = first or line, more and more:gsub("\n\n", "\n") or nil
	local db = W.db and W.db.drive
	local b = type(db) == "table" and type(db.button) == "table" and db.button or nil
	out.tip = b and b.shown == false and W.L["Keep this window open to summon. The big button is set to show only in Wuber."]
		or W.L["You can close this window. The big button stays on screen and keeps hosting."]
	return out
end

local function pioneerData(out)
	if not RaidMode() and dr("ClaimDue") then
		-- (3.0.0) it stays until the claim is made, also for who has put the line of the way there away
		out.text, out.sub, out.share, out.close, out.claim = W.L["You can claim a Pioneer Driver place."], nil, nil, nil, OFFERS.claimPioneer
		return out
	end
	local first, second, share = pioneerRaceText()
	if not first then return nil end
	out.text, out.sub, out.share, out.claim = first, second, share, nil
	out.close = OFFERS.hidePioneer
	return out
end

local function welcomeData(out)
	out.title, out.sub, out.needTitle = WELCOME.title, WELCOME.sub, WELCOME.needTitle
	out.points, out.needs = lines(out.points, unpack(WELCOME.points)), lines(out.needs, unpack(WELCOME.needs))
	out.go, out.skip = OFFERS.setup, OFFERS.helpOnly
	return out
end

local VIEWS = {
	fuel = fuelData, open = openData, goal = goalData, tenmore = tenMoreData, stay = stayData,
	pioneer = pioneerData, welcome = welcomeData,
}
function Mod.Data(arg, out)
	local view = VIEWS[type(arg) == "table" and arg.view or arg]
	if not view then return nil end
	return view(out or {}, arg)
end

-- [acts]
local function redraw()
	if type(D.RefreshNow) == "function" then D.RefreshNow() end
	return true
end
-- writes one of this character's settings, then draws again
local function keep(key, value)
	local ch = Char()
	if not ch then return false, "character" end
	ch[key] = value
	return true
end

Mod.Acts = {
	-- invites the next missing crew member
	invite = function()
		dr("InviteMissingCrew")
		return true
	end,
	-- who is in my group but not in my crew (sig: DR.CrewGuests, as the button was drawn)
	addCrew = function(sig)
		local ok, why = dr("AddCrewGuests", sig)
		redraw()
		return ok == true, why
	end,
	-- the Crew page, also from the mini console while the window is closed
	crew = function()
		local UI = W.UI
		if not UI.IsShown() then
			local may, why = UI.MayOpen("mini")
			if not may then
				toast(why == "cinematic" and W.L["Not during a cinematic."] or W.L["Not in combat."], "warn")
				return false, why or "combat"
			end
		end
		call(UI.ShowDrive, "crew")
		return true
	end,
	tenMore = function()
		if D.StartTenMore() then return true end
		return false, "closed"
	end,
	-- the end of the ten minutes: stop taking riders
	stop = function()
		D.SetOnline(false)
		if IsOpen() then return false, "riders" end -- (it asks first while riders are still there)
		D.DelistOnOffline()
		return true
	end,
	-- (3.0.0) the claim of a Pioneer Driver place: the sheet with the text to copy
	claimPioneer = function()
		if W.UI.Bug.OpenClaim() then return true end
		return false, "window"
	end,
	hidePioneer = function()
		local ok, why = keep("pioneerRaceHidden", true)
		redraw()
		return ok, why
	end,
	setup = function()
		D.ShowScreen("wizard")
		return true
	end,
	helpOnly = function()
		toast(W.L["When a Warlock adds you to their crew, a card asks you to say yes"], "info")
		return true
	end,
}

local GOAL_STEPS = { 20000, 50000, 100000, 200000, 500000, 0 }

function D.SetGoalCopper(copper)
	local g = math.max(0, math.floor((N(copper) or 0) + 0.5))
	local c = goalChar()
	if type(c) == "table" then
		if g > 0 then c.goal = g else c.goal = nil end
	end
	if type(W.Fire) == "function" then W.Fire("SETTINGS", "drive.goal") end
	if type(D.Refresh) == "function" then D.Refresh(true) end
	return D.GoalCopper()
end

function D.CycleGoalCopper(clear)
	if clear == true then return D.SetGoalCopper(0) end
	local cur = D.GoalCopper()
	local nextGoal = GOAL_STEPS[1]
	for i, step in ipairs(GOAL_STEPS) do
		if cur == step then
			nextGoal = GOAL_STEPS[(i % #GOAL_STEPS) + 1]
			break
		end
	end
	return D.SetGoalCopper(nextGoal)
end

-- [draw]
-- What a tone looks like: the colour of its words, and the card it lies on (none: straight on the glass)
local TONE = { good = "coupon", waiting = "danger1", bad = "bad" }
local KIND = { waiting = "gold", bad = "alert" }
-- the open header beside a red or amber "!": the word colours "warn" and "vig" are nearly white on the dark glass
local function marked(level)
	if level == "bad" then return T.RGB(T.Look("danger.text")) end
	return T.RGB("amber")
end
local SMALL_PILL = 30 -- a button inside a card of the console: smaller than a page's own
local CRYSTAL_GAP = 5 -- between the shard count and its crystal
local kept = {} -- what each part was told last: filled again at every redraw
local ASK = {}
local function told(view, line)
	ASK.view, ASK.line = view, line
	local d = Mod.Data(ASK, kept[view] or {})
	kept[view] = d or kept[view]
	return d
end

-- shown or hidden only when it is not already: a redraw that changes nothing writes nothing
local function showIf(f, on)
	if (f:IsShown() and true or false) ~= on then f:SetShown(on) end
end

-- the height a part of this file worked out for itself
local function tall(f, h)
	if math.abs((N(f:GetHeight()) or 0) - h) > 0.1 then f:SetHeight(h) end
	return h
end

-- (2.3; design 1 J, 2.6.0) The fuel gauge: the Soul Shard count and the soul shard picture (Media/soulshard, the
-- maintainer's design C, still at every effects setting): "12" and the shard, white (red when it warns). The picture is
-- the label, so no word "shards" stands in the strip; the tooltip has the words ("12 shards", "1 shard"), and so do
-- the strip's words when the picture cannot be made. D.PaintFuel sets them; g:SetShards(words, colour, count) fits the
-- gauge's width to what it shows (g.w is that width), so a row's layout reads the real room. w, h and px are the first
-- size and the type size, a T.SIZE name (the mini console passes "caption" too: nothing is smaller).
local function buildGauge(parent, w, h, px)
	local g = CreateFrame("Frame", nil, parent)
	g:SetSize(w, h)
	g.w, g.ch = w, h
	g.num = T.Text(g, px or "caption", "white", "CENTER", "medium", "OVERLAY")
	g.num:SetPoint("LEFT", g, "LEFT", 0, 0)
	g.num:SetWidth(w)
	g.num:SetText("")
	-- g:SetShards(words, colour, count): words is the count in words ("12 shards"), count its number ("12"). With the
	-- picture on (g:SetCrystal) the gauge shows the number and the picture after it; with no picture, or no number to go
	-- with the words, it shows the words, so a bare number is never what stands there. No words: nothing (an unknown count).
	function g:SetShards(words, colour, count)
		self.shardText, self.shardColour, self.shardCount = words, colour, count
		local picture = self.crystalOn == true and words ~= "" and count ~= nil
		local text = picture and tostring(count) or words
		self.num:SetWidth(200) -- room first, so the text is fitted at its own size
		self.num:SetText(text)
		self.num:SetTextColor(T.RGB(colour))
		local tw = text == "" and 1 or math.ceil(textW(self.num) * 1.06) + 2
		if text ~= "" and T.poppins == false then
			local fw = math.ceil(N((T.FitWidth(self.num, text))) or 0) + 2
			if fw > tw then tw = fw end
		end
		self.textW = tw -- the number's (or the words') own room, without the picture
		-- the picture right after the number, inside the gauge: the gauge grows by its room (a gap, the picture, a spare 3),
		-- so every layout that reads g.w keeps it clear of the next thing
		if picture then tw = tw + CRYSTAL_GAP + self.ch + 3 end
		self.w = tw
		self.picShown = picture
		if self.crystal then self.crystal:SetShown(picture) end
		self.num:SetWidth(self.textW)
		self:SetWidth(tw)
	end
	-- g:SetCrystal(on): the soul shard picture, a plain texture made on first use; it never turns. If it cannot be made, the
	-- gauge keeps its words. Call it before SetShards, which makes the room.
	function g:SetCrystal(on)
		on = on == true
		if on and not self.crystal then
			local okT, tex = pcall(T.Tex, self, "soulshard", "OVERLAY")
			if okT and tex then
				pcall(tex.SetSize, tex, self.ch, self.ch)
				pcall(tex.SetPoint, tex, "RIGHT", self, "RIGHT", -3, 0)
				self.crystal = tex
			end
		end
		self.crystalOn = on and self.crystal ~= nil
		if self.crystal and not self.crystalOn then self.crystal:Hide() end
	end
	g:EnableMouse(true)
	-- the one tooltip of the gauge (never a second): the count in words as its title, then what the count is made of, asked
	-- when it opens
	local function shardTip() return W.L["Soul Shards"] end -- (a tooltip's title: the kind the text fit coverage counts as self-sizing)
	T.Tip(g, function()
		local words = g.shardText
		return type(words) == "string" and words ~= "" and words or shardTip()
	end, function() return told("fuel").tip end)
	return g
end

local function paintGauge(g)
	if type(g) ~= "table" or not g.num then return end
	ensureDrawHooks()
	local d = told("fuel")
	local crystal, count = d.count ~= nil, d.count and tostring(d.count) or nil
	local numColour, gColour = d.low and "red" or "white", d.count and d.colour or "off"
	if g.wuberFuelEpoch == StateMod.drawEpoch and g.wuberFuelCrystal == crystal
		and g.wuberFuelCrystalOn == g.crystalOn
		and g.shardText == d.words and g.shardColour == numColour and g.shardCount == count
		and g.colour == gColour then
		return
	end
	if type(g.SetCrystal) == "function" then g:SetCrystal(crystal) end
	g:SetShards(d.words, numColour, count) -- white; red only when it warns
	g.colour = gColour
	g.wuberFuelEpoch, g.wuberFuelCrystal, g.wuberFuelCrystalOn = StateMod.drawEpoch, crystal, g.crystalOn
end

-- "YOU ARE OPEN in Undercity for 1g": one quiet line on the glass while all is well. When riders can't see the driver, or see them as
-- busy, it is a card in the colour of a warning, with what to press.
-- UI.Driver.Reach hangs its mark before the words: card.markShift is the room it takes (the words keep their width, so the
-- lines and the height stay the same), card.markTone the colour of the words beside a red or amber mark.
-- What is wrong is drawn on one line where the title stands, and the title, not drawn then, keeps its room: no rider under it moves.
-- card.side: on the page those words start where every heading does; in the small console a little further in.
local HEADER = { "tone", "title", "wrong", "sub", "invite", "find" }
local MARK = 17
local function fitHeader(card, width)
	local calm, bare = card.kind == "open", card.bare == true -- (bare: buttons alone, they belong to the card over them)
	local side = card.side
	local pad, y = bare and 0 or calm and side or T.Look("pad.card"), bare and 0 or calm and 3 or 10
	local room = width - 2 * pad
	local words, x = room, card.markShift and (calm and MARK or pad + card.markShift + 3) or pad -- (the mark's disc stands in the 17 left of the words)
	if side == 0 then -- (the mark starts where the buttons do, and the words have the same lines with it and without it)
		words, x = room - MARK, card.markShift and pad + MARK or pad
	end
	T.PlaceOnce(card.title, "TOPLEFT", card, "TOPLEFT", x, -y)
	if card.wrong then
		T.PlaceOnce(card.wrong, "TOPLEFT", card, "TOPLEFT", x, -y)
		card.wrong:SetWidth(words)
	end
	if not bare then y = y + T.FitPart(card.title, words) end
	if card.sub:IsShown() then
		T.PlaceOnce(card.sub, "TOPLEFT", card, "TOPLEFT", x, -(y + 2))
		y = y + 2 + T.FitPart(card.sub, words)
	end
	local one, two = card.invite:IsShown() and card.invite or nil, card.find:IsShown() and card.find or nil
	if not one then one, two = two, nil end
	if one then
		y = bare and 0 or y + 10
		local gap = T.Look("gap.usual")
		local half = math.floor((room - gap) / 2)
		local beside = two and T.FlowNeed(one) <= half and T.FlowNeed(two) <= half
		local wide = beside and half or (two or side == 0) and room or math.min(room, T.FlowNeed(one))
		one:SetWidth(wide)
		T.PlaceOnce(one, "TOPLEFT", card, "TOPLEFT", pad, -y)
		local h = T.FitPart(one, wide)
		if two then
			two:SetWidth(wide)
			if beside then
				T.PlaceOnce(two, "TOPLEFT", card, "TOPLEFT", pad + half + gap, -y)
				h = math.max(h, T.FitPart(two, wide))
			else
				T.PlaceOnce(two, "TOPLEFT", card, "TOPLEFT", pad, -(y + h + gap))
				h = h + gap + T.FitPart(two, wide)
			end
		end
		y = y + h
	end
	return tall(card, y + (bare and 0 or calm and 3 or 10))
end
local function buildHeader(parent, width)
	local card = T.Card(parent, N(width) or SLOT_W, 40, { kind = "plain" })
	card.title = T.Text(card, "sub", "white", "LEFT", "bold")
	card.sub = T.Text(card, "caption", "quiet", "LEFT", "regular")
	card.invite, card.find = T.Pill(card, "", "primary", 132, SMALL_PILL), T.Pill(card, "", "dark", 120, SMALL_PILL)
	card.invite:Stands()
	card.find:Stands()
	card.side, card.Fit = N(width) and 4 or 0, fitHeader
	card:Hide()
	return card
end
local function paintHeader(card, d)
	local changed = T.Changed(card, d, HEADER)
	local open = d.kind == "open" -- (one line on the glass, whatever its colour)
	if changed then
		card.kind, card.bare = d.kind, d.title == nil
		card.surface:SetKind(not open and KIND[d.tone] or "plain")
		card.surface:SetShown(not open and d.title ~= nil and KIND[d.tone] ~= nil)
		card.title:SetText(d.title or "")
		card.title:SetShown(d.wrong == nil and d.title ~= nil)
		if d.wrong and not card.wrong then card.wrong = T.Text(card, "sub", "white", "LEFT", "bold") end
		if card.wrong then
			card.wrong:SetText(d.wrong or "")
			card.wrong:SetShown(d.wrong ~= nil)
		end
		card.sub:SetText(d.sub or "")
		card.sub:SetShown(d.sub ~= nil)
		card.invite:Offer(d.invite, Mod)
		card.find:Offer(d.find, Mod)
	end
	local tone = open and card.markTone or TONE[d.tone] or "white" -- (no green words beside a red or amber mark)
	if changed or card.toneShown ~= tone then
		card.toneShown = tone
		card.title:SetTextColor(T.RGB(tone))
		if d.wrong then card.wrong:SetTextColor(marked(d.tone)) end
	end
	return changed
end

-- Tonight's goal: what is earned of it, and a thin gold line that fills
local GOAL = { "title", "value", "share", "tipTitle" }
local function buildGoal(parent, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(N(width) or SLOT_W, 26)
	local c = T.Column(f, { pad = N(width) and 4 or 0, over = 4, gap = 5 }) -- (on the page as wide as the cards; in the small console a little further in)
	f.left, f.right = T.Text(c.body, "caption", "quiet", "LEFT", "medium"), T.Text(c.body, "caption", "fare", "RIGHT", "bold")
	c:Add(c:Row({ f.left, f.right }, { fill = f.left }))
	f.bar = c:Add(T.Bar(c.body, N(width) or SLOT_W, 5, "gold"))
	f.fill = f.bar.fill
	f.fraction, f.earnedCopper = 0, 0
	f:EnableMouse(true)
	T.Tip(f, function() return f.wuberShown and f.wuberShown.tipTitle end, function() return f.wuberShown and f.wuberShown.value end)
	f:Hide()
	return f
end
local function paintGoal(f, d)
	f.fraction, f.earnedCopper, f.goalCopper, f.reached = d.share, d.earned, d.goal, d.reached
	if not T.Changed(f, d, GOAL) then return false end
	f.left:SetText(d.title)
	f.right:SetText(d.value)
	f.bar:SetValue(d.share, f:IsVisible() and T.MayMove(f) ~= "off")
	showIf(f.fill, d.share > 0)
	return true
end

-- A card of the console: its parts stand in a column inside it
local function buildCard(parent, gap)
	local card = T.Card(parent, SLOT_W, 60, { kind = "plain" })
	card.column = T.Column(card, { gap = gap })
	return card, card.column, card.column.body
end
-- the words of a card and the small cross that puts it away
local function closeCross(parent) return T.RoundButton(parent, "close", 22, "raised") end

-- "Just 10 more minutes": offered before a busy hour beside the words; then the time left; then what they brought and both ways on
local TENMORE = { "mode", "text", "share", "again", "close" }
local function buildTenMore(parent)
	local card, c, body = buildCard(parent)
	card.text = T.Text(body, "sub", "white", "LEFT", "medium")
	card.soon = T.Pill(body, "", "dark", 100, SMALL_PILL)
	c:Add(c:Row({ card.text, card.soon }, { fill = card.text }))
	card.bar = c:Add(T.Bar(body, SLOT_W, 3, "accent"))
	card.close, card.again = T.Pill(body, "", "dark", 100, SMALL_PILL), T.Pill(body, "", "primary", 100, SMALL_PILL)
	c:Add(c:Grid({ card.close, card.again }, { cols = 2 }), { gap = "gap.big" })
	return card
end
local function paintTenMore(card, d)
	if not T.Changed(card, d, TENMORE) then return false end
	card.text:SetText(d.text)
	showIf(card.bar, d.share ~= nil)
	card.bar:SetValue(d.share or 0)
	card.soon:Offer(d.mode == "offer" and d.again or nil, Mod)
	card.close:Offer(d.close, Mod)
	card.again:Offer(d.mode == "done" and d.again or nil, Mod)
	return true
end

-- The waiting room: a small portal that is not open yet, and that waiting is normal
local STAY = { "text", "more", "tip" }
local WAIT_PORTAL = 44
local function buildStay(parent)
	local card, c, body = buildCard(parent)
	local spot = CreateFrame("Frame", nil, body)
	spot:SetSize(WAIT_PORTAL, WAIT_PORTAL)
	card.portal = W.FX.Portal(spot, WAIT_PORTAL, { disc = true, turn = 14 })
	if card.portal then
		card.portal:SetPoint("CENTER", spot, "CENTER")
		card.portal:Set({ open = 0.35 })
	end
	local words = CreateFrame("Frame", nil, body)
	words:SetSize(200, WAIT_PORTAL)
	local w = T.Column(words, { pad = 0, gap = "gap.small" })
	card.text = T.Text(w.body, "sub", "white", "LEFT", "medium")
	card.more = T.Text(w.body, "caption", "quiet", "LEFT", "regular")
	card.tip = T.Text(w.body, "caption", "quiet", "LEFT", "regular")
	w:Add(card.text)
	w:Add(card.more)
	w:Add(card.tip)
	c:Add(c:Row({ spot, words }, { fill = words, gap = "gap.big" }))
	return card
end
local function paintStay(card, d)
	local tip = d.tip ~= nil
	local came = (card.tip:IsShown() and true or false) ~= tip -- (the page hides it as its own line about closing the window: v.closeTip)
	if came then card.tip:SetShown(tip) end
	if not T.Changed(card, d, STAY) then return came end
	card.text:SetText(d.text)
	card.more:SetText(d.more or "")
	card.tip:SetText(d.tip or "")
	return true
end

-- One line with a sign before it: a point of the welcome. The sign stands by the first line of the words.
local function buildSignRow(parent, size, sign, weight)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(100, 20)
	row.icon = T.Icon(row, "ring", sign, "quiet", "OVERLAY")
	row.text = T.Text(row, size, "white", "LEFT", weight)
	local first = math.floor(T.TextHeight(row.text, 1) / 2 + 0.5) -- the middle of the first line
	function row.Fit(self, width)
		T.PlaceOnce(self.icon, "CENTER", self, "TOPLEFT", sign / 2 + 1, -(first + 2))
		T.PlaceOnce(self.text, "TOPLEFT", self, "TOPLEFT", sign + 12, -2)
		return tall(self, T.FitPart(self.text, width - sign - 12) + 4)
	end
	return row
end

-- The way to Pioneer Driver: how many of the 420 summons there are, and how many places were left; then the button that claims the place
local PIONEER = { "text", "sub", "share", "close", "claim" }
local function buildPioneer(parent)
	local card, c, body = buildCard(parent)
	card.text = T.Text(body, "sub", "white", "LEFT", "medium")
	card.close, card.claim = closeCross(body), T.Pill(body, "", "primary", 100, SMALL_PILL)
	c:Add(c:Row({ card.text, card.claim, card.close }, { fill = card.text }))
	card.bar = c:Add(T.Bar(body, SLOT_W, 4, "teal"))
	card.sub = c:Add(T.Text(body, "caption", "quiet", "LEFT", "regular"))
	return card
end
local function paintPioneer(card, d)
	if not T.Changed(card, d, PIONEER) then return false end
	card.text:SetText(d.text)
	card.sub:SetText(d.sub or "")
	showIf(card.sub, d.sub ~= nil)
	showIf(card.bar, d.share ~= nil)
	card.bar:SetValue(d.share or 0)
	card.close:Offer(d.close, Mod)
	card.claim:Offer(d.claim, Mod)
	return true
end

-- The console's page places them: T.Column's Blocks("drive", { "open", "goal", ... })
for id, b in pairs({
	open = { "open", buildHeader, paintHeader }, goal = { "goal", buildGoal, paintGoal }, tenmore = { "tenmore", buildTenMore, paintTenMore },
	stay = { "stay", buildStay, paintStay }, pioneer = { "pioneer", buildPioneer, paintPioneer },
}) do
	local arg = { view = b[1] }
	local function data(page, out)
		arg.line = type(page) == "table" and page.stayLine or nil
		return Mod.Data(arg, out)
	end
	W.UI.Block("drive", id, { Data = data, Build = function(parent) return b[2](parent) end, Paint = b[3] })
end

-- The Drive tab before the first time: Wuber's own picture, what driving is, what it takes, and one button.
local LOGO = 88
local WELCOME_WORDS = { "title", "sub", "needTitle", "go", "skip" }
-- the title's size, the room under the picture and over each part; close: when the words of a language are too long for the page as it is
local AIR = {
	usual = { size = "title", hero = 12, title = "gap.big", sub = 8, first = 18, point = "gap.small", need = 18 },
	close = { size = "heading", hero = 2, title = "gap.small", sub = "gap.small", first = 8, point = 2, need = 8 },
}
local function stackWelcome(v, air)
	local c = v.column
	v.air = air
	v.hero:SetHeight(LOGO + air.hero)
	T.SetFont(v.title, air.size, "bold")
	c:Clear()
	c:Add(v.over)
	c:Add(v.hero)
	c:Add(v.title, { gap = air.title })
	c:Add(v.sub, { gap = air.sub })
	for i, row in ipairs(v.points) do c:Add(row, { gap = i == 1 and air.first or air.point }) end
	c:Add(v.need, { gap = air.need })
	c:Foot(v.go)
	c:Foot(v.skip, { gap = "gap.small" })
end
local function headRoom() return W.UI.HeadRoom and N(W.UI.HeadRoom()) or 0 end
local function buildWelcome(root)
	local v = CreateFrame("Frame", nil, root)
	v:SetAllPoints(root)
	local c = W.Mod("UI.Rider.Trips").Scrolling(v, { scroll = true, foot = true, cue = true, pad = T.MAIN.side })
	local body, soft = c.body, c.soft
	v.column = c
	v.over = CreateFrame("Frame", nil, body) -- (the window's own buttons stand in the top right corner: what stands here starts under them)
	v.over:SetHeight((W.UI.HEAD_ROW or 44) - T.MAIN.side)
	v.hero = CreateFrame("Frame", nil, body)
	v.art = T.Tex(v.hero, "badge", "ARTWORK") -- (2.6.0) the whole logo: its wordmark reads at this size
	v.art:SetSize(LOGO, LOGO)
	v.art:SetPoint("BOTTOM", v.hero, "BOTTOM", 0, 0)
	v.title = T.Text(body, "title", "white", "CENTER", "bold")
	v.sub = T.Text(body, "sub", "quiet", "CENTER", "regular")
	v.points = {}
	for i = 1, 3 do
		v.points[i] = buildSignRow(body, "sub", 14, "medium")
		T.SetIcon(v.points[i].icon, "check")
		v.points[i].icon:SetVertexColor(T.RGB("teal"))
	end
	v.need = T.Card(body, 300, 74, { kind = "plain" })
	local need = T.Column(v.need, { gap = "gap.small" })
	v.need.title = need:Add(T.Text(need.body, "caption", "link", "LEFT", "bold"))
	v.need.lines = {}
	for i = 1, 3 do v.need.lines[i] = need:Add(T.Text(need.body, "caption", "quiet", "LEFT", "regular")) end
	for _, part in ipairs({ v.hero, v.title, v.sub, v.points[1], v.points[2], v.points[3], v.need }) do soft[#soft + 1] = part end
	v.go = T.MainButton(c.foot, "")
	v.skip = T.Pill(c.foot, "", "ghost", 240, 30)
	stackWelcome(v, AIR.usual)
	-- (the window's fold button goes away a moment after this page came: what stood under it moves up on the next frame)
	v:SetScript("OnUpdate", function(self)
		local room = headRoom()
		if self.headRoom == room then return end
		self.headRoom = room
		W.Safe("welcome", Mod.paintWelcome, self)
	end)
	v:Hide()
	return v
end
local function paintWelcome(v)
	local d = told("welcome")
	local moved = T.Changed(v, d, WELCOME_WORDS)
	if moved then
		v.title:SetText(d.title)
		v.sub:SetText(d.sub)
		for i, row in ipairs(v.points) do row.text:SetText(d.points[i]) end
		v.need.title:SetText(d.needTitle)
		for i, line in ipairs(v.need.lines) do line:SetText(d.needs[i]) end
		v.go:Offer(d.go, Mod)
		v.skip:Offer(d.skip, Mod)
	end
	-- (the word on the window's fold button is long in some languages: then the picture starts under the buttons too)
	local wide = N(v:GetWidth()) or 0
	v.headRoom = headRoom()
	local tight = wide > 0 and wide - v.headRoom < (wide + LOGO) / 2 + 4
	showIf(v.over, tight)
	local c, high = v.column, N(v:GetHeight()) or 0
	local function tooLong() return high > 0 and (select(2, c:Layout()) or 0) > high end
	if v.air ~= AIR.usual and (moved or v.fitHigh ~= high or v.fitWide ~= wide or v.fitTight ~= tight or v.fitMark ~= FlowMod.mark) then stackWelcome(v, AIR.usual) end
	v.fitHigh, v.fitWide, v.fitTight, v.fitMark = high, wide, tight, FlowMod.mark
	-- (the long words of French, German ...: the parts stand closer first; what is too long even then scrolls, over the buttons)
	if tooLong() and v.air == AIR.usual then
		stackWelcome(v, AIR.close)
		c:Layout()
	end
	c:Soften()
end
-- [end]

---------------------------------------------------------------------------
-- The same parts for the pages that still place each thing themselves (UI.Driver.Draw, UI.Driver.Mini)
---------------------------------------------------------------------------
D.FuelGauge, D.PaintFuel = buildGauge, paintGauge
D.BuildOpenHeader, D.BuildGoalBar = buildHeader, buildGoal

-- whether a part must be fitted anew though its words are the same: another width, font, theme, look or size of the window, or the mark
-- before the header's words came or went (Mod.mark of Theme.Flow, T.textEpoch: what its measures stand for)
local function refit(part, width)
	local mark, epoch, scale, shift = FlowMod.mark, T.textEpoch, part:GetEffectiveScale(), part.markShift
	if part.fitW == width and part.fitMark == mark and part.fitEpoch == epoch and part.fitScale == scale and part.fitShift == shift then return false end
	part.fitW, part.fitMark, part.fitEpoch, part.fitScale, part.fitShift = width, mark, epoch, scale, shift
	return true
end
-- one part, painted and as wide as asked -> shown, its height. What says the same as last time is not measured or placed again.
local function bring(part, view, paint, width, line)
	local d = part and told(view, line)
	if not d then
		if part then showIf(part, false) end
		return false, 0
	end
	local changed = paint(part, d)
	width = N(width) or SLOT_W
	if refit(part, width) or changed then
		part:SetWidth(width)
		part.fitH = T.FitPart(part, width)
	end
	showIf(part, true)
	return true, part.fitH
end
function D.PaintOpenHeader(card, width) return bring(card, "open", paintHeader, width) end
function D.PaintGoalBar(bar, width) return bring(bar, "goal", paintGoal, width) end

-- v[field], made when it is first needed, at y of the console's page -> the y under it
local function stand(v, field, view, build, paint, y, gap, line)
	if not v[field] and told(view, line) then v[field] = build(v.scroll.content) end
	local shown, h = bring(v[field], view, paint, nil, line)
	if not shown then return y end
	placeAt(v[field], "TOPLEFT", v.scroll.content, PAD, -y)
	return y + h + gap
end
local function drawOpenHeader(v, y)
	if D.SheetOpen and D.SheetOpen() then
		if v.openHeader then showIf(v.openHeader, false) end
	else
		local m, r = v.reachMark, v.reach
		over.line = m and m:IsShown() and m or r and r:IsShown() and r or nil
		local under = stand(v, "openHeader", "open", buildHeader, paintHeader, y, 8, over.line)
		if under > y then
			v.openHeaderTook = under - y
			return under
		end
	end
	-- a sheet hides the header; under "Can riders see you?", opened from it, its place stays: no rider moves when the sheet opens or closes
	if D.ReachSheetUp and D.ReachSheetUp() then return y + (v.openHeaderTook or 0) end
	v.openHeaderTook = nil
	return y
end
local function drawGoalBar(v, y) return stand(v, "goalBar", "goal", buildGoal, paintGoal, y, 10) end
local function drawTenMore(v, y)
	D.TenMoreTick()
	return stand(v, "tenMore", "tenmore", buildTenMore, paintTenMore, y, 8)
end
local function drawPioneerRace(v, y) return stand(v, "pioneerRace", "pioneer", buildPioneer, paintPioneer, y, 8) end

-- (2.6.4, step 02b) The waiting room while open with an empty queue. The page has a line of its own about closing the window
-- (v.closeTip) under its other card: while this card stands, that line is the one inside it. line: the page's words of D.StayLine.
local function drawStayCard(v, y, line)
	showIf(v.empty, false)
	if v.empty.pulse.running then v.empty.pulse:Stop() end
	if v.empty.spinning and v.empty.spinOn then v.empty.spinning:Stop() end
	v.empty.spinOn = false
	local card = v.stayCard
	if card and v.closeTip == card.tip then v.closeTip = card.pageTip end
	if v.closeTip then showIf(v.closeTip, false) end
	y = stand(v, "stayCard", "stay", buildStay, paintStay, y, 14, line)
	card = v.stayCard
	if card and card:IsShown() then
		if not card.hooked then
			card.hooked = true
			card:HookScript("OnHide", function(self) if v.closeTip == self.tip then v.closeTip = self.pageTip end end)
		end
		card.pageTip, v.closeTip = v.closeTip, card.tip
	end
	return y
end

---------------------------------------------------------------------------
-- The console's frames that UI.Driver.Draw paints
---------------------------------------------------------------------------

-- the scrolling middle: Ready to drive, the queue, the crew strip
local function buildMiddle(v)
	-- (round 9 previews) lift 12: the rows sit 3 levels up; Earnings, Messages, Crew... open over the
	-- console at its level + 20, and a higher fade showed through them
	-- (look 2.6, whole rows) snap: the list ends on a whole row, never cut at its bottom edge (Draw.lua drawConsole gives it the rows)
	local sc = T.Scroll(v, { lift = 12, snap = true })
	sc:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(TOP_FIXED + (v.rowExtra or 0)))
	sc:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0) -- (design 2) down to the body's bottom: no bar of its own
	v.scroll = sc
	local c = sc.content

	v.openHeader = buildHeader(c)
	v.goalBar = buildGoal(c)

	-- Ready to drive
	local ready = T.Card(c, SLOT_W, 60, { kind = "alert" })
	ready:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -2)
	ready.title = T.Text(ready, "body", "red", "LEFT", "bold")
	ready.title:SetPoint("TOPLEFT", ready, "TOPLEFT", 14, -8) -- (2.9.1, compact) Draw.lua drawReady, BuildMod.readyTitle
	ready.title:SetPoint("RIGHT", ready, "RIGHT", -14, 0)
	T.Lines(ready.title, 2)
	ready.title:SetText(W.L["Ready to drive?"])
	ready.lines = {}
	ready:Hide()
	v.ready = ready

	-- the queue
	v.qhead = T.Text(c, "body", "white", "LEFT", "bold")
	v.qhead:SetText(W.L["Riders"])
	v.qcount = T.Text(c, "caption", "muted", "LEFT", "regular")
	v.qcount:SetPoint("LEFT", v.qhead, "RIGHT", 8, 0)
	v.qcount:SetWidth(200)
	v.empty = CreateFrame("Frame", nil, c)
	v.empty:SetSize(SLOT_W, 64)
	v.empty.bg = T.Rounded(v.empty, "card", 14, "BACKGROUND", 0)
	T.FlatCard(v.empty, v.empty.bg, FLAT)
	v.empty.pulse = A.Pulse(v.empty, { size = 44, colour = "accent", alpha = 0.35, period = 3, rings = 1, start = false }) -- (playtest) one soft ring every 3 s
	v.empty.pulse.frame:ClearAllPoints()
	v.empty.pulse.frame:SetPoint("CENTER", v.empty, "LEFT", 32, 0)
	v.empty.ring = T.Icon(v.empty, "ring", 26, "accent", "ARTWORK")
	v.empty.ring:SetPoint("CENTER", v.empty, "LEFT", 32, 0)
	v.empty.icon = T.Icon(v.empty, "radar", 24, "glow", "OVERLAY")
	v.empty.icon:SetPoint("CENTER", v.empty, "LEFT", 32, 0)
	v.empty.text = T.Text(v.empty, "body", "white", "LEFT", "medium")
	v.empty.text:SetPoint("TOPLEFT", v.empty, "TOPLEFT", 60, -15)
	v.empty.text:SetPoint("RIGHT", v.empty, "RIGHT", -12, 0)
	v.empty.sub = T.Text(v.empty, "caption", "muted", "LEFT", "regular")
	v.empty.sub:SetPoint("TOPLEFT", v.empty.text, "BOTTOMLEFT", 0, -3)
	v.empty.sub:SetPoint("RIGHT", v.empty, "RIGHT", -12, 0)
	T.Lines(v.empty.sub, 2) -- (Russian: the card has the room)
	v.coach = T.Text(c, "caption", "muted", "LEFT", "regular")
	v.coach:SetText(W.L["Tip: hold a name (or click its Options button) for more."])
	v.coach:SetWidth(SLOT_W)
	-- (2.8.2) the German tip is longer than the slot even at its smallest size: two lines, and Draw steps down by them
	T.Lines(v.coach, 2)
	v.coach:Hide()
	-- (look 2.6) the one card the queue's rows sit in (UI.Driver.Draw sizes it to the rows each draw), made
	-- before the rows so it lies under them; more cards are made on first use when a row jumps the list's bottom
	v.qcards = { CreateFrame("Frame", nil, c) }
	v.qcards[1].bg = T.Rounded(v.qcards[1], "card", 14, "BACKGROUND", 0)
	T.FlatCard(v.qcards[1], v.qcards[1].bg, FLAT)
	v.qcards[1].lines = {}
	v.qcards[1]:Hide()
	v.rows = {} -- built on demand in Draw.lua / Raid.lua when riders enter the queue
	v.more = T.Text(c, "caption", "muted", "CENTER", "medium")
	v.more:SetWidth(SLOT_W)

	-- the crew strip
	v.crewHead = T.Text(c, "body", "white", "LEFT", "bold")
	v.crewHead:SetText(W.L["Crew"])
	v.shards = T.Text(c, "caption", "muted", "RIGHT", "medium")
	v.shards:SetWidth(200)
	v.chips = {}
end

-- one crew chip: role glyph, name, shards, a star on the caster whose turn it is
local function crewChip(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(100, 30)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = T.PillFill(b, "card", 30, "BACKGROUND", 0)
	b.glyph = T.Icon(b, "summon", 14, "glow", "ARTWORK")
	b.glyph:SetPoint("LEFT", b, "LEFT", 10, 0)
	b.name = T.Text(b, "caption", "white", "LEFT", "bold")
	b.name:SetPoint("LEFT", b.glyph, "RIGHT", 6, 0)
	b.count = T.Text(b, "caption", "gold", "LEFT", "bold")
	b.count:SetPoint("LEFT", b.name, "RIGHT", 5, 0)
	b.star = T.Icon(b, "star", 12, "glow", "OVERLAY")
	b.star:SetPoint("RIGHT", b, "RIGHT", -9, 0)
	safeScript(b, "OnEnter", function(self) self.fill:SetColor("hover") end)
	safeScript(b, "OnLeave", function(self) self.fill:SetColor("card") end)
	safeScript(b, "OnClick", function() D.ShowScreen("crew") end)
	T.Tip(b, function(self) local n = self.m and S(self.m.name) return n and W.ShowName(n, "driver", "as") or W.L["Crew"] end, function(self)
		local m = self.m or {}
		local t = m.role == "lock" and W.L["A Warlock in your crew: summons and clicks."] or W.L["A clicker in your crew."]
		if m.role == "lock" and N(m.shards) and m.shards >= 0 then t = t .. " " .. W.Plural(m.shards, "%d Soul Shard.", "%d Soul Shards.") end
		if self.turn then t = t .. " " .. W.L["Summons next."] end
		if m.silent then t = t .. " " .. W.L["Not heard from for a while (no Wuber running, or away)."] end
		if m.app == false then t = t .. " " .. W.L["Your Wuber can't hear theirs: they click by hand and are never treated as a rider."] end
		-- (2.3) this shift's casts and clicks
		local casts, clicks
		if D.CutFor then casts, clicks = D.CutFor(m.key) end
		if casts and D.CutWords then t = t .. "\n" .. W.Lf("This shift: %s.", D.CutWords(casts, clicks)) end
		return t .. "\n" .. W.L["Click: your crew."]
	end)
	return b
end

-- Places · Crew · Messages · Blocked (N) · Earnings · Customers (round 13, I20: Settings is the top bar's
-- gear only; 2.9.2: Places row for Warlock drivers in Simple + Advanced)
local LINKS = W.LWords(function() return {
	{ "places", W.L["Places"], W.L["Where riders are waiting or asking right now, how many drivers are open, and going prices."], "ms_pin" }, -- row
	{ "crew", W.L["Crew"], W.L["Who summons and clicks with you. Add friends or your own other characters."], "summon" },
	{ "messages", W.L["Messages"], W.L["What Wuber whispers to riders (greeting, price, thanks...). Change any of them."], "chat" },
	{ "blocked", W.L["Blocked"], W.L["Players you won't serve, and why. Unblock anyone here."], "lock" },
	{ "earnings", W.L["Earnings"], W.L["Rides, gold and which hours of the day pay best."], "coin" },
	-- round 9 (Y3): everyone who rode with you, your notes and gifts (UI.Driver.Customers)
	{ "customers", W.L["Customers"], W.L["Everyone who rode with you: your notes, gifts and their rides. Search by name."], "note" },
} end)

-- (design round 2, item 11) "Your business": Crew, Messages, Blocked, Earnings, Customers as ONE grouped list
-- (T.RowGroup) at the END of the console's scrolling page, after the riders. The console has no bar of its own at
-- the bottom any more: the window's tab bar sits there. v.links[i] / v.links[name] is the row (a link is a row):
-- .what, :SetLabel(words), .icon, .label, .dot, .badge, .count, .glow (Messages, until it was opened once).
-- "Blocked (2)": the count is in the row's words (UI.Driver.Draw), so .dot and .badge stay hidden.
local function buildBusiness(v)
	local c = v.scroll.content
	local g = T.FlatCard(T.RowGroup(c, SLOT_W), nil, FLAT)
	g:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -40)
	v.business = g
	v.businessHead = T.RowHeading(c, W.L["Your business"], g)
	v.links = {}
	for i, l in ipairs(LINKS) do
		local rowOpts = { title = l[2], icon = l[4], right = l[1] == "places" and "value" or "chevron",
			chevron = l[1] == "places" or nil, value = l[1] == "places" and "" or nil, tip = { body = l[3] },
			onClick = function(row) D.ShowScreen(row.what) end }
		local b = g:Row(rowOpts)
		b.what = l[1]
		b.label = b.title
		b.badge = T.Text(b.lead, "caption", "ink", "CENTER", "bold")
		b.dot = T.Circle(b.lead, 14, "red", "ARTWORK")
		b.dot:SetPoint("CENTER", b.lead, "TOPRIGHT", -2, -2)
		b.badge:SetPoint("CENTER", b.dot, "CENTER", 0, 0)
		b.dot:Hide()
		b.badge:Hide()
		function b.SetLabel(self, t) self:SetTitle(t) end
		if l[1] == "messages" then
			-- (round 9, S5) until the driver has opened Messages once: a small dot at the icon's
			-- corner that breathes (alpha only, never Scale).
			b.glow = T.Circle(b.lead, 7, "accent", "OVERLAY")
			b.glow:SetPoint("CENTER", b.lead, "TOPRIGHT", -3, -3)
			b.glow:SetAlpha(0)
			local t0 = 0
			safeScript(b, "OnUpdate", function(self, el)
				local db = W.db
				if type(db) == "table" and db.msgSeen then
					self.glow:Hide()
					self:SetScript("OnUpdate", nil)
					return
				end
				t0 = t0 + (el or 0)
				self.glow:SetAlpha(0.55 + 0.45 * (0.5 + 0.5 * math.sin(t0 * 3)))
			end)
		end
		v.links[l[1]] = b
		v.links[i] = b
	end
	g:Layout()
	if type(D.EnsurePlacesPill) == "function" then D.EnsurePlacesPill(v) end
end

local function buildConsole(root)
	local v = CreateFrame("Frame", nil, root)
	v:SetAllPoints(root)
	-- everything above the scroll hangs from v.up, which starts under the window's buttons (and under the Sell/Raid
	-- switch when that has to be a row of its own: D.PlaceModeBar)
	v.up = CreateFrame("Frame", nil, v)
	v.up:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(W.UI.HEAD_ROW or 44))
	v.up:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -(W.UI.HEAD_ROW or 44))
	v.up:SetHeight(TOP_FIXED)
	v.hdr = 0
	buildModeBar(v)
	buildStatus(v)
	ConsoleMod.buildSlot(v)
	ConsoleMod.buildControls(v)
	buildMiddle(v)
	buildBusiness(v)
	v:Hide()
	return v
end

-- Another addon drives (a third-party provider, or the old 1.x summoning addon): its requests,
-- and the retire card for the old addon (UI_Drive.lua's D.screens.retire builds the card)
local function buildProvider(root)
	local v = CreateFrame("Frame", nil, root)
	v:SetAllPoints(root)
	local glyph = T.Icon(v, "summon", 26, "accent", "ARTWORK")
	glyph:SetPoint("TOPLEFT", v, "TOPLEFT", 16, -16)
	v.title = T.Text(v, "heading", "white", "LEFT", "bold")
	v.title:SetPoint("LEFT", glyph, "RIGHT", 10, 0)
	v.title:SetWidth(290)
	v.sub = T.Text(v, "caption", "quiet", "LEFT", "regular")
	v.sub:SetPoint("TOPLEFT", v, "TOPLEFT", 16, -50)
	v.sub:SetWidth(328)
	T.Lines(v.sub, 2) -- (2.4 fix round, HUNT-140) a long addon name wraps onto a second line, the words are never cut
	v.top = 82
	v.head = T.Text(v, "body", "white", "LEFT", "bold")
	v.head:SetText(W.L["Wuber requests"])
	v.empty = T.Text(v, "sub", "quiet", "CENTER", "regular")
	v.empty:SetText(W.L["No Wuber requests yet"])
	v.empty:SetWidth(SLOT_W)
	v.cards = {}
	v:Hide()
	return v
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.buildConsole = buildConsole
Mod.buildGauge, Mod.paintGauge, Mod.HeroFill = buildGauge, paintGauge, D.HeroFill
Mod.buildProvider = buildProvider
Mod.buildWelcome = buildWelcome
Mod.crewChip = crewChip
Mod.drawOpenHeader = drawOpenHeader
Mod.drawGoalBar = drawGoalBar
Mod.drawPioneerRace = drawPioneerRace
Mod.drawStayCard = drawStayCard
Mod.drawTenMore = drawTenMore
Mod.FLAT = FLAT
Mod.HERO = HERO
Mod.paintWelcome = paintWelcome

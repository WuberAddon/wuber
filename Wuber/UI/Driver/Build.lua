-- Module: UI.Driver.Build
-- Purpose: The fuel gauge and the open header, built and painted. Building the console: middle list (the queue's card, v.qcards), crew chips,
--   (2.6.0 look) its cards flat (FLAT, T.FlatCard: see-through on the window's art, a 1 px "line" edge; Mod.FLAT for UI.Driver.Draw),
--   the "Your business" list (v.business, v.links: the five pages as rows at the end of the page),
--   welcome and provider views. (The status line and the mode bar: UI.Driver.State. The big button's place, Skip and the controls:
--   UI.Driver.Console.)
--   (3.0) Mod.Data({ view = ... }, out) and Mod.Acts: what these parts say and do, as plain data and named actions (their list stands
--   at [data]). They become blocks of the page "drive" (UI.Block; T.Column's Blocks("drive", ids)): "open" the header, "goal", "tenmore",
--   "stay" the waiting room, "firstshift", "pioneer". The page only says where they stand.
-- API: D.FuelGauge, D.FuelInfo, D.PaintFuel, D.HeroFill, D.HERO_LOOK, D.BuildOpenHeader, D.OpenHeaderState, D.PaintOpenHeader,
--   D.GoalCopper, D.SetGoalCopper, D.CycleGoalCopper, D.ShiftGoalState, D.ShiftGoalText, D.BuildGoalBar, D.PaintGoalBar, Mod.Data, Mod.Acts
-- Internals: buildConsole, buildProvider, buildWelcome, crewChip, drawOpenHeader, paintWelcome, FLAT, HERO
-- Uses: UI.Driver.State, UI.Driver.Rows
-- Later: UI.Driver.Console (buildSlot, buildControls, D.Refresh, D.ShowScreen, D.WrapLines, D.SheetOpen), UI.Driver.Raid (D.RaidSummoners),
--   UI.Driver.Reach (D.ReachSheetUp)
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
local ensureDrawHooks, placeAt, setShown = StateMod.ensureDrawHooks, StateMod.placeAt, StateMod.setShown
local textW = RowsMod.textW
local T = W.Theme
local A = T.Animate
local Try = T.Try

local DR = W.Drive

local D = W.Driver
local CRYSTAL_GAP = 5 -- (arcane fx) clear space between the shard count and its crystal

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
	function Fill:Paint(lit)
		lit = math.max(0, math.min(1, N(lit) or 1))
		if self.lit == lit then return end
		self.lit = lit
		local w, h, r = self.w, self.h, self.r
		local xs = { 0, r / w, 1 - r / w, 1 }
		local ys = { 0, r / h, 1 - r / h, 1 }
		local function violet(x) return lit * (0.95 - 0.78 * x) end -- across: lit to dim
		local function night(y) return 0.6 * y end                    -- down: clear to dark
		for k, t in pairs(self.violet.parts) do
			ramp(t, "HORIZONTAL", "accent", violet(xs[COL[k]]), violet(xs[COL[k] + 1]))
		end
		for k, t in pairs(self.night.parts) do
			ramp(t, "VERTICAL", "card", night(ys[ROW[k] + 1]), night(ys[ROW[k]]))
		end
	end
	function Fill:SetShown(on)
		self.violet:SetShown(on)
		self.night:SetShown(on)
	end
	function D.HeroFill(frame, w, h, radius, sub)
		sub = sub or 1
		local f = setmetatable({ w = w, h = h, r = radius or 16 }, Fill)
		f.violet = T.NineSlice(frame, "rounded", f.r, 0.25, "BACKGROUND", sub)
		f.night = T.NineSlice(frame, "rounded", f.r, 0.25, "BACKGROUND", sub + 1)
		f.parts = f.violet.parts -- (marks it a slice for the button's skin)
		f:Paint(1)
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
--   "open"      kind ("open" | "crew" | "oncall"), tone ("good" | "bad" | "waiting"), title, sub, invite and find (offers)
--   "goal"      title ("Tonight: 5g"), value ("3g 20s of 5g"), share (0 .. 1), reached, goal and earned (copper), tipTitle
--   "tenmore"   mode ("offer" | "counting" | "done"), text, again (an offer), close (an offer)
--   "stay"      text (the waiting room's first sentence), more (the lines under it, or nil), tip (the window may be closed)
--   "shift"     title, count ("2 of 5"), done (how many), next (the id of the first one that is not done), rows { { id, text, done, now } }
--   "pioneer"   text, sub, share (0 .. 1), close (an offer)
--   "welcome"   kind ("lock" | "other"), title, sub, points { words }, needTitle, needs { words }, go and skip (offers; no skip:
--               nil), nudge ({ text, show, close }, or nil)
-- arg.now: the clock, for "tenmore" (left out: now). The offers are in the words of UI.Act: Mod.Acts below.
local OFFERS = {} -- one table for each button: filled again, never made again
local function offer(id, act, label, tip, tipTitle, off)
	local o = OFFERS[id] or {}
	OFFERS[id] = o
	o.act, o.label, o.tip, o.tipTitle, o.off = act, label, tip, tipTitle, off
	return o
end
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
local function openData(out)
	if not IsOpen() or RaidMode() or D.Role() ~= "driver" then return nil end
	if D.SheetOpen and D.SheetOpen() then return nil end
	local reason = dr("AutoPauseReason")
	if reason == "crew" then
		out.kind, out.tone, out.title, out.sub = "crew", "bad", W.L["RIDERS CANNOT SEE YOU: crew not complete."], nil
		out.invite = offer("invite", "invite", W.L["Invite my crew"], W.L["Fills in /invite for each saved crew member not in your group yet."])
		out.find = offer("find", "find", W.L["Find clickers"], W.L["Open the Clickers tab to find players who offered to click."])
		return out
	end
	if IsPaused() or reason ~= nil then return nil end
	if dr("CrewOnCall") == true then
		out.kind, out.tone, out.title, out.sub, out.find = "oncall", "waiting", W.L["RIDERS SEE YOU AS BUSY: crew on call"], nil, nil
		out.invite = offer("invite", "invite", W.L["Invite my crew"], W.L["Fills in /invite for each saved crew member not in your group yet."])
		return out
	end
	if dr("CrewParked") == true or dr("LastRide") == true then return nil end
	if not IsWarlock() and #List("Summoners") == 0 then return nil end
	local BZ = W.BusyZones
	local s = type(BZ) == "table" and call(BZ.Summary, "asking") or nil -- (the asking count is all this header shows)
	local asking = math.floor(type(s) == "table" and N(s.asking) or 0)
	out.kind, out.tone, out.invite, out.find = "open", "good", nil, nil
	out.title = W.Lf("YOU ARE OPEN in %s for %s", W.PlaceLabel(Dest()), money(LivePrice())) -- (status truth) not "riders see you": unknown here
	out.sub = asking >= 1 and W.Plural(asking, "%d rider asked for a ride in the last 10 minutes", "%d riders asked for a ride in the last 10 minutes") or nil
	return out
end
D.OpenHeaderState = function(out) return openData(out or {}) end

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
	out.leftText = W.Lf("Tonight: %s", money(goal))
	local goalRowReached = W.L["Goal reached"]
	out.rightText = reached and goalRowReached or W.Lf("%s of %s", earned > 0 and money(earned) or "0g", money(goal))
	return out
end

function D.ShiftGoalText(sum)
	local st = D.ShiftGoalState(sum, true)
	if not st then return nil, false end
	return st.rightText, st.reached
end

-- something on the page waits for the driver: a rider, a card about one, an invitation
local function busyNow()
	local unpaid = dr("LeftUnpaidList")
	if type(unpaid) == "table" and #unpaid > 0 then return true end
	local left = dr("LeftEarlyList")
	if type(left) == "table" and #left > 0 then return true end
	if type(DR.scrollAbuse) == "table" then
		for _, a in pairs(DR.scrollAbuse) do
			if type(a) == "table" and not a.dismissed then return true end
		end
	end
	if type(DR.customers) == "table" and next(DR.customers) ~= nil then return true end
	if type(W.CommunityInvite) == "function" and W.CommunityInvite() ~= nil then return true end
	return false
end


local PIONEER_TARGET = 420
local function pioneerRaceText()
	if D.Role() ~= "driver" then return nil end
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

-- Closed and never set up: "Sell summons with Wuber" (a Warlock), "Run a summoning service"
-- (any other class: a Warlock friend or your own Warlock casts)
local WELCOME = W.LWords(function() return {
	lock = {
		title = W.L["Sell summons with Wuber"],
		sub = W.L["Riders find you on the map and in chat. Wuber invites them, whispers and reads the trade: you press one big button."],
		points = { W.L["You set your own price (50s or more)"], W.L["Drive with friends or multibox"], W.L["Nothing goes in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off)"] },
	},
	other = {
		title = W.L["Run a summoning service"],
		sub = W.L["Any class can run it: a Warlock friend or your own Warlock casts, you invite riders, set the price and press one big button."],
		points = { W.L["A Warlock friend or your own Warlock summons"], W.L["Riders pay the Warlock who summons them"], W.L["Raid summons at no charge for your own raid too"] },
	},
} end)

-- "Start your own service?": a Warlock who clicked 25 portals for others and never drove, until it is put away
local function ownServiceNudgeShown()
	if not IsWarlock() then return false end
	local ch = Char()
	if not ch or ch.ownServiceNudged == true then return false end
	if IsOpen() or ch.drive == true or ch.wizard == true then return false end
	if type(ch.rank) == "table" and (N(ch.rank.n) or 0) > 0 then return false end
	local life = dr("Stats")
	if type(life) == "table" and (N(life.rides) or 0) > 0 then return false end
	local clicks = type(W.ClickTotal) == "function" and (N(call(W.ClickTotal)) or 0) or 0
	return clicks >= 25
end


local function fuelData(out)
	local n, colour, tip, share = D.FuelInfo()
	out.count, out.colour, out.tip, out.share, out.low = n, colour, tip, share, colour == "red"
	out.words = n and W.Plural(n, "%d shard", "%d shards") or ""
	return out
end

local function goalData(out)
	if RaidMode() or D.Role() ~= "driver" then return nil end
	local st = D.ShiftGoalState(nil, nil, out)
	if not st then return nil end
	out.title, out.value, out.share, out.tipTitle = st.leftText, st.rightText, st.fraction, W.L["Tonight's goal"]
	return out
end

local function tenMoreData(out, at)
	local info = D.TenMoreInfo(at)
	if not info then return nil end
	out.mode, out.again, out.close = info.mode, nil, nil
	if info.mode == "offer" then
		out.text = W.Lf("Busy hour in %d min", info.mins or 15)
		out.again = offer("tenMore", "tenMore", W.L["Just 10 more minutes"])
	elseif info.mode == "counting" then
		out.text = W.Lf("Staying %d:%02d", math.floor(info.left / 60), info.left % 60)
	else
		local rides, copper = N(info.rides) or 0, N(info.copper) or 0
		if rides > 0 then
			out.text = W.Plural(rides, "In those ten minutes: %d rider, %s. Another ten?", "In those ten minutes: %d riders, %s. Another ten?", copper > 0 and money(copper) or "0c")
		else
			out.text = W.L["Nobody this time. Thanks for staying."]
		end
		out.again = offer("another", "tenMore", W.L["Another ten"])
		out.close = offer("stop", "stop", W.L["Close"])
	end
	return out
end

-- (2.6.4, step 02b) The waiting room, while the driver is open and nobody is there. (2.5.1) A hosting driver may close the window:
-- the big button stays on screen and keeps hosting, unless "Big button on screen" is "Only in Wuber".
local function stayData(out)
	if #StateMod.Queue() > 0 then return nil end
	local all = D.StayLine(false)
	if not all then return nil end
	local first, more = all:match("^(.-)\n\n(.+)$")
	out.text, out.more = first or all, more and more:gsub("\n\n", "\n") or nil
	local db = W.db and W.db.drive
	local b = type(db) == "table" and type(db.button) == "table" and db.button or nil
	out.tip = b and b.shown == false and W.L["Keep this window open to summon. The big button is set to show only in Wuber."]
		or W.L["You can close this window. The big button stays on screen and keeps hosting."]
	return out
end

-- (2.6.4) The five ticks of a driver whom nobody has paid yet
local function ticksData(ticks, out)
	if type(ticks) ~= "table" or #ticks == 0 then return nil end
	out.title, out.done, out.next = W.L["Your first shift"], 0, nil
	local rows = out.rows or {}
	out.rows = rows
	for i, tk in ipairs(ticks) do
		local row = rows[i] or {}
		rows[i] = row
		row.id, row.text, row.done = tk.id or i, S(tk.label) or "", tk.done == true
		if row.done then out.done = out.done + 1 elseif not out.next then out.next = row.id end
		row.now = out.next == row.id
	end
	for i = #rows, #ticks + 1, -1 do rows[i] = nil end
	out.count = W.Lf("%s of %s", out.done, #ticks)
	return out
end
local function shiftData(out)
	if RaidMode() or D.Role() ~= "driver" then return nil end
	return ticksData(dr("FirstShiftTicks"), out)
end

local function pioneerData(out)
	local first, second, share = pioneerRaceText()
	if not first then return nil end
	out.text, out.sub, out.share = first, second, share
	out.close = offer("hidePioneer", "hidePioneer", W.L["Close"], W.L["Hide this Pioneer Driver progress line for this character."])
	return out
end

local function welcomeData(out)
	local lock = IsWarlock() and true or false
	local w = lock and WELCOME.lock or WELCOME.other
	out.kind, out.title, out.sub = lock and "lock" or "other", w.title, w.sub
	out.points = lines(out.points, w.points[1], w.points[2], w.points[3])
	out.needTitle = W.L["What you need"]
	out.needs = lines(out.needs, W.L["A Warlock of level 20+ who knows the summoning spell"], W.L["Two clickers in the group"], W.L["A price"])
	out.go = offer("setup", "setup", W.L["Set up driving"], lock
		and W.L["Three short steps: who summons with you, your crew, then a quick check. No commands to type."]
		or W.L["Three short steps: whose Warlock summons, your crew, then who casts. No commands to type."])
	out.skip = nil
	if not lock then
		out.skip = offer("skip", "helpOnly", W.L["Just help a friend's summons"],
			W.L["Any class can click a Warlock's portal. When a friend adds you to their crew, a card asks you to say yes; then Wuber calls you when it's time to click."])
	elseif type(W.Advanced) == "function" and W.Advanced() then
		out.skip = offer("skip", "console", W.L["Just open the console"],
			W.L["Skip the setup. Open needs two others in your group: set up your crew any time from Crew."])
	end
	if lock and ownServiceNudgeShown() then
		local n = out.nudgeKept or {}
		out.nudgeKept, out.nudge = n, n
		n.text = W.L["You know the job. Start your own service?"]
		n.show = offer("nudgeShow", "nudgeShow", W.L["Show me"])
		n.close = offer("nudgeClose", "nudgeClose", W.L["Close"])
	else
		out.nudge = nil
	end
	return out
end

local VIEWS = {
	fuel = fuelData, open = openData, goal = goalData, tenmore = tenMoreData, stay = stayData,
	shift = shiftData, pioneer = pioneerData, welcome = welcomeData,
}
function Mod.Data(arg, out)
	local view = VIEWS[type(arg) == "table" and arg.view or arg]
	if not view then return nil end
	return view(out or {}, type(arg) == "table" and N(arg.now) or nil)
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
	-- the next missing crew member's /invite in the chat box, for the player to send
	invite = function()
		dr("InviteMissingCrew")
		return true
	end,
	-- the Clickers tab, also from the mini console while the window is closed
	find = function()
		local UI = W.UI
		if not UI.IsShown() then
			local may, why = UI.MayOpen("mini")
			if not may then
				toast(why == "cinematic" and W.L["Not during a cinematic."] or W.L["Not in combat."], "warn")
				return false, why or "combat"
			end
		end
		call(UI.Show, "Clickers")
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
	hidePioneer = function()
		local ok, why = keep("pioneerRaceHidden", true)
		redraw()
		return ok, why
	end,
	setup = function()
		D.ShowScreen("wizard")
		return true
	end,
	console = function()
		local ok, why = keep("welcomed", true)
		D.Refresh()
		return ok, why
	end,
	helpOnly = function()
		toast(W.L["When a Warlock adds you to their crew, a card asks you to say yes"], "info")
		return true
	end,
	nudgeClose = function()
		local ok, why = keep("ownServiceNudged", true)
		redraw()
		return ok, why
	end,
	nudgeShow = function()
		local ok, why = keep("ownServiceNudged", true)
		keep("welcomed", false)
		redraw()
		return ok, why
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
-- (the drawing below already asks the data half and runs its acts; it moves in here piece by piece)
-- [end]

-- (2.3; design 1 J, 2.6.0) The fuel gauge: the Soul Shard count and the soul shard picture (Media/soulshard, the
-- maintainer's design C, still at every effects setting): "12" and the shard, white (red when it warns). The picture is
-- the label, so no word "shards" stands in the strip; the tooltip has the words ("12 shards", "1 shard"), and so do
-- the strip's words when the picture cannot be made. D.PaintFuel sets them; g:SetShards(words, colour, count) fits the
-- gauge's width to what it shows (g.w is that width), so a row's layout reads the real room. w, h and px are the first
-- size and the type size, a T.SIZE name (the mini console passes "caption" too: nothing is smaller).
function D.FuelGauge(parent, w, h, px)
	local g = CreateFrame("Frame", nil, parent)
	g:SetSize(w, h)
	g.w = w
	g.num = T.Text(g, px or "caption", "white", "CENTER", "medium", "OVERLAY")
	g.num:SetPoint("LEFT", g, "LEFT", 0, 0)
	g.num:SetWidth(w)
	g.num:SetText("")
	g.ch = h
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
		if text ~= "" and T.poppins == false and type(T.FitWidth) == "function" then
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
	-- g:SetCrystal(on): the soul shard picture as the gauge's label, a plain texture made on first use. It does not need
	-- W.FX and never turns. If it cannot be made (no texture), the gauge keeps its words. Call it before SetShards, which
	-- makes the room.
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
	-- the one tooltip of the gauge (never a second): the count in words as its title, the translated count words
	-- D.PaintFuel puts on the strip when there is no picture ("12 shards"), then what the count is made of
	local function shardTip() return W.L["Soul Shards"] end -- (a tooltip's title: the kind the text fit coverage counts as self-sizing)
	T.Tip(g, function()
		local words = g.shardText
		return type(words) == "string" and words ~= "" and words or shardTip()
	end, function()
		local _, _, tip = D.FuelInfo()
		return tip
	end)
	return g
end

function D.PaintFuel(g)
	if type(g) ~= "table" or not g.num then return end
	ensureDrawHooks()
	local n, colour = D.FuelInfo()
	local crystal = n ~= nil
	local words = n and W.Plural(n, "%d shard", "%d shards") or ""
	local numColour = colour == "red" and "red" or "white"
	local count = n and tostring(n) or nil
	local gColour = n and colour or "off"
	if g.wuberFuelEpoch == StateMod.drawEpoch and g.wuberFuelCrystal == crystal
		and g.wuberFuelCrystalOn == g.crystalOn
		and g.shardText == words and g.shardColour == numColour and g.shardCount == count
		and g.colour == gColour then
		return
	end
	-- (2.6.0) the soul shard picture is the count's label, in every state (open, paused, fighting, any role) and at every
	-- effects setting: the number and the picture, no word "shards" in the strip. The words ("12 shards") are the gauge's
	-- tooltip, and the strip's text when the picture cannot be made. An unknown count shows nothing.
	if type(g.SetCrystal) == "function" then g:SetCrystal(crystal) end
	-- the count white; red only when it warns
	g:SetShards(words, numColour, count)
	g.colour = gColour
	g.wuberFuelEpoch = StateMod.drawEpoch
	g.wuberFuelCrystal = crystal
	g.wuberFuelCrystalOn = g.crystalOn
end

-- Open state header: full-width card showing YOU ARE OPEN, RIDERS CANNOT SEE YOU, or RIDERS SEE YOU AS BUSY.
function D.BuildOpenHeader(parent, width)
	local w = width or SLOT_W
	local card = T.Card(parent, w, 40, { colour = "card", radius = 14, shadow = false, border = "line" })
	card.title = T.Text(card, "heading", "white", "LEFT", "bold")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
	card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
	card.title.wuberMin = T.SIZE.caption
	card.sub = T.Text(card, "caption", "muted", "LEFT", "regular")
	card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
	card.sub:SetPoint("TOPRIGHT", card.title, "BOTTOMRIGHT", 0, -4)
	T.Lines(card.sub, 2)
	if T.poppins == false then
		card.sub.wuberLines = 2
		Try(card.sub, "SetWordWrap", true)
		card.sub.wuberWrapped = true
	end
	local maxBtnW = math.floor((w - 24 - 8) / 2)
	card.invite = T.Pill(card, W.L["Invite my crew"], "primary", 132, 26)
	T.Box(card.invite.label, card.invite, { min = 100, max = maxBtnW, pad = 22, flow = true })
	safeScript(card.invite, "OnClick", function() W.UI.Act(Mod, "invite") end)
	T.Tip(card.invite, W.L["Invite my crew"], W.L["Fills in /invite for each saved crew member not in your group yet."])
	card.find = T.Pill(card, W.L["Find clickers"], "dark", 120, 26)
	T.Box(card.find.label, card.find, { min = 96, max = maxBtnW, pad = 22, flow = true })
	safeScript(card.find, "OnClick", function() W.UI.Act(Mod, "find") end)
	T.Tip(card.find, W.L["Find clickers"], W.L["Open the Clickers tab to find players who offered to click."])
	card.invite:Hide()
	card.find:Hide()
	card.sub:Hide()
	card:Hide()
	return card
end

local TONES = { good = "coupon", waiting = "danger1", bad = "bad" }
local headerNow = {}
function D.PaintOpenHeader(card, width, small)
	if not card then return false, 0 end
	local spec = D.OpenHeaderState(headerNow)
	if not spec then
		card.wuberOpenSig = nil
		card:Hide()
		return false, 0
	end
	local w = width or SLOT_W
	local sig = tostring(spec.kind) .. "|" .. tostring(spec.title) .. "|" .. tostring(spec.sub or "") .. "|"
		.. tostring(spec.tone) .. "|" .. (spec.invite and "1" or "0") .. "|"
		.. (spec.find and "1" or "0") .. "|" .. tostring(w) .. "|" .. (small and "1" or "0") .. "|"
		.. tostring(card.markShift or 0) .. "|" .. tostring(card.markTone or "")
	if card.wuberOpenSig == sig and card.wuberOpenH and card:IsShown() then
		return true, card.wuberOpenH
	end
	card:SetWidth(w)
	if card.border and card.border.SetColor then card.border:SetColor(TONES[spec.tone]) end
	local oneLine = spec.kind ~= "open"
	local slimOpen = spec.kind == "open" and not small and not spec.sub
	if T and T.SetFont then
		local titleFont = oneLine and "heading" or (slimOpen and "caption" or (small and "sub" or "body"))
		pcall(T.SetFont, card.title, titleFont, "bold")
	end
	if not oneLine or T.poppins == false then
		D.WrapLines(card.title, 2)
	else
		T.Lines(card.title, 1)
		card.title.wuberLines = nil
		pcall(card.title.SetWordWrap, card.title, false)
	end
	card.title.wuberMin = T.SIZE.caption
	card.title:SetWidth(math.max(40, w - 24))
	card.title:ClearAllPoints()
	local padY = slimOpen and 2 or ((spec.kind == "open" and not spec.sub) and 4 or 8)
	local shift = card.markShift or 0 -- (Reach.lua: room for its mark before the words; the width stays, so the lines and the height do)
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 12 + shift, -padY)
	card.title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12 + shift, -padY)
	card.title:SetText(spec.title)
	card.title:SetTextColor(T.RGB(spec.kind == "open" and card.markTone or TONES[spec.tone])) -- (no green words beside a red or amber mark)
	if T.Fit then pcall(T.Fit, card.title) end
	local titleH = math.max(oneLine and 18 or 14, math.ceil(N(T.Try(card.title, "GetStringHeight")) or (oneLine and 18 or 14)))
	local hy = padY + titleH
	if spec.sub then
		card.sub:SetWidth(math.max(40, w - 24))
		card.sub:SetText(spec.sub)
		if T.Fit then pcall(T.Fit, card.sub) end
		setShown(card.sub, true)
		local subH = math.max(14, math.ceil(N(T.Try(card.sub, "GetStringHeight")) or 14))
		hy = hy + 4 + subH
	else
		card.sub:SetText("")
		card.sub:Hide()
	end
	setShown(card.invite, spec.invite ~= nil)
	setShown(card.find, spec.find ~= nil)
	if spec.invite or spec.find then
		hy = hy + 8
		local bx = 12
		if spec.invite then
			card.invite:ClearAllPoints()
			card.invite:SetPoint("TOPLEFT", card, "TOPLEFT", bx, -hy)
			bx = bx + (N(card.invite:GetWidth()) or 132) + 8
		end
		if spec.find then
			local fw = N(card.find:GetWidth()) or 120
			if spec.invite and bx + fw > w - 12 then
				bx = 12
				hy = hy + 30
			end
			card.find:ClearAllPoints()
			card.find:SetPoint("TOPLEFT", card, "TOPLEFT", bx, -hy)
		end
		hy = hy + 26
	end
	hy = hy + padY
	card:SetHeight(hy)
	card.wuberOpenSig, card.wuberOpenH = sig, hy
	setShown(card, true)
	return true, hy
end

local function drawOpenHeader(v, y)
	local card = v.openHeader
	if not card then return y end
	local shown, h = D.PaintOpenHeader(card, SLOT_W)
	if not shown then
		-- a sheet hides the header; under "Can riders see you?", opened from it, its place stays: no rider moves when the sheet opens or closes
		if D.ReachSheetUp and D.ReachSheetUp() then return y + (v.openHeaderTook or 0) end
		v.openHeaderTook = nil
		return y
	end
	placeAt(card, "TOPLEFT", v.scroll.content, PAD, -y)
	v.openHeaderTook = h + (h <= 22 and 4 or 8)
	return y + v.openHeaderTook
end

-- the scrolling middle: Ready to drive, the queue, the crew strip, the community card
local function buildMiddle(v)
	-- (round 9 previews) lift 12: the rows sit 3 levels up; Earnings, Messages, Crew... open over the
	-- console at its level + 20, and a higher fade showed through them
	-- (look 2.6, whole rows) snap: the list ends on a whole row, never cut at its bottom edge (Draw.lua drawConsole gives it the rows)
	local sc = T.Scroll(v, { lift = 12, snap = true })
	sc:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(TOP_FIXED + (v.rowExtra or 0)))
	sc:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 0, 0) -- (design 2) down to the body's bottom: no bar of its own
	v.scroll = sc
	local c = sc.content

	v.openHeader = D.BuildOpenHeader(c, SLOT_W)
	v.goalBar = D.BuildGoalBar(c, SLOT_W)

	-- Ready to drive
	local ready = T.Card(c, SLOT_W, 60, { colour = "card", radius = 14, shadow = false, border = "red" })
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
	v.coach = T.Text(c, "caption", "muted", "LEFT", "regular")
	v.coach:SetText(W.L["Tip: hold a name (or tap its Options button) for more."])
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
		local t = m.role == "lock" and W.L["A Warlock in your crew: summons and clicks."] or W.L["A helper in your crew: clicks the portal."]
		if m.role == "lock" and N(m.shards) and m.shards >= 0 then t = t .. " " .. W.Plural(m.shards, "%d Soul Shard.", "%d Soul Shards.") end
		if self.turn then t = t .. " " .. W.L["Casts the next summon."] end
		if m.silent then t = t .. " " .. W.L["Not heard from for a while (no Wuber running, or away)."] end
		if m.app == false then t = t .. " " .. W.L["Doesn't have Wuber: never treated as a rider."] end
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
	-- (playtest) Simple mode: ONE row for the advert line (the rest of Messages stays Advanced); it opens Messages on the advert
	{ "advert", W.L["My advert line"], W.L["The public line the Advertise button posts. Change its words here."], "chat" },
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
			onClick = function(row)
				if row.what == "advert" then D.ShowScreen("messages", "advert") else D.ShowScreen(row.what) end
			end }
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

local function buildWelcome(root)
	local v = CreateFrame("Frame", nil, root)
	v:SetAllPoints(root)
	-- (2.9.0) a living skin paints the page's header round the logo, down to the first words (FX.Living.Motion 12c)
	local FXM = W.FX and W.FX.Motion
	if FXM and type(FXM.ArtSpot) == "function" then FXM.ArtSpot("drive_head", v, { band = "top", pockets = 2, gap = 14 }) end
	v.nudge = T.Card(v, 352, 42, { colour = { 0.14, 0.12, 0.24, 0.95 }, radius = 12, border = "gold" })
	v.nudge:SetPoint("TOP", v, "TOP", 0, -46)
	v.nudge.close = T.RoundButton(v.nudge, "close", 20, "raised")
	v.nudge.close:SetPoint("TOPRIGHT", v.nudge, "TOPRIGHT", -8, -8)
	safeScript(v.nudge.close, "OnClick", function() W.UI.Act(Mod, "nudgeClose") end)
	T.Tip(v.nudge.close, W.L["Close"], W.L["Close"])
	v.nudge.showMe = T.Pill(v.nudge, W.L["Show me"], "primary", 84, 24)
	v.nudge.showMe:SetPoint("RIGHT", v.nudge.close, "LEFT", -6, 0)
	safeScript(v.nudge.showMe, "OnClick", function() W.UI.Act(Mod, "nudgeShow") end)
	v.nudge.text = T.Para(v.nudge, "caption", "white", 182, "medium")
	v.nudge.text:SetPoint("TOPLEFT", v.nudge, "TOPLEFT", 12, -6)
	v.nudge:Hide()
	v.art = T.Tex(v, "badge", "ARTWORK") -- (2.6.0) the whole logo (its wordmark reads at 132 px), not the small portal
	v.art:SetSize(88, 88)
	v.art:SetPoint("TOP", v, "TOP", 0, -28)
	v.title = T.Text(v, "title", "white", "CENTER", "bold")
	v.title:SetPoint("TOP", v.art, "BOTTOM", 0, -12)
	v.title:SetWidth(356)
	T.FitOrWrap(v.title)
	v.sub = T.Para(v, "sub", "muted", 328)
	v.sub:SetJustifyH("CENTER")
	v.sub:SetPoint("TOP", v.title, "BOTTOM", 0, -6)
	v.points = {}
	for i = 1, 3 do
		local icon = T.Icon(v, "check", 14, "glow", "OVERLAY")
		local t = T.Para(v, "sub", "white", 308, "medium") -- wraps: the longest point (the auto-reply exception) takes more lines
		-- (2.9.0) even gaps: the guess of a row's lines takes no 7% slack, so a line that fits in the addon's own font
		-- (Inter) gets no empty second line under it; a line the game finds cut still gets its line (T.ParaFit)
		t.paraSlack = 1
		t:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 0)
		v.points[i] = { icon = icon, text = t }
	end
	v.need = T.Card(v, 336, 74, { colour = { 0.11, 0.10, 0.20, 0.9 }, radius = 12, border = "edge" })
	v.need.title = T.Para(v.need, "caption", "glow", 312, "bold")
	v.need.title:SetPoint("TOPLEFT", v.need, "TOPLEFT", 12, -8)
	v.need.title:SetPara(W.L["What you need"])
	v.need.lines = {
		T.Para(v.need, "caption", "muted", 312),
		T.Para(v.need, "caption", "muted", 312),
		T.Para(v.need, "caption", "muted", 312),
	}
	for _, l in ipairs(v.need.lines) do l.paraSlack = 1 end -- (2.9.0) even gaps, as the points above
	-- (Design 2) the main button's place; the link under it ("Just open the console") takes the 12 under the page's foot
	v.go = T.MainButton(v, W.L["Set up driving"], { foot = T.MAIN.foot + 30 + 6 })
	safeScript(v.go, "OnClick", function() W.UI.Act(Mod, "setup") end)
	T.Tip(v.go, W.L["Set up driving"], function()
		if IsWarlock() then return W.L["Three short steps: who summons with you, your crew, then a quick check. No commands to type."] end
		return W.L["Three short steps: whose Warlock summons, your crew, then who casts. No commands to type."]
	end)
	v.skip = T.Pill(v, W.L["Just open the console"], "ghost", 240, 30)
	v.skip:SetPoint("TOP", v.go, "BOTTOM", 0, -6)
	-- (2.8.2) wide enough for either of its words (German "Just help a friend's summons" was cut at 240), but never
	-- wider than the page (360) less the main button's sides: the page has no width yet here, so without this cap
	-- German's words made it 405 px and it stuck out past both edges
	v.skip.label.wuberBox.max = 360 - 2 * T.MAIN.side
	T.Reserve(v.skip, { W.L["Just open the console"], W.L["Just help a friend's summons"] })
	v.skip.label:SetTextColor(T.RGB("muted"))
	-- (2.9.0) the link's words follow the look (they stayed the first look's grey: unreadable on a light page)
	if type(T.OnTheme) == "function" then T.OnTheme(v.skip.label, function() v.skip.label:SetTextColor(T.RGB("muted")) end) end
	safeScript(v.skip, "OnClick", function() W.UI.Act(Mod, IsWarlock() and "console" or "helpOnly") end)
	T.Tip(v.skip, function() return IsWarlock() and W.L["Just open the console"] or W.L["Just help a friend's summons"] end, function()
		if IsWarlock() then return W.L["Skip the setup. Open needs two others in your group: set up your crew any time from Crew."] end
		return W.L["Any class can click a Warlock's portal. When a friend adds you to their crew, a card asks you to say yes; then Wuber calls you when it's time to click."]
	end)
	v:Hide()
	return v
end

local placeWelcome -- (below) lays out the welcome under a logo of a given size
-- the welcome's main button (Set up driving), foot px over the page's bottom
local function placeWelcomeGo(v, foot)
	v.go:ClearAllPoints()
	v.go:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", T.MAIN.side, foot)
	v.go:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -T.MAIN.side, foot)
end
local WELCOME_ART_MIN = 56 -- the smallest the welcome's logo gets, in a window too short for the words under a full one

local function paintWelcome(v)
	local lock = IsWarlock()
	local adv = false
	if type(W.Advanced) == "function" and W.Advanced() then adv = true end
	if v.skip then
		v.skip:SetShown((not lock) or adv)
	end
	local nudge = lock and ownServiceNudgeShown() or false
	if v.nudge then
		if nudge then
			local th = v.nudge.text:SetPara(W.L["You know the job. Start your own service?"]) or 14
			v.nudge:SetHeight(math.max(34, 6 + th + 4))
			setShown(v.nudge, true)
		else
			v.nudge:Hide()
		end
	end
	local w = lock and WELCOME.lock or WELCOME.other
	local vh = math.floor(N(v:GetHeight()) or 0)
	local skipShown = (not lock) or adv
	if v.paintedFor == lock and v.paintedNudge == nudge and v.paintedH == vh and v.paintedSkip == skipShown then return end
	v.paintedFor, v.paintedNudge, v.paintedH, v.paintedSkip = lock, nudge, vh, skipShown
	-- (2.8.2) the words, then the What you need card, stop above the main button and its link. The real logo always
	-- stays whole: where a language's longer lines would reach the button (German, French), the gaps between the
	-- lines and in the card close up first, with the logo at its full 88; only a window too short even for that
	-- gets a smaller logo (never under WELCOME_ART_MIN, never hidden), and only when the smaller logo makes room
	local raised = T.MAIN.foot + 30 + 6 -- the main button's place over its link ("Just open the console")
	placeWelcomeGo(v, raised)
	local floor = vh > 0 and (vh - (raised + T.MAIN.h) - 8) or nil
	local bottom = placeWelcome(v, w, nudge, 88)
	if not nudge and floor and bottom > floor then
		bottom = placeWelcome(v, w, nudge, 88, true)
		if bottom > floor and not skipShown then
			-- this character has no link under the main button: the button takes the usual place at the page's foot
			placeWelcomeGo(v, T.MAIN.foot)
			floor = floor + (raised - T.MAIN.foot)
		end
		local art = 88 - math.ceil(bottom - floor) -- everything under the logo moves up by what it loses
		-- smaller only where that makes the words fit (a short window); where even the smallest logo would not
		-- make room, a smaller logo buys nothing and it stays whole
		if bottom > floor and art >= WELCOME_ART_MIN then placeWelcome(v, w, nudge, art, true) end
	end
	v.skip:SetLabel(lock and W.L["Just open the console"] or W.L["Just help a friend's summons"])
end

-- placeWelcome(v, w, nudge, art, tight) -> how far below the page's top the What you need card ends: lays out the
-- welcome's title, line, points and card under the whole logo, art px high (88 normally); tight closes up the gaps
-- between them and inside the card (a language's longer lines), so the logo can stay whole
function placeWelcome(v, w, nudge, art, tight)
	local titleTop = 28 + 88 + 12
	local artGap = tight and 6 or 12
	local artTop = tight and 20 or 28 -- tight: the logo sits a little higher (still clear of the window's top bar)
	v.title:ClearAllPoints()
	if nudge then
		v.art:Hide()
		titleTop = 46 + math.ceil(N(v.nudge:GetHeight()) or 34)
		v.title:SetPoint("TOP", v, "TOP", 0, -titleTop)
	else
		v.art:SetSize(art, art)
		v.art:ClearAllPoints()
		v.art:SetPoint("TOP", v, "TOP", 0, -artTop)
		setShown(v.art, true)
		titleTop = artTop + art + artGap
		v.title:SetPoint("TOP", v.art, "BOTTOM", 0, -artGap)
	end
	v.sub:ClearAllPoints()
	v.sub:SetPoint("TOP", v.title, "BOTTOM", 0, tight and -3 or -6)
	local subW = tight and 344 or 328 -- tight: the line under the title takes the page's width, so it wraps less
	v.sub:SetWidth(subW)
	v.sub.paraW = subW
	v.title:SetText(w.title)
	local th = math.ceil(N(v.title:GetStringHeight()) or 26)
	local h = v.sub:SetPara(w.sub) or 40
	local y = nudge and -(titleTop + th + 2 + h + 5) or tight and -(titleTop + th + 3 + h + 6) or -(titleTop + th + 6 + h + 10)
	for i, p in ipairs(v.points) do
		p.icon:ClearAllPoints()
		p.icon:SetPoint("TOPLEFT", v, "TOPLEFT", tight and 16 or 24, y) -- tight: the points start further left and wrap less
		p.text:SetWidth(tight and 316 or 308)
		p.text.paraW = tight and 316 or 308
		local ph = p.text:SetPara(w.points[i]) or 14
		y = y - ((nudge and math.max(14, ph + 1)) or (tight and math.max(17, ph + 3)) or math.max(20, ph + 6))
	end
	local ny = (nudge and -23) or (tight and -22) or -24
	local l1, l2, l3 = v.need.lines[1], v.need.lines[2], v.need.lines[3]
	-- tight: the card takes the page's width (348 of 360), so a longer line stays on one line
	local cardW = tight and 348 or 336
	v.need:SetWidth(cardW)
	for _, l in ipairs(v.need.lines) do
		l:SetWidth(cardW - 24)
		l.paraW = cardW - 24
	end
	local gap = (nudge and 1) or (tight and 1) or 3
	l1:ClearAllPoints()
	l1:SetPoint("TOPLEFT", v.need, "TOPLEFT", 12, ny)
	ny = ny - ((l1:SetPara(W.L["A Warlock of level 20+ who knows the summoning spell"]) or 12) + gap)
	l2:ClearAllPoints()
	l2:SetPoint("TOPLEFT", v.need, "TOPLEFT", 12, ny)
	ny = ny - ((l2:SetPara(W.L["Two clickers in the group"]) or 12) + gap)
	l3:ClearAllPoints()
	l3:SetPoint("TOPLEFT", v.need, "TOPLEFT", 12, ny)
	ny = ny - ((l3:SetPara(W.L["A price"]) or 12) + gap)
	local needH = (nudge and (-ny + 2)) or (tight and (-ny + 4)) or (-ny + 6)
	v.need:SetHeight(needH)
	v.need:ClearAllPoints()
	local top = (nudge or tight) and (y - 2) or (y - 4)
	v.need:SetPoint("TOP", v, "TOP", 0, top)
	return -top + needH
end

-- Another addon drives (a third-party provider, or the old 1.x summoning addon): its requests,
-- and the retire card for the old addon (UI_Drive.lua's D.screens.retire builds the card)
local function buildProvider(root)
	local v = CreateFrame("Frame", nil, root)
	v:SetAllPoints(root)
	local glyph = T.Icon(v, "summon", 26, "glow", "ARTWORK")
	glyph:SetPoint("TOPLEFT", v, "TOPLEFT", 16, -16)
	v.title = T.Text(v, "heading", "white", "LEFT", "bold")
	v.title:SetPoint("LEFT", glyph, "RIGHT", 10, 0)
	v.title:SetWidth(290)
	v.sub = T.Text(v, "caption", "muted", "LEFT", "regular")
	v.sub:SetPoint("TOPLEFT", v, "TOPLEFT", 16, -50)
	v.sub:SetWidth(328)
	T.Lines(v.sub, 2) -- (2.4 fix round, HUNT-140) a long addon name wraps onto a second line, the words are never cut
	v.top = 82
	v.head = T.Text(v, "body", "white", "LEFT", "bold")
	v.head:SetText(W.L["Wuber requests"])
	v.empty = T.Text(v, "sub", "muted", "CENTER", "regular")
	v.empty:SetText(W.L["No Wuber requests yet"])
	v.empty:SetWidth(SLOT_W)
	v.cards = {}
	v:Hide()
	return v
end

-- (2.6.4, step 02b) Waiting room card while open with an empty queue
local function drawStayCard(v, y, stayText, tip)
	local c = v.scroll.content
	v.empty:Hide()
	if v.empty.pulse.running then v.empty.pulse:Stop() end
	if v.empty.spinning and v.empty.spinOn then v.empty.spinning:Stop() end
	v.empty.spinOn = false
	if not v.stayCard then
		local sc = CreateFrame("Frame", nil, c)
		sc:SetWidth(SLOT_W)
		sc.bg = T.Rounded(sc, "card", 14, "BACKGROUND", 0)
		T.FlatCard(sc, sc.bg, FLAT)
		sc.text = T.Text(sc, "body", "white", "LEFT", "medium")
		sc.text:SetPoint("TOPLEFT", sc, "TOPLEFT", 14, -12)
		sc.text:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -14, -12)
		sc.text:SetWidth(SLOT_W - 28)
		D.WrapLines(sc.text, 8)
		v.stayCard = sc
	end
	v.stayCard.text:SetText(stayText)
	local th = math.max(18, math.ceil(N(Try(v.stayCard.text, "GetStringHeight")) or 18))
	local ch = math.max(52, th + 24)
	v.stayCard:SetSize(SLOT_W, ch)
	v.stayCard:ClearAllPoints()
	v.stayCard:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	setShown(v.stayCard, true)
	if not tip then
		if v.closeTip then v.closeTip:Hide() end
		return y + ch + 14
	end
	if not v.closeTip then
		v.closeTip = T.Text(c, "caption", "muted", "LEFT", "regular")
		D.WrapLines(v.closeTip, 2)
		v.closeTip:SetWidth(SLOT_W)
	end
	v.closeTip:SetText(tip)
	v.closeTip:ClearAllPoints()
	v.closeTip:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -(y + ch + 6))
	setShown(v.closeTip, true)
	local tipH = math.max(14, math.ceil(N(Try(v.closeTip, "GetStringHeight")) or 14))
	return y + ch + 6 + tipH + 14
end

-- (2.6.3, step 08a) [Just 10 more minutes] bar, countdown, and end-of-10-min summary
local function drawTenMore(v, y, t)
	local info = D.TenMoreInfo and D.TenMoreInfo(t) or nil
	if not info then
		if v.tenMore then v.tenMore:Hide() end
		return y
	end
	local card = v.tenMore
	if not card then
		local c = v.scroll.content
		card = CreateFrame("Frame", nil, c)
		card:SetWidth(SLOT_W)
		card.bg = T.Rounded(card, "card", 14, "BACKGROUND", 0)
		T.FlatCard(card, card.bg, FLAT)
		card.text = T.Text(card, "caption", "white", "LEFT", "medium")
		card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
		card.text:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
		card.text:SetWidth(SLOT_W - 24)
		D.WrapLines(card.text, 2)
		card.btn1 = T.Pill(card, "", "dark", 140, 28)
		T.Box(card.btn1.label, card.btn1, { min = 76, max = SLOT_W - 24, pad = 20, flow = true })
		card.btn2 = T.Pill(card, "", "primary", 120, 28)
		T.Box(card.btn2.label, card.btn2, { min = 76, max = math.floor((SLOT_W - 32) / 2), pad = 20, flow = true })
		v.tenMore = card
	end
	local h
	if info.mode == "offer" then
		card.text:SetText(W.Lf("Busy hour in %d min", info.mins or 15))
		card.text:ClearAllPoints()
		card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
		card.text:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
		setShown(card.text, true)
		local th = math.max(14, math.ceil(N(Try(card.text, "GetStringHeight")) or 14))
		setShown(card.btn2, false)
		card.btn1:SetStyle("dark")
		card.btn1:SetLabel(W.L["Just 10 more minutes"])
		safeScript(card.btn1, "OnClick", function() W.UI.Act(Mod, "tenMore") end)
		card.btn1:ClearAllPoints()
		card.btn1:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -(10 + th + 8))
		setShown(card.btn1, true)
		h = 10 + th + 8 + 28 + 10
	elseif info.mode == "counting" then
		setShown(card.btn1, false)
		setShown(card.btn2, false)
		card.text:SetText(W.Lf("Staying %d:%02d", math.floor(info.left / 60), info.left % 60))
		card.text:ClearAllPoints()
		card.text:SetPoint("LEFT", card, "LEFT", 12, 0)
		card.text:SetPoint("RIGHT", card, "RIGHT", -12, 0)
		setShown(card.text, true)
		h = 34
	else
		local summaryPara
		if (info.rides or 0) > 0 then
			local pay = (info.copper or 0) > 0 and W.Money(info.copper) or "0c"
			summaryPara = W.Plural(info.rides, "In those ten minutes: %d rider, %s. Another ten?", "In those ten minutes: %d riders, %s. Another ten?", pay)
		else
			summaryPara = W.L["Nobody this time. Thanks for staying."]
		end
		card.text:SetText(summaryPara)
		card.text:ClearAllPoints()
		card.text:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -10)
		card.text:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
		setShown(card.text, true)
		local th = math.max(14, math.ceil(N(Try(card.text, "GetStringHeight")) or 14))
		card.btn1:SetStyle("dark")
		card.btn1:SetLabel(W.L["Close"])
		safeScript(card.btn1, "OnClick", function() W.UI.Act(Mod, "stop") end)
		card.btn2:SetStyle("primary")
		card.btn2:SetLabel(W.L["Another ten"])
		safeScript(card.btn2, "OnClick", function() W.UI.Act(Mod, "tenMore") end)
		card.btn1:ClearAllPoints()
		card.btn1:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -(10 + th + 8))
		setShown(card.btn1, true)
		card.btn2:ClearAllPoints()
		card.btn2:SetPoint("LEFT", card.btn1, "RIGHT", 8, 0)
		setShown(card.btn2, true)
		h = 10 + th + 8 + 28 + 10
	end
	card:SetSize(SLOT_W, h)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	setShown(card, true)
	return y + h + 8
end

-- (speed, 2.7.0) The first-shift list is drawn again on every console draw. Its frames are shown, hidden, anchored
-- and coloured only in this file (a theme switch repaints the colours to the values T.RGB then gives), so each of
-- these is remembered on the widget and written only when it changes. The words, T.Fit and the height read are not
-- remembered: a late font or a text refresh can change them with nothing here changing.
local function shiftShown(f, on)
	if f.wuberShiftShown ~= on then
		f.wuberShiftShown = on
		setShown(f, on)
	end
end

local function shiftAt(row, card, y)
	if row.wuberShiftY ~= y then
		row.wuberShiftY = y
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -y)
	end
end

local function hideFirstShift(card)
	if card.shiftHead then shiftShown(card.shiftHead, false) end
	for _, row in ipairs(card.shiftRows or {}) do shiftShown(row, false) end
end

local function drawFirstShift(card, ticks, hasBad, ly)
	if type(ticks) ~= "table" or #ticks == 0 then
		hideFirstShift(card)
		return ly
	end
	if hasBad then
		if not card.shiftHead then
			card.shiftHead = T.Text(card, "caption", "accent", "LEFT", "bold")
			T.Lines(card.shiftHead, 2)
		end
		card.shiftHead:SetText(W.L["Your first shift"])
		if card.shiftHead.wuberShiftY ~= ly then
			card.shiftHead.wuberShiftY = ly
			card.shiftHead:ClearAllPoints()
			card.shiftHead:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -(ly + 4))
			card.shiftHead:SetPoint("RIGHT", card, "RIGHT", -14, 0)
		end
		T.Fit(card.shiftHead)
		shiftShown(card.shiftHead, true)
		local headH = math.max(14, math.ceil(N(T.Try(card.shiftHead, "GetStringHeight")) or 14))
		ly = ly + 4 + headH + 4
	elseif card.shiftHead then
		shiftShown(card.shiftHead, false)
	end
	card.shiftRows = card.shiftRows or {}
	for i, tk in ipairs(ticks) do
		local row = card.shiftRows[i]
		if not row then
			row = CreateFrame("Frame", nil, card)
			row:SetSize(SLOT_W - 28, 20)
			row.icon = T.Icon(row, "ring", 11, "muted", "OVERLAY")
			row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
			row.text = T.Text(row, "caption", "white", "LEFT", "medium")
			row.text:SetPoint("LEFT", row, "LEFT", 18, 0)
			row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
			T.Lines(row.text, 2)
			card.shiftRows[i] = row
		end
		local done = tk.done and true or false
		if row.wuberShiftDone ~= done then
			row.wuberShiftDone = done
			T.SetIcon(row.icon, done and "check" or "ring")
		end
		local ir, ig, ib = T.RGB(done and "teal" or "muted")
		if row.wuberIconR ~= ir or row.wuberIconG ~= ig or row.wuberIconB ~= ib then
			row.wuberIconR, row.wuberIconG, row.wuberIconB = ir, ig, ib
			row.icon:SetVertexColor(T.RGB(done and "teal" or "muted")) -- (read again here: the theme repaint follows the last T.RGB)
		end
		row.text:SetText(S(tk.label) or "")
		local tr, tg, tb = T.RGB(done and "white" or "muted")
		if row.wuberTextR ~= tr or row.wuberTextG ~= tg or row.wuberTextB ~= tb then
			row.wuberTextR, row.wuberTextG, row.wuberTextB = tr, tg, tb
			row.text:SetTextColor(T.RGB(done and "white" or "muted"))
		end
		T.Fit(row.text)
		local rowH = math.max(18, math.ceil(N(T.Try(row.text, "GetStringHeight")) or 14) + 4)
		if row.wuberShiftH ~= rowH then
			row.wuberShiftH = rowH
			row:SetHeight(rowH)
		end
		shiftAt(row, card, ly)
		shiftShown(row, true)
		ly = ly + rowH + 2
	end
	for i = #ticks + 1, #card.shiftRows do shiftShown(card.shiftRows[i], false) end
	return ly
end

local function hideFirstShiftCard(v)
	if v.firstShift then shiftShown(v.firstShift, false) end
end

local function drawFirstShiftCard(v, y, ticks)
	if type(ticks) ~= "table" or #ticks == 0 then
		hideFirstShiftCard(v)
		return y
	end
	local card = v.firstShift
	if not card then
		card = T.Card(v.scroll.content, SLOT_W, 60, { colour = "card", radius = 14, shadow = false, border = "line" })
		card.title = T.Text(card, "body", "white", "LEFT", "bold")
		card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		card.title:SetPoint("RIGHT", card, "RIGHT", -14, 0)
		T.Lines(card.title, 2)
		card.title:SetText(W.L["Your first shift"])
		v.firstShift = card
	end
	local title = W.L["Your first shift"]
	local ep = StateMod.drawEpoch or 0
	if card.wuberTitleEpoch ~= ep or card.title.wuberText ~= title then
		card.wuberTitleEpoch = ep
		card.title:SetText(title)
		T.Fit(card.title)
		card.wuberTitleH = math.max(16, math.ceil(N(T.Try(card.title, "GetStringHeight")) or 16))
	end
	local ly = 12 + (card.wuberTitleH or 16) + 8
	ly = drawFirstShift(card, ticks, false, ly)
	if card.wuberShiftH ~= ly + 8 then
		card.wuberShiftH = ly + 8
		card:SetHeight(ly + 8)
	end
	if card.wuberShiftY ~= y then
		card.wuberShiftY = y
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	end
	shiftShown(card, true)
	return y + ly + 8 + 12
end

local function readyTitle(card, hasBad, raid)
	card.title:SetText(hasBad and (raid and W.L["Ready to summon?"] or W.L["Ready to drive?"]) or W.L["Your first shift"])
	card.title:SetTextColor(T.RGB(hasBad and "red" or "white"))
	T.Fit(card.title)
	if card.border then card.border:SetColor(hasBad and "red" or "line") end
	-- (2.9.1, compact) 8 above the title (Build.lua buildMiddle), 4 under it: was 12 and 8
	return 12 + math.max(16, math.ceil(N(T.Try(card.title, "GetStringHeight")) or 16))
end

local function drawPioneerRace(v, y)
	local first, second = pioneerRaceText()
	if not first then
		if v.pioneerRace then v.pioneerRace:Hide() end
		return y
	end
	local box = v.pioneerRace
	if not box then
		box = CreateFrame("Frame", nil, v.scroll.content)
		box:SetWidth(SLOT_W)
		box.close = T.RoundButton(box, "close", 20, "raised")
		box.close:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
		safeScript(box.close, "OnClick", function() W.UI.Act(Mod, "hidePioneer") end)
		T.Tip(box.close, W.L["Close"], W.L["Hide this Pioneer Driver progress line for this character."])
		box.text = T.Text(box, "caption", "muted", "LEFT", "regular")
		box.text:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -2)
		box.text:SetWidth(SLOT_W - 30)
		T.Lines(box.text, 2)
		box.sub = T.Text(box, "caption", "muted", "LEFT", "regular")
		box.sub:SetPoint("TOPLEFT", box.text, "BOTTOMLEFT", 0, -2)
		box.sub:SetWidth(SLOT_W - 30)
		T.Lines(box.sub, 2)
		v.pioneerRace = box
	end
	box.text:SetText(first)
	box.sub:SetText(second)
	local h1 = math.max(14, math.ceil(N(box.text:GetStringHeight()) or 14))
	local h2 = math.max(14, math.ceil(N(box.sub:GetStringHeight()) or 14))
	local h = math.max(22, 2 + h1 + 2 + h2 + 4)
	box:SetSize(SLOT_W, h)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	box:Show()
	return y + h + 6
end

function D.BuildGoalBar(parent, width)
	local w = N(width) or SLOT_W
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(w, 26)
	bar.left = T.Text(bar, "caption", "muted", "LEFT", "medium")
	bar.left:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, 0)
	bar.right = T.Text(bar, "caption", "gold", "RIGHT", "bold")
	bar.right:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -2, 0)
	local track = CreateFrame("Frame", nil, bar)
	track:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -16)
	track:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -16)
	track:SetHeight(6)
	track.bg = T.PillFill(track, "line", 6, "BACKGROUND", 0)
	bar.track = track
	local fill = CreateFrame("Frame", nil, track)
	fill:SetPoint("LEFT", track, "LEFT", 0, 0)
	fill:SetSize(6, 6)
	fill.tex = T.PillFill(fill, "gold", 6, "ARTWORK", 1)
	setShown(fill, false)
	bar.fill = fill
	bar.fraction = 0
	bar.earnedCopper = 0
	bar:EnableMouse(true)
	T.Tip(bar, W.L["Tonight's goal"], function(self)
		if self.right then return S(self.right:GetText()) or "" end
		return ""
	end)
	setShown(bar, false)
	return bar
end

function D.PaintGoalBar(bar, width)
	if not bar then return false, 0 end
	if RaidMode() or D.Role() ~= "driver" then
		setShown(bar, false)
		return false, 0
	end
	local st = D.ShiftGoalState()
	if not st then
		setShown(bar, false)
		return false, 0
	end
	local w = N(width) or SLOT_W
	bar:SetWidth(w)
	bar.goalCopper = st.goal
	bar.earnedCopper = st.earned
	bar.fraction = st.fraction
	bar.reached = st.reached
	local lw = math.ceil(math.max(T.MeasureText(st.leftText, "caption", "medium"), N(T.FitWidth(bar.left, st.leftText)) or 0) * 1.12) + 4
	local rw = math.ceil(math.max(T.MeasureText(st.rightText, "caption", "bold"), N(T.FitWidth(bar.right, st.rightText)) or 0) * 1.12) + 4
	local innerW = math.max(80, w - 4)
	local h = 26
	bar.left:ClearAllPoints()
	bar.right:ClearAllPoints()
	bar.track:ClearAllPoints()
	if lw + rw + 8 <= innerW then
		local rBox = math.min(innerW - 40, rw)
		bar.left:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, 0)
		bar.left:SetWidth(math.max(36, innerW - rBox - 8))
		bar.right:SetJustifyH("RIGHT")
		bar.right:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -2, 0)
		bar.right:SetWidth(rBox)
		bar.track:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -16)
		bar.track:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -16)
	else
		bar.left:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, 0)
		bar.left:SetWidth(innerW)
		bar.right:SetJustifyH("LEFT")
		bar.right:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -15)
		bar.right:SetWidth(innerW)
		bar.track:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -31)
		bar.track:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -31)
		h = 41
	end
	bar.left:SetText(st.leftText)
	bar.right:SetText(st.rightText)
	bar.right:SetTextColor(T.RGB("gold"))
	if T.Fit then
		pcall(T.Fit, bar.left)
		pcall(T.Fit, bar.right)
	end
	if st.fraction <= 0 then
		setShown(bar.fill, false)
	else
		local fillW = math.max(6, math.min(w, math.floor(w * st.fraction + 0.5)))
		bar.fill:SetWidth(fillW)
		setShown(bar.fill, true)
	end
	bar:SetHeight(h)
	setShown(bar, true)
	return true, h
end

local function drawGoalBar(v, y)
	local bar = v.goalBar
	if not bar or type(D.PaintGoalBar) ~= "function" then return y end
	local shown, h = D.PaintGoalBar(bar, SLOT_W)
	if not shown then return y end
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", v.scroll.content, "TOPLEFT", PAD, -y)
	return y + h + 8
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.buildConsole = buildConsole
Mod.buildProvider = buildProvider
Mod.buildWelcome = buildWelcome
Mod.crewChip = crewChip
Mod.drawOpenHeader = drawOpenHeader
Mod.drawFirstShift = drawFirstShift
Mod.drawFirstShiftCard = drawFirstShiftCard
Mod.drawGoalBar = drawGoalBar
Mod.drawPioneerRace = drawPioneerRace
Mod.drawStayCard = drawStayCard
Mod.drawTenMore = drawTenMore
Mod.FLAT = FLAT
Mod.HERO = HERO
Mod.hasActiveAlertOrQueue = busyNow
Mod.hideFirstShift = hideFirstShift
Mod.hideFirstShiftCard = hideFirstShiftCard
Mod.layStatus, Mod.planStatus = StateMod.layStatus, StateMod.planStatus -- (UI.Driver.State's; kept under their old names)
Mod.paintWelcome = paintWelcome
Mod.readyTitle = readyTitle

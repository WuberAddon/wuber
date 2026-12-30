-- Module: UI.Driver.Raid
-- Purpose: Raid-summon console parts: summoners, not-here rows, raid queue drawing (folded: a
--   "+N more below" / "Not here (N) below" cue at the list's edge).
-- API: D.RaidSummoners, D.ClassColour, D.DrawRaidSide, D.FOLD.raid, Mod.Data({ view = "raid" }, out), Mod.Acts (queue: + queues who it stands beside)
-- Internals: drawRaid, hideRaid, drawRaidWide, raidQueue, paintAway, rowTall, buildRaidSide, cueParts, updateCue
-- Uses: UI.Driver.State, UI.Driver.Draw
-- Later: (none)
-- Events: (none)
-- Standalone: no
-- Test: tests/ui/driver/raid_test.lua
-- From: Driver.lua 1980-2265 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Raid", { "UI.Driver.State", "UI.Driver.Draw" })
local StateMod = W.Mod("UI.Driver.State")
local DrawMod = W.Mod("UI.Driver.Draw")
local Crew, IsOpen, List, MAX_ROWS = StateMod.Crew, StateMod.IsOpen, StateMod.List, StateMod.MAX_ROWS
local N, PAD, QROW_GAP, QROW_H = StateMod.N, StateMod.PAD, StateMod.QROW_GAP, StateMod.QROW_H
local S, SLOT_W, call, dr = StateMod.S, StateMod.SLOT_W, StateMod.call, StateMod.dr
local safeScript, setShown, short = StateMod.safeScript, StateMod.setShown, StateMod.short
local toast = StateMod.toast
local layChips = DrawMod.layChips
local T = W.Theme
local Try = T.Try

local DR = W.Drive

local D = W.Driver

---------------------------------------------------------------------------
-- Raid summons: summoners, the raiders' queue, "Not here (N)", summoned tonight
---------------------------------------------------------------------------

-- "dan rider" -> "Dan Rider"
local function nameOf(key)
	local n = S(dr("WhoIs", key))
	if n then return n end
	return ((S(key) or "?"):gsub("([%w\128-\255])([%w'\128-\255]*)", function(a, b) return a:upper() .. b end))
end

-- the chosen summoners, in cast order, with what is known of each (shards, Wuber or not)
function D.RaidSummoners()
	local info = {}
	for _, x in ipairs(List("RaidWarlocks")) do
		if type(x) == "table" and S(x.key) then info[x.key] = x end
	end
	for _, m in ipairs(Crew()) do
		if type(m) == "table" and S(m.key) and not info[m.key] then info[m.key] = m end
	end
	local out = {}
	for _, k in ipairs(List("Summoners")) do
		k = S(k)
		if k then
			local x = info[k] or {}
			local mine = k == W.myKey
			out[#out + 1] = { key = k, name = S(x.name) or (mine and W.Me and W.Me()) or nameOf(k), role = "lock", raid = true,
				shards = mine and dr("Shards") or x.shards, app = mine or x.app ~= false, silent = x.silent }
		end
	end
	return out
end

-- a raid member from DR.NotHere(): a name, or { name, class, zone }
local function notHereView(e)
	if type(e) == "string" then return { name = e } end
	if type(e) == "table" and S(e.name) then return { name = S(e.name), class = S(e.class), zone = S(e.zone) or S(e.place) } end
	return nil
end

local function classColour(class)
	local cc = type(RAID_CLASS_COLORS) == "table" and class and RAID_CLASS_COLORS[class]
	if type(cc) == "table" and N(cc.r) then return { cc.r, cc.g, cc.b, 1 } end
	return "white"
end
D.ClassColour = classColour

-- the raiders who asked
local function raidQueue()
	local q = {}
	for _, row in ipairs(List("RaidQueue")) do
		if type(row) == "table" and S(row.name) then q[#q + 1] = row end
	end
	return q
end

-- (round 9, S7) "Not here" with nobody listed: everyone is here only when there is a raid
local function nobodyAway()
	-- a raid console that is open, or has raiders waiting, is a raid (a demo has no real group)
	if dr("InRaid") == false and not IsOpen() and #raidQueue() == 0 then return W.L["Join a raid to see who isn't here"] end
	if dr("InRaid") == false then return W.L["Nobody to wait for"] end
	return W.L["Everyone in your raid is here"]
end

---------------------------------------------------------------------------
-- Version 3: what the raid's part of the page says. Mod.Data({ view = "raid" }, out) -> out filled again:
--   runner (this window runs the summons), open, count (how many asked), queue (the engine's rows, in order), sums (the Warlocks who
--   summon, in cast order), turn (the key of who casts next), tonight
--   away = { { key, name, shown, colour, where, tip, add } }: raid members who are not where the Warlocks stand, for the runner; add: the
--   offer of the "+", off until the summons run. nobody: the words when nobody is away.
---------------------------------------------------------------------------

-- [data]
local function awayIn(out, e, on)
	local zone = W.PlaceLabel(e.zone)
	local n = #out.away + 1
	local it = out.spare[n] or { add = { arg = {} } }
	out.spare[n], out.away[n] = it, it
	it.key, it.name, it.shown, it.colour, it.where = W.Key and W.Key(e.name) or e.name, e.name, short(e.name), classColour(e.class), zone
	it.tip = zone and W.Lf("In your raid but not where your summoners stand (in %s). Click + to queue them.", zone)
		or W.L["In your raid but not where your summoners stand. Click + to queue them."]
	local o = it.add
	o.label, o.act, o.off, o.tipTitle = "+", "queue", not on and W.L["Raid summons are stopped"] or nil, W.Lf("Queue %s", it.shown)
	o.tip = W.L["Adds them to the summon queue by hand. Only for someone who asked (in voice, say): nobody is queued who didn't ask."]
	o.arg = { key = it.key, name = e.name }
end

function Mod.Data(arg, out)
	if type(arg) ~= "table" or arg.view ~= "raid" then error("UI.Driver.Raid: no view " .. tostring(arg and arg.view)) end
	out = out or {}
	out.away, out.spare = out.away or {}, out.spare or {}
	for i = #out.away, 1, -1 do out.away[i] = nil end
	out.runner, out.open, out.queue = D.Role() == "driver", IsOpen(), raidQueue()
	out.count, out.sums, out.tonight = #out.queue, D.RaidSummoners(), D.RaidTonight()
	local _, turn = dr("MayCast")
	out.turn = turn or out.sums[1] and out.sums[1].key or nil
	if out.runner then
		local on = call(DR.RaidOn) == true
		for _, e in ipairs(List("NotHere")) do
			local x = notHereView(e)
			if x then awayIn(out, x, on) end
		end
	end
	out.nobody = #out.away == 0 and nobodyAway() or nil
	return out
end

-- [acts]
Mod.Acts = {
	queue = function(who)
		if not call(DR.RaidOn) then
			toast(W.L["Raid summons are stopped"], "warn") -- (AUD-173) nobody is queued before Start
			return false, "stopped"
		end
		local ok, why = call(DR.RaidAdd, who.name)
		if ok == false then toast(S(why) or W.Lf("Couldn't add %s", short(who.name)), "warn")
		else toast(W.Lf("%s is in the queue", short(who.name)), "info") end
		D.RefreshNow() -- (at once: until then a second click could still meet the old list)
		return ok ~= false
	end,
}

-- [draw]
local ASK, said = { view = "raid" }, {}

local function notHereRow(parent, w)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(w or SLOT_W, 32)
	T.Surface(r, "plain")
	r.name = T.Text(r, "sub", "white", "LEFT", "bold")
	r.name:SetPoint("LEFT", r, "LEFT", 12, 0)
	r.name:SetWidth(150)
	r.zone = T.Text(r, "caption", "quiet", "RIGHT", "regular")
	r.zone:SetPoint("RIGHT", r, "RIGHT", -44, 0)
	-- (2.8.2) the zone keeps to what is left after the name (12 + 150 + 8 gap and the + at the right): a narrow pane no longer overlaps
	r.zone:SetWidth(math.min(140, math.max(60, (w or SLOT_W) - 214)))
	r.add = CreateFrame("Button", nil, r)
	r.add:SetSize(26, 26)
	r.add:SetPoint("RIGHT", r, "RIGHT", -6, 0)
	r.add:RegisterForClicks("LeftButtonUp")
	r.add.bg = T.Circle(r.add, 24, "accent", "BACKGROUND")
	r.add.bg:SetPoint("CENTER", r.add, "CENTER")
	r.add.plus = T.Text(r.add, "heading", "ink", "CENTER", "bold")
	r.add.plus:SetPoint("CENTER", r.add, "CENTER", 0, 1)
	r.add.plus:SetText("+")
	safeScript(r.add, "OnEnter", function(self) self.bg:SetVertexColor(T.RGB("glow")) end)
	safeScript(r.add, "OnLeave", function(self) self.bg:SetVertexColor(T.RGB("accent")) end)
	T.Press(r.add, { fill = r.add.bg })
	T.TakesOffers(r.add)
	r:EnableMouse(true)
	T.Tip(r, function() return r.tipTitle end, function() return r.tip end)
	return r
end
local AWAY = { "key", "shown", "colour", "where", "add" }
-- the raider in this row (nil: the row is empty). The next one moves up when somebody is queued: their "+" takes no click for half a
-- second then (UI.Driver.Draw's Shows), also when a raider asked in chat and the whole list moved down. place: a name for the row's
-- spot; y: where it stands
local function paintAway(r, it, place, y)
	W.Mod("UI.Driver.Draw").Shows(place, r.add, it and it.key .. " " .. math.floor(y + 0.5) or nil)
	setShown(r, it ~= nil)
	if not it then return end
	r.tipTitle, r.tip = it.shown, it.tip
	r.name:SetText(it.shown)
	r.name:SetTextColor(T.RGB(it.colour))
	r.zone:SetText(it.where or "")
	r.add:Offer(it.add, Mod)
end
-- [end]

local function raidPart(v)
	if v.raid then return v.raid end
	local c = v.scroll.content
	local R = { chips = {}, nh = {} }
	R.sumHead = T.Text(c, "heading", "white", "LEFT", "bold")
	R.sumHead:SetText(W.L["Summoners"])
	R.none = T.Text(c, "caption", "bad", "LEFT", "medium")
	R.none:SetWidth(SLOT_W - 8)
	R.none:SetText(W.L["Nobody summons yet: click Warlocks to pick who summons"])
	T.Lines(R.none, 2) -- (design 3, P) wraps onto a second line when Inter's size needs it; the page below follows
	R.qHead = T.Text(c, "heading", "white", "LEFT", "bold")
	R.qHead:SetText(W.L["Raiders"])
	R.qCount = T.Text(c, "sub", "quiet", "LEFT", "regular") -- (as large as the count beside "Riders")
	R.qCount:SetPoint("LEFT", R.qHead, "RIGHT", 8, 0)
	R.qCount:SetWidth(200)
	R.empty = CreateFrame("Frame", nil, c)
	R.empty:SetSize(SLOT_W, 56)
	T.Surface(R.empty, "plain")
	R.empty.icon = T.Icon(R.empty, "summon", 22, "glow", "OVERLAY")
	R.empty.icon:SetPoint("LEFT", R.empty, "LEFT", 18, 0)
	R.empty.text = T.Text(R.empty, "body", "white", "LEFT", "medium")
	R.empty.text:SetPoint("TOPLEFT", R.empty, "TOPLEFT", 54, -11)
	R.empty.text:SetPoint("RIGHT", R.empty, "RIGHT", -12, 0)
	R.empty.sub = T.Text(R.empty, "caption", "quiet", "LEFT", "regular")
	R.empty.sub:SetPoint("TOPLEFT", R.empty.text, "BOTTOMLEFT", 0, -3)
	R.empty.sub:SetPoint("RIGHT", R.empty, "RIGHT", -12, 0)
	T.Lines(R.empty.text, 2) -- (2.8.2) a longer language wraps the headline too; the card grows with it (see below)
	T.Lines(R.empty.sub, 2)
	-- "Not here (N)": tap to open the list
	R.nhHead = CreateFrame("Button", nil, c)
	R.nhHead:SetSize(SLOT_W, 28)
	R.nhHead:RegisterForClicks("LeftButtonUp")
	R.nhHead.fill = T.PillFill(R.nhHead, "card", 28, "BACKGROUND", 0)
	R.nhHead.chev = T.Icon(R.nhHead, "back", 10, "muted", "OVERLAY")
	R.nhHead.chev:SetPoint("LEFT", R.nhHead, "LEFT", 12, 0)
	R.nhHead.label = T.Text(R.nhHead, "sub", "white", "LEFT", "bold")
	R.nhHead.label:SetPoint("LEFT", R.nhHead, "LEFT", 30, 0)
	R.nhHead.label:SetWidth(SLOT_W - 40)
	safeScript(R.nhHead, "OnEnter", function(self) self.fill:SetColor("hover") end)
	safeScript(R.nhHead, "OnLeave", function(self) self.fill:SetColor("card") end)
	T.Press(R.nhHead, { fill = R.nhHead.fill })
	safeScript(R.nhHead, "OnClick", function()
		R.open = not R.open
		D.Refresh(true)
	end)
	T.Tip(R.nhHead, W.L["Not here"], W.L["Raid members who aren't where your summoners stand. Open the list to queue someone by hand (only if they asked)."])
	R.nhMore = T.Text(c, "caption", "quiet", "CENTER", "medium")
	R.nhMore:SetWidth(SLOT_W)
	R.tonight = T.Text(c, "caption", "quiet", "CENTER", "medium")
	R.tonight:SetSize(SLOT_W, T.DrawnSize("caption") + 8) -- (the page ends here, and it is cut at its last row's edge: 3 for the letters' tails)
	v.raid = R
	return R
end

local RAID_NH_MAX = 12
-- (3.0.0) how tall a raider's row is: long words give it a second line, and the next row starts under it
local function rowTall(r) return N(r.paintH) or N(r:GetHeight()) or QROW_H end

-- (round 17, S6) folded: a cue at the list's bottom edge while raiders, or "Not here", are below it
-- ("+2 more below", "Not here (3) below"); a tap scrolls to them. ROOM: what the cue leaves free
-- under the row it brings into view.
local CUE = { W = 230, H = 24, ROOM = 40, EVERY = 0.2, GAP = 34 } -- GAP: the pill's own strip (its height, its lift, a margin)

-- (round 19) a row faded out under the cue takes no clicks and shows no tooltip
local function rowMouse(row, on)
	if not row or not row.EnableMouse then return end
	row:EnableMouse(on)
	for _, k in ipairs({ "more", "getapp" }) do
		local ch = row[k]
		if ch and ch.EnableMouse then ch:EnableMouse(on) end
	end
end

local function updateCue(v, R)
	local b, items = R.cue, R.cueItems
	if not b then return end
	v.more:SetAlpha(1)
	if not items or not R.cueHolder:IsShown() then
		b:Hide()
		if R.nhHead and R.nhHead.SetAlpha then
			R.nhHead:SetAlpha(1)
			if R.nhHead.EnableMouse then R.nhHead:EnableMouse(true) end
		end
		for i = 1, math.max(MAX_ROWS, #v.rows) do
			local row = v.rows[i]
			if row and row.SetAlpha then row:SetAlpha(1) end
			rowMouse(row, true)
		end
		return
	end
	local viewH = N(Try(v.scroll, "GetHeight")) or 0
	local edge = (N(v.scroll.offset) or 0) + viewH + 1
	-- a row the pill would touch is not drawn (alpha 0) and counted as below, so the pill
	-- never sits on a row, sliced or whole
	-- (HUNT-145) the "Not here" header counts like a row: one under the pill's strip is below, not half hidden
	local cueMode = items.nh and items.nh > edge - CUE.GAP
	for _, bottom in ipairs(items.rows) do
		if bottom > edge then cueMode = true end
	end
	-- (prep-242 r3 C) the "Nobody waiting" / "stopped" card is words, not a row that can fade: while its lines reach
	-- into the pill's strip, no pill (it would sit on the card's second line); the page still scrolls by wheel or drag
	if items.card and items.card > edge - CUE.GAP then cueMode = false end
	local reserve = cueMode and CUE.GAP or 0
	local below, first = 0, nil
	for i, bottom in ipairs(items.rows) do
		local hide = bottom > edge - reserve
		if hide then
			below = below + 1
			first = first or bottom
		end
		local row = v.rows[i]
		if row and row.SetAlpha then
			local gone = hide and cueMode
			row:SetAlpha(gone and 0 or 1)
			rowMouse(row, not gone)
		end
	end
	-- (HUNT-145) the header under the pill's strip is not drawn (and takes no click) while the pill is up
	local nhGone = cueMode and items.nh and items.nh > edge - reserve and true or false
	if R.nhHead and R.nhHead.SetAlpha then
		R.nhHead:SetAlpha(nhGone and 0 or 1)
		if R.nhHead.EnableMouse then R.nhHead:EnableMouse(not nhGone) end
	end
	local text, to
	if items.card and items.card > edge - CUE.GAP then
		-- no pill over the card (see above)
	elseif below > 0 then
		text, to = W.Lf("+%d more below", below), first
		if items.nh then text = text .. " · " .. items.nhText end
	elseif items.nh and items.nh > edge - reserve then
		text, to = W.Lf("%s below", items.nhText), items.nh
	end
	if not text or viewH <= 0 or D.PageOver(nil) then
		b:Hide()
		return
	end
	b.to = to - viewH + CUE.ROOM
	if b.text ~= text then
		b.text = text
		b:SetLabel(text)
	end
	-- (HUNT-115) above the rows but under Settings and the sheets (the window's level + 40) that cover this page
	Try(R.cueHolder, "SetFrameLevel", (N(Try(v.scroll, "GetFrameLevel")) or 1) + 25)
	Try(b, "SetFrameLevel", (N(Try(R.cueHolder, "GetFrameLevel")) or 26) + 1)
	b:Show()
	-- (the line about more raiders is not read through the button: it comes when the page is scrolled)
	local line, top = N(v.more:GetBottom()), N(b:GetTop())
	if line and top and line < top + 2 then v.more:SetAlpha(0) end
end

local function cueParts(v, R)
	if R.cue then return end
	local holder = CreateFrame("Frame", nil, v.scroll)
	holder:SetAllPoints(v.scroll)
	local b = T.Pill(holder, "", "dark", CUE.W, CUE.H)
	b:SetPoint("BOTTOM", holder, "BOTTOM", 0, 6)
	b.fill:SetColor("raised")
	b:HookScript("OnLeave", function(self) self.fill:SetColor("raised") end)
	b:Hide()
	safeScript(b, "OnClick", function(self)
		if self.to then v.scroll:ScrollTo(self.to) end
	end)
	Try(b, "EnableMouseWheel", true)
	safeScript(b, "OnMouseWheel", function(_, delta)
		v.scroll:ScrollTo((N(v.scroll.target) or 0) - (N(delta) or 0) * 60)
	end)
	T.Tip(b, W.L["More below"], W.L["The raid page goes on below. Click to scroll down, or use the mouse wheel."])
	holder.wait = 0
	holder:SetScript("OnUpdate", function(self, elapsed)
		self.wait = self.wait - (N(elapsed) or 0)
		if self.wait > 0 then return end
		self.wait = CUE.EVERY
		pcall(updateCue, v, R)
	end)
	R.cueHolder, R.cue = holder, b
end

-- (unfolded) the left keeps the slot, Start/Stop, Pause and Summoners; (round 9, S10)
-- the raiders are listed once, in the side pane, with "Not here" and the summoners ("Summoned
-- tonight" is the status line's number)
local function drawRaidWide(v, y, t, R)
	for _, f in ipairs({ R.sumHead, R.none, R.nhHead, R.nhMore, R.qHead, R.qCount, R.empty, R.tonight }) do f:Hide() end
	for _, b in ipairs(R.chips) do b:Hide() end
	for _, r in ipairs(R.nh) do r:Hide() end
	if R.cueHolder then R.cueHolder:Hide() end
	for i = 1, math.max(MAX_ROWS, #v.rows) do
		local r = v.rows[i]
		if r then
			r:SetAlpha(1)
			rowMouse(r, true)
			r:Hide()
			r.c = nil
		end
	end
	v.more:Hide()
	if D.DrawRaidSide then call(D.DrawRaidSide, v, t) end
	return y
end

local function drawRaid(v, y, t)
	local c = v.scroll.content
	local R = raidPart(v)
	if D.Wide("raid") then return drawRaidWide(v, y, t, R) end
	local d = Mod.Data(ASK, said)
	local runner, sums, turn, q, nh = d.runner, d.sums, d.turn, d.queue, d.away
	-- the summoner strip
	R.sumHead:ClearAllPoints()
	R.sumHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	R.sumHead:Show()
	y = y + 26
	if #sums == 0 and runner and v.ready and v.ready:IsShown() then
		-- (round 9) the checklist above already says "Pick who summons": no strip saying it again
		for _, b in ipairs(R.chips) do b:Hide() end
		R.none:Hide()
		R.sumHead:Hide()
		y = y - 26
	elseif #sums == 0 then
		for _, b in ipairs(R.chips) do b:Hide() end
		R.none:ClearAllPoints()
		R.none:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		R.none:Show()
		y = y + 24 + (R.none.wuberWrapped and T.Spacing("caption") or 0)
	else
		R.none:Hide()
		y = layChips(R.chips, c, sums, y, turn)
	end
	y = y + 6
	-- the raiders who asked
	R.qHead:ClearAllPoints()
	R.qHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	R.qHead:Show()
	R.qCount:Show()
	R.qCount:SetText(#q == 0 and "" or (W.Plural(#q, "%d waiting", "%d waiting")))
	y = y + 24
	local n, made = math.min(#q, MAX_ROWS), false
	for i = #v.rows + 1, n do
		local okMake, row = pcall(D.Row, c, SLOT_W)
		if not okMake or not row then n = i - 1 break end
		row:SetHeight(QROW_H)
		v.rows[i] = row
		made = true
	end
	if made and W.After then W.After(0.05, function() D.Refresh(true) end) end
	local cueRows = {}
	for i = 1, #v.rows do
		local r = v.rows[i]
		if i <= n then
			D.FlatRow(r, false) -- (look 2.6) the console's queue drew it in its card; here it is its own card
			D.PaintRaidRow(r, q[i], t)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			r.placedY = nil -- (UI.Driver.Draw places it anew when summons are sold again)
			cueRows[#cueRows + 1] = y + rowTall(r)
			y = y + rowTall(r) + QROW_GAP
		else
			r:Hide()
			r.c = nil
		end
	end
	if #q > n then
		v.more:ClearAllPoints()
		v.more:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		v.more:SetText(W.Lf("+%d more", #q - n))
		v.more:Show()
		y = y + 20
	else
		v.more:Hide()
	end
	if #q == 0 then
		R.empty:ClearAllPoints()
		R.empty:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		R.empty.icon:SetVertexColor(T.RGB(d.open and "glow" or "off"))
		if not d.open then
			R.empty.text:SetText(W.L["Raid summons are stopped"])
			R.empty.sub:SetText(runner and W.L["Press Start, then raiders type 123 in raid chat"] or W.L["Your raid leader starts them"])
		else
			R.empty.text:SetText(W.L["Nobody waiting"])
			R.empty.sub:SetText(W.L["Raiders type 123 in raid chat, or click Summon me"])
		end
		local h = 56 + (R.empty.sub.wuberWrapped and (T.DrawnSize("caption") + T.Spacing("caption")) or 0)
			+ (R.empty.text.wuberWrapped and (T.DrawnSize("body") + T.Spacing("body")) or 0)
		R.empty:SetHeight(h)
		R.empty.text:SetPoint("TOPLEFT", R.empty, "TOPLEFT", 54, -(h - T.TextHeight(R.empty.text) - 3 - T.TextHeight(R.empty.sub)) / 2)
		R.empty:Show()
		y = y + h + 10
	else
		R.empty:Hide()
		y = y + 4
	end
	-- "Not here (N)": the runner may queue someone by hand
	setShown(R.nhHead, runner)
	local shown = 0
	cueParts(v, R)
	R.cueItems = { rows = cueRows, card = (#q == 0) and (y - 10) or nil }
	if runner then
		R.nhHead:ClearAllPoints()
		R.nhHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		R.nhHead.label:SetText(W.Lf("Not here (%d)", #nh))
		-- (round 30) no cue to an empty "Not here (0)": it would sit on the message above it
		if #nh > 0 then R.cueItems.nh, R.cueItems.nhText = y + 28, W.Lf("Not here (%d)", #nh) end
		Try(R.nhHead.chev, "SetRotation", R.open and (math.pi / 2) or math.pi)
		y = y + 34
		if R.open then
			shown = math.min(#nh, RAID_NH_MAX)
			for i = 1, shown do
				local r = R.nh[i]
				if not r then
					r = notHereRow(c)
					R.nh[i] = r
				end
				paintAway(r, nh[i], "away " .. i, y)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
				y = y + 36
			end
			if #nh == 0 then
				R.nhMore:SetText(d.nobody)
			elseif #nh > shown then
				R.nhMore:SetText(W.Lf("+%d more", #nh - shown))
			else
				R.nhMore:SetText("")
			end
			R.nhMore:ClearAllPoints()
			R.nhMore:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			R.nhMore:Show()
			if R.nhMore.wuberText ~= "" then y = y + 18 end
		end
	end
	if not (runner and R.open) then R.nhMore:Hide() end
	for i = shown + 1, #R.nh do paintAway(R.nh[i], nil, "away " .. i) end
	R.tonight:ClearAllPoints()
	R.tonight:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	R.tonight:SetText(W.Lf("Summoned tonight: %s", d.tonight))
	R.tonight:Show()
	R.cueHolder:Show()
	updateCue(v, R)
	return y + 28
end

local function hideRaid(v)
	local R = v.raid
	if not R then return end
	for _, f in ipairs({ R.sumHead, R.none, R.qHead, R.qCount, R.empty, R.nhHead, R.nhMore, R.tonight }) do f:Hide() end
	for _, b in ipairs(R.chips) do b:Hide() end
	for _, r in ipairs(R.nh) do r:Hide() end
	if R.cueHolder then R.cueHolder:Hide() end
	v.more:SetAlpha(1)
	for i = 1, math.max(MAX_ROWS, #v.rows) do
		if v.rows[i] then
			v.rows[i]:SetAlpha(1)
			rowMouse(v.rows[i], true)
		end
	end
end

---------------------------------------------------------------------------
-- (2.3) The raid page's side pane: every raider who asked, "Not here (N)" with a +
-- per member (the whole list, it scrolls), and the summoner strip (shards, "no Wuber")
---------------------------------------------------------------------------

local side -- the side pane's parts (made by the page's build)
local SIDE_W = 324 -- what fits in the side pane at x PAD (18 px padding, as the rider's pages)

local function buildRaidSide(holder)
	if side or type(D.SidePane) ~= "function" then return end
	local p = D.SidePane(holder)
	local c = p.content
	p.qHead = T.Text(c, "heading", "white", "LEFT", "bold")
	p.qCount = T.Text(c, "caption", "quiet", "LEFT", "regular")
	p.qCount:SetPoint("LEFT", p.qHead, "RIGHT", 8, 0)
	p.qCount:SetWidth(200)
	p.empty = T.Text(c, "sub", "quiet", "LEFT", "regular")
	p.empty:SetWidth(SIDE_W - 8)
	T.Lines(p.empty, 2) -- (2.8.2) wraps onto a second line when the words need it; the page below follows
	p.nhHead = T.Text(c, "heading", "white", "LEFT", "bold")
	p.nhNone = T.Text(c, "caption", "quiet", "LEFT", "regular")
	p.nhNone:SetWidth(SIDE_W - 8)
	T.Lines(p.nhNone, 2)
	p.nh = {}
	p.sumHead = T.Text(c, "heading", "white", "LEFT", "bold")
	p.sumHead:SetText(W.L["Summoners"])
	p.none = T.Text(c, "caption", "bad", "LEFT", "medium")
	p.none:SetWidth(SIDE_W - 8)
	p.none:SetText(W.L["Nobody summons yet: click Warlocks to pick who summons"])
	T.Lines(p.none, 2)
	side = p
end

function D.DrawRaidSide(v, t)
	local p = side
	if not p then return end
	local c = p.content
	local d = Mod.Data(ASK, said)
	local runner, sums, turn, q, nh = d.runner, d.sums, d.turn, d.queue, d.away
	local y = 4
	-- every raider who asked
	p.qHead:ClearAllPoints()
	p.qHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	p.qHead:SetText(W.Lf("Raiders (%d)", #q))
	-- (2.8.2) the hint stands beside the heading in what the heading leaves of the pane; words longer than that
	-- (a longer language) take their own line under it, whole, and the rows move down by it
	local hint = #q > 0 and W.L["click: summon next"] or ""
	local room = SIDE_W - 4 - (N(Try(p.qHead, "GetStringWidth")) or 0) - 8
	local own = hint ~= "" and (N((T.FitWidth(p.qCount, hint))) or 0) > room
	p.qCount:ClearAllPoints()
	if own then
		p.qCount:SetPoint("TOPLEFT", p.qHead, "BOTTOMLEFT", 0, -2)
		p.qCount:SetWidth(SIDE_W - 8)
	else
		p.qCount:SetPoint("LEFT", p.qHead, "RIGHT", 8, 0)
		p.qCount:SetWidth(math.max(60, math.min(200, room)))
	end
	p.qCount:SetText(hint)
	y = y + 26 + (own and (T.DrawnSize("caption") + T.Spacing("caption")) or 0)
	for i = 1, math.max(#q, #p.rows) do
		local r = p.rows[i]
		if i <= #q then
			if not r then
				r = D.Row(c, SIDE_W)
				r:SetHeight(QROW_H)
				p.rows[i] = r
			end
			D.PaintRaidRow(r, q[i], t)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			y = y + rowTall(r) + QROW_GAP
		elseif r then
			r:Hide()
			r.c = nil
		end
	end
	setShown(p.empty, #q == 0)
	if #q == 0 then
		p.empty:ClearAllPoints()
		p.empty:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		p.empty:SetText(d.open and W.L["Nobody waiting: raiders type 123 in raid chat"] or W.L["Raid summons are stopped"])
		y = y + 24 + (p.empty.wuberWrapped and (T.DrawnSize("sub") + T.Spacing("sub")) or 0)
	end
	y = y + 8
	-- "Not here (N)": the whole list, with + (the runner only)
	setShown(p.nhHead, runner)
	setShown(p.nhNone, runner and #nh == 0)
	if runner then
		p.nhHead:ClearAllPoints()
		p.nhHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		p.nhHead:SetText(W.Lf("Not here (%d)", #nh))
		y = y + 24
		if #nh == 0 then
			p.nhNone:ClearAllPoints()
			p.nhNone:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			p.nhNone:SetText(d.nobody)
			y = y + 22 + (p.nhNone.wuberWrapped and (T.DrawnSize("caption") + T.Spacing("caption")) or 0)
		end
	end
	for i = 1, math.max(#nh, #p.nh) do
		local r = p.nh[i]
		if i <= #nh then
			if not r then
				r = notHereRow(c, SIDE_W)
				p.nh[i] = r
			end
			paintAway(r, nh[i], "away side " .. i, y)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			y = y + 36
		elseif r then
			paintAway(r, nil, "away side " .. i)
		end
	end
	y = y + 8
	-- the summoners
	p.sumHead:ClearAllPoints()
	p.sumHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	y = y + 28
	setShown(p.none, #sums == 0)
	if #sums == 0 then
		for _, b in ipairs(p.chips) do b:Hide() end
		p.none:ClearAllPoints()
		p.none:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		y = y + 24 + (p.none.wuberWrapped and T.Spacing("caption") or 0)
	elseif D.LaySideChips then
		y = D.LaySideChips(p.chips, c, sums, y, turn) + 6
	end
	p.scroll:SetContentHeight(y + 6)
end

D.FOLD.raid = {
	build = buildRaidSide,
	layout = function(unfolded)
		D.wide.raid = unfolded == true
		D.Refresh(true)
		if D.RefreshNow then D.RefreshNow() end
	end,
}

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.drawRaid = drawRaid
Mod.hideRaid = hideRaid
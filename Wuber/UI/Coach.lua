-- Module: UI.Coach
-- Purpose: the cards of the first days: the first-open guide (UI.COACH), the front door and the size card; and what every card that
--   comes by itself shares with them: when it may come, where it may stand, and its face
-- API: UI.COACH, UI.EndCoach, UI.ReplayCoach, UI.CoachStep, UI.MaybeCoach, Mod.Why, UI.MaybeSize, UI.SizeCard, UI.EndSize,
--   Mod.Data, Mod.Acts, Mod.Kept (version 3: what a card shows, what its buttons do, what it remembers), Mod.Divide,
--   Mod.Busy, Mod.StandsOn, Mod.Bring, Mod.Moved, Mod.Width, Mod.Escape, Mod.Face, Mod.Buttons, Mod.PaintFace, Mod.Ring (UI.Tips and
--   UI.WhatsNew use them), Mod.CARD_W, Mod.LEAST_W, Mod.TWICE
--   (2.9.0) the size card (WuberSizeCard): "How big should Wuber be?" once per account, beside the window
--   Why(): nil, or the line /wuber why prints while the guide is held back ("First-open guide: ..."); read-only.
-- Internals: maybeCoach, stopCoachForNow, maybeFrontDoor, stopFrontDoorForNow, maybeSize, hideSize
-- Uses: UI.Kit, UI.Window
-- Later: UI.Fold (Apply, when the guide starts or stops); UI.Secure (UI.SlotButtons), UI.Driver.Mini (UI.DriveSlot); the guide waits while
--   UI.Tips' card shows (the frame WuberTipCard, read by its name).
--   The common rules for opening by itself (combat, a cinematic, the first seconds after login, another self-opening
--   thing up) are UI.MayOpen("coach") (UI.Kit); its own rules are Home in the Ride tab, no ride and no summon.
-- Events: listens MAYOPEN_CLOSED, EATS, PAGE, login, On CONFIRM_SUMMON; fires SETTINGS
-- Standalone: no
-- Test: tests/v3_cards/draw_test.lua, tests/v3_cards/data_test.lua, tests/v24/f3_l_coach_test.lua
-- From: UI.lua 4354-4522 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Coach", { "UI.Kit", "UI.Window" })
local KitMod = W.Mod("UI.Kit")
local WindowMod = W.Mod("UI.Window")
local N = KitMod.N
local call = KitMod.call
local rideActive = KitMod.rideActive
local ui = KitMod.ui
local screens = WindowMod.screens
local T = W.Theme
local UI = W.UI

-- the first-open guide's five steps: a picture, a title, one or two sentences, and the thing on the page the ring is drawn round (a step
-- is left out while its thing is not there)
local COACH = W.LWords(function() return {
	{ icon = "search", title = W.L["Where to?"], text = W.L["Type a place, like Undercity. Only drivers who match are listed."],
		target = function() return screens.home and screens.home.search end },
	{ icon = "wheel", title = W.L["Pick a driver"], text = W.L["Click a card to see the fare, then Request summon."],
		target = function() return screens.home and screens.home.header end },
	{ icon = "coin", title = W.L["Pay when you land"], text = W.L["Nothing up front. After the summon your driver opens a trade. Type the fare in the gold box and click Trade."],
		target = function() return screens.home and screens.home.clip end, ring = false }, -- (that trade is not on this page)
	{ icon = "summon", title = W.L["Sell summons too"], text = W.L["Warlocks and their friends can sell summons from the Drive tab."],
		target = function()
			for _, tab in ipairs(ui.tabs) do if tab.name == "Drive" then return tab.button end end
			return nil
		end },
	{ icon = "gear", title = W.L["Your trips and settings"], text = W.L["Trips keeps your rides. The cog has every option; hover for tips."],
		target = function() return ui.gear end },
} end)
UI.COACH = COACH

---------------------------------------------------------------------------
-- When a card may come, and where it may stand. The five cards that come by themselves share this: the guide, the front door and the
-- size card (here), the login tip (UI.Tips) and What's new (UI.WhatsNew). Each is a UI.Float card.
---------------------------------------------------------------------------

Mod.CARD_W, Mod.LEAST_W = 320, 240
Mod.TWICE = 0.25 -- (seconds) the second half of a double click never counts for what has only just come under it
local LOOK = 0.25 -- how often a card that is up is looked at (a few edges are compared, nothing is drawn)
local GAME = { "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4", "TradeFrame", "SendMailFrame" }

-- Mod.Busy() -> why none of them may come up or stay: "combat", "ride" (or its thanks page) or "summoning" (one waits for the player's
-- answer, a rider asks, this driver is in the middle of one, a raid is being summoned); nil: nothing
function Mod.Busy()
	if KitMod.inCombat() then return "combat" end
	if rideActive() or ui.screen == "thanks" then return "ride" end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.Busy) == "function" and call(DR.Busy) == true then return "summoning" end
	if type(W.incoming) == "table" and #W.incoming > 0 then return "summoning" end
	if KitMod.summonWaiting() or KitMod.raidSummonActive() then return "summoning" end
	return nil
end

local function seenRect(f, out)
	if type(f) ~= "table" or type(f.IsVisible) ~= "function" or W.Plain(call(f.IsVisible, f)) ~= true then return nil end
	return KitMod.rectOf(f, out)
end
local mine, other = {}, {} -- (this look comes four times a second: it leaves nothing behind)
local function on(f)
	local r = seenRect(f, other)
	return r ~= nil and KitMod.hits(mine, r)
end

-- Mod.StandsOn(card, over) -> "button" when it lies over a button that asks, pays or summons (the slots of UI.Secure, the big button and
-- its console, the game's own question, trade and mail); "window" when it lies over Wuber's window (over = true: it may); nil: neither
local dock -- the big button's place on the Drive page, as last told (under a cover UI.DriveSlot says nil)
function Mod.StandsOn(card, over)
	if not seenRect(card, mine) then return nil end
	dock = type(UI.DriveSlot) == "function" and call(UI.DriveSlot) or dock
	if on(dock) or on(rawget(_G, "WuberDriveButton")) or on(rawget(_G, "WuberDriveMini")) then return "button" end
	for _, b in pairs(type(UI.SlotButtons) == "function" and call(UI.SlotButtons) or {}) do if on(b) then return "button" end end
	for _, name in ipairs(GAME) do if on(rawget(_G, name)) then return "button" end end
	if not over and on(ui.phone or ui.win) then return "window" end
	return nil
end

-- Mod.Width(most) -> how wide a card is that is to stand beside the window: most (CARD_W), less where there is less room (a wide window on a small
-- screen), never under LEAST_W
function Mod.Width(most)
	most = most or Mod.CARD_W
	local r = seenRect(ui.win) and seenRect(ui.phone or ui.win)
	local sw = N(call(UIParent.GetWidth, UIParent)) or 0
	if not r or sw <= 0 then return most end
	local room = math.floor(math.max(r.l, sw - r.r)) - 13 -- (UI.Float's 12 beside the window)
	return room >= Mod.LEAST_W and math.min(room, most) or most
end

local up = {} -- [card] = its rules, while it is up

-- Mod.Bring(card, rules) -> true when it stands. rules: over (it may lie over the window: only for a card the player asked for), why()
-- -> a reason of its own to go, aside(reason) puts it away for now, look() at each look,
-- knew: what Mod.Busy said when it was shown all the same (only the in-game check does that: every other way in asks first). A card that has no place clear of the buttons
-- is gone again before it was seen. While the mouse is on it, it stays: under it nothing else can be clicked (UI.Cover).
function Mod.Bring(card, rules)
	if card.open then return card:Open(true) end
	card.trying = true
	local stands = card:Open(true)
	if stands and Mod.StandsOn(card, rules.over) then
		card:Hide()
		stands = false
	end
	card.trying = nil
	if not stands then return false end
	up[card] = rules
	local watch = {}
	card.watch = watch -- (closed and opened again between two looks: still one that looks)
	local function again()
		if card.watch ~= watch then return end
		if not card.open then
			up[card] = nil
			return
		end
		local why = Mod.Busy()
		if why == rules.knew then why = nil end
		why = why or (rules.why and rules.why()) or nil
		if not why and W.Plain(card:IsMouseOver()) ~= true then why = Mod.StandsOn(card, rules.over) end
		if why then return rules.aside(why) end
		if rules.look then rules.look() end
		W.After(LOOK, again)
	end
	W.After(LOOK, again)
	return true
end

-- the game asks "accept the summon?": every one of them goes at once
W.On("CONFIRM_SUMMON", function()
	for card, rules in pairs(up) do if card.open then W.Safe("cards", rules.aside, "summoning") end end
end)

-- Mod.Moved(card): what is in it, or the window, has another size by a click on this very card. UI.Float leaves a card alone while the
-- mouse is on it; here it has to step aside at once, or the window would lie under it.
function Mod.Moved(card)
	card.IsMouseOver = function() return false end
	W.Safe("cards", card.SetTitle, card, nil) -- (it has no title of its own; this lays it out and finds its place again)
	card.IsMouseOver = nil
end

-- Mod.Escape(card, on): while it is up the first Escape closes the card, the next one the window (as a sheet in the window does it: the
-- card takes the window's place in the game's list)
local taken
function Mod.Escape(card, on)
	local list = rawget(_G, "UISpecialFrames")
	if type(list) ~= "table" then return end
	local name, from, to = card.name, "WuberFrame", nil
	if on then
		if taken then return end
		to = name
	else
		if taken ~= name then return end
		from, to = name, "WuberFrame"
	end
	for i = 1, #list do
		if list[i] == from then
			list[i] = to
			taken = on and name or nil
			return
		end
	end
end

-- What each card shows by (Mod.Data). Settings and the ride are asked for each time, not kept.
--   guide  step (which of UI.COACH), place and of ("Tip 2 of 5": only the steps whose thing is on the screen count)
--   door   lock (true: the words for a Warlock)
--   size   picked (true once a size was clicked: closing the window then counts as Done)
Mod.Kept = { guide = { view = "guide", step = 1, place = 1, of = 1 }, door = { view = "door" }, size = { view = "size" } }

-- set by the drawing below. away(view) puts a card off the screen, sizeMoved() is told that a click has changed the window's size.
local away, sizeMoved

-- [data]

-- (the last three: the wide ones of the Chinese files)
local ENDS = { ".", "?", "!", "\227\128\130", "\239\188\159", "\239\188\129" } -- (matched, never drawn)

-- Mod.Divide(text) -> its first sentence, the rest: the large line of a card and the quiet one under it. A full stop at the end of the
-- large one goes. A text of one sentence comes back whole.
function Mod.Divide(text)
	local first, last
	for _, mark in ipairs(ENDS) do
		local from, to = text:find(mark, 1, true)
		-- (a mark of our own letters ends a sentence only before a space, and "..." never does)
		while from and #mark == 1 and (text:sub(to + 1, to + 1) ~= " " or text:sub(from - 1, from - 1) == ".") do
			from, to = text:find(mark, to + 1, true)
		end
		if from and (not first or from < first) then first, last = from, to end
	end
	local rest = first and text:sub(last + 1):match("^%s*(.+)$")
	if not rest then return text end
	local stop = text:sub(first, last)
	return text:sub(1, (stop == "." or stop == ENDS[4]) and first - 1 or last), rest
end

-- does this player drive, or summon for a driver?
local function drivesToo()
	if type(W.IsWarlock) == "function" and call(W.IsWarlock) == true then return true end
	local DR = W.Drive
	local role = type(DR) == "table" and type(DR.Role) == "function" and call(DR.Role) or nil
	return role == "driver" or role == "helper"
end

local view = {}

-- Mod.Data(arg, out) -> out: icon, step (the small line above), title (the large one), line (the quiet one) and the buttons main and
-- quiet. The size card also has sizes and size (the choices and the one it is), and for a driver driveLine, driveSizes and driveSize.
-- arg: one of Mod.Kept.
local FIELDS = { "icon", "step", "title", "line", "main", "quiet", "sizes", "size", "driveLine", "driveSizes", "driveSize" }
function Mod.Data(arg, out)
	out = out or {}
	for _, name in ipairs(FIELDS) do out[name] = nil end
	out.view = arg.view
	view[arg.view](arg, out)
	return out
end

function view.guide(arg, out)
	local tip = UI.COACH[arg.step]
	out.icon, out.title, out.line = tip.icon, tip.title, tip.text
	out.step = W.Lf("Tip %s of %s", arg.place, arg.of)
	local nextTip, skipTip = W.L["Show the next tip."], W.L["Hide these tips. Settings > Riding > Tips > Replay shows them again."]
	if arg.place >= arg.of then
		out.main = { label = W.L["Got it"], act = "next", arg = arg.step, style = "primary" }
	else
		out.main = { label = W.L["Next"], act = "next", arg = arg.step, style = "primary", tipTitle = W.L["Next tip"], tip = nextTip }
		out.quiet = { label = W.L["Skip tips"], act = "skip", style = "dark", tip = skipTip }
	end
end

function view.door(arg, out)
	if arg.lock then
		out.title, out.line = Mod.Divide(W.L["Riders pay for summons. Wuber finds them for you: in the app, in whispers and in public chat. You press one big button."])
		out.main = { label = W.L["See what it takes"], act = "door", arg = "lock", style = "primary" }
		out.quiet = { label = W.L["Later"], act = "doorLater", style = "dark" }
	else
		out.title, out.line = Mod.Divide(W.L["Have a Warlock friend? You can run the service together"])
		out.main = { label = W.L["Show me"], act = "door", arg = "friend", style = "primary" }
		out.quiet = { label = W.L["No thanks"], act = "doorLater", style = "dark" }
	end
end

function view.size(_, out)
	local fitTip, buttonTip = W.L["A size made for your screen by itself."], W.L["The big button's own size."]
	local doneTip = W.L["Keeps this size. You can change it any time in Settings, This window."]
	out.title = W.L["How big should Wuber be?"]
	out.line = W.L["Click a size: the window changes at once. You can change it any time in Settings, This window."]
	out.sizes = {
		{ value = "small", label = W.L["Small"] },
		{ value = "medium", label = W.L["Medium"] },
		{ value = "large", label = W.L["Large"] },
		{ value = "fit", label = W.L["Fit my screen"], tip = fitTip },
	}
	out.size = UI.SizeChoice and UI.SizeChoice() or "fit"
	if drivesToo() then
		out.driveLine = W.L["Driving window: the console under your big button."]
		out.driveSizes = {
			{ value = "small", label = W.L["Small"] },
			{ value = "medium", label = W.L["Medium"], tip = buttonTip },
			{ value = "large", label = W.L["Large"] },
		}
		out.driveSize = UI.DriveSizeChoice and UI.DriveSizeChoice() or "medium"
	end
	out.main = { label = W.L["Done"], act = "sizeDone", style = "primary", tip = doneTip }
end

-- [acts]

-- Nothing here asks for a ride, pays or posts.
Mod.Acts = {}

-- Next (or Got it) under the step that was shown. The second half of a double click does not turn the page that has just come.
function Mod.Acts.next(step)
	local kept, at = Mod.Kept.guide, GetTime()
	if step ~= kept.step or (kept.turned and at - kept.turned < Mod.TWICE) then return true end
	kept.turned = at
	if step >= #UI.COACH then UI.EndCoach() else UI.CoachStep(step + 1) end
	return true
end

function Mod.Acts.skip()
	UI.EndCoach()
	return true
end

-- the front door: See what it takes (a Warlock) or Show me (a Warlock's friend, who gets the Drive tab with it)
function Mod.Acts.door(who)
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if c then c.frontDoor = true end
	if who ~= "lock" then
		if c then c.driveTab = true end
		if type(WindowMod.syncTabs) == "function" then call(WindowMod.syncTabs) end
	end
	away("door")
	UI.Show("drive")
	return true
end

function Mod.Acts.doorLater()
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if c then c.frontDoor = true end
	away("door")
	UI.Refresh(true)
	return true
end

function Mod.Acts.size(value)
	Mod.Kept.size.picked = true
	if UI.SetSize then UI.SetSize(value) end
	sizeMoved()
	return true
end

function Mod.Acts.driveSize(value)
	Mod.Kept.size.picked = true
	if UI.SetDriveSize then UI.SetDriveSize(value) end
	return true
end

function Mod.Acts.sizeDone()
	UI.EndSize()
	return true
end

-- [draw]

-- The face these cards share: a picture at the left, a small line, one large line, a quiet one under it, a gold button and a quiet one.
local PIC, X_ROOM = 58, 22 -- (X_ROOM: what the lines beside the x leave free for it)
local WORDS = { "icon", "step", "title", "line" }

-- a small picture on a soft disc; p:Show(name)
local function disc(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetSize(PIC, PIC)
	p.disc = T.Circle(p, PIC, "accent", "BACKGROUND")
	p.disc:SetAllPoints(p)
	T.OnTheme(p.disc, function(self) self:SetVertexColor(T.RGB("accent", 0.18)) end)
	p.disc:SetVertexColor(T.RGB("accent", 0.18))
	p.icon = T.Icon(p, "star", 28, "accent", "ARTWORK")
	p.icon:SetPoint("CENTER", p, "CENTER", 0, 0)
	return p
end

local function lines(text, size, weight, width)
	if not text or text == "" then return 0 end
	local n = T.ParaLines(text, size, weight, width)
	return n * T.DrawnSize(size) + (n - 1) * T.Spacing(size)
end

-- Mod.Face(card, opts): opts.portal (a portal in place of the picture), opts.plain (no picture), opts.colour (of the large line), opts.tallest() -> the list of
-- { title, line } this card may show: it is as tall as the tallest from the start, so its buttons stay under the mouse
function Mod.Face(c, opts)
	local pad, gap, small = T.Look("pad.card"), T.Look("gap.usual"), T.Look("gap.small")
	local h = CreateFrame("Frame", nil, c.card)
	if not opts.plain then c.pic = opts.portal and W.FX.Portal(h, PIC, { ring = true }) or disc(h) end
	local tallPic, side = c.pic and PIC or 0, c.pic and PIC + gap or 0
	local words = CreateFrame("Frame", nil, h)
	local col = T.Column(words, { pad = 0, gap = "gap.small", width = Mod.CARD_W })
	c.step = T.Text(col.body, "caption", "quiet", "LEFT", "medium")
	c.text = T.Text(col.body, "heading", opts.colour or "white", "LEFT", "bold")
	c.line = T.Text(col.body, "body", "quiet", "LEFT", "medium")
	local function clear(part)
		local free = CreateFrame("Frame", nil, col.body)
		free:SetSize(X_ROOM, 1)
		return col:Row({ part, free }, { fill = part, gap = 0 })
	end
	if opts.step then
		col:Add(c.step)
	else
		c.step:Hide()
	end
	col:Add(clear(c.text))
	col:Add(c.line, { gap = "gap.usual" })
	c.words = col
	local least, leastAt = 0, nil
	local function tallest(wide)
		if not opts.tallest then return 0 end
		if leastAt ~= wide then
			least, leastAt = 0, wide
			for _, it in ipairs(opts.tallest()) do
				least = math.max(least, lines("1", "caption", "medium", wide) + small + lines(it[1], "heading", "bold", wide - X_ROOM)
					+ (it[2] and gap + lines(it[2], "body", "medium", wide) or 0))
			end
		end
		return c.main and c.main:IsShown() and least or 0
	end
	function h.Fit(_, width)
		local wide = width - side
		local tall = col:Fit(wide)
		local all = math.max(tallPic, tall)
		h:SetSize(width, math.max(all, tallest(wide)))
		words:SetSize(wide, tall)
		T.PlaceOnce(words, "TOPLEFT", h, "TOPLEFT", side, -math.floor((all - tall) / 2))
		if c.pic then T.PlaceOnce(c.pic, "TOPLEFT", h, "TOPLEFT", 0, -math.min(math.floor((all - PIC) / 2), gap)) end
		return h:GetHeight()
	end
	h:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -pad)
	c.head = h
	c.air = CreateFrame("Frame", nil, c.column.body) -- (its room in the card's column: the head itself starts higher, beside the x)
	c.air:SetSize(1, 1)
	local above = pad + c.x:GetHeight() - 4
	function c.air.Fit(_, width) return math.max(1, h:Fit(width) - above) end
	c.column:Add(c.air)
end

-- Mod.Buttons(card, quiet): the gold button, with quiet the second one beside it
function Mod.Buttons(c, quiet)
	c.main = T.Pill(c.column.foot, "", "primary", 150)
	if not quiet then return c.column:Foot(c.main, { gap = "gap.big" }) end
	c.quiet = T.Pill(c.column.foot, "", "dark", 90)
	c.pair = { c.main, c.quiet }
	c.column:Foot(c.column:Row(c.pair, { fill = c.main }), { gap = "gap.big" })
end

-- Mod.PaintFace(card, data, mod): the words and the buttons as the data says, and the card as tall as they are
function Mod.PaintFace(c, d, mod)
	if T.Changed(c, d, WORDS) then
		if c.pic and c.pic.icon and d.icon then T.SetIcon(c.pic.icon, d.icon) end
		c.step:SetText(d.step or "")
		c.text:SetText(d.title or "")
		c.line:SetText(d.line or "")
	end
	if c.main then c.main:Offer(d.main, mod) end
	if c.quiet then c.quiet:Offer(d.quiet, mod) end
	if c.pair then c.column:Row(c.pair, { fill = d.main and c.main or c.quiet }) end
end

-- Mod.Ring(ring, target) -> ring: a soft line round the thing a card is about; it breathes, and it never takes the mouse
function Mod.Ring(r, target)
	if not r then
		r = CreateFrame("Frame", nil, ui.win)
		r:EnableMouse(false)
		r.edge = T.Edge(r, "glow", 12, "OVERLAY", 0, 2)
		r.ag = r:CreateAnimationGroup()
		r.ag:SetLooping("BOUNCE")
		local a = r.ag:CreateAnimation("Alpha")
		a:SetFromAlpha(1)
		a:SetToAlpha(0.35)
		a:SetDuration(0.8)
	end
	r:SetFrameStrata(ui.strata or "HIGH") -- (the window may have been raised over the world map)
	local host = target.GetFrameLevel and target or target:GetParent() -- (a heading is no frame)
	r:SetFrameLevel((tonumber(host:GetFrameLevel()) or 0) + 10)
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
	r:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
	r:SetAlpha(1)
	r:Show()
	if T.ReduceMotion() then r.ag:Stop() else r.ag:Play() end -- (Reduce motion: it stands still, lit)
	return r
end

local cards, make = {}, {}

function make.guide()
	local c = UI.Float("WuberGuideCard", { near = "window", width = Mod.CARD_W,
		closeTip = W.L["Hide these tips. Settings > Riding > Tips > Replay shows them again."],
		onClose = function(byPlayer) if byPlayer and ui.coaching then UI.Act(Mod, "skip") end end })
	Mod.Face(c, { step = true, tallest = function()
		local list = {}
		for i, tip in ipairs(UI.COACH) do list[i] = { tip.title, tip.text } end
		return list
	end })
	Mod.Buttons(c, true)
	c.next, c.skip = c.main, c.quiet
	return c
end

function make.door()
	local c = UI.Float("WuberFrontDoorCard", { what = "frontDoor", near = "window", width = Mod.CARD_W,
		onClose = function() Mod.Escape(cards.door, false) end })
	Mod.Face(c, { portal = true })
	Mod.Buttons(c, true)
	c.go, c.skip = c.main, c.quiet
	return c
end

local function choices(c, list, value, act)
	return T.Segmented(c.column.body, list, value, function(v) UI.Act(Mod, act, v) end, Mod.CARD_W - 2 * T.Look("pad.card"), 34,
		{ byLabel = true, pad = 6, stackIfTight = true })
end

function make.size()
	local c = UI.Float("WuberSizeCard", { what = "size", near = "window", width = Mod.CARD_W,
		closeTip = W.L["Keeps the size you have now. You can change it any time in Settings, This window."],
		onClose = function(byPlayer) if byPlayer then UI.Act(Mod, "sizeDone") end end })
	local d = Mod.Data(Mod.Kept.size)
	Mod.Face(c, { plain = true })
	c.seg = c.column:Add(choices(c, d.sizes, d.size, "size"), { gap = "gap.big" })
	c.driveLine = c.column:Add(T.Text(c.column.body, "body", "white", "LEFT", "medium"), { gap = "gap.big" })
	Mod.Buttons(c)
	c.done = c.main
	return c
end

local out = {}
-- draws a card as it is to be now (made at its first time) -> the card
local function paint(which)
	local c = cards[which] or make[which]()
	cards[which] = c
	out[which] = Mod.Data(Mod.Kept[which], out[which])
	local d = out[which]
	if not c.open then c.wide = Mod.Width() end
	Mod.PaintFace(c, d, Mod)
	if c.seg then
		c.seg:SetValue(d.size)
		c.driveLine:SetText(d.driveLine or "")
		if d.driveSizes and not c.driveSeg then c.driveSeg = c.column:Add(choices(c, d.driveSizes, d.driveSize, "driveSize")) end
		if c.driveSeg then
			c.driveSeg:SetShown(d.driveSizes ~= nil)
			if d.driveSize then c.driveSeg:SetValue(d.driveSize) end
		end
	end
	c.column:Layout()
	return c
end

function away(which) if cards[which] then cards[which]:Hide() end end

-- [end]

---------------------------------------------------------------------------
-- First-open coach marks: five short tips beside the window (finding, paying, driving), a ring round the thing each is about,
-- skippable; done only on "Got it", "Skip tips" or the x (review #22), Settings > Replay tips again
---------------------------------------------------------------------------

local function refold()
	-- the window folds while the tips run and may open out again after (UI.Fold loads later)
	if UI.Fold and type(UI.Fold.Apply) == "function" then W.Safe("fold", UI.Fold.Apply) end
end

local function guideUp() return ui.coach ~= nil and ui.coach.open == true end

-- hides the tips; done = they were read or skipped (W.db.coach), else they come back
local function hideCoach(done)
	ui.coaching = false
	refold()
	if done and W.db then
		W.db.coach = true
		ui.coachStep, Mod.asked = nil, nil
		W.Fire("SETTINGS", "coach")
	end
	local b = ui.coach
	if not b then return end
	if b.ring then
		b.ring.ag:Stop()
		b.ring:Hide()
	end
	if done then b:Close(true) else b:Hide() end
end

function UI.EndCoach() hideCoach(true) end

-- Settings > Replay tips: the tips again from the first, on Home
function UI.ReplayCoach()
	if W.db then W.db.coach = false end
	ui.coachTried, ui.coachStep, ui.coachNoRoom = false, nil, nil
	ui.homeList = true
	hideCoach(false)
	Mod.asked = true
	if type(UI.CloseSettings) == "function" and ui.settingsOpen then call(UI.CloseSettings, true) end
	if ui.tab ~= "Ride" then call(UI.SelectTab, "Ride") end
	UI.Show("home")
	UI.Refresh(true)
end

local maybeCoachAgain -- (maybeCoach, for its own timer)
local function coachLater(secs)
	if ui.coachRetry then return end
	ui.coachRetry = true
	W.After(secs or 1, function() ui.coachRetry = false maybeCoachAgain() end)
end

local function stopCoachForNow()
	if not ui.coaching then return end
	-- a ride, another tab or screen, or closing the window: hidden for now, never "done"
	-- (only Got it / Skip tips / the x are); they come back on Home where they were
	hideCoach(false)
	ui.coachTried = false
end

-- the game needs the place, or there is none: gone for now, and it starts again where it was when the rules allow
local GUIDE = { aside = function(why)
	stopCoachForNow()
	ui.coachNoRoom = (why == "window" or why == "button") or nil
	coachLater(ui.coachNoRoom and 5 or 1)
end }

function UI.CoachStep(i)
	local tip = COACH[i]
	local win = ui.win
	if not (ui.coach and tip and win and win:IsShown()) then
		hideCoach(false)
		return
	end
	if ui.screen == "home" and not ui.homeList then
		ui.homeList = true
		if type(UI.RefreshNow) == "function" then UI.RefreshNow() else UI.Refresh(true) end
	end
	if not ui.coachBarHooked then
		ui.coachBarHooked = true
		UI.OnBarSync(function()
			if ui.coaching and guideUp() then UI.CoachStep(ui.coachStep or 1) end
		end)
	end
	local target = tip.target()
	if not (target and target:IsVisible()) then
		-- nothing to point at (e.g. no Drive tab): the next tip, or the end
		if i < #COACH then return UI.CoachStep(i + 1) end
		UI.EndCoach()
		return
	end
	local pos, total = 0, 0
	for k = 1, #COACH do
		local t = COACH[k].target()
		if t and t:IsVisible() then
			total = total + 1
			if k <= i then pos = total end
		end
	end
	local kept = Mod.Kept.guide
	ui.coachStep, kept.step, kept.place, kept.of = i, i, pos, total
	local b = paint("guide")
	GUIDE.over = Mod.asked == true
	if not Mod.Bring(b, GUIDE) then return GUIDE.aside("window") end
	if tip.ring ~= false then b.ring = Mod.Ring(b.ring, target) elseif b.ring then b.ring:Hide() end
end

-- the login tip card is up (Help > Show a tip before the guide has run): the guide waits for a later look
local function tipUp()
	-- (the frame by its name: asking UI.Tips for its card would build it on every first look)
	local c = rawget(_G, "WuberTipCard")
	return type(c) == "table" and type(c.IsShown) == "function" and c:IsShown() and true or false
end

-- Starts the tips on the first open (and after an interruption: where they were): Home, no
-- ride, nothing else on top (not the login tip card either).
local function maybeCoach()
	if ui.coaching or ui.coachTried or not W.db or W.db.coach == true then return end
	local win = ui.win
	if not (win and win:IsShown()) or ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" then return end
	if rideActive() then return end
	if ui.coachNoRoom and ui.coachRetry then return end -- (there was no place for it a moment ago)
	if not UI.MayOpen("coach") or Mod.Busy() then
		-- held by a common rule (combat, a cinematic, just logged in, the tip card, a summon): one look again shortly
		return coachLater()
	end
	ui.coachTried = true
	ui.coaching = true
	if not ui.homeList then
		ui.homeList = true
		UI.Refresh(true)
	end
	refold()
	-- a token: a timer from an earlier queueing (left Home, came back) must not start the tips
	ui.coachToken = (ui.coachToken or 0) + 1
	local token = ui.coachToken
	W.After(0.6, function()
		if not ui.coaching or ui.coachToken ~= token then return end
		if ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" or not UI.MayOpen("coach") or Mod.Busy() then
			ui.coaching, ui.coachTried = false, false
			refold()
			return coachLater()
		end
		ui.coach = ui.coach or paint("guide")
		UI.CoachStep(ui.coachStep or 1)
	end)
end
UI.MaybeCoach = maybeCoach
maybeCoachAgain = function() UI.MaybeCoach() end

-- the common rules' lines (UI.MayOpen's reasons)
local GATE_WHY = W.LWords(function() return {
	combat = W.L["First-open guide: not in combat."],
	cinematic = W.L["First-open guide: not during a cinematic."],
	login = W.L["First-open guide: shows a few seconds after login."],
	other = W.L["First-open guide: waits for the card on screen to close."],
} end)

-- /wuber why: nil while the guide shows, once it is done (Got it or Skip tips), or when no rule
-- holds it back; else one line naming the first of maybeCoach's rules that does. Read-only.
function Mod.Why()
	if ui.coaching or not W.db or W.db.coach == true then return nil end
	if ui.coachTried then return W.L["First-open guide: stopped for this session. The Replay button on the Login tips row of Settings, Riding, starts it again."] end
	local win = ui.win
	if not (win and win:IsShown()) then return W.L["First-open guide: it shows when you open Wuber."] end
	if ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" then
		return W.L["First-open guide: it shows on the Ride tab's first screen."]
	end
	if rideActive() then return W.L["First-open guide: not during a ride."] end
	if tipUp() then return W.L["First-open guide: waiting for the tip card to close."] end
	local okGate, gate = UI.MayOpen("coach")
	if not okGate then return GATE_WHY[gate] end
	if Mod.Busy() then return W.L["First-open guide: not during a ride."] end -- (a summon is part of one)
	return nil
end

---------------------------------------------------------------------------
-- First-open front-door cards (once per character): Warlocks see why riders pay;
-- other classes are offered the Drive tab to run a service with a Warlock friend.
---------------------------------------------------------------------------

local function doorUp() return ui.frontDoor ~= nil and ui.frontDoor.open == true end

local function stopFrontDoorForNow()
	if not ui.frontDoor then return end
	away("door")
	ui.frontDoorTried = false
end

local maybeFrontDoorAgain
local function doorLater(secs)
	if ui.frontDoorRetry then return end
	ui.frontDoorRetry = true
	W.After(secs or 1, function() ui.frontDoorRetry = false maybeFrontDoorAgain() end)
end

local DOOR = { aside = function(why)
	stopFrontDoorForNow()
	doorLater((why == "window" or why == "button") and 5 or 1)
end }

local function maybeFrontDoor()
	if ui.frontDoorTried or not W.db or W.db.coach ~= true then return end
	local win = ui.win
	if not (win and win:IsShown()) or ui.splashing or ui.settingsOpen or ui.tab ~= "Ride" or ui.screen ~= "home" then return end
	if rideActive() or ui.coaching then return end
	local c = type(W.Char) == "function" and call(W.Char) or nil
	if type(c) ~= "table" or c.frontDoor == true then return end
	local isLock = call(W.IsWarlock) == true
	if isLock then
		if c.welcomed == true or c.wizard == true then return end
		if type(W.Drive) == "table" and type(W.Drive.IsOpen) == "function" and call(W.Drive.IsOpen) == true then return end
	else
		if c.driveTab == true then return end
		if type(W.Drive) == "table" and type(W.Drive.Role) == "function" and call(W.Drive.Role) ~= nil then return end
	end
	if ui.frontDoorRetry then return end
	if not UI.MayOpen("frontDoor") or Mod.Busy() then return doorLater() end
	ui.frontDoorTried = true
	Mod.Kept.door.lock = isLock
	ui.frontDoor = paint("door")
	local portal = ui.frontDoor.pic
	portal:Set({ open = 0 })
	if not Mod.Bring(ui.frontDoor, DOOR) then return DOOR.aside("window") end
	portal:Set({ open = 1 })
	Mod.Escape(ui.frontDoor, true)
end
maybeFrontDoorAgain = maybeFrontDoor

-- a fight or a cinematic closes them (UI.GameClosed): never "done", and they come back when the rules allow
W.Listen("MAYOPEN_CLOSED", function(reason)
	if ui.coaching then GUIDE.aside(reason) end
	if doorUp() then DOOR.aside(reason) end
end)

-- (2.8.2) a Wuber Eats offer or order went live while a first-session card is up: it goes away for now (never "done")
-- and comes back once nothing is live (UI.MayOpen holds both while UI.EatsLive())
W.Listen("EATS", function(what)
	if what ~= "offer" and what ~= "order" and what ~= "accepted" then return end
	if not (type(UI.EatsLive) == "function" and UI.EatsLive()) then return end
	if ui.coaching then GUIDE.aside("eats") end
	if doorUp() then DOOR.aside("eats") end
end)

---------------------------------------------------------------------------
-- (2.9.0) The size card: "How big should Wuber be?", once per account (W.db.sizeAsked), on the first open and, once,
-- for players set up before 2.9.0. It stands beside the window, never over it: the window itself is the preview; where there is
-- no room beside it, it waits.
-- Small / Medium / Large / Fit my screen apply at once (UI.SetSize); a Warlock (or a crew member) picks the driving
-- window's size too (UI.SetDriveSize). Done or the x end it for good, and so does closing the window after a pick; a
-- fight, a cinematic, a ride or closing the window put it away for now (the next open brings it back). It never holds
-- a ride up and is last in line (UI.MayOpen("size"), rank 13): it waits for every other card, and until the first-open guide is
-- done (it used to flash up for a second before the guide), and steps aside (comes back later) when another card comes while it shows.
---------------------------------------------------------------------------

local function hideSize(done)
	if done and type(W.db) == "table" then W.db.sizeAsked = true end
	ui.sizeUp = false
	if ui.sizeCard then if done then ui.sizeCard:Close() else ui.sizeCard:Hide() end end
end

local maybeSizeAgain
local function sizeLater(secs)
	if ui.sizeRetry then return end
	ui.sizeRetry = true
	W.After(secs or 1, function()
		ui.sizeRetry = false
		maybeSizeAgain()
	end)
end

-- another card that came by itself: What's new, a tip, an offer (one card at a time)
local function otherUp() return type(UI.OtherCardUp) == "function" and UI.OtherCardUp("WuberSizeCard") or nil end

local SIZE = {
	why = function()
		if not (ui.win and ui.win:IsShown()) then return "shut" end
		return (W.db.coach ~= true or ui.coaching or ui.splashing or otherUp()) and "other" or nil
	end,
	aside = function(why)
		-- the window was closed: a pick made is kept for good. No place beside the window after a pick (it is larger now): the same.
		local done = Mod.Kept.size.picked and (why == "shut" or why == "window")
		hideSize(done)
		if not done and why ~= "shut" then sizeLater(why == "window" and 5 or 1) end
	end,
}

-- the card when it is due and the window is open; held back (a look again each second while the window is open) by the
-- first-open guide, the splash, a ride and the common rules
local function maybeSize()
	if ui.sizeUp or type(W.db) ~= "table" or W.db.sizeAsked == true then return end
	local win = ui.win
	if not (win and win:IsShown()) then return end
	if Mod.Busy() or SIZE.why() or not UI.MayOpen("size") then return sizeLater() end
	Mod.Kept.size.picked = false
	ui.sizeCard = paint("size")
	if not Mod.Bring(ui.sizeCard, SIZE) then return sizeLater(5) end
	ui.sizeUp = true
	return true
end
UI.MaybeSize = maybeSize
maybeSizeAgain = function() UI.MaybeSize() end

function sizeMoved()
	local c = ui.sizeCard
	if not (c and c.open) then return end
	c.wide = Mod.Width()
	paint("size")
	Mod.Moved(c)
	local on = Mod.StandsOn(c)
	if on then SIZE.aside("window") end
end

-- UI.SizeCard() -> the card (nil until it was first shown); UI.EndSize() ends it for good, as Done does
function UI.SizeCard() return ui.sizeCard end
function UI.EndSize() hideSize(true) end

W.Listen("PAGE", function()
	if ui.win and ui.win:IsShown() then UI.MaybeSize() end
end)
W.Listen("MAYOPEN_CLOSED", function() if ui.sizeUp then SIZE.aside("combat") end end)
-- the window opening (the PAGE event fires only when the page changes): a look a moment later
local function hookWindow()
	local win = ui.win
	if ui.sizeHooked or not (win and type(win.HookScript) == "function") then return end
	ui.sizeHooked = true
	pcall(win.HookScript, win, "OnShow", function() W.After(0.5, function() W.Safe("size card", UI.MaybeSize) end) end)
	pcall(win.HookScript, win, "OnHide", function() if ui.sizeUp and not win:IsShown() then W.Safe("size card", SIZE.aside, "shut") end end)
end
W.OnLogin(function()
	W.After(0, hookWindow)
	W.After(3, function()
		hookWindow()
		W.Safe("size card", UI.MaybeSize)
	end)
end)

-- internals other modules use (bound at load by later modules, or called late)
-- (2.9.0) the size card's own show and hide: the layout scenes call them (UI.MaybeSize is the way in for everything else)
Mod.maybeSize, Mod.hideSize = maybeSize, hideSize
Mod.maybeCoach = maybeCoach
Mod.stopCoachForNow = stopCoachForNow
Mod.maybeFrontDoor = maybeFrontDoor
Mod.stopFrontDoorForNow = stopFrontDoorForNow

-- Module: UI.InFlight
-- Purpose: the cards that come by themselves outside Wuber's window, beside those of UI.Bird: the offer while you fly (a flight
--   path with at least 90 s left and an open driver where it lands, once per flight), the Wuber Helper cards ("Find drivers
--   faster", "Get Wuber Helper", the web address to copy), the Mage tip and the question about the realm's type.
--   (3.0.0) They are UI.Float cards, drawn from plain data (Mod.Data); every click is a named act (Mod.Acts). The functions of all
--   but the first keep their names on UI.Bird's module table.
-- API: Mod.Data, Mod.Acts, Mod.Kept, Mod.Check, Mod.Refresh, Mod.Hide, Mod.Card, Mod.Driver, Mod.Why, UI.HelperCopyBox, UI.HideHelperCopy, UI.ShowHelperCopy
--   Refresh(): while the offer is up, reads the driver, the price and the time left again (the step calls it each second); false when no open driver is left
-- Internals: divide, bare, head, buttons, address, signal, window, inAir, make, paint, bring, away, redraw, onTaxi, flightLeft, rideBlocks,
--   placeKey, pickDriver (skips a driver whose summon is not faster than the flight left), keepOffer, overWindow, onLand, wireLand, startWatch, beginFlight
-- Sets: UI.Bird's HelperCard, HideHelperNudge, ShowHelperNudge; MageTipCard, TryMageTip, HideMageTip, MageTipWhy, MageTipSetUp, MageTipHow;
--   RealmAskCard, TryRealmAsk, HideRealmAsk, RealmAskWhy, RealmAskPick, RealmAskWanted; GetHelperCard, ShowGetHelper, HideGetHelper, GetHelperWhy
-- Uses: UI.Kit, UI.Bird
-- Later: UI.Map.Map (RedrawSoon), Theme.Stack (T.Column, T.Changed), FX.Effects (FX.Portal), UI.Secure (UI.Picked), UI.Eats.Card (Eats.Brand, Eats.Picture)
-- Events: listens On PLAYER_CONTROL_LOST, On TAXIMAP_CLOSED, On PLAYER_REGEN_DISABLED,
--   On PLAYER_ENTERING_WORLD, Listen RIDE (from the first flight: On PLAYER_CONTROL_GAINED), Listen MAYOPEN_CLOSED;
--   for the Helper cards, the Mage tip and the realm question also login, Listen MAYOPEN_CLOSED, PAGE, SETTINGS, DRIVE_PAID, DRIVE_RAID_DONE,
--   DRIVE_MODE, RIDE, On PLAYER_ENTERING_WORLD and the window's OnShow and OnHide;
--   fires SETTINGS (midFlight, from "Don't show")
-- Standalone: no
-- Test: tests/v24/inflight_test.lua, tests/v3_inflight/data_test.lua, tests/v3_inflight/draw_test.lua
-- From: new in Wuber 2.4 (part 6)

local _, W = ...
local Mod = W.Module("UI.InFlight", { "UI.Kit", "UI.Bird" })
local KitMod = W.Mod("UI.Kit")
local BirdMod = W.Mod("UI.Bird")
local N = KitMod.N
local S = KitMod.S
local call = KitMod.call
local duration = KitMod.duration
local inCombat = KitMod.inCombat
local money = KitMod.money
local myKey = KitMod.myKey
local rideActive = KitMod.rideActive
-- two of the questions the cards ask before they come (UI.Kit)
local inRaidOrInstance, summonWaiting = KitMod.inRaidOrInstance, KitMod.summonWaiting
local T = W.Theme
local UI = W.UI

local CHECK = 1 -- a card that is up looks at its surroundings this often (seconds)

-- a drawn part of Wuber Eats (Eats.Brand, Eats.Picture), nil when Eats is not loaded
local function eatsPart(name, ...)
	local fn = type(W.Eats) == "table" and W.Eats[name]
	local ok, part = pcall(fn or error, ...)
	return ok and type(part) == "table" and part or nil
end

local HELPER_URL, MAGE_URL = "wuber.io/helper", "wuber.io/mage"
local REALM_TYPES = { { id = "PvE", label = "PvE" }, { id = "PvP", label = "PvP" }, { id = "RP", label = "RP" },
	{ id = "RPPvP", label = "RP-PvP" }, { id = "HC", label = "Hardcore" } }

local function charData()
	local okC, c = pcall(W.Char)
	return okC and type(c) == "table" and c or nil
end

-- What the cards show now: the argument of Mod.Data for each. Only the rules under [end] and the acts change it.
--   flight  key, name, place and price of the driver, left (seconds to the landing), wait (what their summon takes); spot: where
--           the player left the card, { left, bottom }
--   nudge   status ("none" or "stale"), fix (true once How to fix was clicked)
--   mage    how (true once How it works was clicked)
--   realm   region ("EU" or "US"), guess (the type most players here claim)
Mod.Kept = { flight = { view = "flight" }, copy = { view = "copy" }, nudge = { view = "nudge" }, helper = { view = "helper" },
	mage = { view = "mage" }, realm = { view = "realm", region = "EU" } }

-- set by the drawing below. away(view, now) puts a card off the screen (now: without the fade), redraw(view) draws an open one again.
local away, redraw

-- [data]

local STOP = string.char(227, 128, 130) -- (the full stop of the Chinese files. Built here: matched, never drawn)
-- "About %s min left. A summon takes about %s sec." -> its two sentences, the first without its full stop; one of another shape
-- is the first whole (nothing is lost, only not divided)
local function divide(text)
	local one, two = text:match("^(.-)%.%s+(.+)$")
	if not one then one, two = text:match("^(.-)" .. STOP .. "%s*(.+)$") end
	return one or text, two
end
local function bare(text) return (text:gsub("%.$", ""):gsub(STOP .. "$", "")) end

local FIELDS = { "main", "quiet", "guide", "region", "address", "line", "who", "fare", "tip", "key" }

-- Mod.Data(arg, out) -> out: title (the one large line), line (the quiet one under it), an offer's who and fare, and the buttons
-- main and quiet; mage: guide and address once How it works was clicked; copy: address; realm: region and types (one offer
-- each). arg: one of Mod.Kept.
local view = {}
function Mod.Data(arg, out)
	out = out or {}
	for _, name in ipairs(FIELDS) do out[name] = nil end
	out.view = arg.view
	view[arg.view](arg, out)
	return out
end

function view.flight(arg, out)
	local wait, left = N(arg.wait) or 30, math.max(60, N(arg.left) or 60)
	local secs, mins = math.floor(wait + 0.5), math.floor(left / 60)
	local place = W.PlaceLabel(S(arg.place)) or ""
	out.key, out.fare = arg.key, money(arg.price)
	out.title = divide(W.L["Summon %s. Fly %s."]):format(wait < 60 and W.Lf("%s sec", secs) or W.Lf("about %s", duration(wait)),
		W.Lf("about %s", duration(left)))
	out.line = divide(W.L["About %s min left. A summon takes about %s sec."]):format(mins, secs)
	out.who = (S(arg.name) or "") .. " · " .. place
	out.tip = W.Lf("The summon is at %s: check your world map to see it.", place)
	local bookTip = W.L["Opens Wuber on this driver. You still click Request yourself."]
	out.main = { label = W.L["Book"], act = "book", arg = arg.key, style = "primary", tip = bookTip }
end

function view.copy(_, out)
	out.title, out.line, out.address = W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."], HELPER_URL
end

function view.nudge(arg, out)
	if arg.status == "stale" then
		out.title, out.line = divide(W.L["Your Wuber Helper isn't updating. Is it running?"])
		if arg.fix then
			out.line = W.L["Make sure it is running (look for its icon by your clock), then type /reload."]
		else
			local fixTip = W.L["Shows how to get it running again."]
			out.main = { label = W.L["How to fix"], act = "fix", style = "primary", tip = fixTip }
		end
	else
		out.title, out.line = W.L["Find drivers faster"], W.L["The Wuber Helper finds open drivers on every layer in seconds."]
		local getTip = W.L["Shows the web address so you can copy it."]
		out.main = { label = W.L["Get it"], act = "copy", arg = "nudge", style = "primary", tipTitle = W.L["Get Wuber Helper"], tip = getTip }
	end
	local laterTip = W.L["Hide this card. It can come back after 3 days."]
	out.quiet = { label = W.L["Not now"], act = "close", arg = "nudge", style = "dark", tip = laterTip }
end

function view.helper(_, out)
	out.title = W.L["Find drivers even when channels are busy"]
	out.line = W.L["Wuber Helper is a free Windows app that keeps the driver list fresh on every layer."]
	local getTip, laterTip = W.L["Shows the web address so you can copy it."], W.L["Hide this card. It can come back after 3 days."]
	out.main = { label = W.L["Get it"], act = "copy", arg = "helper", style = "primary", tipTitle = W.L["Get Wuber Helper"], tip = getTip }
	out.quiet = { label = W.L["Not now"], act = "later", style = "dark", tip = laterTip }
end

function view.mage(arg, out)
	local one, two = divide(W.L["You're a Mage. Riders need your food and water."])
	out.title = bare(two or one) -- (a Mage knows the first half)
	out.line = W.L["Deliver it with Wuber Eats: riders order from you, and you set your own fee."]
	out.main = { label = W.L["Set it up"], act = "setUp", style = "primary" }
	if arg.how then
		out.guide, out.address = W.L["Watch the 3-minute guide: wuber.io/mage"], MAGE_URL
	else
		out.quiet = { label = W.L["How it works"], act = "how", style = "dark" }
	end
end

function view.realm(arg, out)
	local why, tap = divide(W.L["The game doesn't say on this server. Tap it once and Wuber remembers it here."])
	out.title, out.line, out.region = W.L["Which server type are you on?"], tap or why, arg.region
	out.types = out.types or {}
	for i, t in ipairs(REALM_TYPES) do
		local o = out.types[i] or { act = "realm", arg = t.id }
		o.label, o.style = W.L[t.label], arg.guess == t.id and "violet" or "dark"
		out.types[i] = o
	end
	out.quiet = { label = W.L["Not now"], act = "close", arg = "realm", style = "ghost" }
end

-- [acts]

-- Nothing here books, asks or sends for a ride. Book opens the page of the driver; its own button asks.
Mod.Acts = {}

-- a card goes and that is all: Not now where the rules count from the showing
function Mod.Acts.close(which)
	away(which)
	return true
end

function Mod.Acts.book(key)
	away("flight", true)
	if not key then return false, "gone" end
	if UI.Toggle and not (UI.IsShown and UI.IsShown()) then UI.Toggle(true) end
	UI.Picked("request") -- (the player's own pick, so the page's first click counts)
	UI.Show("confirm", key)
	return true
end

-- "Don't show" on the offer in the air (the card goes by itself after it)
function Mod.Acts.flightOff()
	if W.db then W.db.midFlight = false end
	W.Fire("SETTINGS", "midFlight")
	UI.Toast(W.L["No more offers while you fly. To get them back, turn Flight offers off and on in Settings (Riding)."], "info")
	return true
end

-- the player dragged that card: { left, bottom }
function Mod.Acts.moved(spot)
	if W.db then W.db.flightCardPos = { spot[1], spot[2] } end
	return true
end

-- Get it: that card goes, and the web address to copy comes in its place
function Mod.Acts.copy(from)
	away(from, true)
	UI.ShowHelperCopy()
	return true
end

function Mod.Acts.fix()
	Mod.Kept.nudge.fix = true
	redraw("nudge")
	return true
end

function Mod.Acts.nudgeOff()
	if W.db then W.db.helperNudgeOff = true end
	return true
end

function Mod.Acts.later()
	if W.db then W.db.helperCardLaterAt = time() end
	away("helper")
	return true
end

function Mod.Acts.helperOff()
	if W.db then W.db.helperCardOff = true end
	return true
end

-- Set it up: the tip has done its job on this character; the Wuber window opens on the Mage console
function Mod.Acts.setUp()
	local c = charData()
	if c then
		local t = type(c.mageTip) == "table" and c.mageTip or {}
		t.done = true
		c.mageTip = t
	end
	away("mage", true)
	if UI.Toggle and not (UI.IsShown and UI.IsShown()) then UI.Toggle(true) end
	if type(W.Eats) == "table" then call(W.Eats.OpenMage) end
	return true
end

-- How it works: the guide line and its address to copy; the card stays
function Mod.Acts.how()
	Mod.Kept.mage.how = true
	redraw("mage")
	return true
end

function Mod.Acts.region(id)
	Mod.Kept.realm.region = id == "US" and "US" or "EU"
	redraw("realm")
	return true
end

-- One tap: this server's realm type (W.SetRuleset: remembered for the server, never asked again there)
function Mod.Acts.realm(id)
	local rs = Mod.Kept.realm.region .. "-" .. tostring(id)
	local ok = type(W.SetRuleset) == "function" and call(W.SetRuleset, rs) == true
	away("realm", true)
	return ok
end

-- [draw]

-- Every card here is a UI.Float card with the face of UI.Bird's: a picture at the left, one large line, a quiet line under it, and
-- one gold button.
local CARD_W, WIDE_W, PIC = 300, 340, 58 -- (the wide one: the cards with a whole sentence on them)
local ASK_W = 325 -- the realm question: beside Wuber's window on a screen 1024 wide there is room for 328
local X_ROOM = 26 -- what the first line leaves free for the x
local FLIGHT_TOP = 210 -- the offer in the air: this far under the top, below the zone's name and Daylight UI's bar for the flight
local WORDS = { "title", "line", "who", "fare", "guide", "address", "region", "key", "tip" }

-- The picture, and beside it the words. It starts at the card's top edge, beside the x; c.air holds its room in the column of
-- UI.Float. o: pic(parent) -> the picture; offer: a line with who, where and the fare; under: it stands under a line of its own.
local function head(c, o)
	local pad, gap = T.Look("pad.card"), T.Look("gap.usual")
	local h = CreateFrame("Frame", nil, o.under and c.column.body or c.card)
	c.pic = o.pic and o.pic(h) or nil
	local side = c.pic and PIC + gap or 0
	local words = CreateFrame("Frame", nil, h)
	local col = T.Column(words, { pad = 0, gap = "gap.usual", width = CARD_W })
	c.text = T.Text(col.body, "heading", "white", "LEFT", "bold")
	c.line = T.Text(col.body, "body", "quiet", "LEFT", "medium")
	if o.under then
		col:Add(c.text)
	else
		local free = CreateFrame("Frame", nil, col.body)
		free:SetSize(X_ROOM, 1)
		col:Add(col:Row({ c.text, free }, { fill = c.text, gap = 0 }))
	end
	col:Add(c.line)
	if o.offer then
		c.who = CreateFrame("Frame", nil, col.body)
		c.sub = T.Text(c.who, "sub", "white", "LEFT", "medium")
		c.sub:SetPoint("TOPLEFT", c.who, "TOPLEFT", 0, 0)
		-- (a line of two halves that does not fit breaks at its dot, and the dot goes)
		function c.who.Fit(_, width)
			local line = c.wuberShown and c.wuberShown.who or ""
			if c.who.flowNeed and c.who.flowNeed > width then line = line:gsub(" · ", "\n", 1) end
			if c.sub:GetText() ~= line then c.sub:SetText(line) end
			return T.FitPart(c.sub, width)
		end
		c.fare = T.Text(col.body, "heading", "fare", "RIGHT", "bold")
		col:Add(col:Row({ c.who, c.fare }, { fill = c.who, gap = "gap.small" }))
	end
	function h.Fit(_, width)
		local wide = width - side
		local tall = col:Fit(wide)
		-- (a fare that did not fit beside the words has a line of its own, and starts where they do)
		if c.fare then c.fare:SetJustifyH(select(4, c.fare:GetPoint(1)) == 0 and "LEFT" or "RIGHT") end
		local all = math.max(c.pic and PIC or 0, tall)
		h:SetSize(width, all)
		words:SetSize(wide, tall)
		T.PlaceOnce(words, "TOPLEFT", h, "TOPLEFT", side, -math.floor((all - tall) / 2))
		if c.pic then T.PlaceOnce(c.pic, "TOPLEFT", h, "TOPLEFT", 0, -math.min(math.floor((all - PIC) / 2), gap)) end
		return all
	end
	c.head = h
	if o.under then return c.column:Add(h) end
	h:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -pad)
	c.air = CreateFrame("Frame", nil, c.column.body)
	c.air:SetSize(1, 1)
	local above = pad + c.x:GetHeight() - 4 -- (how far under the head's top the column's first part stands)
	function c.air.Fit(_, width) return math.max(1, h:Fit(width) - above) end
	c.column:Add(c.air)
end

-- the gold button and the quiet one beside it
local function buttons(c, main, quiet)
	c.column.gap = "gap.big" -- (as much room over the buttons as round the card)
	c.never = c.link
	c.main = T.Pill(c.column.foot, "", "primary", 150)
	c[main] = c.main
	if not quiet then return c.column:Foot(c.main) end
	c.quiet = T.Pill(c.column.foot, "", "dark", 90)
	c[quiet] = c.quiet
	c.pair = { c.main, c.quiet }
	c.column:Foot(c.column:Row(c.pair, { fill = c.main }))
end

-- a web address to copy: always the whole address, and all of it selected
local function address(c, tipTitle, onEscape)
	local f
	local function whole()
		f:SetText(c.wuberShown.address)
		pcall(f.edit.HighlightText, f.edit)
	end
	f = T.Field(c.column.body, CARD_W, 34, { max = 64, size = "body", get = function() return c.wuberShown and c.wuberShown.address end,
		onChange = whole, onEscape = onEscape })
	pcall(f.edit.HookScript, f.edit, "OnMouseUp", whole)
	T.Tip(f.edit, tipTitle or W.L["Press Ctrl+C to copy, then paste in your browser."], tipTitle and W.L["Press Ctrl+C to copy, then paste in your browser."])
	c.box, c.edit = f, f.edit
	function c.Select()
		whole()
		pcall(f.edit.SetFocus, f.edit)
		whole()
	end
	return f
end

-- (the picture of a Helper card: the signal bars, which its list fills, on a soft disc)
local function signal(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetSize(PIC, PIC)
	p.disc = T.Circle(p, PIC, "accent", "BACKGROUND")
	p.disc:SetAllPoints(p)
	T.OnTheme(p.disc, function(self) self:SetVertexColor(T.RGB("accent", 0.18)) end)
	p.disc:SetVertexColor(T.RGB("accent", 0.18))
	p.icon = T.Icon(p, "signal", 26, "accent", "ARTWORK")
	p.icon:SetPoint("CENTER", p, "CENTER", 0, 0)
	return p
end

-- Wuber's window, for the offer in the air: it stands beside it, never over it, or waits
local function window()
	local win = UI.IsShown and UI.IsShown() and KitMod.ui.win
	return win and (KitMod.ui.phone or win) or nil
end

-- where that offer likes to be: in the middle, FLIGHT_TOP under the top, or the nearest place clear of the game's bars, the
-- window, the big button and its console and Wuber's other cards. nil: UI.Float looks for one beside the window.
local function inAir(c)
	local sw, sh = N(call(UIParent.GetWidth, UIParent)) or 0, N(call(UIParent.GetHeight, UIParent)) or 0
	local l, b = (sw - c.wide) / 2, math.max(0, sh - FLIGHT_TOP - c.tall)
	if sw <= 0 or sh <= 0 or type(UI.ClearOfHud) ~= "function" then return l, b end
	local avoid = {}
	local function clear(r) if r then avoid[#avoid + 1] = { r.l - 12, r.r + 12, r.b - 12, r.t + 12 } end end
	clear(KitMod.rectOf(window()))
	for _, o in ipairs(KitMod.bigPieces()) do clear(o.rect) end
	for _, name in ipairs(UI.SELF_CARDS or {}) do
		local other = name ~= c.name and rawget(_G, name)
		if type(other) == "table" and W.Plain(call(other.IsVisible, other)) == true then clear(KitMod.rectOf(other)) end
	end
	l, b = UI.ClearOfHud(l, b, c.wide, c.tall, avoid)
	for _, x in ipairs(avoid) do
		if l < x[2] - 1 and l + c.wide > x[1] + 1 and b < x[4] - 1 and b + c.tall > x[3] + 1 then return nil end
	end
	return l, b
end

local cards, make = {}, {}
local flightGone -- under [end]: the offer in the air has gone, however that came

function make.flight()
	local c = UI.Float("WuberInFlight", { what = "inflight", near = window, at = inAir, layer = "HIGH", width = CARD_W, mod = Mod,
		never = { label = W.L["Don't show"], act = "flightOff",
			tip = W.L["No more offers while you fly."] },
		onClose = function() flightGone() end,
		drag = function(l, t)
			UI.Act(Mod, "moved", { math.floor(l + 0.5), math.floor(t - cards.flight.tall + 0.5) })
		end })
	head(c, { offer = true, pic = function(parent) return W.FX.Portal(parent, PIC, { ring = true }) end })
	buttons(c, "book")
	T.Tip(c, W.L["Drag to move"], function() return c.wuberShown.tip end, "ANCHOR_BOTTOM") -- (below: Daylight UI's bar is above)
	return c
end

function make.copy()
	local c = UI.Float("WuberHelperCopyBox", { near = "window", layer = "DIALOG", width = WIDE_W })
	head(c, { pic = signal })
	c.column:Add(address(c, W.L["Get Wuber Helper"], function() c:Hide() end), { gap = "gap.big" })
	return c
end

function make.nudge()
	local c = UI.Float("WuberHelperNudgeCard", { what = "helperNudge", near = "top", layer = "DIALOG", width = WIDE_W, mod = Mod,
		closeTip = W.L["Hide this card. It can come back after 3 days."], -- (HELPER_COOLDOWN runs from the show)
		never = { label = W.L["Don't show again"], act = "nudgeOff",
			tip = W.L["Hide this card. You won't see it again."] } })
	head(c, { pic = signal })
	buttons(c, "primary", "notNow")
	return c
end

function make.helper()
	local c = UI.Float("WuberGetHelperCard", { what = "getHelper", near = "top", layer = "DIALOG", width = WIDE_W, mod = Mod,
		closeTip = W.L["Hide this card. It can come back the next time you log in."],
		never = { label = W.L["Don't show again"], act = "helperOff",
			tip = W.L["Hide this card. You won't see it again."] } })
	head(c, { pic = signal })
	buttons(c, "primary", "notNow")
	return c
end

function make.mage()
	local c = UI.Float("WuberMageTipCard", { what = "mageTip", near = "top", width = WIDE_W,
		onClose = function() pcall(cards.mage.edit.ClearFocus, cards.mage.edit) end })
	-- "Wuber Eats" with the gnome courier's head, beside the x, and the painted Mage (neither when Eats is not loaded)
	c.brandRow = eatsPart("Brand", c.card, 18)
	if c.brandRow then c.brandRow:SetPoint("TOPLEFT", c, "TOPLEFT", T.Look("pad.card"), -T.Look("pad.card")) end
	head(c, { under = true, pic = function(parent) return eatsPart("Picture", parent, PIC, "magetip") end })
	c.guide = c.column:Add(T.Text(c.column.body, "sub", "white", "LEFT", "medium"), { gap = "gap.big" })
	c.column:Add(address(c))
	buttons(c, "setUp", "how")
	return c
end

function make.realm()
	local c = UI.Float("WuberRealmAskCard", { what = "realmAsk", near = "window", width = ASK_W })
	head(c, {})
	c.region = T.Segmented(c.column.body, { { value = "EU", label = W.L["EU"] }, { value = "US", label = W.L["US"] } }, "EU",
		function(v) UI.Act(Mod, "region", v) end, ASK_W, 34)
	c.column:Add(c.region, { gap = "gap.big" })
	c.types = {}
	local cells = {}
	for i, t in ipairs(REALM_TYPES) do
		cells[i] = T.Pill(c.column.body, "", "dark", 80, 34)
		c.types[t.id] = cells[i]
	end
	c.quiet = T.Pill(c.column.body, "", "ghost", 80, 34)
	c.notNow = c.quiet
	cells[#cells + 1] = c.quiet
	c.column:Add(c.column:Grid(cells, { cols = 2 })) -- (three fit in some languages and screen sizes only)
	return c
end

local out = {}
local function paint(which)
	local c = cards[which]
	out[which] = Mod.Data(Mod.Kept[which], out[which])
	local d = out[which]
	if T.Changed(c, d, WORDS) then
		c.text:SetText(d.title)
		c.line:SetText(d.line or "")
		if c.who then
			c.sub:SetText(d.who)
			-- (as narrow as its longest word and no narrower: in Chinese and Korean a line may break anywhere, also in the driver's name)
			local least = 0
			for word in d.who:gmatch("%S+") do least = math.max(least, T.FitWidth(c.sub, word)) end
			c.who.flowNeed, c.who.flowMin = T.FitWidth(c.sub, d.who), least
			c.fare:SetText(d.fare)
		end
		if c.guide then c.guide:SetText(d.guide or "") end
		if c.box then
			local new = d.address and not c.box:IsShown()
			c.box:SetShown(d.address ~= nil)
			if new then c.wantsKeys = true end
		end
		if c.region then c.region:SetValue(d.region) end
	end
	if c.main then c.main:Offer(d.main, Mod) end
	if c.quiet then c.quiet:Offer(d.quiet, Mod) end
	if c.pair then c.column:Row(c.pair, { fill = d.main and c.main or c.quiet }) end -- (one alone is as wide as the card)
	for _, o in ipairs(c.types and d.types or {}) do c.types[o.arg]:Offer(o, Mod) end
	c.column:Layout()
	return c
end

-- a card comes on the screen, or is drawn again where it is. The portal opens with it.
local function bring(which)
	cards[which] = cards[which] or make[which]()
	local c = paint(which)
	local new = not c.open
	if new and which == "flight" then
		local spot = Mod.Kept.flight.spot
		local sw, sh = N(call(UIParent.GetWidth, UIParent)) or 0, N(call(UIParent.GetHeight, UIParent)) or 0
		local l, b = spot and N(spot[1]), spot and N(spot[2])
		c.put = l and b and l >= 0 and b >= 0 and l + c.wide <= sw and b + c.tall <= sh and { l, b + c.tall } or nil
	end
	local portal = which == "flight" and c.pic or nil
	if new and portal then portal:Set({ open = 0 }) end
	if not c:Open(true) then return false end
	if new and portal then portal:Set({ open = 1 }) end
	return true
end

function away(which, atOnce)
	local c = cards[which]
	if not c then return end
	if atOnce then c:Hide() else c:Close() end
end

function redraw(which)
	local c = cards[which]
	if not (c and c.open) then return end
	paint(which)
	if c.wantsKeys then c.Select() end
	c.wantsKeys = nil
end

-- [end]

---------------------------------------------------------------------------
-- The Wuber Helper: the web address to copy, and the card after login
---------------------------------------------------------------------------

local HELPER_DELAY = 60
local HELPER_COOLDOWN = 3 * 86400

local helperShownSession, helperLoginAt, helperWinHooked, helperCopyWinHooked

local function isUp(which) return cards[which] ~= nil and cards[which].open == true end

function UI.HelperCopyBox() return cards.copy end
function UI.HideHelperCopy() away("copy", true) end

function UI.ShowHelperCopy()
	local new = not cards.copy
	bring("copy")
	-- Escape closes it also when the address is not being typed in (with the gamepad UI that list would close it at once)
	local special = rawget(_G, "UISpecialFrames")
	if new and type(special) == "table" and not (type(W.GamepadUI) == "function" and W.GamepadUI()) then
		table.insert(special, "WuberHelperCopyBox")
	end
	if not helperCopyWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		helperCopyWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnHide", function() UI.HideHelperCopy() end)
	end
	cards.copy.Select()
	return cards.copy
end

local function helperStatusNow()
	return type(W.HelperStatus) == "function" and W.HelperStatus() or "mac"
end

function BirdMod.HelperCard() return cards.nudge end
function BirdMod.HideHelperNudge() away("nudge") end

function BirdMod.ShowHelperNudge()
	if helperShownSession then return false end
	if not W.db or W.db.tipsOn == false or W.db.helperNudgeOff == true then return false end
	local nowUnix = time()
	if type(W.db.helperNudgeAt) == "number" and nowUnix - W.db.helperNudgeAt < HELPER_COOLDOWN then return false end
	local hs = helperStatusNow()
	if hs ~= "none" and hs ~= "stale" then return false end
	if not helperLoginAt or (GetTime() - helperLoginAt) < HELPER_DELAY then return false end
	if InCombatLockdown() or inRaidOrInstance() or rideActive(KitMod.rideView()) then return false end
	if UI.IsShown and UI.IsShown() then return false end
	if not UI.MayOpen("helperNudge") then return false end
	Mod.Kept.nudge.status, Mod.Kept.nudge.fix = hs, nil
	bring("nudge")
	helperShownSession = true
	W.db.helperNudgeAt = nowUnix
	if not helperWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		helperWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnShow", function()
			away("nudge", true)
		end)
	end
	return true
end

W.Listen("MAYOPEN_CLOSED", function()
	away("nudge", true)
	UI.HideHelperCopy()
	if BirdMod.HideNextStop then BirdMod.HideNextStop(true) end
	if BirdMod.HideGetHelper then BirdMod.HideGetHelper(true) end
end)

W.Listen("PAGE", function()
	if UI.IsShown and UI.IsShown() then away("nudge", true) end
	UI.HideHelperCopy()
	if BirdMod.HideNextStop and UI.IsShown and UI.IsShown() then
		local nc = BirdMod.NextStopCard and BirdMod.NextStopCard()
		if nc and nc:IsShown() then BirdMod.HideNextStop(true) end
	end
	if BirdMod.HideGetHelper and UI.IsShown and UI.IsShown() then
		local st = UI.state
		if type(st) == "table" and not st.settingsOpen and st.tab == "Ride"
			and (st.screen == "found" or st.screen == "confirm" or st.screen == "finding" or st.screen == "pay" or st.screen == "arrived" or st.screen == "place") then
			BirdMod.HideGetHelper(true)
		end
	end
end)

W.OnLogin(function()
	helperLoginAt = GetTime()
	W.After(HELPER_DELAY, function()
		local deadline = GetTime() + 600
		local function tryNudge()
			if helperShownSession then return end
			if not W.db or W.db.tipsOn == false or W.db.helperNudgeOff == true then return end
			if type(W.db.helperNudgeAt) == "number" and time() - W.db.helperNudgeAt < HELPER_COOLDOWN then return end
			local hs = helperStatusNow()
			if hs ~= "none" and hs ~= "stale" then return end
			if BirdMod.ShowHelperNudge() then return end
			local left = deadline - GetTime()
			if left <= 0 then return end
			if not UI.MayOpen("helperNudge") then
				UI.WhenMayOpen("helperNudge", tryNudge, { key = "helperNudge", every = 2, max = left })
			else
				W.After(2, tryNudge)
			end
		end
		tryNudge()
	end)
end)


---------------------------------------------------------------------------
-- The Mage tip (2.7.7): a gentle card for a Mage who can conjure water or food (knows a Conjure spell), has not signed up as
-- a courier and has Wuber Eats on: "You're a Mage. Riders need your food and water." with Set it up (the Wuber window on the
-- Mage console, Eats.OpenMage; it ends the tip for good on that character), How it works (the guide's short address in a copy
-- box, wuber.io/mage) and the x. About MAGE_TIP_DELAY after entering the world, once a session at most, only when nothing else
-- is going on: no fight, instance or raid, no ride, booking, waiting summon, flight or Eats order, the Wuber window shut and no
-- other Wuber card up (UI.MayOpen "mageTip": last in line, and the quiet rules). Again only MAGE_TIP_AGAIN after it last
-- showed, MAGE_TIP_MAX times in all: each showing counts (the x is one time). A fight, the window, another card or a
-- cinematic takes it away. It stands where the Next stop card does (UI.Float: clear of the big round button, above a toast).
-- Saved (this character, W.Char().mageTip): n (times shown), at (time() it last showed), done (Set it up).
-- Setting: "Mage tip" under Wuber Eats (W.db.mageTip, default on). Nothing is sent: no whisper, chat line or sound.
---------------------------------------------------------------------------
do
	local MAGE_TIP_DELAY = 120 -- about two minutes after entering the world
	local MAGE_TIP_AGAIN = 7 * 86400
	local MAGE_TIP_MAX = 3
	local MAGE_TIP_LOOK = 5 -- seconds between looks while something else is going on
	local MAGE_TIP_WINDOW = 1800 -- the looks stop this long after the first one (the next session tries again)
	-- a "no" that lasts the session: no more looks
	local FOR_GOOD = { ["not a Mage"] = true, ["set up"] = true, ["shown enough"] = true, ["shown this week"] = true, ["this session"] = true }

	local mt = { shownSession = false, loginAt = nil, hooked = false }

	local function up(f) return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true end

	-- the other Wuber cards that appear by themselves: UI.SELF_CARDS is the one list (Eats offer, Tip card and the rest too)
	local function otherCardUp()
		if type(UI.OtherCardUp) == "function" then return UI.OtherCardUp("WuberMageTipCard") end
		if up(BirdMod.Card()) then return "bird" end -- the flight map and dock card
		return nil
	end

	-- the Mage delivers already, or an order is on the go (bought or offered)
	local function eatsBusy(Eats)
		if type(Eats.Delivering) == "function" and call(Eats.Delivering) == true then return true end
		local o = type(Eats.MyOrder) == "function" and call(Eats.MyOrder) or nil
		if type(o) == "table" and (o.state == "waiting" or o.state == "accepted") then return true end
		local offers = type(Eats.Offers) == "function" and call(Eats.Offers) or nil
		return type(offers) == "table" and next(offers) ~= nil
	end

	-- BirdMod.MageTipWhy(force) -> nil when the tip may show now, else the first rule that says no (force: no wait after login)
	function BirdMod.MageTipWhy(force)
		if not W.db or W.db.mageTip == false then return "setting" end
		local Eats = W.Eats
		if type(Eats) ~= "table" or type(Eats.IsOn) ~= "function" or call(Eats.IsOn) ~= true then return "eats off" end
		if call(Eats.IsMage) ~= true then return "not a Mage" end
		if call(Eats.SignedUp) == true then return "signed up" end
		if (N(call(Eats.CanMake, "water", true)) or 0) <= 0 and (N(call(Eats.CanMake, "food", true)) or 0) <= 0 then return "no Conjure spell" end
		local c = charData()
		if not c then return "no character" end
		local t = type(c.mageTip) == "table" and c.mageTip or {}
		if t.done then return "set up" end
		if (N(t.n) or 0) >= MAGE_TIP_MAX then return "shown enough" end
		if type(t.at) == "number" and time() - t.at < MAGE_TIP_AGAIN then return "shown this week" end
		if mt.shownSession then return "this session" end
		if not force and (not mt.loginAt or GetTime() - mt.loginAt < MAGE_TIP_DELAY) then return "login" end
		if W.InCombat() or InCombatLockdown() then return "combat" end
		if inRaidOrInstance() then return "instance" end
		if rideActive(KitMod.rideView()) then return "ride" end
		local bs = type(W.Booking) == "table" and call(W.Booking.State) or nil
		if type(bs) == "table" and bs.active then return "booking" end
		if summonWaiting() then return "summon" end
		if W.Plain(call(rawget(_G, "UnitOnTaxi"), "player")) == true then return "flight" end
		if eatsBusy(Eats) then return "order" end
		if UI.IsShown and UI.IsShown() then return "window" end
		if otherCardUp() then return "card" end
		local may, why = UI.MayOpen("mageTip")
		if not may then return why or "wait" end
		return nil
	end

	function BirdMod.MageTipCard() return cards.mage end

	function BirdMod.HideMageTip(immediate)
		mt.token = nil
		away("mage", immediate)
	end

	function BirdMod.MageTipSetUp() UI.Act(Mod, "setUp") end
	function BirdMod.MageTipHow() if isUp("mage") then UI.Act(Mod, "how") end end

	function BirdMod.TryMageTip(force)
		if BirdMod.MageTipWhy(force) then return false end
		Mod.Kept.mage.how = nil
		bring("mage")
		mt.shownSession = true
		local data = charData()
		local t = type(data.mageTip) == "table" and data.mageTip or {}
		t.n = (N(t.n) or 0) + 1
		t.at = time()
		data.mageTip = t
		local token = {}
		mt.token = token
		-- once a second: the window, another card or a fight takes it away
		local function watch()
			if mt.token ~= token or not isUp("mage") then return end
			if (UI.IsShown and UI.IsShown()) or otherCardUp() or W.InCombat() or inRaidOrInstance() then
				BirdMod.HideMageTip(true)
				return
			end
			W.After(CHECK, watch)
		end
		W.After(CHECK, watch)
		return true
	end

	W.OnLogin(function()
		mt.loginAt = GetTime()
		local win = UI.state and UI.state.win
		if win and type(win.HookScript) == "function" and not mt.hooked then
			mt.hooked = true
			pcall(win.HookScript, win, "OnShow", function() W.Safe("mage_tip", BirdMod.HideMageTip, true) end)
		end
		W.After(MAGE_TIP_DELAY, function()
			local deadline = GetTime() + MAGE_TIP_WINDOW
			local function look()
				if mt.shownSession then return end
				local why = BirdMod.MageTipWhy()
				if not why then
					W.Safe("mage_tip", BirdMod.TryMageTip)
					return
				end
				if FOR_GOOD[why] or GetTime() >= deadline then return end
				W.After(MAGE_TIP_LOOK, look)
			end
			look()
		end)
	end)
	W.Listen("MAYOPEN_CLOSED", function() BirdMod.HideMageTip(true) end)
	W.Listen("PAGE", function()
		if UI.IsShown and UI.IsShown() then BirdMod.HideMageTip(true) end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "mageTip" and W.db and W.db.mageTip == false then BirdMod.HideMageTip(true) end
	end)
end


---------------------------------------------------------------------------
-- (2.8.2) "Which server type are you on?": the one-tap question
-- The game names no realm on WoW Forever, and Wuber knows a server's realm type from the player's pick, its memory, the
-- founders' servers, the Wuber Helper's servers table or 3 or more other Wuber players there (Core.Base W.Ruleset).
-- Only when none of those knows it, the first time it matters (the player opens Wuber's window, REALM_ASK_DELAY s or
-- more after login, so other players had time to say it, and lists no driver, or the Helper's list cannot be picked
-- without the type), this card asks once per server (account-wide, W.db.realmAsked[server id]: never again there,
-- also after Not now), until it is known: the region
-- (EU picked first, or the region most players here claimed), then one tap on the type sets it for this server
-- (W.SetRuleset, as Settings' Realm type does). Not now or the x close it for the session. Beside the window, never
-- over it; a fight, a cinematic or an instance takes it away, unseen, and it asks again when the window next opens.
---------------------------------------------------------------------------
do
	local REALM_ASK_DELAY = 60
	local ra = { shownSession = false, loginAt = nil, wanted = false, hooked = false }

	local function rulesetNow()
		return type(W.Ruleset) == "function" and call(W.Ruleset) or nil
	end

	-- once per server: W.db.realmAsked[server id] = true once the card was shown there (a fight or a loading screen that
	-- put it away unanswered clears it: asked again when the window next opens)
	local function serverNow()
		local id = type(W.ServerId) == "function" and call(W.ServerId) or nil
		return type(id) == "number" and id or nil
	end
	local function askedHere()
		local id, db = serverNow(), W.db
		return id ~= nil and type(db) == "table" and type(db.realmAsked) == "table" and db.realmAsked[id] == true
	end
	local function markAsked(on)
		local id, db = serverNow(), W.db
		if not (id and type(db) == "table") then return end
		if type(db.realmAsked) ~= "table" then db.realmAsked = {} end
		db.realmAsked[id] = on and true or nil
	end

	-- the region most players here claimed this session (W.RealmClaims), else EU; and that type, to mark first
	local function guessRegion()
		local by = type(W.RealmClaims) == "function" and call(W.RealmClaims) or nil
		local count, best, bestN = {}, nil, 0
		for _, rs in pairs(type(by) == "table" and by or {}) do
			if type(rs) == "string" then
				count[rs] = (count[rs] or 0) + 1
				if count[rs] > bestN or (count[rs] == bestN and best and rs < best) then best, bestN = rs, count[rs] end
			end
		end
		local reg, typ = (best or ""):match("^(%u%u)%-(%a+)$")
		return reg or "EU", typ
	end

	-- it matters now: nobody is listed (the right starter names and saved drivers need the type), or the Helper's list cannot
	-- be picked without it (W.HelperStatus "elsewhere")
	local function mattersNow()
		if type(W.HelperStatus) == "function" and call(W.HelperStatus) == "elsewhere" then return true end
		local list = type(W.DriversSorted) == "function" and call(W.DriversSorted) or nil
		return type(list) ~= "table" or #list == 0
	end

	-- BirdMod.RealmAskWhy(force) -> nil when the question may show now, else the first rule that says no (force: no login wait,
	-- no window needed)
	function BirdMod.RealmAskWhy(force)
		if rulesetNow() ~= nil then return "known" end
		if not W.db then return "no db" end
		if ra.shownSession then return "this session" end
		if askedHere() then return "asked here" end
		if not force and (not ra.loginAt or GetTime() - ra.loginAt < REALM_ASK_DELAY) then return "login" end
		if not force and not ra.wanted then return "not needed yet" end
		if not force and not mattersNow() then return "drivers listed" end
		if W.InCombat() or InCombatLockdown() then return "combat" end
		if inRaidOrInstance() then return "instance" end
		-- (Alt-Z, a cinematic: nobody would see it, and it is asked once. The window says OnShow when the interface is back: wanted)
		if W.Plain(call(UIParent.IsVisible, UIParent)) == false then return "hidden" end
		local may, why = UI.MayOpen("realmAsk")
		if not may then return why or "wait" end
		return nil
	end

	function BirdMod.RealmAskCard() return cards.realm end
	function BirdMod.HideRealmAsk(immediate) away("realm", immediate) end
	function BirdMod.RealmAskPick(id) return (UI.Act(Mod, "realm", id)) end

	function BirdMod.TryRealmAsk(force)
		if BirdMod.RealmAskWhy(force) then return false end
		Mod.Kept.realm.region, Mod.Kept.realm.guess = guessRegion()
		if not bring("realm") then return false end
		ra.shownSession = true
		markAsked(true)
		-- (no timer watches it: a type picked in Settings or learned from other players fires SETTINGS "ruleset", a fight or a
		-- cinematic MAYOPEN_CLOSED, a loading screen PLAYER_ENTERING_WORLD: each takes it away)
		return true
	end

	-- the moment it matters: the window opens (now, or once the login wait is over while it is still open; after the
	-- first-open guide or another card in front of it has gone)
	local function wanted()
		ra.wanted = true
		if ra.shownSession or askedHere() or rulesetNow() ~= nil then return end
		local wait = ra.loginAt and (REALM_ASK_DELAY - (GetTime() - ra.loginAt)) or REALM_ASK_DELAY
		if wait > 0 then
			W.After(wait + 0.5, function()
				if UI.IsShown and UI.IsShown() then W.Safe("realm ask", wanted) end
			end)
			return
		end
		if not BirdMod.TryRealmAsk() and not ra.shownSession then
			UI.WhenMayOpen("realmAsk", function()
				if UI.IsShown and UI.IsShown() then W.Safe("realm ask", BirdMod.TryRealmAsk) end
			end, { key = "realmAsk", every = 2, max = 600 })
		end
	end
	BirdMod.RealmAskWanted = wanted -- (tests)

	W.OnLogin(function()
		ra.loginAt = GetTime()
		local win = UI.state and UI.state.win
		if win and type(win.HookScript) == "function" and not ra.hooked then
			ra.hooked = true
			pcall(win.HookScript, win, "OnShow", function() W.Safe("realm ask", wanted) end)
		end
	end)
	W.Listen("MAYOPEN_CLOSED", function()
		if isUp("realm") then
			BirdMod.HideRealmAsk(true)
			ra.shownSession = false -- (put away unseen: asked again when the window next opens)
			markAsked(false)
		end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "ruleset" and rulesetNow() ~= nil then BirdMod.HideRealmAsk(true) end
	end)
	W.On("PLAYER_ENTERING_WORLD", function()
		if isUp("realm") then
			BirdMod.HideRealmAsk(true)
			ra.shownSession = false -- (a loading screen, an instance perhaps: asked again when the window next opens)
			markAsked(false)
		end
	end)
end

---------------------------------------------------------------------------
-- "Get Wuber Helper" card:
--   Shown only when W.HelperStatus() == "none". Zero outbound messages.
--   Drivers first: after the 3rd completed summon on this character (>= 3), OR when a driver
--   goes open (DR.Selling()) and UI.SignalBars() <= 1.
--   Riders: after the 2nd completed paid ride (>= 2), never before (0 or 1).
--   Suppressed: once per session, in combat, in an instance/battleground/raid, over the pay card /
--   summon card / active ride / any card that needs a click (UI.MayOpen, UI.OtherCardUp), in Simple
--   mode's first ride, within 3 days of "Not now" (W.db.helperCardLaterAt), or after "Don't show
--   again" (W.db.helperCardOff).
---------------------------------------------------------------------------
do
	local GH_FRAME = "WuberGetHelperCard"
	local GH_SUMMONS_NEED = 3
	local GH_RIDES_NEED = 2
	local GH_COOLDOWN = 3 * 86400
	local gh = { shownSession = false }

	local function namedShown(name)
		local f = rawget(_G, name)
		return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true
	end

	local function popupShown(which)
		local fn = rawget(_G, "StaticPopup_FindVisible")
		return type(fn) == "function" and W.Plain(call(fn, which)) ~= nil
	end

	local function summonCardUp()
		local SI = rawget(_G, "C_SummonInfo")
		local siFn = type(SI) == "table" and SI.GetSummonConfirmTimeLeft or nil
		if type(siFn) == "function" and (N(call(siFn)) or 0) > 0 then return true end
		local gFn = rawget(_G, "GetSummonConfirmTimeLeft")
		if type(gFn) == "function" and (N(call(gFn)) or 0) > 0 then return true end
		if popupShown("CONFIRM_SUMMON") then return true end
		local pop = rawget(_G, "StaticPopup1")
		return type(pop) == "table" and type(pop.IsShown) == "function" and W.Plain(call(pop.IsShown, pop)) == true
			and pop.which == "CONFIRM_SUMMON"
	end

	local CLICK_SCREENS = { found = true, confirm = true, finding = true, pay = true, arrived = true, place = true }
	local function clickScreenUp()
		if type(UI.EatsLive) == "function" and W.Plain(call(UI.EatsLive)) == true then return true end
		if type(UI.ToastMatters) == "function" and W.Plain(call(UI.ToastMatters)) == true then return true end
		if not (UI.IsShown and UI.IsShown()) then return false end
		local st = UI.state
		if type(st) ~= "table" or st.settingsOpen then return false end
		if st.tab ~= "Ride" then return false end
		return st.screen ~= nil and CLICK_SCREENS[st.screen] == true
	end

	local function driverSummonsNow()
		local okC, c = pcall(W.Char)
		if not okC or type(c) ~= "table" then return 0 end
		return N(c.helperSummons) or 0
	end

	local function bumpSummon()
		local okC, c = pcall(W.Char)
		if not okC or type(c) ~= "table" then return end
		c.helperSummons = (N(c.helperSummons) or 0) + 1
	end

	local function driverSellingNow()
		local DR = W.Drive
		return type(DR) == "table" and type(DR.Selling) == "function" and W.Plain(call(DR.Selling)) == true
	end

	local function signalBarsNow()
		if type(UI.SignalBars) ~= "function" then return nil end
		return N(call(UI.SignalBars))
	end

	local function riderRidesNow()
		if type(W.Stats) ~= "function" then return 0 end
		local okS, st = pcall(W.Stats)
		if not okS or type(st) ~= "table" then return 0 end
		return N(st.rides) or 0
	end

	local function bookingActive()
		if type(W.Booking) ~= "table" or type(W.Booking.State) ~= "function" then return false end
		local bs = call(W.Booking.State)
		return type(bs) == "table" and bs.active == true
	end

	local function simpleFirstRide()
		return type(W.Advanced) == "function" and not W.Advanced() and riderRidesNow() <= 1
	end

	function BirdMod.GetHelperCard() return cards.helper end
	function BirdMod.HideGetHelper(immediate) away("helper", immediate) end

	-- nil when allowed to show, else the first blocking rule name.
	function BirdMod.GetHelperWhy(trigger, force)
		if helperStatusNow() ~= "none" then return "helper" end
		if not W.db then return "db" end
		if not force then
			if gh.shownSession then return "session" end
			if W.db.helperCardOff == true then return "off" end
			local laterAt = N(W.db.helperCardLaterAt)
			if laterAt and (time() - laterAt) < GH_COOLDOWN then return "later" end
		end
		if W.InCombat() or InCombatLockdown() then return "combat" end
		if inRaidOrInstance() then return "instance" end
		if rideActive(KitMod.rideView()) then return "ride" end
		if bookingActive() then return "booking" end
		if namedShown("TradeFrame") then return "trade" end
		if summonCardUp() then return "summon" end
		if popupShown("PARTY_INVITE") then return "invite" end
		if clickScreenUp() then return "clickScreen" end
		if type(UI.OtherCardUp) == "function" and UI.OtherCardUp(GH_FRAME) then return "card" end
		local may, why = UI.MayOpen("getHelper")
		if not may then return why or "other" end
		if force then return nil end
		local summons = driverSummonsNow()
		local bars = signalBarsNow()
		local quietOpen = driverSellingNow() and bars ~= nil and bars <= 1
		if trigger == "summons" then
			if summons < GH_SUMMONS_NEED then return "summons count" end
			return nil
		elseif trigger == "quiet" then
			if not driverSellingNow() then return "not open" end
			if bars == nil or bars > 1 then return "not quiet" end
			return nil
		elseif trigger == "rider" then
			if simpleFirstRide() then return "simple first ride" end
			if riderRidesNow() < GH_RIDES_NEED then return "rider count" end
			return nil
		end
		if summons >= GH_SUMMONS_NEED or quietOpen then return nil end
		if simpleFirstRide() then return "simple first ride" end
		if riderRidesNow() < GH_RIDES_NEED then return "rider count" end
		return nil
	end

	local GH_STOP_WHY = {
		helper = true, db = true, session = true, off = true, later = true,
		["summons count"] = true, ["not open"] = true, ["not quiet"] = true,
		["simple first ride"] = true, ["rider count"] = true,
	}

	function BirdMod.ShowGetHelper(trigger, force)
		if BirdMod.GetHelperWhy(trigger, force) then return false end
		bring("helper")
		if not force then gh.shownSession = true end
		return true
	end

	local retryToken = 0
	local function triggerGetHelper(trigger)
		local why = BirdMod.GetHelperWhy(trigger)
		if not why then
			BirdMod.ShowGetHelper(trigger)
			return
		end
		if GH_STOP_WHY[why] then return end
		retryToken = retryToken + 1
		local tok = retryToken
		local deadline = GetTime() + 300
		local function retry()
			if tok ~= retryToken or gh.shownSession then return end
			local rwhy = BirdMod.GetHelperWhy(trigger)
			if not rwhy then
				BirdMod.ShowGetHelper(trigger)
				return
			end
			if GH_STOP_WHY[rwhy] or GetTime() >= deadline then return end
			W.After(2, retry)
		end
		W.After(2, retry)
	end

	W.Listen("DRIVE_PAID", function(name, copper, _, _, mine, how)
		if mine ~= true then return end
		local DR = W.Drive
		if type(DR) == "table" and type(DR.customers) == "table" and name and W.Key then
			local k = W.Key(name)
			local c = k and DR.customers[k]
			if type(c) == "table" then
				if c.crewRide then return end
				local paidNow = N(c.paid) or 0
				local price = N(c.price) or 0
				if how ~= "m" and price > 0 and paidNow > 0 then
					if paidNow < price then return end
					if (paidNow - (N(copper) or 0)) >= price then return end
				end
			end
		end
		bumpSummon()
		W.Safe("get_helper", function() triggerGetHelper("summons") end)
	end)

	W.Listen("DRIVE_RAID_DONE", function(_, claimedBy)
		if claimedBy and W.myKey and W.Key and W.Key(claimedBy) ~= W.myKey then return end
		bumpSummon()
		W.Safe("get_helper", function() triggerGetHelper("summons") end)
	end)

	local function onDriverOpen()
		if not driverSellingNow() then return end
		W.Safe("get_helper", function() triggerGetHelper("quiet") end)
	end
	W.Listen("DRIVE_MODE", onDriverOpen)
	W.Listen("SETTINGS", function(key)
		if key == "drive" then onDriverOpen() end
	end)

	W.Listen("RIDE", function(r)
		if type(r) ~= "table" or r.state ~= "done" or r.unpaid or r.crewRide then return end
		W.Safe("get_helper", function() triggerGetHelper("rider") end)
	end)
end

---------------------------------------------------------------------------
-- The offer while you fly
---------------------------------------------------------------------------
local MIN_LEFT = 90

local shownThisFlight, flightOn, watchToken
local landWired = false
local noRoom = false -- no place clear of Wuber's own window: the offer waits

local function onTaxi()
	return type(W.OnTaxi) == "function" and W.OnTaxi() == true
end

local function flightLeft()
	if type(W.FlightLeft) ~= "function" then return nil, nil end
	local left, dest = W.FlightLeft()
	return N(left), S(dest)
end

local function rideBlocks()
	local rv = KitMod.rideView()
	return rideActive(rv) and (rv.rank or 0) < KitMod.RIDE_RANK.arrived
end

local function placeKey(name)
	name = S(name)
	if not name then return nil end
	if type(W.FLY) == "table" and type(W.FLY.NodePlace) == "function" then
		name = S(call(W.FLY.NodePlace, name)) or name
	end
	local k = type(W.NormPlace) == "function" and S(call(W.NormPlace, name)) or name:lower()
	return k ~= "" and k or nil
end

-- (left: the flight seconds left; a driver whose summon, UI.SummonWait(d), is not faster than that is no offer)
local function pickDriver(dest, left)
	local target = placeKey(dest)
	if not target then return nil end
	local me = myKey()
	local best, bestGlow
	for _, d in ipairs(UI.Drivers and UI.Drivers() or {}) do
		if type(d) == "table" and d.state == "open" and d.key ~= me and placeKey(d.dest) == target
			and not (left and (N(UI.SummonWait and UI.SummonWait(d)) or 30) >= left) then
			local glow = UI.Prominence and N((select(1, UI.Prominence(d)))) or 0
			local price = N(d.price) or 0
			if not best or glow > bestGlow or (glow == bestGlow and price < (N(best.price) or 0)) then
				best, bestGlow = d, glow
			end
		end
	end
	return best
end

-- does the card lie over Wuber's window? (UI.Float finds another place when the window moves, if there is one)
local function overWindow()
	local c, win = KitMod.rectOf(cards.flight), KitMod.rectOf(window())
	return c ~= nil and win ~= nil and KitMod.hits(c, win)
end

function Mod.Card() return cards.flight end

function Mod.Driver()
	return isUp("flight") and Mod.Kept.flight.key or nil
end

local function redrawMap()
	if type(W.Map) == "table" and type(W.Map.RedrawSoon) == "function" then
		call(W.Map.RedrawSoon)
	end
end
function flightGone()
	Mod.Kept.flight.key = nil
	redrawMap()
end

function Mod.Hide() away("flight", true) end

local function onLand()
	watchToken = nil
	flightOn = false
	shownThisFlight = false
	noRoom = false
	Mod.Hide()
end

local function wireLand()
	if landWired then return end
	landWired = true
	W.On("PLAYER_CONTROL_GAINED", function()
		if not onTaxi() then onLand() end
	end)
end

local function startWatch()
	wireLand()
	if watchToken then return end
	local tok = {}
	watchToken = tok
	local function step()
		if watchToken ~= tok then return end
		if not onTaxi() then onLand() return end
		if isUp("flight") then
			if inCombat() or rideBlocks() then
				Mod.Hide()
			elseif not Mod.Refresh() then
				-- the driver has closed his shop (or gone): the card goes; another open driver may bring it back
				shownThisFlight = false
				Mod.Hide()
			elseif not cards.flight.dragging and not cards.flight.put and overWindow() and not cards.flight:Open(true) then
				-- the window now leaves no room: the card is gone and may come back on this flight
				noRoom, shownThisFlight = true, false
			end
		elseif not shownThisFlight then
			Mod.Check()
		end
		W.After(CHECK, step)
	end
	W.After(0.1, step)
end

local function beginFlight()
	if not onTaxi() then return end
	if not flightOn then
		flightOn = true
		shownThisFlight = false
	end
	startWatch()
end

-- What the offer says for driver d (Check fills it, Refresh keeps it true while it is up).
local function keepOffer(d, left, dest)
	local k = Mod.Kept.flight
	k.key, k.name, k.place, k.price = d.key, S(d.short) or (S(d.name) and W.ShowName(S(d.name), "driver")), S(d.dest) or dest, d.price
	k.left, k.wait = left, UI.SummonWait and UI.SummonWait(d)
end

-- While the card is up: the driver it names, the price and the time left, as they are now.
-- Returns false when no open driver goes there any more.
function Mod.Refresh()
	if not isUp("flight") then return true end
	local left, dest = flightLeft()
	if not left or not dest then return true end
	local d = pickDriver(dest, left)
	if not d then return false end
	keepOffer(d, left, dest)
	redraw("flight")
	return true
end

function Mod.Check()
	if not onTaxi() then
		if flightOn then onLand() end
		return false
	end
	if not flightOn then
		flightOn = true
		shownThisFlight = false
		startWatch()
	end
	if shownThisFlight or isUp("flight") then return false end
	if not W.db or W.db.flightOffers == false or W.db.midFlight == false then return false end
	if inCombat() or rideBlocks() then return false end
	if not UI.MayOpen("inflight") then return false end -- (a cinematic, the login delay, another card of ours; never the world map)
	local left, dest = flightLeft()
	if not left or left < MIN_LEFT or not dest then return false end
	local d = pickDriver(dest, left)
	if not d then return false end
	keepOffer(d, left, dest)
	Mod.Kept.flight.spot = type(W.db.flightCardPos) == "table" and W.db.flightCardPos or nil
	noRoom = not bring("flight")
	if noRoom then return false end
	shownThisFlight = true
	redrawMap()
	return true
end

function Mod.Why()
	if isUp("flight") then return nil end
	if not W.db then return nil end
	if W.db.flightOffers == false or W.db.midFlight == false then
		return W.L["Mid-flight offer: off in Settings (Riding, Flight offers)."]
	end
	if not onTaxi() then return nil end
	if shownThisFlight then return W.L["Mid-flight offer: already shown on this flight."] end
	if inCombat() then return W.L["Mid-flight offer: in combat."] end
	if rideBlocks() then return W.L["Mid-flight offer: on a ride."] end
	local left, dest = flightLeft()
	if not left then return W.L["Mid-flight offer: time left is unknown."] end
	if left < MIN_LEFT then return W.L["Mid-flight offer: under 90 seconds left."] end
	if not pickDriver(dest, left) then return W.L["Mid-flight offer: no open driver to that place."] end
	if noRoom then return W.L["Mid-flight offer: no room beside Wuber's window."] end
	return nil
end

W.On("PLAYER_CONTROL_LOST", function()
	if onTaxi() then beginFlight() else W.After(0.1, beginFlight) end
end)
W.On("TAXIMAP_CLOSED", function()
	W.After(1.1, beginFlight)
end)
-- the game puts the offer away (a fight, a cinematic): not shown on this flight, so it comes back when it may
local function gameHid()
	if isUp("flight") then shownThisFlight = false end
	Mod.Hide()
end
W.On("PLAYER_REGEN_DISABLED", gameHid)
W.Listen("MAYOPEN_CLOSED", function(reason) if reason == "cinematic" then gameHid() end end)
W.On("PLAYER_ENTERING_WORLD", function()
	if not onTaxi() then onLand() else Mod.Hide() end
end)
W.Listen("RIDE", function()
	if rideBlocks() then Mod.Hide() end
end)

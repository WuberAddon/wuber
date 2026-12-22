-- Module: UI.InFlight
-- Purpose: mid-flight summon offer: while on a flight path with at least 90 s left and an open
--   driver at the destination, shows a small card once per flight with Book and Don't show. (Design 2) The card is a
--   T.SheetCard (the one sheet look) inside a frame named WuberInFlight that carries the place: "Book · <price>" is
--   its gold main button, "Don't show" its link, the x hides it for this flight. It sits clear of Wuber's window.
--   Also here: the Wuber Helper cards (the copy box, "Find drivers faster", "Get Wuber Helper"), the Mage tip and the question
--   about the realm's type; their functions keep their names on UI.Bird's module table.
-- API: Mod.Check, Mod.Refresh, Mod.Hide, Mod.Card, Mod.Driver, Mod.Why, UI.HelperCopyBox, UI.HideHelperCopy, UI.ShowHelperCopy
--   Refresh(): while the card is up, re-reads the driver, his price and the time left (the step calls it each second); false when no open driver is left
-- Internals: onTaxi, flightLeft, rideBlocks, placeKey, pickDriver (skips a driver whose summon is not faster than the flight left), buildCard, layoutCard,
--   frameRect, windowRect, winChanged, onScreen, rectsNear, setAnchor, validPlacement,
--   placeCard, fillCard, openBook, onLand, wireLand, startWatch, beginFlight
-- Sets: UI.Bird's HelperCard, HideHelperNudge, ShowHelperNudge; MageTipCard, TryMageTip, HideMageTip, MageTipWhy, MageTipSetUp, MageTipHow;
--   RealmAskCard, TryRealmAsk, HideRealmAsk, RealmAskWhy, RealmAskPick, RealmAskWanted; GetHelperCard, ShowGetHelper, HideGetHelper, GetHelperWhy
-- Uses: UI.Kit, UI.Bird
-- Later: UI.Map.Map (RedrawSoon)
-- Events: listens On PLAYER_CONTROL_LOST, On TAXIMAP_CLOSED, On PLAYER_REGEN_DISABLED,
--   On PLAYER_ENTERING_WORLD, Listen RIDE (from the first flight: On PLAYER_CONTROL_GAINED), Listen MAYOPEN_CLOSED;
--   for the Helper cards, the Mage tip and the realm question also login, Listen MAYOPEN_CLOSED, PAGE, SETTINGS, DRIVE_PAID, DRIVE_RAID_DONE,
--   DRIVE_MODE, RIDE, On PLAYER_ENTERING_WORLD and the window's OnShow and OnHide;
--   fires SETTINGS (midFlight, from "Don't show")
-- Standalone: no
-- Test: tests/v24/inflight_test.lua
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
local safeScript = KitMod.safeScript
-- the placing of cards and two of the questions they ask (UI.Kit)
local DOCK_TOP_Y = KitMod.DOCK_TOP_Y
local strataRank, placeTop = KitMod.strataRank, KitMod.placeTop
local coveredByBig, liftOverToasts = KitMod.coveredByBig, KitMod.liftOverToasts
local inRaidOrInstance, summonWaiting = KitMod.inRaidOrInstance, KitMod.summonWaiting
local T = W.Theme
local A = T.Animate
local UI = W.UI

local CHECK = 1 -- the Mage tip looks at its surroundings this often while it is up (seconds)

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

-- "About %s min left. A summon takes about %s sec." -> its two sentences, the first without its full stop; one of another shape
-- is the first whole (nothing is lost, only not divided)
local function divide(text)
	local one, two = text:match("^(.-)%.%s+(.+)$")
	if not one then one, two = text:match("^(.-)\227\128\130%s*(.+)$") end -- (the full stop of the Chinese files)
	return one or text, two
end
local function bare(text) return (text:gsub("%.$", ""):gsub("\227\128\130$", "")) end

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

-- [end]

---------------------------------------------------------------------------
-- Helper copy box & login nudge card (2.6.3 step 16)
---------------------------------------------------------------------------

local HELPER_URL = "wuber.io/helper"
local HELPER_DELAY = 60
local HELPER_COOLDOWN = 3 * 86400

local copyBox, helperCard, helperShownSession, helperLoginAt, helperWinHooked, helperCopyWinHooked

local function makeCloseBtn(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(22, 22)
	b:RegisterForClicks("LeftButtonUp")
	b.glyph = T.Icon(b, "close", 9, "muted", "ARTWORK")
	b.glyph:SetPoint("CENTER", b, "CENTER")
	T.Press(b)
	safeScript(b, "OnClick", onClick)
	return b
end

local function makeNeverLink(parent, label, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(98, 18)
	b:RegisterForClicks("LeftButtonUp")
	b.label = T.Text(b, "caption", "muted", "RIGHT", "regular")
	b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	T.Box(b.label, b, { min = 76, pad = 0, grow = false })
	b.label:SetText(label)
	T.Press(b)
	safeScript(b, "OnClick", onClick)
	return b
end

local function buildCopyBox()
	local f = CreateFrame("Frame", "WuberHelperCopyBox", UIParent)
	local boxW = 280
	f:SetSize(boxW, 114)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f.card = T.Card(f, boxW, 114, { colour = { 0.09, 0.08, 0.17, 0.98 }, radius = 14, border = "accent", solid = true })
	f.card:SetAllPoints(f)
	f.title = T.Text(f.card, "body", "white", "LEFT", "bold")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
	f.title:SetWidth(boxW - 44)
	T.Lines(f.title, 1); f.title:SetText(W.L["Get Wuber Helper"])
	f.x = makeCloseBtn(f.card, function() f:Hide() end)
	f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
	T.Tip(f.x, W.L["Close"])
	f.hint = T.Text(f.card, "caption", "muted", "LEFT", "regular")
	f.hint:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.hint:SetWidth(boxW - 28)
	T.Lines(f.hint, 2); f.hint:SetText(W.L["Press Ctrl+C to copy, then paste in your browser."])
	local box = T.Field(f.card, 252, 28, { max = 64, size = "body", get = function() return HELPER_URL end })
	box:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
	box:SetText(HELPER_URL)
	local eb = box.edit
	T.Tip(eb, W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."])
	eb:SetAutoFocus(false)
	local function selectUrl(self)
		if (S(self:GetText()) or "") ~= HELPER_URL then self:SetText(HELPER_URL) end
		pcall(self.HighlightText, self)
	end
	pcall(eb.HookScript, eb, "OnEditFocusGained", function(self) pcall(selectUrl, self) end)
	pcall(eb.HookScript, eb, "OnMouseUp", function(self) pcall(selectUrl, self) end)
	pcall(eb.HookScript, eb, "OnTextChanged", function(self, userInput)
		if userInput then pcall(selectUrl, self) end
	end)
	safeScript(eb, "OnEscapePressed", function(self)
		pcall(self.ClearFocus, self)
		f:Hide()
	end)
	f.box = box
	f.edit = eb
	local special = rawget(_G, "UISpecialFrames")
	if type(special) == "table" and not (type(W.GamepadUI) == "function" and W.GamepadUI()) then
		local there
		for _, n in ipairs(special) do if n == "WuberHelperCopyBox" then there = true end end
		if not there then table.insert(special, "WuberHelperCopyBox") end
	end
	f:Hide()
	return f
end

function UI.HelperCopyBox() return copyBox end

function UI.HideHelperCopy()
	if copyBox and copyBox:IsShown() then copyBox:Hide() end
end

function UI.ShowHelperCopy()
	copyBox = copyBox or buildCopyBox()
	if not helperCopyWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		helperCopyWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnHide", function() UI.HideHelperCopy() end)
	end
	copyBox.edit:SetText(HELPER_URL)
	copyBox:Show()
	pcall(copyBox.edit.SetFocus, copyBox.edit)
	pcall(copyBox.edit.HighlightText, copyBox.edit)
	return copyBox
end

local function helperStatusNow()
	return type(W.HelperStatus) == "function" and W.HelperStatus() or "mac"
end

function BirdMod.HelperCard() return helperCard end

function BirdMod.HideHelperNudge()
	if helperCard and helperCard:IsShown() then
		A.FadeOut(helperCard, 0.2)
	end
end

local function layoutHelperCard(c, showPrimary)
	local pad = 14
	local pw1, pw2 = 0, 0
	if showPrimary then
		c.primary:Show()
		T.GrowPill(c.primary)
		pw1 = N(call(c.primary.GetWidth, c.primary)) or 76
	else
		c.primary:Hide()
	end
	T.GrowPill(c.notNow)
	pw2 = N(call(c.notNow.GetWidth, c.notNow)) or 76
	local fs = c.never.label
	local lw = N(call(fs.GetStringWidth, fs)) or 98
	if fs.wuberBox then
		lw = math.max(lw, N(call(T.FitWidth, fs, fs.wuberText or "")) or 0)
	end
	lw = math.max(98, math.ceil(lw) + 4)
	c.never:SetSize(lw, 18)
	c.never.label:SetWidth(lw)
	local pillsW = showPrimary and (pw1 + 8 + pw2) or pw2
	local w = math.max(300, pad + pillsW + 14 + lw + pad)
	local stacked = false
	if w > 340 then
		stacked = true
		w = math.max(300, pad + pillsW + pad, pad + lw + pad)
	end
	c.title:SetWidth(w - 44)
	c.body:SetWidth(w - pad * 2)
	local th = N(call(c.body.GetStringHeight, c.body)) or 26
	if th < 26 then th = 26 end
	local h = math.max(122, math.ceil(th) + 84 + (stacked and 22 or 0))
	c:SetSize(w, h)
	c.card:SetSize(w, h)
	if showPrimary then
		c.primary:ClearAllPoints()
		c.primary:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", pad, stacked and 32 or 12)
		c.notNow:ClearAllPoints()
		c.notNow:SetPoint("LEFT", c.primary, "RIGHT", 8, 0)
	else
		c.notNow:ClearAllPoints()
		c.notNow:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", pad, stacked and 32 or 12)
	end
	c.never:ClearAllPoints()
	c.never:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -12, stacked and 8 or 15)
end

local function buildHelperCard()
	local toast = CreateFrame("Frame", "WuberHelperNudgeCard", UIParent)
	toast:SetSize(300, 126)
	toast:SetPoint("TOP", UIParent, "TOP", 0, -18)
	toast:SetFrameStrata("DIALOG")
	toast:SetClampedToScreen(true)
	toast:EnableMouse(true)
	toast.card = T.Card(toast, 290, 126, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
	toast.card:SetAllPoints(toast)
	toast.title = T.Text(toast.card, "body", "white", "LEFT", "bold")
	toast.title:SetPoint("TOPLEFT", toast, "TOPLEFT", 14, -12)
	toast.title:SetText(W.L["Find drivers faster"])
	toast.x = makeCloseBtn(toast.card, function() BirdMod.HideHelperNudge() end)
	toast.x:SetPoint("TOPRIGHT", toast, "TOPRIGHT", -5, -5)
	T.Tip(toast.x, W.L["Close"], W.L["Hide this card. It can come back after 3 days."]) -- (HELPER_COOLDOWN runs from the show)
	toast.body = T.Text(toast.card, "caption", "muted", "LEFT", "regular")
	toast.body:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -6)
	toast.body:SetWidth(262)
	T.Lines(toast.body, 4)
	toast.primary = T.Pill(toast.card, W.L["Get it"], "primary", 104, 24) -- (its tip follows its words: ShowHelperNudge)
	toast.primary:SetPoint("BOTTOMLEFT", toast, "BOTTOMLEFT", 14, 12)
	toast.notNow = T.Pill(toast.card, W.L["Not now"], "dark", 76, 24)
	toast.notNow:SetPoint("LEFT", toast.primary, "RIGHT", 8, 0)
	safeScript(toast.notNow, "OnClick", function() BirdMod.HideHelperNudge() end)
	T.Tip(toast.notNow, W.L["Not now"], W.L["Hide this card. It can come back after 3 days."])
	toast.never = makeNeverLink(toast.card, W.L["Don't show again"], function()
		if W.db then W.db.helperNudgeOff = true end
		BirdMod.HideHelperNudge()
	end)
	toast.never:SetPoint("BOTTOMRIGHT", toast, "BOTTOMRIGHT", -12, 15)
	T.Tip(toast.never, W.L["Don't show again"], W.L["Hide this card. You won't see it again."])
	toast:Hide()
	return toast
end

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
	helperCard = helperCard or buildHelperCard()
	local toast = helperCard
	toast.title:SetText(W.L["Find drivers faster"])
	if hs == "none" then
		toast.body:SetText(W.L["The Wuber Helper finds open drivers on every layer in seconds."])
		toast.primary:SetLabel(W.L["Get it"])
		T.Tip(toast.primary, W.L["Get Wuber Helper"], W.L["Shows the web address so you can copy it."])
		safeScript(toast.primary, "OnClick", function()
			BirdMod.HideHelperNudge()
			UI.ShowHelperCopy()
		end)
	else
		toast.body:SetText(W.L["Your Wuber Helper isn't updating. Is it running?"])
		toast.primary:SetLabel(W.L["How to fix"])
		T.Tip(toast.primary, W.L["How to fix"], W.L["Shows how to get it running again."])
		safeScript(toast.primary, "OnClick", function()
			toast.body:SetText(W.L["Make sure it is running (look for its icon by your clock), then type /reload."])
			layoutHelperCard(toast, false)
		end)
	end
	layoutHelperCard(toast, true)
	helperShownSession = true
	W.db.helperNudgeAt = nowUnix
	if not helperWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		helperWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnShow", function()
			if helperCard and helperCard:IsShown() then helperCard:Hide() end
		end)
	end
	A.FadeIn(toast, 0.2)
	return true
end

W.Listen("MAYOPEN_CLOSED", function()
	if helperCard and helperCard:IsShown() then
		helperCard:Hide()
	end
	UI.HideHelperCopy()
	if BirdMod.HideNextStop then BirdMod.HideNextStop(true) end
	if BirdMod.HideGetHelper then BirdMod.HideGetHelper(true) end
end)

W.Listen("PAGE", function()
	if helperCard and helperCard:IsShown() and UI.IsShown and UI.IsShown() then
		helperCard:Hide()
	end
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
-- cinematic takes it away. Placed as the Next stop card (placeTop: clear of the big round button, above a toast).
-- Saved (this character, W.Char().mageTip): n (times shown), at (time() it last showed), done (Set it up).
-- Setting: "Mage tip" under Wuber Eats (W.db.mageTip, default on). Nothing is sent: no whisper, chat line or sound.
---------------------------------------------------------------------------
do
	local MAGE_URL = "wuber.io/mage"
	local MAGE_TIP_DELAY = 120 -- about two minutes after entering the world
	local MAGE_TIP_AGAIN = 7 * 86400
	local MAGE_TIP_MAX = 3
	local MAGE_TIP_LOOK = 5 -- seconds between looks while something else is going on
	local MAGE_TIP_WINDOW = 1800 -- the looks stop this long after the first one (the next session tries again)
	-- a "no" that lasts the session: no more looks
	local FOR_GOOD = { ["not a Mage"] = true, ["set up"] = true, ["shown enough"] = true, ["shown this week"] = true, ["this session"] = true }

	local mt = { card = nil, shownSession = false, loginAt = nil, hooked = false }

	local function up(f) return type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true end

	local function charData()
		local okC, c = pcall(W.Char)
		return okC and type(c) == "table" and c or nil
	end

	-- the other Wuber cards that appear by themselves: UI.SELF_CARDS is the one list (Eats offer, Tip card and the rest too)
	local function otherCardUp()
		if type(UI.OtherCardUp) == "function" then return UI.OtherCardUp("WuberMageTipCard") end
		if up(BirdMod.Card()) then return "bird" end -- the flight map and dock card
		return nil
	end

	-- (shared summonWaiting helper lives above)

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

	-- sizes the card from its real contents (the words wrap, the pills grow); returns width, height
	-- (2.8.0) one point, the old ones cleared first
	local function anchor(f, ...)
		f:ClearAllPoints()
		f:SetPoint(...)
	end

	local function layoutMageTip(c)
		local pad, gap = 14, 8
		local w = 300
		T.GrowPill(c.setUp)
		local pw1 = N(call(c.setUp.GetWidth, c.setUp)) or 96
		local pw2 = 0
		if c.how:IsShown() then
			T.GrowPill(c.how)
			pw2 = N(call(c.how.GetWidth, c.how)) or 96
		end
		local rowW = pw1 + (pw2 > 0 and (gap + pw2) or 0)
		local stacked = false
		if pad + rowW + pad > w then
			if pad + rowW + pad <= 360 then w = pad + rowW + pad else stacked = true end
		end
		w = math.max(w, pad + pw1 + pad, pad + pw2 + pad)
		c:SetWidth(w)
		c.card:SetWidth(w)
		-- every line wraps (T.Para, as the Eats card) and the card grows to hold it
		local function para(fs, width, text)
			fs:SetWidth(width)
			fs.paraW = width
			return N(fs:SetPara(text)) or 14
		end
		local y = 12
		-- (2.8.0) the Wuber Eats row with the gnome's head at the top (the maintainer: "make sure it's got the Wuber Eats branding on it")
		if c.brandRow then
			anchor(c.brandRow, "TOPLEFT", c, "TOPLEFT", pad, -y)
			c.brandRow:Show()
			y = y + 18 + 8
		end
		-- (2.8.0) the picture at the left (56 px), title and line beside it; the copy box and buttons stay full width
		local x, picTop = pad, y
		if c.pic then
			anchor(c.pic, "TOPLEFT", c, "TOPLEFT", pad, -y)
			c.pic:Show()
			x = pad + 56 + 10
		end
		local th = para(c.title, w - x - 34, c.words.title) -- (room for the x)
		anchor(c.title, "TOPLEFT", c, "TOPLEFT", x, -y)
		y = y + th + 4
		local lh = para(c.line, w - x - pad, c.words.line)
		anchor(c.line, "TOPLEFT", c, "TOPLEFT", x, -y)
		y = y + lh + 10
		if c.pic then y = math.max(y, picTop + 56 + 10) end
		if c.howOpen then
			local gh = para(c.guide, w - pad * 2, c.words.guide)
			c.guide:Show()
			anchor(c.guide, "TOPLEFT", c, "TOPLEFT", pad, -y)
			y = y + gh + 6
			c.box:SetWidth(w - pad * 2)
			anchor(c.box, "TOPLEFT", c, "TOPLEFT", pad, -y)
			c.box:Show()
			y = y + 28 + 10
		else
			c.guide:Hide()
			c.box:Hide()
		end
		anchor(c.setUp, "TOPLEFT", c, "TOPLEFT", pad, -y)
		if c.how:IsShown() then
			c.how:ClearAllPoints()
			if stacked then
				y = y + 24 + 6
				c.how:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
			else
				c.how:SetPoint("LEFT", c.setUp, "RIGHT", gap, 0)
			end
		end
		y = y + 24 + 12
		c:SetSize(w, y)
		c.card:SetSize(w, y)
		return w, y
	end

	local function buildMageTip()
		local f = CreateFrame("Frame", "WuberMageTipCard", UIParent)
		f:SetSize(300, 120)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 300, 120, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		-- (2.8.0) "Wuber Eats" with the gnome courier's head (UI.Eats.Card's Eats.Brand; none when Eats is not loaded)
		local Eats = W.Eats
		if type(Eats) == "table" and type(Eats.Brand) == "function" then
			local ok, row = pcall(Eats.Brand, f.card, 18)
			if ok and type(row) == "table" then f.brandRow = row end
		end
		-- (2.8.0) the painted Mage picture at the left of the title and line (none when Eats is not loaded)
		if type(Eats) == "table" and type(Eats.Picture) == "function" then
			local ok, pic = pcall(Eats.Picture, f.card, 56, "magetip")
			if ok and type(pic) == "table" then f.pic = pic end
		end
		f.title = T.Para(f.card, "body", "white", 252, "bold") -- drawn by a T.Para line (wraps; the card grows)
		f.line = T.Para(f.card, "sub", "muted", 272) -- drawn by a T.Para line (wraps; the card grows)
		f.guide = T.Para(f.card, "sub", "white", 272, "medium") -- drawn by a T.Para line (wraps; the card grows)
		f.x = makeCloseBtn(f.card, function() BirdMod.HideMageTip() end)
		f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		T.Tip(f.x, W.L["Close"])
		f.setUp = T.Pill(f.card, W.L["Set it up"], "primary", 96, 24)
		safeScript(f.setUp, "OnClick", function() BirdMod.MageTipSetUp() end)
		f.how = T.Pill(f.card, W.L["How it works"], "dark", 96, 24)
		safeScript(f.how, "OnClick", function() BirdMod.MageTipHow() end)
		-- the address to copy, as the Helper's copy box: always the whole address, selected for Ctrl+C
		local box = T.Field(f.card, 272, 28, { max = 64, size = "body", get = function() return MAGE_URL end })
		local eb = box.edit
		eb:SetAutoFocus(false)
		local function selectUrl(self)
			if (S(self:GetText()) or "") ~= MAGE_URL then self:SetText(MAGE_URL) end
			pcall(self.HighlightText, self)
		end
		pcall(eb.HookScript, eb, "OnEditFocusGained", function(self) pcall(selectUrl, self) end)
		pcall(eb.HookScript, eb, "OnMouseUp", function(self) pcall(selectUrl, self) end)
		pcall(eb.HookScript, eb, "OnTextChanged", function(self, userInput)
			if userInput then pcall(selectUrl, self) end
		end)
		safeScript(eb, "OnEscapePressed", function(self) pcall(self.ClearFocus, self) end)
		T.Tip(box, W.L["Press Ctrl+C to copy, then paste in your browser."])
		f.box, f.edit = box, eb
		box:Hide()
		f:Hide()
		return f
	end

	function BirdMod.MageTipCard() return mt.card end

	function BirdMod.HideMageTip(immediate)
		local c = mt.card
		if not c then return end
		c.token = nil
		pcall(c.edit.ClearFocus, c.edit)
		if c:IsShown() then
			if immediate then c:Hide() else A.FadeOut(c, 0.2) end
		end
	end

	-- Set it up: the tip has done its job on this character; the Wuber window opens on the Mage console
	function BirdMod.MageTipSetUp()
		local c = charData()
		if c then
			local t = type(c.mageTip) == "table" and c.mageTip or {}
			t.done = true
			c.mageTip = t
		end
		BirdMod.HideMageTip(true)
		if UI.Toggle and not (UI.IsShown and UI.IsShown()) then UI.Toggle(true) end
		local Eats = W.Eats
		if type(Eats) == "table" then call(Eats.OpenMage) end
	end

	-- How it works: the guide line and its address to copy; the card stays
	function BirdMod.MageTipHow()
		local c = mt.card
		if not (c and c:IsShown()) then return end
		c.howOpen = true
		c.how:Hide()
		c.edit:SetText(MAGE_URL)
		placeTop(c, layoutMageTip(c))
		pcall(c.edit.SetFocus, c.edit)
		pcall(c.edit.HighlightText, c.edit)
	end

	function BirdMod.TryMageTip(force)
		if BirdMod.MageTipWhy(force) then return false end
		local c = mt.card or buildMageTip()
		mt.card = c
		c.words = { title = W.L["You're a Mage. Riders need your food and water."], -- drawn by a T.Para line (wraps; the card grows)
			line = W.L["Deliver it with Wuber Eats: riders order from you, and you set your own fee."], -- drawn by a T.Para line (wraps; the card grows)
			guide = W.L["Watch the 3-minute guide: wuber.io/mage"] } -- drawn by a T.Para line (wraps; the card grows)
		c.howOpen = false
		c.how:Show()
		c.edit:SetText(MAGE_URL)
		placeTop(c, layoutMageTip(c))
		mt.shownSession = true
		local data = charData()
		local t = type(data.mageTip) == "table" and data.mageTip or {}
		t.n = (N(t.n) or 0) + 1
		t.at = time()
		data.mageTip = t
		A.FadeIn(c, 0.2)
		local token = {}
		c.token = token
		-- once a second: the window, another card or a fight takes it away; the big button dragged onto it moves it; a toast
		-- over it puts it on top
		local function watch()
			if c.token ~= token or not c:IsShown() then return end
			if (UI.IsShown and UI.IsShown()) or otherCardUp() or W.InCombat() or inRaidOrInstance() then
				BirdMod.HideMageTip(true)
				return
			end
			if coveredByBig(c) then placeTop(c, layoutMageTip(c)) end
			liftOverToasts(c)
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
	local REALM_TYPES = { { id = "PvE", label = "PvE" }, { id = "PvP", label = "PvP" }, { id = "RP", label = "RP" },
		{ id = "RPPvP", label = "RP-PvP" }, { id = "HC", label = "Hardcore" } }
	local ra = { card = nil, shownSession = false, loginAt = nil, wanted = false, hooked = false, region = "EU" }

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
		local may, why = UI.MayOpen("realmAsk")
		if not may then return why or "wait" end
		return nil
	end

	-- one point, the old ones cleared first
	local function pin(f, ...)
		f:ClearAllPoints()
		f:SetPoint(...)
	end

	local function layoutRealmAsk(c)
		local pad, gap, w = 14, 6, 312
		local y = 12
		local th = N(c.title:SetPara(c.words.title)) or 16
		pin(c.title, "TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + th + 4
		local lh = N(c.line:SetPara(c.words.line)) or 14
		pin(c.line, "TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + lh + 10
		pin(c.region, "TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + 28 + 8
		local cols, btnH = 3, 26
		local btnW = math.floor((w - pad * 2 - gap * (cols - 1)) / cols)
		for i, t in ipairs(REALM_TYPES) do
			local b = c.types[t.id]
			local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
			b:SetWidth(btnW)
			pin(b, "TOPLEFT", c, "TOPLEFT", pad + col * (btnW + gap), -(y + row * (btnH + gap)))
		end
		-- (Not now in the free sixth place of the grid)
		c.notNow:SetWidth(btnW)
		pin(c.notNow, "TOPLEFT", c, "TOPLEFT", pad + 2 * (btnW + gap), -(y + btnH + gap))
		y = y + 2 * btnH + gap + 12
		c:SetSize(w, y)
		c.card:SetSize(w, y)
		return w, y
	end

	-- beside the window (its left side, else its right), never over it: the question is about the list in it; a side under
	-- the big round button or its console (coveredByBig) is skipped; with no free side, at the top middle as the other cards
	-- (UI.PlaceCardTop: clear of the big button, drawn above the window)
	local function placeRealmAsk(c, cw, ch)
		local win = UI.state and UI.state.win
		if win and UI.IsShown and UI.IsShown() then
			local l, r = N(call(win.GetLeft, win)), N(call(win.GetRight, win))
			local sw = N(call(UIParent.GetWidth, UIParent)) or 0
			local sides = {}
			if l and l - 12 - cw >= 0 then sides[#sides + 1] = { "TOPRIGHT", "TOPLEFT", -12 } end
			if r and sw > 0 and r + 12 + cw <= sw then sides[#sides + 1] = { "TOPLEFT", "TOPRIGHT", 12 } end
			for _, sd in ipairs(sides) do
				pin(c, sd[1], win, sd[2], sd[3], 0)
				if not coveredByBig(c) then
					c:SetFrameStrata(S(call(win.GetFrameStrata, win)) or "HIGH")
					c:SetFrameLevel((N(call(win.GetFrameLevel, win)) or 1) + 20)
					return
				end
			end
		end
		UI.PlaceCardTop(c, cw, ch)
	end

	local function markGuess(c, typ)
		for id, b in pairs(c.types) do
			b.markColour = id == typ and "accent" or "raised"
			if b.fill and b.fill.SetColor then b.fill:SetColor(b.markColour) end
		end
	end

	function BirdMod.RealmAskCard() return ra.card end

	function BirdMod.HideRealmAsk(immediate)
		local c = ra.card
		if not (c and c:IsShown()) then return end
		c.token = nil
		if immediate then c:Hide() else A.FadeOut(c, 0.2) end
	end

	-- One tap: this server's realm type (W.SetRuleset: remembered for the server, never asked again there)
	function BirdMod.RealmAskPick(id)
		local rs = (ra.region == "US" and "US" or "EU") .. "-" .. tostring(id)
		local ok = type(W.SetRuleset) == "function" and call(W.SetRuleset, rs) == true
		BirdMod.HideRealmAsk(true)
		return ok
	end

	local function buildRealmAsk()
		local f = CreateFrame("Frame", "WuberRealmAskCard", UIParent)
		f:SetSize(312, 180)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("HIGH")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 312, 180, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		f.title = T.Para(f.card, "body", "white", 312 - 28 - 24, "bold") -- drawn by a T.Para line (wraps; the card grows)
		f.line = T.Para(f.card, "sub", "muted", 312 - 28) -- drawn by a T.Para line (wraps; the card grows)
		f.x = makeCloseBtn(f.card, function() BirdMod.HideRealmAsk() end)
		f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		T.Tip(f.x, W.L["Close"])
		f.region = T.Segmented(f.card, { { value = "EU", label = W.L["EU"] }, { value = "US", label = W.L["US"] } }, ra.region,
			function(v) ra.region = v == "US" and "US" or "EU" end, 312 - 28, 28)
		f.types = {}
		for _, t in ipairs(REALM_TYPES) do
			local b = T.Pill(f.card, W.L[t.label], "dark", 88, 26)
			b.fill:SetColor("raised")
			b:HookScript("OnLeave", function(self) self.fill:SetColor(self.markColour or "raised") end)
			local id = t.id
			safeScript(b, "OnClick", function() BirdMod.RealmAskPick(id) end)
			f.types[id] = b
		end
		f.notNow = T.Pill(f.card, W.L["Not now"], "ghost", 88, 26)
		safeScript(f.notNow, "OnClick", function() BirdMod.HideRealmAsk() end)
		f:Hide()
		return f
	end

	function BirdMod.TryRealmAsk(force)
		if BirdMod.RealmAskWhy(force) then return false end
		local c = ra.card or buildRealmAsk()
		ra.card = c
		local typ
		ra.region, typ = guessRegion()
		if c.region.SetValue then c.region:SetValue(ra.region, true) end
		markGuess(c, typ)
		c.words = { title = W.L["Which server type are you on?"], -- drawn by a T.Para line (wraps; the card grows)
			line = W.L["The game doesn't say on this server. Tap it once and Wuber remembers it here."] } -- drawn by a T.Para line (wraps; the card grows)
		placeRealmAsk(c, layoutRealmAsk(c))		ra.shownSession = true
		markAsked(true)
		A.FadeIn(c, 0.2)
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
		local c = ra.card
		if c and c:IsShown() then
			BirdMod.HideRealmAsk(true)
			ra.shownSession = false -- (put away unseen: asked again when the window next opens)
			markAsked(false)
		end
	end)
	W.Listen("SETTINGS", function(key)
		if key == "ruleset" and rulesetNow() ~= nil then BirdMod.HideRealmAsk(true) end
	end)
	W.On("PLAYER_ENTERING_WORLD", function()
		local c = ra.card
		if c and c:IsShown() then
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
	local gh = { card = nil, shownSession = false }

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

	local function layoutGetHelperCard(c)
		local pad = 14
		T.GrowPill(c.notNow)
		local pw = N(call(c.notNow.GetWidth, c.notNow)) or 76
		local fs = c.never.label
		local lw = N(call(fs.GetStringWidth, fs)) or 98
		if fs.wuberBox then
			lw = math.max(lw, N(call(T.FitWidth, fs, fs.wuberText or "")) or 0)
		end
		lw = math.max(98, math.ceil(lw) + 4)
		local stacked = false
		local w = math.max(300, pad + pw + 14 + lw + pad)
		if w > 340 then
			stacked = true
			w = math.max(300, math.min(360, math.max(pad + pw + pad, pad + lw + pad)))
		end
		local maxLw = w - pad * 2
		if lw > maxLw then lw = maxLw end
		c.never:SetWidth(lw)
		c.never.label:SetWidth(lw)
		local neverH = N(call(c.never.label.GetStringHeight, c.never.label)) or 14
		if neverH < 14 then neverH = 14 end
		neverH = math.max(18, math.ceil(neverH))
		c.never:SetHeight(neverH)

		local y = 12
		local tw = w - pad - 30
		c.title:SetWidth(tw)
		c.title.paraW = tw
		local titleH = N(c.title:SetPara(W.L["Find drivers even when channels are busy"])) or 16
		if titleH <= 0 then titleH = 16 end
		c.title:ClearAllPoints()
		c.title:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + math.ceil(titleH) + 6

		local bw = w - pad * 2
		c.body:SetWidth(bw)
		c.body.paraW = bw
		local bodyH = N(c.body:SetPara(W.L["Wuber Helper is a free Windows app that keeps the driver list fresh on every layer."])) or 26
		if bodyH <= 0 then bodyH = 26 end
		c.body:ClearAllPoints()
		c.body:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + math.ceil(bodyH) + 8

		c.link:SetWidth(bw)
		c.link.label:SetWidth(bw)
		c.link.label.paraW = bw
		local linkH = N(c.link.label:SetPara(W.L["Get it at wuber.io/helper"])) or 14
		if linkH <= 0 then linkH = 14 end
		local linkBtnH = math.max(18, math.ceil(linkH))
		c.link:SetHeight(linkBtnH)
		c.link:ClearAllPoints()
		c.link:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
		y = y + linkBtnH + 12

		c.notNow:ClearAllPoints()
		c.never:ClearAllPoints()
		if stacked then
			c.notNow:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
			y = y + 24 + 8
			c.never:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad, -y)
			y = y + neverH + 10
		else
			c.notNow:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -y)
			local rowH = math.max(24, neverH)
			c.never:SetPoint("TOPRIGHT", c, "TOPRIGHT", -pad, -(y + math.floor((rowH - neverH) / 2)))
			y = y + rowH + 12
		end
		c:SetSize(w, y)
		c.card:SetSize(w, y)
		placeTop(c, w, y)
		if strataRank(S(call(c.GetFrameStrata, c)) or "") < strataRank("DIALOG") then
			c:SetFrameStrata("DIALOG")
		end
		liftOverToasts(c)
	end

	local function makeUrlLink(parent, onClick)
		local b = CreateFrame("Button", nil, parent)
		b:SetSize(272, 18)
		b:RegisterForClicks("LeftButtonUp")
		b.label = T.Para(b, "caption", "accent", 272, "medium")
		b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
		T.Press(b)
		safeScript(b, "OnClick", onClick)
		return b
	end

	local function buildGetHelperCard()
		local f = CreateFrame("Frame", GH_FRAME, UIParent)
		f:SetSize(300, 148)
		f:SetPoint("TOP", UIParent, "TOP", 0, DOCK_TOP_Y)
		f:SetFrameStrata("DIALOG")
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f.card = T.Card(f, 300, 148, { colour = { 0.09, 0.08, 0.17, 0.97 }, radius = 14, border = "accent", solid = true })
		f.card:SetAllPoints(f)
		f.title = T.Para(f.card, "body", "white", 256, "bold")
		f.x = makeCloseBtn(f.card, function() BirdMod.HideGetHelper() end)
		f.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -5)
		T.Tip(f.x, W.L["Close"], W.L["Hide this card. It can come back the next time you log in."])
		f.body = T.Para(f.card, "caption", "muted", 272)
		f.link = makeUrlLink(f.card, function()
			BirdMod.HideGetHelper(true)
			UI.ShowHelperCopy()
		end)
		T.Tip(f.link, W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."])
		f.notNow = T.Pill(f.card, W.L["Not now"], "dark", 76, 24)
		safeScript(f.notNow, "OnClick", function()
			if W.db then W.db.helperCardLaterAt = time() end
			BirdMod.HideGetHelper()
		end)
		T.Tip(f.notNow, W.L["Not now"], W.L["Hide this card. It can come back after 3 days."])
		f.never = makeNeverLink(f.card, W.L["Don't show again"], function()
			if W.db then W.db.helperCardOff = true end
			BirdMod.HideGetHelper()
		end)
		T.Lines(f.never.label, 2)
		T.Tip(f.never, W.L["Don't show again"], W.L["Hide this card. You won't see it again."])
		f:Hide()
		return f
	end

	function BirdMod.GetHelperCard() return gh.card end

	function BirdMod.HideGetHelper(immediate)
		local c = gh.card
		if not (c and c:IsShown()) then return end
		if immediate then c:Hide() else A.FadeOut(c, 0.2) end
	end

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
		gh.card = gh.card or buildGetHelperCard()
		local c = gh.card
		c.notNow:SetLabel(W.L["Not now"])
		c.never.label:SetText(W.L["Don't show again"])
		layoutGetHelperCard(c)
		if not force then gh.shownSession = true end
		A.FadeIn(c, 0.2)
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
-- The offer while you fly (the first lines of this file)
---------------------------------------------------------------------------
local K = {
	MIN_LEFT = 90,
	CHECK = 1,
	W = 280,
	MAXW = 320,
	TOP_Y = -210, -- (run 1) lower than the Daylight "Flying to" bar and the zone text at top centre
	TOP = 18, -- the sheet card's body starts this far below its top (no title: the two lines are the offer)
	FOOT = 100, -- the main button (46 high, 12 clear below and above) and the link under it (30)
	TEXT_W = 216, -- the lines' width: clear of the x at the right
	WIN_GAP = 32, -- (lead review) parts of Wuber's window stick out past its frame (the layout checker measured 21 px or more): keep well clear
}

local card, shownThisFlight, flightOn, watchToken
local dragging = false
local saveCardPos -- below, where frameRect is
local landWired = false
local lastWinShown, lastWl, lastWr, lastWt, lastWb
local noRoom = false -- (lead review) no place clear of Wuber's own window: the card waits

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

local function openBook()
	local key = card and card.key
	Mod.Hide()
	if not key then return end
	if UI.Toggle and not (UI.state and UI.state.win and UI.state.win:IsShown()) then UI.Toggle(true) end
	UI.Show("confirm", key)
end

local function buildCard()
	local c = CreateFrame("Frame", "WuberInFlight", UIParent)
	c:SetSize(K.W, 200)
	c:SetClampedToScreen(true)
	c:SetFrameStrata("HIGH")
	local sc = T.SheetCard(c, K.W, 200, "")
	sc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
	c.sheet = sc
	sc.card.topPad = K.TOP
	c.line1 = T.Para(sc.body, "sub", "white", K.TEXT_W, "medium")
	c.line1:SetPoint("TOPLEFT", sc.body, "TOPLEFT", 16, 0)
	c.line2 = T.Para(sc.body, "caption", "muted", K.TEXT_W, "regular")
	c.line2:SetPoint("TOPLEFT", c.line1, "BOTTOMLEFT", 0, -6)

	c.book = sc:MainButton(W.L["Book"], openBook, W.L["Opens Wuber on this driver. You still click Request yourself."])
	c.x = sc.close
	T.Press(c.x)
	safeScript(c.x, "OnClick", function() Mod.Hide() end)
	T.Tip(c.x, W.L["Close"])
	c.never = sc:Link(W.L["Don't show"], function()
		if W.db then W.db.midFlight = false end
		W.Fire("SETTINGS", "midFlight")
		Mod.Hide()
		UI.Toast(W.L["No more offers while you fly. To get them back, turn Flight offers off and on in Settings (Riding)."], "info")
	end, W.L["No more offers while you fly."])
	-- (run 1) the card can be dragged by the left button (from the card, its sheet, or its inner sheet card); the spot is saved
	c:SetMovable(true)
	sc.card.wuberNoTip = nil
	for _, f in ipairs({ c, sc, sc.card }) do
		f:EnableMouse(true)
		-- (run 1, Q5, 22 Nov) "Drag to move" on Wuber's own tip card; below the card, never above it (the Daylight "Flying to" bar is up there)
		T.Tip(f, W.L["Drag to move"], nil, "ANCHOR_BOTTOM")
		f:RegisterForDrag("LeftButton")
		safeScript(f, "OnDragStart", function()
			dragging = true
			c:StartMoving()
		end)
		safeScript(f, "OnDragStop", function()
			c:StopMovingOrSizing()
			dragging = false
			saveCardPos(c)
		end)
	end
	-- the sheet's own fade-out ends hidden: the frame that carries the name goes with it
	sc:HookScript("OnHide", function() c:Hide() end)
	c:Hide()
	return c
end

-- the card's height follows its two lines (wrapped, with line spacing); the width is the sheet card's own
local fillCard
local function layoutCard(c)
	local h1 = tonumber(c.line1.paraH) or 0
	local h2 = tonumber(c.line2.paraH) or 0
	local w, h = K.W, K.TOP + h1 + 6 + h2 + 10 + K.FOOT
	c:SetSize(w, h)
	c.sheet:SetSize(w, h)
	return w, h
end

local function frameRect(f)
	if type(f) ~= "table" and type(f) ~= "userdata" then return nil end
	local uScale = type(UIParent.GetEffectiveScale) == "function" and N(call(UIParent.GetEffectiveScale, UIParent)) or 1
	if not uScale or uScale <= 0 then uScale = 1 end
	local fScale = type(f.GetEffectiveScale) == "function" and N(call(f.GetEffectiveScale, f)) or uScale
	if not fScale or fScale <= 0 then fScale = uScale end
	local l = type(f.GetLeft) == "function" and N(call(f.GetLeft, f)) or nil
	local r = type(f.GetRight) == "function" and N(call(f.GetRight, f)) or nil
	local t = type(f.GetTop) == "function" and N(call(f.GetTop, f)) or nil
	local b = type(f.GetBottom) == "function" and N(call(f.GetBottom, f)) or nil
	if not (l and r and t and b) then return nil end
	local k = fScale / uScale
	return l * k, r * k, t * k, b * k
end

-- where the player dropped the card: the left and bottom edge in screen units (W.db.flightCardPos, made here)
saveCardPos = function(c)
	local l, r, t, b = frameRect(c)
	if l and b and W.db then W.db.flightCardPos = { math.floor(l + 0.5), math.floor(b + 0.5) } end
end

local function windowRect()
	local wf = type(_G) == "table" and rawget(_G, "WuberFrame") or nil
	if type(wf) ~= "table" and type(wf) ~= "userdata" then return false end
	if type(wf.IsShown) ~= "function" or W.Plain(call(wf.IsShown, wf)) ~= true then return false end
	local wl, wr, wt, wb = frameRect(wf)
	if not wl then return true end
	return true, wl, wr, wt, wb
end

local function winChanged()
	local shown, wl, wr, wt, wb = windowRect()
	if shown ~= lastWinShown then return true end
	if not shown then return false end
	return wl ~= lastWl or wr ~= lastWr or wt ~= lastWt or wb ~= lastWb
end

local function onScreen(l, b, w, h, sw, sh)
	return l >= 0 and l + w <= sw and b >= 0 and b + h <= sh
end

local function rectsNear(l, b, w, h, wl, wr, wt, wb, gap)
	return l < wr + gap and l + w > wl - gap and b < wt + gap and b + h > wb - gap
end

local function setAnchor(c, pt, x, y)
	c:ClearAllPoints()
	c:SetPoint(pt, UIParent, "BOTTOMLEFT", x, y)
	c:SetFrameStrata("HIGH")
end

local function validPlacement(c, sw, sh, wl, wr, wt, wb, gap)
	local cl, cr, ct, cb = frameRect(c)
	if not cl then return true end
	if not onScreen(cl, cb, cr - cl, ct - cb, sw, sh) then return false end
	if wl and rectsNear(cl, cb, cr - cl, ct - cb, wl, wr, wt, wb, gap) then return false end
	return true
end

-- Wuber's own floating pieces that can be up with the card (the driver's floating button and mini console)
local function ownRects()
	local out = {}
	for _, name in ipairs({ "WuberDriveButton", "WuberDriveMini" }) do
		local f = rawget(_G, name)
		if type(f) == "table" and type(f.IsShown) == "function" and W.Plain(call(f.IsShown, f)) == true then
			local l, r, t, b = frameRect(f)
			if l then out[#out + 1] = { l, r, t, b } end
		end
	end
	return out
end

local function placeCard(c)
	local cw, ch = layoutCard(c)
	local sw, sh = N(call(UIParent.GetWidth, UIParent)) or 0, N(call(UIParent.GetHeight, UIParent)) or 0
	local shown, wl, wr, wt, wb = windowRect()
	lastWinShown, lastWl, lastWr, lastWt, lastWb = shown, wl, wr, wt, wb
	if sw <= 0 or sh <= 0 then
		c:ClearAllPoints()
		c:SetPoint("TOP", UIParent, "TOP", 0, K.TOP_Y)
		c:SetFrameStrata("HIGH")
		return true
	end
	-- (run 1) a spot the player chose, while it is on screen: used as it is, no nudging
	local sp = W.db and W.db.flightCardPos
	if type(sp) == "table" and N(sp[1]) and N(sp[2]) and onScreen(N(sp[1]), N(sp[2]), cw, ch, sw, sh) then
		setAnchor(c, "BOTTOMLEFT", N(sp[1]), N(sp[2]))
		return true
	end
	local dl, db = sw / 2 - cw / 2, sh + K.TOP_Y - ch
	if type(UI.ClearOfHud) == "function" then
		local nl, nb, moved = UI.ClearOfHud(dl, db, cw, ch)
		if moved then
			dl, db = N(nl) or dl, N(nb) or db
		end
	end
	-- under a floating piece of Wuber's: below it, else to its right
	for _, r in ipairs(ownRects()) do
		if rectsNear(dl, db, cw, ch, r[1], r[2], r[3], r[4], K.WIN_GAP) then
			if r[4] - K.WIN_GAP - ch >= 0 then db = r[4] - K.WIN_GAP - ch else dl = r[2] + K.WIN_GAP end
		end
	end
	dl = math.min(math.max(0, dl), math.max(0, sw - cw))
	db = math.min(math.max(0, db), math.max(0, sh - ch))
	setAnchor(c, "BOTTOMLEFT", dl, db)
	if not (shown and wl) then return true end
	local cl, cr, ct, cb = frameRect(c)
	local near
	if cl then
		near = rectsNear(cl, cb, cr - cl, ct - cb, wl, wr, wt, wb, K.WIN_GAP)
	else
		near = rectsNear(dl, db, cw, ch, wl, wr, wt, wb, K.WIN_GAP)
	end
	if not near then return true end

	-- (lead review) above the window when that fits on screen
	local ax = (wl + wr) / 2
	if onScreen(ax - cw / 2, wt + K.WIN_GAP, cw, ch, sw, sh) then
		setAnchor(c, "BOTTOM", ax, wt + K.WIN_GAP)
		if validPlacement(c, sw, sh, wl, wr, wt, wb, K.WIN_GAP - 0.5) then return true end
	end
	-- else beside it: the card narrows to the free strip (its text wraps: nothing is cut)
	local function beside(avail, point, x)
		if avail < K.W then return false end
		local w2, h2 = layoutCard(c, math.min(K.MAXW, avail))
		if w2 > avail or h2 > sh then return false end
		setAnchor(c, point, x, math.min(sh, math.max(h2, wt)))
		return validPlacement(c, sw, sh, wl, wr, wt, wb, K.WIN_GAP - 0.5)
	end
	if beside(wl - 2 * K.WIN_GAP, "TOPRIGHT", wl - K.WIN_GAP) then return true end
	if beside(sw - wr - 2 * K.WIN_GAP, "TOPLEFT", wr + K.WIN_GAP) then return true end
	-- no free place: the caller hides the card until there is one
	layoutCard(c)
	setAnchor(c, "BOTTOMLEFT", dl, db)
	return false
end

function Mod.Card() return card end

function Mod.Driver()
	if card and card:IsShown() then return card.key end
	return nil
end

local function redrawMap()
	if type(W.Map) == "table" and type(W.Map.RedrawSoon) == "function" then
		call(W.Map.RedrawSoon)
	end
end

function Mod.Hide()
	lastWinShown, lastWl, lastWr, lastWt, lastWb = nil, nil, nil, nil, nil
	if card then
		local wasShown = card:IsShown()
		card.key = nil
		if wasShown then
			card.sheet:Close(true)
			card:Hide()
			redrawMap()
		end
	end
end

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
		if card and card:IsShown() then
			if inCombat() or rideBlocks() then
				Mod.Hide()
			elseif not Mod.Refresh() then
				-- the driver has closed his shop (or gone): the card goes; another open driver may bring it back
				shownThisFlight = false
				Mod.Hide()
			elseif not dragging and winChanged() then
				if not placeCard(card) then
					-- the window now leaves no room: the card goes and may come back on this flight
					noRoom, shownThisFlight = true, false
					Mod.Hide()
				end
			end
		elseif not shownThisFlight then
			Mod.Check()
		end
		W.After(K.CHECK, step)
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

-- The card's words for driver d (Check fills it, Refresh keeps it true while it is up).
fillCard = function(d, left, dest)
	local mins = math.max(1, math.floor(left / 60))
	local wait = math.floor((N(UI.SummonWait and UI.SummonWait(d)) or 30) + 0.5)
	local place = S(d.dest) or dest
	card.line1:SetPara(W.Lf("About %s min left. A summon takes about %s sec.", mins, wait))
	card.line2:SetPara(W.Lf("The summon is at %s: check your world map to see it.", W.PlaceLabel(place)))
	card.book:SetLabel(W.Lf("Book · %s", money(d.price)))
	card.key = d.key
	card.words = mins .. "|" .. wait .. "|" .. place .. "|" .. tostring(d.price) .. "|" .. tostring(d.key)
end

-- While the card is up: the driver it names, his price and the time left, as they are now.
-- Returns false when no open driver goes there any more.
function Mod.Refresh()
	if not (card and card:IsShown()) then return true end
	local left, dest = flightLeft()
	if not left or not dest then return true end
	local d = pickDriver(dest, left)
	if not d then return false end
	local before = card.words
	fillCard(d, left, dest)
	if card.words ~= before then layoutCard(card) end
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
	if shownThisFlight or (card and card:IsShown()) then return false end
	if not W.db or W.db.flightOffers == false or W.db.midFlight == false then return false end
	if inCombat() or rideBlocks() then return false end
	if not UI.MayOpen("inflight") then return false end -- (a cinematic, the login delay, another card of ours; never the world map)
	local left, dest = flightLeft()
	if not left or left < K.MIN_LEFT or not dest then return false end
	local d = pickDriver(dest, left)
	if not d then return false end
	card = card or buildCard()
	fillCard(d, left, dest)
	if not placeCard(card) then
		noRoom = true
		return false
	end
	shownThisFlight = true
	card.key = d.key
	card.sheet:Open() -- (first: an Open ends a drop still running, which hides the frame that carries the name)
	card:Show()
	if not placeCard(card) then
		noRoom, shownThisFlight = true, false
		Mod.Hide()
		return false
	end
	noRoom = false
	redrawMap()
	return true
end

function Mod.Why()
	if card and card:IsShown() then return nil end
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
	if left < K.MIN_LEFT then return W.L["Mid-flight offer: under 90 seconds left."] end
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
	if card and card:IsShown() then shownThisFlight = false end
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

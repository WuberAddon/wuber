-- Module: UI.InFlight
-- Purpose: two small things the player opens: Wuber Helper's web address to copy (a card, from a click), and "Which server type are you
--   on?", a row on Ride home for the servers whose type nobody has told Wuber yet.
--   (3.0.0) The cards that once came by themselves from this file are gone: the offer while you fly, "Find drivers faster", "Get Wuber
--   Helper", the Mage tip and the card with the realm question. The realm question's names stay on UI.Bird's module table.
-- API: Mod.Data, Mod.Acts, Mod.Kept, UI.HelperCopyBox, UI.HideHelperCopy, UI.ShowHelperCopy; the block home/realm (UI.Block)
-- Internals: divide, signal, realm (the row's parts)
-- Sets: UI.Bird's RealmAskWhy (why the row does not show: nil while it does), RealmAskCard (the row), RealmAskPick
-- Uses: UI.Kit, UI.Bird
-- Later: Theme.Stack (T.Column, T.Changed), UI.Rider.Home (where the row stands)
-- Events: listens login, Listen SETTINGS, MAYOPEN_CLOSED, PAGE; fires (none)
-- Standalone: no
-- Test: tests/v3_inflight/data_test.lua, tests/v3_inflight/draw_test.lua
-- From: new in Wuber 2.4 (part 6)

local _, W = ...
local Mod = W.Module("UI.InFlight", { "UI.Kit", "UI.Bird" })
local KitMod = W.Mod("UI.Kit")
local BirdMod = W.Mod("UI.Bird")
local call = KitMod.call
local INNER = KitMod.INNER
local T = W.Theme
local UI = W.UI

local HELPER_URL = "wuber.io/helper"
local REALM_TYPES = { { id = "PvE", label = "PvE" }, { id = "PvP", label = "PvP" }, { id = "RP", label = "RP" },
	{ id = "RPPvP", label = "RP-PvP" }, { id = "HC", label = "Hardcore" } }

-- What they show now: the argument of Mod.Data for each. Only the rules under [end] and the acts change it.
--   realm   open (true once the row was clicked: the choices stand under it); region ("EU" or "US") and typ as the player tapped them;
--           saidRegion and saidType: what stands lit before that, from what others here say
Mod.Kept = { copy = { view = "copy" }, realm = { view = "realm" } }

-- [data]

local STOP = string.char(227, 128, 130) -- (the full stop of the Chinese files. Built here: matched, never drawn)
-- "The game doesn't say on this server. Click yours and Wuber remembers it here." -> its two sentences, the first without its full stop;
-- one of another shape is the first whole (nothing is lost, only not divided)
local function divide(text)
	local one, two = text:match("^(.-)%.%s+(.+)$")
	if not one then one, two = text:match("^(.-)" .. STOP .. "%s*(.+)$") end
	return one or text, two
end

-- Mod.Data(arg, out) -> out: title, line (the quiet one under it). copy: address. realm: open, region, types (one offer each) and quiet
-- (Not now). arg: one of Mod.Kept.
local view = {}
function Mod.Data(arg, out)
	out = out or {}
	out.view = arg.view
	view[arg.view](arg, out)
	return out
end

function view.copy(_, out)
	out.title, out.line, out.address = W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."], HELPER_URL
end

function view.realm(arg, out)
	local why, tap = divide(W.L["The game doesn't say on this server. Click yours and Wuber remembers it here."])
	out.title, out.line, out.open, out.region = W.L["Which server type are you on?"], tap or why, arg.open == true, arg.region or arg.saidRegion
	out.types = out.types or {}
	local lit = arg.typ or arg.saidType
	for i, t in ipairs(REALM_TYPES) do
		local o = out.types[i] or { act = "realm", arg = t.id }
		o.label, o.style = W.L[t.label], lit == t.id and "violet" or "dark"
		out.types[i] = o
	end
	out.quiet = out.quiet or { act = "later", style = "ghost" }
	out.quiet.label = W.L["Not now"]
end

-- [acts]

-- Nothing here books, asks or sends for a ride.
Mod.Acts = {}

-- the row was clicked: the choices under it, or away again
function Mod.Acts.ask()
	local k = Mod.Kept.realm
	k.open = not k.open
	UI.Refresh(true)
	return true
end

function Mod.Acts.region(id)
	local k = Mod.Kept.realm
	k.region = id == "US" and "US" or "EU"
	if k.typ then return Mod.Acts.realm(k.typ) end
	UI.Refresh(true)
	return true
end

-- A tap on a type: this server's realm type (W.SetRuleset: remembered for the server, never asked again there). With no region
-- lit yet the type is marked and waits for the tap on one.
local answered, suggest -- under [end]: the question of now has its answer; what stands lit before the player taps
function Mod.Acts.realm(id)
	local k = Mod.Kept.realm
	suggest(k)
	local region = k.region or k.saidRegion
	if not region then
		k.typ = id
		UI.Refresh(true)
		return false
	end
	local rs = region .. "-" .. tostring(id)
	answered()
	local ok = type(W.SetRuleset) == "function" and call(W.SetRuleset, rs) == true
	UI.Refresh(true)
	return ok
end

-- Not now: the row goes on this character, until there is another question to ask here
function Mod.Acts.later()
	answered()
	UI.Refresh(true)
	return true
end

-- [draw]

-- The address to copy is a UI.Float card: a picture at the left, one large line, a quiet line under it, and the address in a field.
local WIDE_W, PIC = 340, 58
local X_ROOM = 26 -- what the first line leaves free for the x

-- (the picture: the signal bars, which the Helper's list fills, on a soft disc)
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

-- The picture, and beside it the words. It starts at the card's top edge, beside the x; c.air holds its room in the column of UI.Float.
local function head(c)
	local pad, gap = T.Look("pad.card"), T.Look("gap.usual")
	local h = CreateFrame("Frame", nil, c.card)
	c.pic = signal(h)
	local side = PIC + gap
	local words = CreateFrame("Frame", nil, h)
	local col = T.Column(words, { pad = 0, gap = "gap.usual", width = WIDE_W })
	c.text = T.Text(col.body, "heading", "white", "LEFT", "bold")
	c.line = T.Text(col.body, "body", "quiet", "LEFT", "medium")
	local free = CreateFrame("Frame", nil, col.body)
	free:SetSize(X_ROOM, 1)
	col:Add(col:Row({ c.text, free }, { fill = c.text, gap = 0 }))
	col:Add(c.line)
	function h.Fit(_, width)
		local wide = width - side
		local tall = col:Fit(wide)
		local all = math.max(PIC, tall)
		h:SetSize(width, all)
		words:SetSize(wide, tall)
		T.PlaceOnce(words, "TOPLEFT", h, "TOPLEFT", side, -math.floor((all - tall) / 2))
		T.PlaceOnce(c.pic, "TOPLEFT", h, "TOPLEFT", 0, -math.min(math.floor((all - PIC) / 2), gap))
		return all
	end
	c.head = h
	h:SetPoint("TOPLEFT", c, "TOPLEFT", pad, -pad)
	c.air = CreateFrame("Frame", nil, c.column.body)
	c.air:SetSize(1, 1)
	local above = pad + c.x:GetHeight() - 4 -- (how far under the head's top the column's first part stands)
	function c.air.Fit(_, width) return math.max(1, h:Fit(width) - above) end
	c.column:Add(c.air)
end

-- a web address to copy: always the whole address, and all of it selected
local function address(c)
	local f
	local function whole()
		f:SetText(c.wuberShown.address)
		pcall(f.edit.HighlightText, f.edit)
	end
	f = T.Field(c.column.body, WIDE_W, 34, { max = 64, size = "body", get = function() return c.wuberShown and c.wuberShown.address end,
		onChange = whole, onEscape = function() c:Hide() end })
	pcall(f.edit.HookScript, f.edit, "OnMouseUp", whole)
	T.Tip(f.edit, W.L["Get Wuber Helper"], W.L["Press Ctrl+C to copy, then paste in your browser."])
	c.box, c.edit = f, f.edit
	function c.Select()
		whole()
		pcall(f.edit.SetFocus, f.edit)
		whole()
	end
	return f
end

local copyCard
local function drawCopy()
	if not copyCard then
		copyCard = UI.Float("WuberHelperCopyBox", { near = "window", layer = "DIALOG", width = WIDE_W })
		head(copyCard)
		copyCard.column:Add(address(copyCard), { gap = "gap.big" })
	end
	local c = copyCard
	local d = Mod.Data(Mod.Kept.copy)
	if T.Changed(c, d, { "title", "line", "address" }) then
		c.text:SetText(d.title)
		c.line:SetText(d.line)
	end
	c.column:Layout()
	return c:Open(true)
end

-- The realm question on Ride home: one quiet row; a click on it brings the two choices and Not now under it.
local realm = {}
function realm.build(parent)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0, gap = "gap.small" })
	f.row = c:Add(T.ItemRow(c.body, { left = "icon", right = { "chevron" } }))
	f.row.item = { icon = "question", kind = "raised" }
	function f.row.onClick() UI.Act(Mod, "ask") end
	f.region = c:Add(T.Segmented(c.body, { { value = "EU", label = W.L["EU"] }, { value = "US", label = W.L["US"] } }, nil,
		function(v) UI.Act(Mod, "region", v) end, INNER, 32), { gap = "gap.usual" })
	f.types = {}
	local cells = {}
	for i, t in ipairs(REALM_TYPES) do
		cells[i] = T.Pill(c.body, "", "dark", 80, 32)
		f.types[t.id] = cells[i]
	end
	f.notNow = T.Pill(c.body, "", "ghost", 80, 32)
	cells[#cells + 1] = f.notNow
	f.grid = c:Add(c:Grid(cells, { cols = 3 }))
	realm.row = f
	return f
end
function realm.paint(f, d)
	local it = f.row.item
	it.title, it.sub = d.title, d.line
	f.row:Set(it)
	f.region:SetShown(d.open)
	f.grid:SetShown(d.open)
	f.region:SetValue(d.region)
	for _, o in ipairs(d.types) do f.types[o.arg]:Offer(d.open and o or nil, Mod) end
	f.notNow:Offer(d.open and d.quiet or nil, Mod)
end

-- [end]

---------------------------------------------------------------------------
-- The Wuber Helper's web address, from a click
---------------------------------------------------------------------------

local copyWinHooked

function UI.HelperCopyBox() return copyCard end
function UI.HideHelperCopy() if copyCard then copyCard:Hide() end end

function UI.ShowHelperCopy()
	local new = not copyCard
	drawCopy()
	-- Escape closes it also when the address is not being typed in (with the gamepad UI that list would close it at once)
	local special = rawget(_G, "UISpecialFrames")
	if new and type(special) == "table" and not (type(W.GamepadUI) == "function" and W.GamepadUI()) then
		table.insert(special, "WuberHelperCopyBox")
	end
	if not copyWinHooked and UI.state and UI.state.win and type(UI.state.win.HookScript) == "function" then
		copyWinHooked = true
		pcall(UI.state.win.HookScript, UI.state.win, "OnHide", function() UI.HideHelperCopy() end)
	end
	copyCard.Select()
	return copyCard
end
-- (a fight, a cinematic or another page puts it away, as in 2.9)
W.Listen("MAYOPEN_CLOSED", UI.HideHelperCopy)
W.Listen("PAGE", UI.HideHelperCopy)

---------------------------------------------------------------------------
-- (2.8.2) "Which server type are you on?": the question
-- The game names no realm on WoW Forever, and Wuber knows a server's realm type from the player's pick, its memory, the
-- founders' servers or the Wuber Helper's servers table (Core.Base W.Ruleset).
-- Only when none of those knows it, where it matters: a row on Ride home while no driver is listed, or while the Helper's list cannot be
-- picked without the type; REALM_ASK_DELAY s or more after login, so other players had time to say it. A tap on the region and one on the
-- type, in either order, set it for this server (W.SetRuleset, as Settings' Realm type does). Not now takes the row away on this
-- character, until there is another question (W.Char().realmRow: the one that was answered). It never comes by itself anywhere else,
-- and there is none while a ride runs, the player's own or one they give.
-- (2.9.9) What 3 or more other players here say, and more than twice as many as say anything else ("peers", Net.Beacons
-- W.HeardRealmClaim), is a suggestion: that region is lit and that type marked, and the player answers it.
-- What fewer say lights nothing; nor does Wuber pick a region of its own. With a region lit one tap on the type is the answer.
-- (2.9.6) The type of the Helper's one list ("helperlist") is the weakest guess: the list may be for another character. Then
-- it is asked too, also with drivers listed (VIG proofs, the channel's memory and the right Helper list hang on the answer).
-- (2.9.8) And once more when others on this server say another type than the player tapped (W.RulesetDoubt): theirs is marked. The same
-- tap again stands.
---------------------------------------------------------------------------
do
	local REALM_ASK_DELAY = 60
	local loginAt = nil

	-- the realm type, whether it is worth asking about (only the type of the Helper's one list, a guess, or in doubt), and whether
	-- only other players' word
	local function doubtNow() return type(W.RulesetDoubt) == "function" and call(W.RulesetDoubt) or nil end
	local function rulesetNow()
		local rs = type(W.Ruleset) == "function" and call(W.Ruleset) or nil
		local from = rs ~= nil and type(W.RulesetSource) == "function" and call(W.RulesetSource) or nil
		return rs, from == "helperlist" or rs ~= nil and doubtNow() ~= nil, from == "peers"
	end
	local function settled()
		local rs, weak, said = rulesetNow()
		return rs ~= nil and not weak and not said
	end

	-- a ride runs: my own, or a rider I serve (or one who asks)
	local function rideNow()
		if type(W.RideActive) == "function" and call(W.RideActive) == true then return true end
		local DR = W.Drive
		if type(DR) == "table" and type(DR.Busy) == "function" and call(DR.Busy) == true then return true end
		return type(W.incoming) == "table" and #W.incoming > 0
	end

	-- the question of now, as W.Char().realmRow keeps it once it has its answer: what the others say, else this server
	local function question()
		local doubt = doubtNow()
		if doubt then return doubt end
		local id = type(W.ServerId) == "function" and call(W.ServerId) or nil
		return type(id) == "number" and id or 0
	end
	local function answeredHere()
		local c, doubt = W.Char(), doubtNow()
		return c.realmRow == question() or doubt ~= nil and c.realmDoubt == doubt -- (realmDoubt: answered on the card of 2.9)
	end
	function answered()
		W.Char().realmRow = question()
		local k = Mod.Kept.realm
		k.open, k.region, k.typ, k.saidRegion, k.saidType = nil, nil, nil, nil, nil
	end

	-- the region to light first: the guess's (rulesetNow), or none; and the type to mark, when enough players here said it. In
	-- doubt both are what the others say.
	function suggest(k)
		local rs, _, said = rulesetNow()
		local doubt = doubtNow()
		local reg, typ = (doubt or rs or ""):match("^(%u%u)%-(%a+)$")
		k.saidRegion, k.saidType = reg, (doubt or said) and typ or nil
	end

	-- it matters now: nobody is listed (the right starter names and saved drivers need the type), or the Helper's list cannot
	-- be picked without it (W.HelperStatus "elsewhere"), or it was picked by the weakest guess
	local function mattersNow()
		if select(2, rulesetNow()) then return true end
		if type(W.HelperStatus) == "function" and call(W.HelperStatus) == "elsewhere" then return true end
		local list = type(W.DriversSorted) == "function" and call(W.DriversSorted) or nil
		return type(list) ~= "table" or #list == 0
	end

	-- BirdMod.RealmAskWhy(force) -> nil while the row belongs on Ride home, else the first rule that says no (force: no login wait)
	function BirdMod.RealmAskWhy(force)
		if settled() then return "known" end
		if not W.db then return "no db" end
		if answeredHere() then return "asked here" end
		if not force and (not loginAt or GetTime() - loginAt < REALM_ASK_DELAY) then return "login" end
		if not force and not mattersNow() then return "drivers listed" end
		if rideNow() then return "ride" end
		return nil
	end
	function BirdMod.RealmAskCard() return realm.row end -- (the row's frame: row, region, types, notNow; nil before it first stood there)
	function BirdMod.RealmAskPick(id) return (UI.Act(Mod, "realm", id)) end

	UI.Block("home", "realm", { Data = function(_, out)
		if BirdMod.RealmAskWhy() then return nil end
		local k = Mod.Kept.realm
		suggest(k) -- (what the others say may come, and change, while the row stands there)
		return Mod.Data(k, out)
	end, Build = realm.build, Paint = realm.paint })

	W.OnLogin(function()
		loginAt = GetTime()
		W.After(REALM_ASK_DELAY + 0.5, function() if UI.IsShown and UI.IsShown() then UI.Refresh(true) end end)
	end)
	W.Listen("SETTINGS", function(key) if key == "ruleset" and UI.IsShown and UI.IsShown() then UI.Refresh(true) end end)
end

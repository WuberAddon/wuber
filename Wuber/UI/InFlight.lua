-- Module: UI.InFlight
-- Purpose: "Which server type are you on?", a row on Ride home for the servers whose type nobody has told Wuber yet.
--   (3.0.0) The cards that once came by themselves from this file are gone: the offer while you fly, "Find drivers faster", "Get Wuber
--   Helper", the Mage tip and the card with the realm question. The realm question's names stay on UI.Bird's module table.
-- API: Mod.Data, Mod.Acts, Mod.Kept; the block home/realm (UI.Block)
-- Internals: divide, realm (the row's parts)
-- Sets: UI.Bird's RealmAskWhy (why the row does not show: nil while it does), RealmAskCard (the row), RealmAskPick
-- Uses: UI.Kit, UI.Bird
-- Later: Theme.Stack (T.Column), UI.Rider.Home (where the row stands)
-- Events: listens login, Listen SETTINGS; fires (none)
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

local REALM_TYPES = { { id = "PvE", label = "PvE" }, { id = "PvP", label = "PvP" }, { id = "RP", label = "RP" },
	{ id = "RPPvP", label = "RP-PvP" }, { id = "HC", label = "Hardcore" } }

-- What they show now: the argument of Mod.Data for each. Only the rules under [end] and the acts change it.
--   realm   open (true once the row was clicked: the choices stand under it); region ("EU" or "US") and typ as the player tapped them;
--           saidRegion and saidType: what stands lit before that, from what others here say
Mod.Kept = { realm = { view = "realm" } }

-- [data]

local STOP = string.char(227, 128, 130) -- (the full stop of the Chinese files. Built here: matched, never drawn)
-- "The game doesn't say on this server. Click yours and Wuber remembers it here." -> its two sentences, the first without its full stop;
-- one of another shape is the first whole (nothing is lost, only not divided)
local function divide(text)
	local one, two = text:match("^(.-)%.%s+(.+)$")
	if not one then one, two = text:match("^(.-)" .. STOP .. "%s*(.+)$") end
	return one or text, two
end

-- Mod.Data(arg, out) -> out: title, line (the quiet one under it). realm: open, region, types (one offer each) and quiet
-- (Not now). arg: one of Mod.Kept.
local view = {}
function Mod.Data(arg, out)
	out = out or {}
	out.view = arg.view
	view[arg.view](arg, out)
	return out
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
-- it is asked too, also with drivers listed (the channel's memory and the right Helper list hang on the answer).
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

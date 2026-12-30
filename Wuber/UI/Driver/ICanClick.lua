-- Module: UI.Driver.ICanClick
-- Purpose: (3.0.0) The side of a player who clicks portals for others. A quiet button "I can click" on the Drive tab's first page
--   (UI.Driver.Wizard) of whoever drives for nobody; pressed, the player is on the list and this page opens: that they are on it, with
--   "Stop", and the drivers who are looking for clickers, the nearest first, each with "Offer to click". What it says is plain data,
--   every click a named act. Nobody is told anything by itself: no pop-up, no sound, and no group invite is accepted here.
-- API: D.screens.canclick
-- Internals: Offer (the button on the first page), Data, Acts, view (the page as drawn), near, rows, shut, muted
-- Uses: UI.Driver.Screens, UI.Driver.Wizard
-- Later: Net.Clickers (W.Clickers, at run time), UI.Driver.Draw and UI.Driver.Mini (the question of a driver who wants this player),
--   UI.Window (UI.Page)
-- Events: listens CLICKERS; fires (none)
-- Standalone: no
-- Test: tests/v3_find_clickers/click_side_test.lua
-- From: UI/Clickers.lua of Wuber 2.9 (the Clickers tab), its half for the clicker
--
local _, W = ...
local Mod = W.Module("UI.Driver.ICanClick", { "UI.Driver.Screens", "UI.Driver.Wizard" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local T, UI = W.Theme, W.UI
local DR, D = W.Drive, W.Driver

local function CL()
	local cl = W.Clickers
	return type(cl) == "table" and cl.Built() and cl or nil
end

-- An account whose hidden messages reach nobody: no driver would ever see it on the list, nor hear its offer. It gets no button.
local function muted() return W.net.cantSend == true or W.ListenOnly() end

-- Whether this player has no place on the list now: open as a driver, in a crew or in a group with a Warlock, looking for clickers.
local function shut()
	local cl = CL()
	return not cl or muted() or not cl.IsAvailable() and not cl.CanAvail()
end

---------------------------------------------------------------------------
-- What the button and the page say, as plain data
---------------------------------------------------------------------------
--   Mod.Offer(first, out) -> out or nil   the button under the first page's big one; first: that page's data
--   Mod.Data(arg, out) -> out   ask (the question of a driver who wants this player, or nil), on, card { title, sub, offer }, head, note, rows, empty;
--     shut: there is nothing for this player here now

-- [data]

local ItemAt, CutAfter, Button, Carry = UI.ItemAt, UI.CutAfter, WizardMod.Button, WizardMod.Carry

local WORDS = W.LWords(function() return {
	can = W.L["I can click"],
	canTip = W.L["Tells Warlocks with Wuber that you can click. You join nobody until you accept an invite."],
	on = W.L["You're on the list. Warlocks nearby can invite you."],
	stop = W.L["Stop"],
	head = W.L["Looking for clickers"],
	note = W.L["Click portals for a Warlock. Agree on your share first."],
	offer = W.L["Offer to click"],
	offered = W.L["Offered"],
	empty = W.L["Nobody is looking right now."],
} end)

-- Only while that page has nothing better: it is short of people ("Invite a friend"). Who is on the list has the way back to it.
function Mod.Offer(first, out)
	if shut() then return nil end
	local act = first.main.act
	if act == "answer" or act ~= "invite" and not CL().IsAvailable() then return nil end
	return Button(out, WORDS.can, "canClick", nil, WORDS.canTip) -- (UI.Driver.Wizard's act, which is Acts.list here)
end

-- On the game's own ignore list (whom I hid or blocked in Wuber the list leaves out itself)
local function ignored(name)
	local friends = C_FriendList
	if type(friends) ~= "table" or type(friends.IsIgnored) ~= "function" then return false end
	local ok, yes = pcall(friends.IsIgnored, name)
	return ok and W.Plain(yes) == true
end

-- How far away a driver is: 0 in my zone, else the yards to the middle of theirs; another continent, or a place nobody knows, is last.
local FAR = 1e9
local function near(r, map, cont, x, y)
	if r.mapID == 0 then return FAR end
	if r.mapID == map then return 0 end
	if not cont then return FAR end
	local c, rx, ry = W.WorldPos(r.mapID, 0.5, 0.5)
	if c ~= cont then return FAR end
	return math.sqrt((rx - x) ^ 2 + (ry - y) ^ 2)
end

local function myMap()
	if type(C_Map) ~= "table" or type(C_Map.GetBestMapForUnit) ~= "function" then return nil end
	local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
	return ok and tonumber((W.Plain(id))) or nil
end

local function rows(list)
	local map = myMap()
	local cont, x, y
	if map then cont, x, y = W.WorldPos(map, 0.5, 0.5) end -- (the middle of my zone: a step to the side changes no order)
	local found = {}
	for _, r in ipairs(CL().List()) do -- (newest first)
		if not ignored(r.name) then
			r.far, r.at = near(r, map, cont, x, y), #found
			found[#found + 1] = r
		end
	end
	table.sort(found, function(a, b)
		if a.far ~= b.far then return a.far < b.far end
		return a.at < b.at
	end)
	for i, r in ipairs(found) do
		local it = ItemAt(list, i, r.key)
		it.name, it.title, it.icon = r.name, W.ShowName(r.name, "driver", "as"), "summon"
		it.sub, it.tip = r.place, WORDS.note
		it.offer = Button(it.offer, r.offered and WORDS.offered or WORDS.offer, "offer", Carry(it.offer, r.key, r.name), WORDS.note, r.offered or nil)
	end
	return CutAfter(list, #found)
end

function Mod.Data(_, out)
	out = out or {}
	out.shut = shut()
	out.ask = W.Mod("UI.Driver.Mini").Data({ view = "waiting", listed = true }, out.ask)
	local cl = CL()
	out.on = cl ~= nil and cl.IsAvailable()
	local card = out.card or { id = "me" }
	out.card = card
	card.title = out.on and WORDS.on or WORDS.note
	local left = out.on and cl.AvailLeft()
	card.sub = left and W.Lf("Ends by itself in %d min", left) or nil
	card.offer = out.on and Button(card.offer, WORDS.stop, "stop") or Button(card.offer, WORDS.can, "list", nil, WORDS.canTip)
	if out.shut then card.offer = nil end
	out.head = WORDS.head
	out.rows = out.shut and CutAfter(out.rows or {}, 0) or rows(out.rows or {})
	out.empty = #out.rows == 0 and WORDS.empty or nil
	return out
end

-- [acts]

Mod.Acts = {}
local Acts = Mod.Acts

local function redraw(ok, why)
	D.Refresh(true)
	if ok then return true end
	return false, why
end

-- "I can click": on the list, and to the page that says so. (On it already: only the page.)
function Acts.list()
	if shut() then return redraw(false, "changed") end
	local ok, why = CL().Available(true)
	if not ok then return redraw(false, why) end
	if D.CurrentScreen() == "canclick" then return redraw(true) end
	return D.ShowScreen("canclick")
end

function Acts.stop()
	local cl = CL()
	return redraw(cl ~= nil and cl.Available(false), "changed")
end

-- One whisper to the driver the row showed; a minute later they can be told again.
local AGAIN = 61
function Acts.offer(a)
	if shut() then return redraw(false, "changed") end
	local ok, why = CL().Offer(a.key)
	if ok then W.After(AGAIN, function() D.Refresh() end) end
	return redraw(ok, why)
end

function Acts.back() return D.ShowScreen("console") end

-- There is nothing here for this player any more (they joined a driver, or opened): back to the Drive tab, which says what comes next
local function leave()
	if D.CurrentScreen() == "canclick" and shut() then D.ShowScreen("console") end
end

-- [draw]
local People, Words, Say, ROOM, AIR = WizardMod.People, WizardMod.Words, WizardMod.Say, WizardMod.ROOM, WizardMod.AIR

local function paint(v)
	local d = Mod.Data(nil, v.data)
	v.data = d
	local asked = d.ask ~= nil
	if v.on ~= d.on or v.ask:IsShown() ~= asked then -- (the same button does something else, or stands elsewhere)
		v.on = d.on
		v.still:Moved()
	end
	v.ask:SetShown(asked)
	if asked then W.Mod("UI.Driver.Draw").Ask.paint(v.ask, d.ask) end
	v.still:Drawn(d.rows)
	v.card:Set(d.card)
	v.head:SetText(d.head)
	v.rows:SetShown(d.empty == nil)
	v.rows:Set(d.rows)
	Say(v.empty, d.empty)
	v.column:Layout()
	if d.shut then W.After(0, leave) end
end

local function open(parent)
	local v = UI.Page(parent, { title = W.L["I can click"], tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
	ScreensMod.st.screens.canclick, Mod.view = v, v
	local still = UI.Still(Mod)
	v.still = still
	local c = v.column
	c.cue = true -- (the list may go on under the edge)
	v.ask = c:Add(W.Mod("UI.Driver.Draw").Ask.build({}, c.body), { gap = 0 })
	v.card = c:Add(T.ItemRow(c.body, { right = { "button" }, mod = still, air = AIR }), { gap = ROOM.part })
	v.head = c:Add(Words(c, "heading", "white", "LEFT", "bold"), { gap = ROOM.section })
	v.rows = c:Add(People(c.body, still, { "button" }), { gap = "gap.usual" })
	v.empty = c:Add(Words(c, "sub", "quiet", "LEFT"), { gap = "gap.usual" })
	v.enter = function()
		still:Moved()
		c.scroll:ScrollTo(0, true)
	end
	v.update = function() paint(v) end
	return v
end

-- [end]

D.screens.canclick = open

W.Listen("CLICKERS", function() D.Refresh(true) end)

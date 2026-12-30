-- Module: UI.Driver.FindClickers
-- Purpose: (3.0.0) the page "Find clickers", for a driver whose crew is short: that Wuber is asking, with Stop, and under it who offered or
--   said that they can click, each with Invite. Reached by one button on the Crew page and in the setup, there only while clickers are
--   missing. Nobody is invited but by that click. What it says is plain data, every click a named act.
-- API: D.screens.find
-- Internals: Data, Offer (the button the two pages show), Acts, page (from: the page to go back to, invited = { [key] = GetTime() })
-- Uses: UI.Driver.Screens, UI.Driver.Wizard, UI.Driver.Crew
-- Later: Net.Clickers (W.Clickers at run time), Drive.Service (DR.InviteClicker), UI.Window (UI.Page)
-- Events: listens CLICKERS; fires (none)
-- Standalone: no
-- Test: tests/v3_find_clickers/page_test.lua
-- From: new in Wuber 3.0.0 (the Clickers tab of 2.5 to 2.9)
--
local _, W = ...
local Mod = W.Module("UI.Driver.FindClickers", { "UI.Driver.Screens", "UI.Driver.Wizard", "UI.Driver.Crew" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local st, toast, crewName = ScreensMod.st, ScreensMod.toast, ScreensMod.crewName
local T, UI = W.Theme, W.UI
local DR, D = W.Drive, W.Driver

-- [data]

local ItemAt, CutAfter, Button, Carry = UI.ItemAt, UI.CutAfter, WizardMod.Button, WizardMod.Carry
local INVITED_FOR = 60 -- s a row says "Invited": as long as the game's own invite waits at them

local function askingFor(n) return W.Plural(n, "Asking for %d clicker", "Asking for %d clickers") end

-- The button of the Crew page and the setup: nil unless this driver may ask now, or asks already (then it says so). style: how it looks
-- until then ("primary": gold; none: the setup, whose gold one is another)
function Mod.Offer(o, style)
	local cl = W.Clickers
	if not (cl and cl.Built()) or DR.IsCaptain() == false or DR.Mode() == "raid" then return nil end
	local left, n = cl.MinutesLeft()
	if not left and not cl.CanAsk() then return nil end
	o = Button(o, left and askingFor(n) or W.L["Find clickers"], "find")
	o.tip = W.L["Asks players with Wuber who can click your portal. Nobody is invited until you click Invite."]
	o.tipTitle, o.style = W.L["Find clickers"], left and "dark" or style or "dark"
	return o
end

-- Who may be invited: never a rider of mine, nobody who stands here already, nobody who said No.
local function mayShow(key)
	local o = DR.offers[key]
	return DR.units[key] == nil and DR.IsRider(key) ~= "rider" and not (o and o.state == "no")
end

-- First who answered me, then who says that they can click, the same zone first (Net.Clickers).
local function peopleData(list, cl, invited)
	local n, seen, t = 0, {}, GetTime()
	local function add(r, sub)
		if seen[r.key] or not mayShow(r.key) then return end
		seen[r.key], n = true, n + 1
		local it = ItemAt(list, n, r.key)
		local sent = invited[r.key] ~= nil and t - invited[r.key] < INVITED_FOR
		it.name, it.title, it.sub = r.name, W.ShowName(r.name, "clicker", "as"), sub
		it.offer = Button(it.offer, sent and W.L["Invited"] or W.L["Invite"], "invite", Carry(it.offer, r.key, r.name), nil, sent and W.L["Invited"] or nil)
	end
	local avail, at = cl.AvailList(), {}
	for _, r in ipairs(avail) do at[r.key] = r.place end
	for _, o in ipairs(cl.Offers()) do add(o, at[o.key] or W.L["Clicks the portal"]) end
	for _, r in ipairs(avail) do add(r, r.place) end
	return CutAfter(list, n)
end

-- arg: { page = Mod.page }. ask: the row that says that Wuber is asking, with Stop, or nil; head and people: who can click; empty: nobody yet;
-- state: the crew is complete, or how many are missing; main: the one big button, "Done" then, or "Find clickers" when the asking has ended without
function Mod.Data(arg, out)
	out = out or {}
	local page = type(arg) == "table" and arg.page or nil
	local cl = W.Clickers
	local left, need = cl.MinutesLeft()
	local may, why = cl.CanAsk()
	out.title = W.L["Find clickers"]
	out.back = Button(out.back, W.L["Back"], "back")
	out.ask, out.state, out.main = out.ask or {}, nil, nil
	if left then
		local it = ItemAt(out.ask, 1, "ask")
		it.title, it.sub = askingFor(need), cl.Here() .. "\n" .. W.Lf("Ends by itself in %d min", left)
		it.offer = Button(it.offer, W.L["Stop"], "stop")
	else
		CutAfter(out.ask, 0)
		if may then
			local n = cl.Missing()
			out.state, out.main = W.Plural(n, "%d clicker to go", "%d clickers to go"), Button(nil, W.L["Find clickers"], "ask")
		elseif why == "crew" then
			out.state, out.main = W.L["Crew ready"], Button(nil, W.L["Done"], "back")
		end
	end
	out.people = out.people or {}
	if left or may then peopleData(out.people, cl, page and page.invited or {}) else CutAfter(out.people, 0) end
	out.head = #out.people > 0 and W.L["Can click for you"] or nil
	out.empty = left and #out.people == 0 and W.L["Nobody yet. Wuber keeps asking."] or nil
	return out
end

-- [acts]

Mod.page = { from = "console", invited = {} }
Mod.Acts = {}
local Acts = Mod.Acts

local function redraw(ok, why)
	D.Refresh(true)
	if ok then return true end
	return false, why
end

function Acts.ask()
	local ok, why = W.Clickers.Ask(true)
	return redraw(ok, why)
end

-- The button of the two pages: asks at once (or goes on asking) and shows the page. from: where it was pressed
function Acts.start(from)
	local ok, why = W.Clickers.Ask(true)
	if not ok then return redraw(false, why) end
	Mod.page.from = (from == "crew" or from == "wizard") and from or "console"
	return D.ShowScreen("find")
end

function Acts.back() return D.ShowScreen(Mod.page.from) end

function Acts.stop()
	W.Clickers.Ask(false)
	return Acts.back()
end

-- One stranger: the game's invite to the group and the usual crew question, which only they can answer.
function Acts.invite(a)
	if not mayShow(a.key) then return redraw(false, "changed") end
	local ok, why = DR.InviteClicker(a.name)
	if not ok then
		if why ~= "offline" then toast(W.Lf("Couldn't send the offer to %s", crewName(a.name)), "warn") end
		return redraw(false, why or "failed")
	end
	Mod.page.invited[a.key] = GetTime()
	return redraw(true)
end

-- [draw]
local People, Words, Say, ROOM = WizardMod.People, WizardMod.Words, WizardMod.Say, WizardMod.ROOM

local function paint(v)
	local d = Mod.Data({ page = Mod.page }, v.data)
	v.data = d
	v.ask:SetShown(#d.ask > 0)
	v.ask:Set(d.ask)
	Say(v.state, d.state)
	Say(v.head, d.head)
	v.people:SetShown(#d.people > 0)
	v.people:Set(d.people)
	Say(v.empty, d.empty)
	v.still:Drawn(d.ask, d.people)
	local does = d.main and d.main.act
	if v.does ~= does then
		v.does = does
		v.still:Moved()
	end
	v.main:Offer(d.main, v.still)
	v.column:Layout()
end

local function open(parent)
	local v = UI.Page(parent, { title = W.L["Find clickers"], foot = true, tip = { W.L["Back"] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
	st.screens.find, Mod.view = v, v
	local still, c = UI.Still(Mod), v.column
	v.still, v.scroll, c.cue = still, c.scroll, true
	v.ask = c:Add(People(c.body, still, { "button" }, false))
	v.state = c:Add(Words(c, "title", "white", "CENTER", "bold"), { gap = ROOM.section })
	v.head = c:Add(Words(c, "heading", "white", "LEFT", "bold"), { gap = ROOM.section })
	v.people = c:Add(People(c.body, still, { "button" }, false))
	v.empty = c:Add(Words(c, "sub", "quiet", "CENTER"), { gap = ROOM.section })
	v.main = c:Foot(T.MainButton(c.foot, ""))
	v.enter = function()
		v.does = nil
		still:Moved()
	end
	v.update = function() paint(v) end
	return v
end

-- [end]

D.screens.find = open

W.Listen("CLICKERS", function() D.Refresh() end)

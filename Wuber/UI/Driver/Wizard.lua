-- Module: UI.Driver.Wizard
-- Purpose: (3.0.0) The crew setup, one page with one big button: "Start" takes the friends who stand here along and opens;
--   with too few of them "Invite a friend" fills in /invite, "Invite my crew" when some of a crew are not here. Without a crew it is the Drive tab itself (D.Mode "setup"). And "Who
--   summons?", only with "Choose who summons" on or for raid summons. What it says is plain data, every click a named act. Also the parts the Crew page is made of too.
-- API: D.SaveSummoners, D.screens.wizard
-- Internals: Data, Acts, page (what it remembers, see "What the setup says"), view (the page as drawn); Button, Carry, Person, NameBox,
--   AddTyped, Portal (data) and Hero, People, AddBox, Words, Say, ROOM, AIR (drawing), shared with UI.Driver.Crew; ROLE_TEXT, plainState,
--   rosterNotCrew, indexOf, isWarlock, saveOrder
-- Uses: UI.Driver.Screens
-- Later: UI.Window (UI.Page, run time), UI.Driver.FindClickers (Offer, start), UI.Driver.ICanClick (the button "I can click")
-- Events: listens (none: the console draws its open page again, UI.Driver.Console); fires (none)
-- Standalone: no
-- Test: tests/v300/start_page_test.lua, tests/v3_crew/wizard_data_test.lua, tests/v3_crew/acts_test.lua
-- From: UI_Drive.lua 164-878 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Wizard", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local Char, call, dr, nameOf = ScreensMod.Char, ScreensMod.call, ScreensMod.dr, ScreensMod.nameOf
local short, toast = ScreensMod.crewName, ScreensMod.toast
local T = W.Theme
local UI = W.UI

local DR = W.Drive
local D = W.Driver

local K = D.kit or {}

local S, N = W.Str, W.Num

local function isWarlock() return K.IsWarlock and K.IsWarlock() == true end

local function classRole(class)
	return S(class) == "WARLOCK" and "lock" or "helper"
end

local ROLE_TEXT = W.LWords(function() return { lock = W.L["Summons and clicks"], helper = W.L["Clicks the portal"] } end)

local function unitClass(unit)
	if not unit then return nil end
	local ok, _, class = pcall(UnitClass, unit)
	return ok and S(class) or nil
end

-- the people a crew list can offer: in my group, not yet in my crew, and no rider of mine
local function rosterNotCrew()
	local crewKeys = {}
	local crew = dr("Crew")
	if type(crew) == "table" then for _, m in ipairs(crew) do if m.key then crewKeys[m.key] = m end end end
	local out = {}
	if dr("WantedBy") then return out end -- (3.0.0: this player is another driver's clicker)
	local roster = dr("Roster")
	if type(roster) == "table" then
		for _, p in ipairs(roster) do
			if type(p) == "table" and p.key and not crewKeys[p.key] and DR.IsRider(p.key) ~= "rider" then
				out[#out + 1] = { name = S(p.name) or p.key, key = p.key, class = S(p.class) or unitClass(p.unit) }
			end
		end
		if #roster > DR.HELPERS_MAX then -- (a raid is a long list: its Warlocks stand on top, the others as they stand in the group)
			local at = {}
			for i, p in ipairs(out) do at[p] = (p.class == "WARLOCK" and 0 or 1000) + i end
			table.sort(out, function(a, b) return at[a] < at[b] end)
		end
	end
	return out
end

-- (2.9.5) a member taken with "Add anyway": what their own Wuber says since (Drive.Team asks them once when it speaks up).
-- Text and colour, or nil; and whether their Wuber is heard after all
local function plainState(key, name)
	local o = type(DR.offers) == "table" and DR.offers[key] or nil
	local heard = type(DR.apps) == "table" and DR.apps[key] ~= nil
	if heard and type(o) == "table" then
		if o.state == "waiting" then return W.L["Waiting"], "muted", heard end
		if o.state == "no" then return W.L["Said no"], "red", heard end
	end
	return nil, nil, heard
end

-- the line of somebody who does not answer: it names the button beside it
local function pressAnyway() return W.Lf("No answer? Press %s.", W.L["Add anyway"]) end

-- (3.0.0) one on my list whose own window has not said that it is in my crew: what the row says instead of "Joined", its colour and
-- what may be done now, "ask" (again) or "anyway"; nil: linked, or nobody I ask
local function apart(m)
	if m.me or m.app == false or not DR.Unlinked(m.key) then return nil end
	local o = DR.offers[m.key]
	if DR.NoWord(m.key) then return pressAnyway(), "red", "anyway" end
	if o and o.state == "no" then return W.L["Said no"], "red", "ask" end
	if o and o.state == "waiting" and not o.late and not o.quiet then return W.L["Waiting"], "muted" end
	return W.L["not linked yet"], "red", "ask"
end

-- somebody was asked 20 s ago and there is no answer: what to look at, on their screen; or nil. (Never why: whoever hid or blocked this
-- player is not given away.) Not for an ask that came back: no question waits there.
local function noAnswer()
	for _, o in pairs(DR.offers) do
		if o.late and not o.bounced and (o.state == "waiting" or o.state == "noapp") then
			return W.L["No answer? The question waits on their Drive tab. Not there? Look under Blocked, and under Blocked drivers in Settings."]
		end
	end
	return nil
end

-- what an offer row says now: text, colour, and whether "Add anyway" shows
local function offerState(key, name)
	local crew = dr("Crew")
	if type(crew) == "table" then
		for _, m in ipairs(crew) do
			if m.key == key and not m.me then
				if m.app == false then
					local says, tone, heard = plainState(key, name)
					if says then return says, tone end
					if heard then return nil end -- (they have Wuber: not "doesn't have Wuber")
					return W.L["Joined"], "muted"
				end
				local says, tone, may = apart(m)
				if says then return says, tone, may == "anyway" end
				return W.L["Joined"], "glow"
			end
		end
	end
	local o = type(DR.offers) == "table" and DR.offers[key] or nil
	if type(o) ~= "table" then return nil end
	if o.state == "no" then return W.L["Said no"], "red" end
	if DR.NoWord(key) then return pressAnyway(), "red", true end
	if o.state == "yes" then return W.L["Joined"], "glow" end
	return W.L["Waiting"], "muted"
end

local function offer(name)
	local ok, why = dr("OfferCrew", name)
	if ok then
		toast(W.Lf("Crew offer sent to %s", short(name)), "info")
	elseif why == "offline" then -- (Drive.Team says it in chat, one line for the whole click)
	elseif why == "badname" then
		toast(W.L["That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm."], "warn")
	elseif why == "member" then
		toast(W.L["Only your driver can add people"], "warn")
	else
		toast(W.Lf("Couldn't send the offer to %s", short(name)), "warn")
	end
	D.Refresh(true)
	if ok then return true end
	return false, why
end

-- the people the setup lists: the crew so far, then my group
local function wizardPeople()
	local out, seen = {}, {}
	local crew = dr("Crew")
	if type(crew) == "table" then
		for _, m in ipairs(crew) do
			if not m.me and m.key then
				seen[m.key] = true
				out[#out + 1] = { name = m.name, key = m.key, role = m.role }
			end
		end
	end
	for _, p in ipairs(rosterNotCrew()) do
		if not seen[p.key] then
			seen[p.key] = true
			out[#out + 1] = p
		end
	end
	return out
end

-- who can summon: me (a Warlock) and the crew's Warlocks, with or without Wuber
local function summonerChoices()
	local out, seen = {}, {}
	if isWarlock() and W.myKey then
		out[1] = { key = W.myKey, name = W.Me and W.Me() or "Me", me = true, app = true, shards = dr("Shards") }
		seen[W.myKey] = true
	end
	local crew = dr("Crew")
	if type(crew) == "table" then
		for _, m in ipairs(crew) do
			if type(m) == "table" and m.key and not m.me and not seen[m.key] and m.role == "lock" then
				seen[m.key] = true
				out[#out + 1] = { key = m.key, name = S(m.name) or nameOf(m.key), app = m.app ~= false, shards = m.shards, silent = m.silent }
			end
		end
	end
	return out
end

-- the chosen order: the engine's, else the saved one, else me (a Warlock alone)
local function summonerOrder()
	local list = dr("Summoners")
	if type(list) ~= "table" then
		local c = Char()
		list = c and type(c.summoners) == "table" and c.summoners or {}
	end
	local out = {}
	for _, k in ipairs(list) do if S(k) then out[#out + 1] = S(k) end end
	return out
end

local function saveOrder(order)
	local copy = {}
	for i, k in ipairs(order) do copy[i] = k end
	if type(DR.SetSummoners) == "function" then
		dr("SetSummoners", copy)
	else
		local c = Char()
		if c then c.summoners = copy end
	end
	call(DR.Changed)
	D.Refresh(true)
end
D.SaveSummoners = saveOrder

local function indexOf(list, v)
	for i, x in ipairs(list) do if x == v then return i end end
	return nil
end

---------------------------------------------------------------------------
-- What the setup says and offers, as plain data
---------------------------------------------------------------------------
--   Mod.Data({ page = Mod.page }, out) -> out   the setup as it stands (no page: as it would open now)
--   Mod.page   what it remembers, made by Mod.Acts.open and changed only by an act:
--     step, order = { keys }, seen, allIn, at
--   Button, Carry, Person, NameBox, Portal: the makers UI.Driver.Crew uses too

-- [data]

local ItemAt, CutAfter = UI.ItemAt, UI.CutAfter

-- One button as data, in last time's table o.
local function Button(o, label, act, arg, tip, off)
	o = o or {}
	o.label, o.act, o.arg, o.tip, o.off = label, act, arg, tip, off
	return o
end

-- The flat table a click about one player carries, in the one button o carried last time.
local function Carry(o, key, name)
	local a = o and type(o.arg) == "table" and o.arg or {}
	for k in pairs(a) do a[k] = nil end
	a.key, a.name = key, name
	return a
end

local TONE = { red = "bad", glow = "good" } -- (muted: the usual colour of a row's line)

local TIPS = W.LWords(function() return {
	take = W.L["They click the portal for you. A clicker never pays."],
	add = W.L["Sends them a crew offer. They click Yes in their Wuber. No answer? You can add them anyway as a clicker."],
	anyway = W.L["Trusts them on this window only: they're never treated as a rider. They don't get the portal call."],
} end)

-- In my crew with their own Wuber, and linked: there is nothing left to ask them.
local function joined(key)
	local m = DR.CrewEntry(key)
	return m ~= nil and m.app ~= false and not DR.MayAsk(key)
end

local function AnywayButton(o, key, name, role)
	local a = Carry(o, key, name)
	a.role = role == "lock" and "lock" or "helper"
	return Button(o, W.L["Add anyway"], "addAnyway", a, TIPS.anyway)
end

-- What the Crew page's row of a member offers beside "Remove"; nil: they are linked, or their answer is on its way
local function AgainButton(o, m)
	local _, _, may = apart(m)
	if may == "anyway" then return AnywayButton(o, m.key, m.name, m.role) end
	return may == "ask" and Button(o, W.L["Ask again"], "ask", Carry(o, m.key, m.name), TIPS.add) or nil
end

-- One person on it: words, icon and, with mode "add", the button that asks them. mode "mine": the page's big button takes them along, or
-- they are in: no button of their own.
local function Person(it, p, mode)
	local name = S(p.name) or "?"
	local role = p.role or classRole(p.class)
	local lock = role == "lock" and not (p.key and DR.CantSummon(p.key) == true) -- (too low for the summoning spell: clicks)
	local live, colour, anyway = offerState(p.key, name)
	it.name, it.me = name, nil
	it.title = W.ShowName(name, "driver", "as")
	it.sub = live or (lock and ROLE_TEXT.lock or ROLE_TEXT.helper)
	it.subTone = TONE[colour or ""]
	it.icon = lock and "summon" or "click"
	it.tip = lock and W.L["A Warlock: summons and clicks the portal."] or W.L["Any other class: clicks the portal."]
	local btn = it.offer
	it.offer, it.switch = nil, nil
	local here = DR.units[p.key] and not DR.CrewEntry(p.key)
	local bounced = anyway and DR.Bounced(p.key)
	if anyway and (here and not bounced or mode ~= "add") then it.sub = W.L["No Wuber?"] end -- (the row has no "Add anyway" to name)
	if mode == "add" and here then
		-- (3.0.0) they stand here: one click and they count, with Wuber or without
		if DR.IsRider(p.key) then it.sub, it.subTone = W.L["Rider?"], nil end
		-- (their ask came back: the button says that they are taken without an answer)
		it.offer = bounced and AnywayButton(btn, p.key, name, role) or Button(btn, W.L["Add"], "take", Carry(btn, p.key, name), TIPS.take)
	elseif mode == "add" and anyway then
		it.offer = AnywayButton(btn, p.key, name, role)
	elseif mode == "add" and not joined(p.key) then
		it.offer = Button(btn, live and W.L["Ask again"] or W.L["Add"], "ask", Carry(btn, p.key, name), TIPS.add)
	end
	return it
end

-- "Add by name": the box and its button.
local function NameBox(o)
	o = Button(o, W.L["Add"], "add", nil,
		W.L["Sends a crew offer to this player. They click Yes in their Wuber. Someone without Wuber can be added anyway as a clicker."])
	o.title = W.L["Add by name"]
	o.hint = W.L["Name or Name-Realm"]
	o.fieldTip = W.L["A player who isn't in your group yet: type their name (with -Realm if they're on another realm)."]
	o.max = 48
	return o
end

-- The order the page "Who summons?" shows: the driver's own (page.order) with what changed in the engine since it was read (page.seen): a
-- Warlock who says Yes while the page is open is in, one who left is out, the driver's own ticks stay. Also the engine's now.
local function orderNow(page, list)
	local now = summonerOrder()
	local was, isNow, can, has, order = {}, {}, {}, {}, {}
	for k in string.gmatch(page.seen or "", "[^,]+") do was[k] = true end
	for _, k in ipairs(now) do isNow[k] = true end
	for _, p in ipairs(list) do can[p.key] = true end
	local function add(k)
		if can[k] and not has[k] then
			has[k] = true
			order[#order + 1] = k
		end
	end
	for _, k in ipairs(page.order) do if isNow[k] or not was[k] then add(k) end end
	for _, k in ipairs(now) do if not was[k] then add(k) end end
	-- nothing was ever chosen and no tick touched: every Warlock of the crew
	if page.allIn then for _, p in ipairs(list) do add(p.key) end end
	return order, table.concat(now, ",")
end

-- "Who summons?" starts from the saved order; nothing saved: me, then every Warlock of the crew.
local function readOrder(page)
	page.order = summonerOrder()
	page.seen = table.concat(page.order, ",")
	page.allIn = nil
	if #page.order == 0 and isWarlock() and W.myKey then
		page.order[1] = W.myKey
		page.allIn = true
	end
	return page
end

-- What the page remembers when it opens (arg 3: "Who summons?", only where this window may choose).
local function newPage(arg)
	local who = tonumber(arg) == 3 and DR.IsCaptain() and (DR.Mode() == "raid" or DR.ChoosesCaster())
	return readOrder({ step = who and 3 or 1 })
end

-- The portal: one dot for each of the two others it takes. It opens as they come. more: who would come with the page's button.
local function Portal(o, more)
	o = o or {}
	o.of = DR.CREW_NEED - 1
	o.dots = math.max(0, math.min(o.of, DR.CrewHere() - 1 + (more or 0)))
	o.open = (3 + o.dots) / (3 + o.of)
	return o
end

-- Whom the big button takes along, at most four, never a rider, and in a raid no stranger (DR.TakeHelpers looks again).
local function takeAlong(list)
	local here, more = DR.HelpersToTake()
	local lock = false
	for i, p in ipairs(here) do list[i] = p.key end
	CutAfter(list, #here)
	for _, p in ipairs(DR.HelpersHere()) do lock = lock or p.class == "WARLOCK" and not DR.CantSummon(p.key) end
	return #here, lock, more > 0
end

-- The whole setup: who is here and one big button. "Start" takes them as clickers and opens; with too few of them it invites more: the rest
-- of my crew when I have one, else a friend or a character of my own.
local function InviteMore()
	local first = W.L["Riders don't see you until your crew is complete."]
	for _, m in ipairs(DR.Crew()) do
		if not m.me and not m.here then
			return Button(nil, W.L["Invite my crew"], "inviteCrew", nil, first)
		end
	end
	return Button(nil, W.L["Invite a friend"], "invite", nil, first .. "\n" .. W.L["Fills in /invite: type their name and press Enter."])
end
-- (3.0.0) The driver whose question comes before this page: whose clicker this player is (DR.WantedBy), or somebody in my group who has
-- asked me into their crew though I have people of my own here. While it waits there is no "Start": pressed in each window, one crew
-- would become several drivers. "No thanks" brings it back. (Only who is in my group: a stranger's whisper hides nothing.)
local function askedBy()
	local _, driver = dr("WantedBy")
	if driver or DR.IsOpen() then return driver end
	local first
	for k, p in pairs(DR.pendingOffers) do
		local unit = p.service ~= "raid" and DR.units[k]
		if unit and DR.Online(unit) ~= false and (not first or p.at < first.at or p.at == first.at and p.name < first.name) then first = p end
	end
	return first and first.name
end
-- Its page is that driver's question, and its big button the Yes.
local function dataAsked(out, driver)
	local q = W.Mod("UI.Driver.Mini").Data({ view = "offer", from = driver })
	out.ask, out.head, out.text = nil, q.title, q.text
	out.main = Button(nil, W.L["Yes"], "answer", { from = driver, raid = false, yes = true })
	out.second = Button(nil, W.L["No thanks"], "answer", { from = driver, raid = false, yes = false }, W.L["Says no. Nothing changes for you."])
	out.people = CutAfter(out.people or {}, 0)
end
-- In my group, but the game sees them nowhere near: on another map and out of sight. Only words: a wrong answer locks no driver out.
local function away(key)
	local unit = key and DR.units[key]
	return unit ~= nil and not DR.Visible(unit) and not DR.SameMap(unit)
end
-- Somebody else leads the group and "Start" would not put that right (it does ask a leader with Wuber, who then hands the lead on).
local function leaderBlocks()
	local k = dr("LedByOther")
	return k and not (DR.apps[k] and not DR.CrewEntry(k)) and D.LeadLine() or nil
end
-- "Start" is there: what is still wrong comes before "You're ready to drive!", and the price stands on the page before the first rider
local function dataStart(out, list, keys, alone)
	local fare = W.Mod("UI.Driver.State").Data({ view = "fare" })
	-- (a full party leaves room for one line only: then the price alone)
	local does = W.L["Wuber invites and whispers riders for you."]
	out.text = not fare and does or #list > 2 and fare.text or fare.text .. "\n" .. does
	out.main = Button(nil, W.L["Start"], "start", keys, W.L["Everybody listed here is your clicker: they click the portal and never pay. Then you're open for riders."])
	local blocks, far = leaderBlocks(), 0
	for _, p in ipairs(list) do if away(p.key) and (indexOf(keys, p.key) or DR.CrewEntry(p.key)) then far = far + 1 end end
	local near = DR.CrewHere() + #keys - far
	if blocks then
		out.head, out.text, out.main.off = W.L["Riders can't see you"], blocks, blocks
	elseif near < DR.CREW_NEED then
		out.head = W.Plural(DR.CREW_NEED - near, "You need %d clicker", "You need %d clickers")
		out.portal = Portal(out.portal, #keys - far) -- (a dot for who is here)
	elseif alone and DR.Shards() == 0 then
		out.head, out.text = W.L["No Soul Shards on this Warlock"], W.L["Drain Soul a mob as it dies to make more."]
	end
end
-- The quiet button of a page that is new in 3.0.0: absent until the game has loaded its file (a /reload after an update has not).
local function offered(name, first)
	local offer = W.Mod(name).Offer
	return offer and offer(first)
end

local function dataCrew(out, lock)
	local driver = askedBy()
	if driver then return dataAsked(out, driver) end
	local list = wizardPeople()
	local keys = type(out.keys) == "table" and out.keys or {}
	out.keys = keys
	local n, caster, many = takeAlong(keys)
	local again = 0 -- (of my crew: not linked, asked with the same click)
	for _, m in ipairs(DR.Crew()) do if not m.me and DR.MayAsk(m.key) then again = again + 1 end end
	for _, m in ipairs(DR.Crew()) do caster = caster or not m.me and m.role == "lock" and m.here and not DR.CrewOffline(m.key) end
	local alone = not caster and lock -- (nobody but me summons)
	caster = caster or lock and not DR.CantSummon(W.myKey)
	local need = math.max(0, DR.CREW_NEED - DR.CrewHere() - n)
	out.portal = Portal(out.portal, caster and n or 0)
	out.head, out.text, out.second = W.L["You're ready to drive!"], nil, nil
	local selling = DR.Mode() ~= "raid" and DR.IsCaptain()
	if not caster then
		out.head = lock and W.L["No summoning spell on this Warlock"] or W.L["You need a Warlock"]
		out.text = W.L["Invite a Warlock to your group."]
		out.main = InviteMore()
	elseif selling and many and not DR.IsOpen() then
		-- a raid: opening now would make riders of them all, so the one button is for the raid's own summons. It takes along whom I know,
		-- as "Start" does in a party; everybody else has "Add"
		out.head, out.text = W.L["Raid summons"], W.L["Raid summons: raiders who say 123 in raid chat are summoned at no charge."]
		out.main = Button(nil, W.L["Raid summons"], "raid", keys, (n > 0 or again > 0) and TIPS.take or nil)
	elseif need > 0 and selling then
		out.head = W.Plural(need, "You need %d clicker", "You need %d clickers")
		out.text = W.L["Invite friends or your own characters to your group."]
		out.main = InviteMore()
		if DR.InRaid() then out.second = Button(nil, W.L["Raid summons"], "raid") else out.can = offered("UI.Driver.FindClickers") end
	elseif selling and not DR.IsOpen() then
		dataStart(out, list, keys, alone)
	elseif n > 0 then
		out.main = Button(nil, n == 1 and W.L["Add"] or W.L["Add all"], "takeAll", keys, TIPS.take)
	elseif again > 0 then
		out.main = Button(nil, W.L["Ask again"], "takeAll", keys, TIPS.add)
	else
		out.main = Button(nil, W.L["Done"], "done", nil, W.L["Back to your driver console."])
	end
	-- the big button asks whoever of my crew is not linked; where it does something else (too few helpers), their own row does.
	-- Whoever does not answer has "Add anyway" on their own row in any case.
	local asks = out.main.act == "start" or out.main.act == "takeAll" or out.main.arg == keys
	out.people = out.people or {}
	for i, p in ipairs(list) do
		local silent = DR.Unlinked(p.key) and DR.NoWord(p.key)
		local mine = indexOf(keys, p.key) or DR.CrewEntry(p.key) and not silent and (asks or not DR.MayAsk(p.key))
		local it = Person(ItemAt(out.people, i, p.key), p, mine and "mine" or "add")
		if away(p.key) and it.subTone ~= "bad" then it.sub, it.subTone = W.L["Not here"], "warn" end
	end
	CutAfter(out.people, #list)
	out.text = noAnswer() or out.text
end

local CAST = { up = -1, down = 1 }

-- Advanced mode only, with "Choose who summons" on (DR.ChoosesCaster): the ticks, their order, and whoever clicks first.
local function dataWho(out, page, lock)
	out.head = W.L["Who summons?"]
	out.text = W.L["Tick the Warlocks who summon. The first one summons; when they can't, the next one does."]
	local list = summonerChoices()
	local order = orderNow(page, list)
	local was = table.concat(order, ",") -- every click that saves an order carries the one that was drawn
	-- the ticked ones first, in their order, then the others by name
	table.sort(list, function(a, b)
		local pa, pb = indexOf(order, a.key) or 99, indexOf(order, b.key) or 99
		if pa ~= pb then return pa < pb end
		return (a.name or "") < (b.name or "")
	end)
	out.summoners = out.summoners or {}
	for i, p in ipairs(list) do
		local it = ItemAt(out.summoners, i, p.key)
		local n = indexOf(order, p.key)
		local bits = {}
		if n then
			bits[1] = (n == 1 and W.L["summons first"]) or (n == 2 and W.L["summons second"]) or (n == 3 and W.L["summons third"])
				or W.Lf("summons %s", UI.Ordinal(n))
		end
		if not p.app then
			bits[#bits + 1] = W.L["no Wuber"]
		else
			if N(p.shards) then bits[#bits + 1] = W.Plural(p.shards, "%d shard", "%d shards") end
			if p.silent then bits[#bits + 1] = W.L["not heard lately"] end
		end
		it.name, it.me = p.name, p.me
		it.title = p.me and W.Lf("You (%s)", short(p.name)) or short(p.name)
		it.sub = #bits > 0 and table.concat(bits, " · ") or W.L["Tick to summon"]
		it.subTone = n and "good" or nil
		it.num, it.icon = n, not n and "summon" or nil
		it.tip = p.app and W.L["A Warlock with Wuber: their big button summons when it's their turn."]
			or W.L["Your Wuber can't hear theirs: when it's their turn, your big button asks them in party chat to summon the rider."]
		local a = Carry(it.switch, p.key)
		a.on, a.was = not n, was
		it.switch = Button(it.switch, W.LC("caster toggle", "Summons"), "tick", a,
			p.me and W.L["On: you summon too. The first in the list summons first."]
			or W.L["On: this Warlock summons. The first in the list summons; when they can't, the next one does."])
		it.switch.on = n ~= nil
		for dir, by in pairs(CAST) do
			if n and order[n + by] then
				local m = Carry(it[dir], p.key)
				m.by, m.past, m.was = by, order[n + by], was
				it[dir] = Button(it[dir], by < 0 and W.L["Earlier"] or W.L["Later"], "move", m,
					by < 0 and W.L["Summons earlier."]
					or W.L["Summons later."])
			else
				it[dir] = nil
			end
		end
	end
	CutAfter(out.summoners, #list)
	out.warn = nil
	if #list == 0 then
		out.warn = W.L["No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here."]
	elseif #order == 0 and not lock then
		out.warn = W.L["Tick at least one Warlock."]
	end
	if #order >= 2 then
		local on = S((Char() or {}).caster) == "-"
		local a = Carry(out.anyone)
		a.on, a.was = not on, was
		out.anyone = Button(out.anyone, W.L["Whoever clicks first"], "anyone", a,
			W.L["On: whoever clicks first summons. Click again for the order above."])
		out.anyone.on = on
	else
		out.anyone = nil
	end
	out.main = Button(out.main, W.L["Done"], "done", was,
		#order == 0 and not lock and W.L["Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose."]
		or W.L["Finish the setup and go back to your console. Press Open there to take riders."])
end

-- arg: { page = Mod.page }. step: 1 the setup, 3 "Who summons?". portal is the picture; head and text the page's words; main is the big
-- button and second the small one above it; can the quiet one under it: "Find clickers" for
-- who can summon and is short (UI.Driver.FindClickers), else "I can click" (UI.Driver.ICanClick). The setup: people, guild. "Who summons?": summoners, warn, anyone.
function Mod.Data(arg, out)
	out = out or {}
	local page = type(arg) == "table" and arg.page or newPage()
	local lock = isWarlock()
	if out.step ~= page.step then for k in pairs(out) do out[k] = nil end end -- (nothing of the other page stays)
	out.step = page.step
	out.ask = W.Mod("UI.Driver.Mini").Data({ view = "waiting", listed = true }, out.ask) -- (3.0.0: somebody wants this player in their crew)
	out.portal = Portal(out.portal)
	-- (3.0.0) the Drive tab itself shows it as long as there is no crew (D.Mode "setup"): in Simple mode there is nothing to go back to
	-- (nor to another class that drives for nobody yet: the console is a driver's)
	local only = D.Mode() == "setup" and (D.Role() ~= "driver" or not (W.Advanced and W.Advanced()))
	out.back = not (only and page.step == 1) and Button(out.back, W.L["Back"], "back", page.step, W.L["Back to your driver console."]) or nil
	out.title = out.back and W.L["Your crew"] or nil
	out.can = nil
	if page.step == 3 then dataWho(out, page, lock) else dataCrew(out, lock) end
	out.can = out.can or D.Mode() == "setup" and page.step == 1 and offered("UI.Driver.ICanClick", out) or nil
	return out
end

-- [acts]

Mod.Acts = {}
local Acts = Mod.Acts

local function pageNow()
	if not Mod.page then Mod.page = newPage() end
	return Mod.page
end

local function redraw(ok, why)
	D.Refresh(true)
	if ok then return true end
	return false, why
end

-- Yes or No to the driver whose clicker this player is
function Acts.answer(a) return W.Mod("UI.Driver.Mini").Acts.answer(a) end

-- A crew offer to one player. One who joined since the button was drawn is not asked again.
function Acts.ask(a)
	if joined(a.key) then return redraw(false, "changed") end
	local ok, why = offer(a.name)
	return ok, not ok and (why or "failed") or nil
end

-- "Add anyway", only while there is still no answer: a Yes that came in since would be turned into a helper without Wuber.
function Acts.addAnyway(a)
	local _, _, anyway = offerState(a.key, a.name)
	if not anyway then return redraw(false, "changed") end
	-- (3.0.0) they stand here and the ask came back: taken as "Add" takes them (a full crew makes room)
	if DR.Bounced(a.key) and DR.units[a.key] and not DR.CrewEntry(a.key) then
		local ok, why = Acts.take(a)
		if ok then toast(W.Lf("%s added as a clicker", short(a.name)), "info") end
		return ok, why
	end
	if not DR.AddPlainHelper(a.name, a.role == "lock" and "lock" or nil) then
		toast(W.Lf("Crew is full (%d players)", DR.CREW_MAX), "warn")
		return redraw(false, "full")
	end
	toast(W.Lf("%s added as a clicker", short(a.name)), "info")
	return redraw(true)
end

-- A typed name: offered and, unless refused, kept in extra. "empty" and "badname": the box keeps the words.
local function AddTyped(text, extra)
	-- (the ends are trimmed for the player; a double space inside is still refused, so ValidName gets the text as typed)
	local typed = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local name = W.Clean(typed, 48)
	if name == "" then
		toast(W.L["Type a name first"], "warn")
		return false, "empty"
	end
	if not DR.ValidName(typed) then
		toast(W.L["That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm."], "warn")
		return false, "badname"
	end
	local ok, why = offer(name)
	if not ok then return false, why or "failed" end
	local key = W.Key(name)
	for _, p in ipairs(extra) do if p.key == key then return true end end
	extra[#extra + 1] = { name = name, key = key }
	return true
end

-- The page opens (arg 3: at "Who summons?").
function Acts.open(arg)
	Mod.page = newPage(arg)
	Mod.page.at = GetTime()
	return true
end

-- page.at: when the big button last became another one: the page opened, the offers went out. The second click of a double
-- click lands on it, or on the way back, unread: it does nothing.
local TOO_SOON = 0.5
local function unread(page) return page.at ~= nil and GetTime() - page.at < TOO_SOON end

-- the console comes up under the mouse that clicked here
local function toConsole()
	local ok = D.ShowScreen("console")
	W.Mod("UI.Driver.Draw").Rests()
	return ok
end

function Acts.back(step)
	local page = pageNow()
	if page.step ~= step then return redraw(false, "changed") end
	if unread(page) then return false, "soon" end
	if D.Mode() == "setup" and D.CurrentScreen() == "console" then
		if step == 3 then return Acts.open() and redraw(true) end
		local c = Char()
		if c then c.welcomed = true end
		D.settingUp = nil
		return redraw(true)
	end
	return D.ShowScreen("console")
end

-- Another class with a crew of its own drives: this character runs the service from here on.
local function runs()
	if not isWarlock() and DR.IsCaptain() and not DR.IsRunner() then DR.SetRunner(true) end
end

-- One player who stands here: my helper from this click on. The Drive tab stays on this page while it is being filled.
function Acts.take(a)
	if D.Mode() == "setup" then D.settingUp = true end
	local ok, why = DR.TakeHelper(a.key)
	if ok then runs() end
	return redraw(ok, why)
end

-- keys: the players the button was drawn for (DR.TakeHelpers: nobody else, and nobody when that has changed). Whoever of my crew is not
-- linked is asked with the same click.
local function takeAll(keys)
	if unread(pageNow()) then return false, "soon" end
	local ok, why = DR.TakeHelpers(keys)
	if not ok then return redraw(false, why) end
	runs()
	DR.AskUnlinked()
	return true
end
function Acts.takeAll(keys)
	local ok, why = takeAll(keys)
	if not ok then return ok, why end
	pageNow().at = GetTime() -- (the same button says something else now)
	return redraw(true)
end

-- "Start": they are my helpers, and I am open for riders.
function Acts.start(keys)
	local ok, why = takeAll(keys)
	if not ok then return ok, why end
	if not D.SetOnline(true) then return redraw(false, "refused") end
	local c = Char()
	if c then c.wizard = true end
	W.Sound("found")
	return toConsole()
end

-- "Invite a friend": /invite waits in the chat box for the name.
function Acts.invite()
	if unread(pageNow()) then return false, "soon" end
	return dr("ChatBox", "/invite ") == true, "nochat"
end

-- "Invite my crew": the next of them who is not here is invited.
function Acts.inviteCrew()
	if unread(pageNow()) then return false, "soon" end
	return dr("InviteMissingCrew") == true, "here"
end

-- "Find clickers" (UI.Driver.FindClickers)
function Acts.find()
	if unread(pageNow()) then return false, "soon" end
	return W.Mod("UI.Driver.FindClickers").Acts.start(D.CurrentScreen())
end

-- "I can click": on the list of those who click for others, and its page.
function Acts.canClick() return W.Mod("UI.Driver.ICanClick").Acts.list() end

function Acts.raid(keys)
	if type(keys) == "table" then -- (the setup's big button in a raid)
		local ok, why = takeAll(keys)
		if not ok then return ok, why end
	end
	D.settingUp = nil
	D.SetMode("raid")
	return D.ShowScreen("console")
end

-- The order as it stands, or nil when it is not the one that was drawn (was): a click never saves a summoner the page did
-- not show, nor drops one who said Yes since.
local function drawnOrder(page, was)
	local order = orderNow(page, summonerChoices())
	return table.concat(order, ",") == was and order or nil
end

-- The driver's own change of the drawn order: change(order) -> false when it does not fit; saved at once.
local function reorder(was, change)
	local page = pageNow()
	local order = drawnOrder(page, was)
	if not order or change(order) == false then return redraw(false, "changed") end
	saveOrder(order)
	page.order, page.seen, page.allIn = order, table.concat(summonerOrder(), ","), nil
	return true
end

function Acts.tick(a)
	return reorder(a.was, function(order)
		local i = indexOf(order, a.key)
		if not a.on then
			if i then table.remove(order, i) end
			return
		end
		if i then return end
		for _, p in ipairs(summonerChoices()) do
			if p.key == a.key then
				order[#order + 1] = a.key
				return
			end
		end
		return false
	end)
end

-- One place up (by -1) or down (1), past the Warlock it was drawn beside.
function Acts.move(a)
	return reorder(a.was, function(order)
		local i = indexOf(order, a.key)
		if not i or order[i + a.by] ~= a.past then return false end
		order[i], order[i + a.by] = a.past, a.key
	end)
end

function Acts.anyone(a)
	local order = drawnOrder(pageNow(), a.was)
	if not order then return redraw(false, "changed") end
	if a.on then
		DR.SetCaster("-")
	else
		local first = order[1]
		DR.SetCaster((not first or first == W.myKey) and "" or nameOf(first))
	end
	return redraw(true)
end

-- was: the order as drawn on "Who summons?" (keys with commas between); nil from the setup (open already, or raid summons).
function Acts.done(was)
	local page = pageNow()
	if unread(page) then return false, "soon" end
	local order = page.step == 3 and drawnOrder(page, was)
	if page.step == 3 and not order then return redraw(false, "changed") end
	local c = Char()
	if c then c.wizard = true end
	D.settingUp = nil
	if order then
		if #order == 0 and isWarlock() and W.myKey then order[1] = W.myKey end
		saveOrder(order)
		readOrder(page)
	end
	return toConsole()
end

-- for UI.Driver.Crew's data half
Mod.Button, Mod.Carry, Mod.AgainButton = Button, Carry, AgainButton
Mod.Person, Mod.NameBox, Mod.AddTyped, Mod.Portal = Person, NameBox, AddTyped, Portal
-- [draw]

---------------------------------------------------------------------------
-- What both pages are made of (UI.Driver.Crew uses these too)
---------------------------------------------------------------------------

-- The setup's rows go through this, not through Mod: none takes a click just after it moved (UI.Still)
local still = UI.Still(Mod)

-- The room above a part of a page and above a section of it
local ROOM = { part = 16, section = 24 }

-- The portal over a page's first words and a dot under it for each clicker: hero:Paint(data.portal)
local DOTS, RIM = 22, 0.12 -- the dots and the air over them; how far the turning pictures reach over the ring (a part of its size)
local function Hero(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	local rim = math.ceil(size * RIM)
	f:SetHeight(rim + size + DOTS)
	local portal = W.FX.Portal(f, size, { ring = true, dots = true })
	f.portal = portal
	function f.Paint(_, d) if portal then portal:Set(d) end end
	if portal then
		portal:SetPoint("TOP", f, "TOP", 0, -rim)
		portal.dotRow:SetParent(f)
		portal:Set({ open = 0 }) -- (it opens as the page does)
		f:SetScript("OnHide", function() portal:Set({ open = 0 }) end)
	end
	return f
end

-- A person's second switch ("This is my own character") has a line of its own under the row, its words at the left and the switch at the right edge: beside
-- 'Remove' it left the names no room, and every row broke in another place. line:Paint(offer), nil: no such line
local OWN = { over = 8.5, under = 8.5, w = 44, h = 24 }
local function ownLine(row, mod)
	local f = CreateFrame("Frame", nil, row)
	f:Hide()
	local line = T.Line(f, "hair")
	line:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	line:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.text = T.Text(f, "sub", "quiet", "LEFT", "regular")
	f.toggle = T.Toggle(f, false)
	f.toggle.onTurn = function() T.Forget(row) end -- (the next redraw says what the engine says)
	function f.Fit(self, width)
		local words = T.FitPart(self.text, width - OWN.w - T.Look("gap.usual"))
		local high = math.max(OWN.h, words)
		T.PlaceOnce(self.text, "TOPLEFT", self, "TOPLEFT", 0, -(OWN.over + (high - words) / 2))
		T.PlaceOnce(self.toggle, "TOPRIGHT", self, "TOPRIGHT", 0, -(OWN.over + (high - OWN.h) / 2))
		self:SetSize(width, OWN.over + high + OWN.under)
		return OWN.over + high + OWN.under
	end
	function f.Paint(self, offer)
		if self:IsShown() ~= (offer ~= nil) then
			self:SetShown(offer ~= nil)
			row.layout = row.layout + 1
		end
		self.text:SetText(offer and offer.label or "")
		self.toggle:Offer(offer, mod)
	end
	return f
end

-- Rows of people: list:Set(items). mod: whose acts their buttons run (a UI.Still); right: what stands at a row's right (T.ItemRow);
-- left: "icon" unless false; own: true: they may have a line for "This is my own character".
local AIR = 11 -- over and under a row's words, as much with three lines as with two
local TWO = 56 -- the least height T.ItemRow gives a row with two lines
local PERSON = { "title", "tone", "sub", "subTone", "icon", "num", "dot", "tip", "again", "offer", "switch", "own", "up", "down", "name", "me" }
-- (what the photo tour calls a row's parts)
local PART = { again = "again", offer = "btn", switch = "toggle", up = "up", down = "down" }
local function People(parent, mod, right, left, own)
	local l = T.List(parent, {
		scroll = false, gap = "gap.usual", fields = PERSON,
		build = function(host)
			local row = T.ItemRow(host, { left = left ~= false and "icon" or nil, right = right, mod = mod, air = AIR })
			row.name = row.title
			if own then
				row.below = ownLine(row, mod)
				row.own, row.ownLabel = row.below.toggle, row.below.text
			end
			return row
		end,
		paint = function(row, it)
			row:Set(it)
			if row.below then row.below:Paint(it.own) end
			row.person = { key = it.id, name = it.name, me = it.me }
			row.p = row.person
			for _, c in ipairs(row.controls) do
				if PART[c.field] then row[PART[c.field]] = c.frame end
			end
		end,
	})
	l.list = l.order
	return l
end

-- A name to type and its button; mod's act "add" gets what stands in the box: box:Paint(data.add)
local function AddBox(parent, mod)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0 })
	local high, button = T.Look("pill.h"), {}
	local function submit()
		local ok, why = UI.Act(mod, "add", f.field:Text())
		if not ok and (why == "empty" or why == "badname" or why == "soon") then return end -- (the words stay, to be put right or clicked again)
		f.field:SetText("")
		f.field.edit:ClearFocus()
	end
	f.add = T.Pill(c.body, "", "dark", nil, high)
	f.add:SetScript("OnClick", submit)
	function f.Paint(self, d)
		self.data = d
		if not self.field then
			self.field = T.Field(c.body, 200, high, { placeholder = d.hint, max = d.max, onEnter = submit })
			-- (in a language where the hint would be cut, the button goes under the box)
			self.field.flowMin = function(box) return T.FlowNeed(box.hint) + 2 * box.inset + 2 end
			c:Row({ self.field, self.add }, { fill = self.field })
			T.Tip(self.field.edit, function() return f.data.title end, function() return f.data.fieldTip end)
		end
		button.label, button.tip, button.tipTitle = d.label, d.tip, d.title
		self.add:Offer(button)
	end
	return f
end

-- A line of words in a column, under a gap
local function Words(c, size, tone, justify, weight)
	return T.Text(c.body, size, tone, justify, weight or "regular")
end

-- What a text says now; nil: it is not there
local function Say(text, words)
	text:SetText(words or "")
	text:SetShown(words ~= nil)
end

---------------------------------------------------------------------------
-- The setup, one page; and "Who summons?" (Advanced mode)
---------------------------------------------------------------------------

-- the portal: smaller where a list of people has to fit under it, and smaller still under a full party
local PORTAL, SMALL, TINY = 88, 60, 40

-- each part is made when its step first shows
local MAKE = {}

function MAKE.tall(body) return Hero(body, PORTAL) end
function MAKE.low(body) return Hero(body, SMALL) end
function MAKE.tiny(body) return Hero(body, TINY) end

function MAKE.people(body) return People(body, still, { "button" }) end
function MAKE.summoners(body) return People(body, still, { "up", "down", "switch" }) end
function MAKE.warn(body) return T.Text(body, "sub", "warn", "CENTER", "medium") end
function MAKE.any(body)
	local row = T.ItemRow(body, { left = "icon", right = { "switch" }, mod = still, air = AIR })
	function row.onClick() -- (the whole card, as its switch)
		local o = Mod.view.data.anyone
		if o then UI.Act(still, o.act, o.arg) end
	end
	local fit = row.Fit
	function row.Fit(self, width) -- (one line of words, but as tall as the people over it with two)
		local high = fit(self, width)
		for _ = 1, 3 do -- (once more when its sign was taller than its words)
			if high >= TWO then break end
			self.air, self.layout = self.air + (TWO - high) / 2, self.layout + 1
			high = fit(self, width)
		end
		return high
	end
	return row
end
local function part(v, name)

	if not v[name] then v[name] = MAKE[name](v.column.body) end
	return v[name]
end

-- What stands on each page, and what is drawn on it.
local FILL, PAINT = {}, {}
-- The height nobody needs goes half over the portal and half under the words, so the buttons stand together at the foot.
function MAKE.over(body) return CreateFrame("Frame", nil, body) end
-- the question of another captain, over it all (UI.Driver.Mini, "waiting")
function MAKE.ask(body) return W.Mod("UI.Driver.Draw").Ask.build({}, body) end
MAKE.under = MAKE.over

FILL[1] = function(v, c)
	c:Add(part(v, "people"), { gap = ROOM.part })
	c:Add(part(v, "under"), { gap = 0, fill = true })
end
PAINT[1] = function(v, d)
	v.people:Set(d.people)
end

FILL[3] = function(v, c)
	c:Add(part(v, "summoners"), { gap = ROOM.part })
	c:Add(part(v, "warn"), { gap = "gap.big" })
	c:Add(part(v, "any"), { gap = "gap.usual" })
end
PAINT[3] = function(v, d)
	v.summoners:Set(d.summoners)
	Say(v.warn, d.warn)
	v.any:SetShown(d.anyone ~= nil)
	if d.anyone then v.any:Set({ icon = "click", title = d.anyone.label, tip = d.anyone.tip, switch = d.anyone }) end
end

local function show(v, d, kind)
	still:Drawn(d.people, d.summoners)
	if d.ask or v.ask then
		local ask = part(v, "ask")
		if ask:IsShown() ~= (d.ask ~= nil) then still:Moved() end
		ask:SetShown(d.ask ~= nil)
		if d.ask then W.Mod("UI.Driver.Draw").Ask.paint(ask, d.ask) end
	end
	v.hero:Paint(d.portal)
	v.head:SetText(d.head)
	Say(v.text, d.text)
	PAINT[kind](v, d)
	v.second:Offer(d.second, Mod)
	if v.does ~= d.main.act then -- (somebody came or left: the same button does something else, and nobody has read it yet)
		v.does = d.main.act
		still:Moved()
	end
	v.main:Offer(d.main, still)
	v.can:Offer(d.can, still)
	v.next, v.send, v.skip = v.main, v.main, v.second -- (for the photo tour)
	if v.back:IsShown() ~= (d.back ~= nil) then
		v.back:SetShown(d.back ~= nil)
		v.frame.wuberFirst = d.back == nil or nil -- (no way back: the window's cog stays)
		UI.HeadPush() -- (the page itself was up already: the strip the window is dragged by lay over the button until something else moved)
	end
	v:SetTitle(d.title or "")
	v.column:Layout()
end

-- how tall the portal may be: the setup's by how many stand on it
local function heroFor(d)
	local n = d.step == 1 and #d.people or 3
	return n <= 2 and "tall" or n == 3 and "low" or "tiny"
end

local function fill(v, kind)
	local c = v.column
	c:Clear()
	if v.data.ask or v.ask then c:Add(part(v, "ask"), { gap = 0 }) end
	v.hero = part(v, heroFor(v.data))
	if kind == 1 then c:Add(part(v, "over"), { fill = true }) end
	c:Add(v.hero, { gap = 0 })
	c:Add(v.head, { gap = "gap.big" })
	c:Add(v.text, { gap = "gap.usual" })
	FILL[kind](v, c)
	c:Foot(v.second)
	c:Foot(v.main)
	c:Foot(v.can)
	c.scroll:ScrollTo(0, true)
end

local function paint(v)
	local d = Mod.Data({ page = Mod.page }, v.data)
	local kind, hero = d.step, heroFor(d)
	v.data = d
	if v.kind == kind and v.heroKind == hero and (v.ask or not d.ask) then return show(v, d, kind) end
	v.kind, v.heroKind = kind, hero
	fill(v, kind)
	show(v, d, kind)
end

-- What the page remembers can be read, and set, on it too: the photo tour gets there that way.
local REMEMBERS = { step = true, order = true }
local function remember(v)
	local own = {} -- (what else is set on the page)
	setmetatable(v, {
		__index = function(_, k)
			if not (REMEMBERS[k] and Mod.page) then return own[k] end
			return k == "order" and orderNow(Mod.page, summonerChoices()) or Mod.page[k]
		end,
		__newindex = function(_, k, value)
			if REMEMBERS[k] and Mod.page then Mod.page[k] = value else own[k] = value end
		end,
	})
end

local function open(parent)
	local v
	v = UI.Page(parent, { title = W.L["Your crew"], foot = true, tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			if v.data.back then UI.Act(Mod, "back", v.data.back.arg) end
			return true -- (D.ShowScreen puts the page away)
		end })
	remember(v)
	ScreensMod.st.wizard, Mod.view = v, v
	local c = v.column
	c.cue = true -- (in a raid the list goes on under the edge)
	v.scroll = c.scroll
	v.head, v.text = Words(c, "title", "white", "CENTER", "bold"), Words(c, "sub", "quiet", "CENTER")
	v.second = T.Pill(c.foot, "", "ghost")
	v.main = T.MainButton(c.foot, W.L["Done"])
	v.can = T.Pill(c.foot, "", "dark")
	v.paint = function() paint(v) end
	v.update = v.paint
	v.enter = function(arg)
		UI.Act(Mod, "open", arg)
		v.kind, v.does = nil, nil
		still:Moved()
	end
	return v
end

-- [end]

D.screens.wizard = open

-- for UI.Driver.Crew's drawing
Mod.Hero, Mod.People, Mod.AddBox, Mod.Words, Mod.Say, Mod.ROOM, Mod.AIR = Hero, People, AddBox, Words, Say, ROOM, AIR

-- for other modules: set at the end, when every local holds its final value
Mod.apart, Mod.noAnswer = apart, noAnswer -- UI.Driver.Crew
Mod.ROLE_TEXT, Mod.classRole, Mod.plainState, Mod.rosterNotCrew = ROLE_TEXT, classRole, plainState, rosterNotCrew -- UI.Driver.Crew
Mod.indexOf, Mod.isWarlock, Mod.saveOrder = indexOf, isWarlock, saveOrder -- UI.Driver.Sheets

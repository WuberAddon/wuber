-- Module: UI.Driver.Wizard
-- Purpose: The driver's setup in three steps: who summons with you, your crew, who casts and a check. One page (UI.Page) whose
--   next step slides in; what it says is plain data, every click a named act. Also the parts the Crew page is made of too.
-- API: D.SaveSummoners, D.screens.wizard
-- Internals: Data, Acts, page (what it remembers, see "What the setup says"), view (the page as drawn); Button, Carry, Person, NameBox,
--   AddTyped, Portal (data) and Hero, People, AddBox, Words, Say, ROOM, AIR (drawing), shared with UI.Driver.Crew; ROLE_TEXT, plainState,
--   rosterNotCrew, offer, indexOf, isWarlock, saveOrder
-- Uses: UI.Driver.Screens
-- Later: UI.Share, UI.Window, UI.Settings.Panel (UI.Share.Register, UI.Page, UI.SelectTab, UI.OpenSettings, run time)
-- Events: listens (none: the console draws its open page again, UI.Driver.Console); fires (none)
-- Standalone: no
-- Test: tests/ui/driver/wizard_test.lua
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

local GUILD_ASK_COOLDOWN = 600 -- 10 minutes between guild clicker asks
local lastGuildAskAt = nil

local CHOICES = W.LWords(function() return {
	{ id = "solo", title = W.L["Just me"], glyph = "summon",
		text = W.L["You need two others in your group to click."],
		tip = W.L["You need two others in your group to click the portal before you can open."] },
	{ id = "friends", title = W.L["My friends help"], glyph = "click",
		text = W.L["They click the portal. Warlocks can summon too."],
		tip = W.L["Friends in your group click the portal (any class). Warlock friends can summon too."] },
	{ id = "multi", title = W.L["My other characters"], glyph = "star",
		text = W.L["Each window says yes once."],
		tip = W.L["You multibox. Your other windows summon and click; each says yes once."] },
} end)

-- a runner who isn't a Warlock needs one to cast: step 1 says so
local CHOICES_OTHER = W.LWords(function() return {
	{ id = "solo", title = W.L["Just me"], glyph = "summon", off = true,
		text = W.L["You need a Warlock to cast: pick one in the next step."],
		tip = W.L["You need a Warlock to cast: pick one in the next step."] },
	{ id = "friends", title = W.L["A Warlock friend"], glyph = "summon",
		text = W.L["You invite and take the gold."],
		tip = W.L["A Warlock friend in your group casts. You invite, set the price and look after riders."] },
	{ id = "multi", title = W.L["My other account"], glyph = "star",
		text = W.L["Each window says yes once."],
		tip = W.L["Your own Warlock in another window casts; each window says yes once."] },
} end)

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

-- the people a crew list can offer: in my group, not yet in my crew
local function rosterNotCrew()
	local crewKeys = {}
	local crew = dr("Crew")
	if type(crew) == "table" then for _, m in ipairs(crew) do if m.key then crewKeys[m.key] = m end end end
	local out = {}
	local roster = dr("Roster")
	if type(roster) == "table" then
		for _, p in ipairs(roster) do
			if type(p) == "table" and p.key and not crewKeys[p.key] then
				out[#out + 1] = { name = S(p.name) or p.key, key = p.key, class = S(p.class) or unitClass(p.unit) }
			end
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
		if o.state == "waiting" then return W.Lf("Waiting for %s to tap Yes", short(name)), "muted", heard end
		if o.state == "no" then return W.Lf("%s said no", short(name)), "red", heard end
	end
	return nil, nil, heard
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
					return W.Lf("%s doesn't have Wuber: added as a helper without it", short(name)), "muted"
				end
				return W.Lf("%s joined", short(name)), "glow"
			end
		end
	end
	local o = type(DR.offers) == "table" and DR.offers[key] or nil
	if type(o) ~= "table" then return nil end
	if o.state == "no" then return W.Lf("%s said no", short(name)), "red" end
	if o.state == "noapp" then return W.Lf("No answer: %s may not have Wuber", short(name)), "red", true end
	if o.state == "yes" then return W.Lf("%s joined", short(name)), "glow" end
	return W.Lf("Waiting for %s to tap Yes", short(name)), "muted"
end

local function offer(name)
	local ok, why = dr("OfferCrew", name)
	if ok then
		toast(W.Lf("Crew offer sent to %s", short(name)), "info")
	elseif why == "offline" then -- (Drive.Team says it in chat, one line for the whole click)
	elseif why == "badname" then
		toast(W.L["That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm."], "warn")
	elseif why == "member" then
		toast(W.L["Only your crew's captain can add people"], "warn")
	else
		toast(W.Lf("Couldn't send the offer to %s", short(name)), "warn")
	end
	D.Refresh(true)
	if ok then return true end
	return false, why
end

-- the people step 2 lists: my group (not yet crew), the names added, and the crew so far
local function wizardPeople(w)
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
	for _, p in ipairs(w.extra or {}) do
		if p.key and not seen[p.key] then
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
--     step, choice, picked = { [key] = false }, extra = { { name, key } }, sent, order = { keys }, seen, allIn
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
	add = W.L["Sends them a crew offer. They tap Yes in their Wuber. No answer? You can add them anyway as a helper."],
	anyway = W.L["Trusts them on this window only: they're never treated as a rider. They don't get the portal call."],
	pick = W.L["On: this person gets a crew offer when you tap Send offers. They must tap Yes on their side."],
} end)

-- In my crew with their own Wuber: there is nothing left to ask them.
local function joined(key)
	local m = DR.CrewEntry(key)
	return m ~= nil and m.app ~= false
end

-- One person on it: words, icon and, by mode, a switch ("pick") or a button ("add", and "pick" after no answer).
local function Person(it, p, mode, picks)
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
	local btn, switch = it.offer, it.switch
	it.offer, it.switch = nil, nil
	if (mode == "pick" or mode == "add") and anyway then
		local a = Carry(btn, p.key, name)
		a.role = role == "lock" and "lock" or "helper"
		it.offer = Button(btn, W.L["Add anyway"], "addAnyway", a, TIPS.anyway)
	elseif mode == "add" and not joined(p.key) then
		it.offer = Button(btn, live and W.L["Ask again"] or W.L["Add"], "ask", Carry(btn, p.key, name), TIPS.add)
	elseif mode == "pick" and not live then
		local on = not (picks and picks[p.key] == false)
		local a = Carry(switch, p.key, name)
		a.on = not on
		it.switch = Button(switch, W.L["In my crew"], "pick", a, TIPS.pick)
		it.switch.on = on
	end
	return it
end

-- "Add by name": the box and its button.
local function NameBox(o)
	o = Button(o, W.L["Add"], "add", nil,
		W.L["Sends a crew offer to this player. They tap Yes in their Wuber. Someone without Wuber can be added anyway as a helper."])
	o.title = W.L["Add by name"]
	o.hint = W.L["Name or Name-Realm"]
	o.fieldTip = W.L["A player who isn't in your group yet: type their name (with -Realm if they're on another realm)."]
	o.max = 48
	return o
end

-- The order the page shows: the driver's own (page.order) with what changed in the engine since it was read (page.seen): a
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

-- Step 3 starts from the saved order; nothing saved: me, then every Warlock of the crew ("Just me": me alone).
local function readOrder(page)
	page.order = summonerOrder()
	page.seen = table.concat(page.order, ",")
	page.allIn = nil
	if #page.order == 0 and isWarlock() and W.myKey then
		page.order[1] = W.myKey
		page.allIn = page.choice ~= "solo" or nil
	end
	return page
end

-- What the wizard remembers when it opens (arg 3: straight to "Who summons?"). Names added by hand stay from before.
local function newPage(arg, before)
	local n = 0
	for _, m in ipairs(DR.Crew()) do if not m.me then n = n + 1 end end
	local c = Char()
	local page = { step = 1, picked = {}, extra = before and before.extra or {},
		choice = n > 0 and "friends" or ((c and c.wizard and isWarlock()) and "solo" or nil) }
	if tonumber(arg) == 3 then
		page.step = 3
		page.choice = page.choice or "friends"
	end
	return readOrder(page)
end

-- The line "Ask my guild" posts, or nil: no guild, or asked less than 10 minutes ago.
local function guildLine()
	if type(IsInGuild) ~= "function" or not W.Plain(call(IsInGuild)) then return nil end
	if lastGuildAskAt and GetTime() - lastGuildAskAt < GUILD_ASK_COOLDOWN then return nil end
	return W.Lf("Looking for 2 clickers for Warlock summons!")
end

-- The portal: one dot for each of the two clickers who are in the group. step: how far the setup is; it opens on the way.
local function Portal(o, step)
	o = o or {}
	o.of = DR.CREW_NEED - 1
	o.dots = math.max(0, math.min(o.of, DR.CrewHere() - 1))
	o.open = (step + o.dots) / (3 + o.of)
	return o
end

local function nextButton(o, out, off)
	return Button(o, W.L["Next"], "next", out.step, W.L["The next step."], off)
end

local function dataOne(out, page, lock)
	out.head = lock and W.L["Who summons with you?"] or W.L["Who casts?"]
	out.text = lock and W.L["You and two who click the portal. You can change this later."]
		or W.L["One Warlock casts. Two more click the portal."]
	out.choices = out.choices or {}
	for i, ch in ipairs(lock and CHOICES or CHOICES_OTHER) do
		local it = ItemAt(out.choices, i, ch.id)
		it.icon = ch.glyph
		it.picked = ch.id == out.choice
		it.offer = Button(it.offer, ch.title, "choose", ch.id, ch.tip, ch.off and ch.tip or nil)
		it.offer.foot = ch.text
	end
	out.main = nextButton(out.main, out, not out.choice and W.L["Pick one of the three first"] or nil)
end

-- Whom "Send offers" asks: everyone ticked, and again everyone who has not said yes or no.
local function wantsOffer(p, page)
	if not offerState(p.key, p.name) then return page.picked[p.key] ~= false end
	local o = type(DR.offers) == "table" and DR.offers[p.key] or nil
	return type(o) == "table" and o.state ~= "yes" and o.state ~= "no"
end

local function dataTwoSolo(out)
	out.head = W.L["Find two clickers"]
	out.text = W.L["Two others in your group click the portal. Invite your crew, ask your guild, or find clickers on the board."]
	local list = W.Clickers.AvailList()
	out.people = out.people or {}
	for i, r in ipairs(list) do
		r.role = "helper"
		Person(ItemAt(out.people, i, r.key), r, "add")
	end
	CutAfter(out.people, #list)
	out.empty = #list == 0 and W.L["No clickers on the board right now."] or nil
	out.inviteCrew = Button(out.inviteCrew, W.L["Invite my crew"], "inviteCrew", nil,
		W.L["Fills in /invite for each saved crew member not in your group yet."])
	-- a share slot (UI.Share.Register, guild): it has a line to post and no act; "guildAsked" after the post
	local line = guildLine()
	out.guild = line and Button(out.guild, W.L["Ask my guild"], nil, nil,
		W.L["Posts one line in guild chat asking for clickers (at most once in 10 minutes)."]) or nil
	if line then out.guild.line = line end
	out.findClickers = Button(out.findClickers, W.L["Find clickers"], "findClickers", nil,
		W.L["Open the Clickers tab to find players who offered to click."])
	out.main = nextButton(out.main, out)
end

local function dataTwo(out, page)
	local multi = out.choice == "multi"
	out.head = W.L["Pick your crew"]
	out.text = multi and W.L["Your other characters in this group. Each window shows a card: tap Yes there once."]
		or W.L["People in your group now. Warlocks summon and click; anyone else clicks the portal."]
	local list = wizardPeople(page)
	out.people = out.people or {}
	-- the names a click asks are the ones ticked on screen, not who stands in the group by then
	local send = page.sent and out.second or out.main
	local ask = send and type(send.arg) == "table" and send.arg or {}
	local n = 0
	for i, p in ipairs(list) do
		Person(ItemAt(out.people, i, p.key), p, "pick", page.picked)
		if wantsOffer(p, page) then
			n = n + 1
			ask[n] = p.key
		end
	end
	CutAfter(out.people, #list)
	CutAfter(ask, n)
	out.empty = #list == 0 and (multi and W.L["Nobody in your group yet. Invite your other characters, then they show here."]
		or W.L["Nobody in your group yet. Invite your friends, then they show here. Or add a name below."]) or nil
	out.add = NameBox(out.add)
	send = Button(send, page.sent and W.L["Send offers again"] or W.L["Send offers"], "sendOffers", ask,
		W.L["Each person you picked gets one card: \"Join your summoning crew?\" They tap Yes or No thanks. Nobody joins without their own click."],
		n == 0 and W.L["Pick someone first, or add a name"] or nil)
	if page.sent then
		out.main, out.second = nextButton(out.main, out), send
	else
		out.main = send
		out.second = Button(out.second, W.L["Skip for now"], "next", out.step, W.L["Skip this. You can set it up later on the Drive tab."])
	end
end

local CAST = { up = -1, down = 1 }

local function dataThree(out, page, lock)
	out.head = W.L["Who summons?"]
	out.text = W.L["Tick the Warlocks who cast. The first one is the main caster; when they can't, the next one does."]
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
			bits[1] = (n == 1 and W.L["main caster"]) or (n == 2 and W.L["casts second"]) or (n == 3 and W.L["casts third"])
				or W.Lf("casts %s", UI.Ordinal(n))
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
		it.tip = p.app and W.L["A Warlock with Wuber: their big button casts when it's their turn."]
			or W.L["A Warlock without Wuber: when it's their turn, your big button asks them in party chat to summon the rider."]
		local a = Carry(it.switch, p.key)
		a.on, a.was = not n, was
		it.switch = Button(it.switch, W.LC("caster toggle", "Summons"), "tick", a,
			p.me and W.L["On: you cast summons too (first in the list = the main caster)."]
			or W.L["On: this Warlock casts summons. The first in the list casts; when they can't (no shard, away), the next one does."])
		it.switch.on = n ~= nil
		for dir, by in pairs(CAST) do
			if n and order[n + by] then
				local m = Carry(it[dir], p.key)
				m.by, m.past, m.was = by, order[n + by], was
				it[dir] = Button(it[dir], by < 0 and W.L["Earlier"] or W.L["Later"], "move", m,
					by < 0 and W.L["Move up the order: the first one casts first."]
					or W.L["Move down the order: casts only when the ones above can't."])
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
		out.warn = W.L["Tick at least one Warlock: someone has to cast."]
	end
	if #order >= 2 then
		local on = S((Char() or {}).caster) == "-"
		local a = Carry(out.anyone)
		a.on, a.was = not on, was
		out.anyone = Button(out.anyone, W.L["Whoever clicks first"], "anyone", a,
			W.L["On: no main caster. Any ticked Warlock casts when they click their big button first. Click again for the order above."])
		out.anyone.on = on
	else
		out.anyone = nil
	end
	out.checksHead = W.L["Ready to drive"]
	out.checks = out.checks or {}
	local n = 0
	for _, l in ipairs(DR.Readiness()) do
		if S(l.text) then
			n = n + 1
			local it = ItemAt(out.checks, n, l.text)
			local bad = l.ok == false
			it.title = l.text
			it.tone = bad and "bad" or nil
			it.icon = bad and "close" or (l.ok and "check" or "star")
			it.iconTone = bad and "bad" or (l.ok and "good" or nil)
			it.tip = bad and W.Lf("%s Fix it on your console's Ready card.", l.text) or l.text
		end
	end
	CutAfter(out.checks, n)
	out.alert = Button(out.alert, W.L["I have a second account to alert"], "alertSettings", nil,
		W.L["A character on another account that flashes and beeps when one of your windows needs a click. Set it in Settings."])
	out.alert.title = W.L["Alert character"]
	out.main = Button(out.main, W.L["Done"], "done", was,
		#order == 0 and not lock and W.L["Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose."]
		or W.L["Finish the setup and go back to your console. Press Open there to take riders."])
end

-- arg: { page = Mod.page }. step and steps are the dots; portal is the picture; head and text the step's own words; main is the big button and
-- second the small one above it. By step: choices | people, empty, add | people, empty, inviteCrew, guild, findClickers |
-- summoners, warn, anyone, checksHead, checks, alert.
function Mod.Data(arg, out)
	out = out or {}
	local page = type(arg) == "table" and arg.page or newPage()
	local lock = isWarlock()
	local choice = page.choice
	if choice == "solo" and not lock then choice = nil end
	-- another step (or another kind of step 2) starts from an empty table: nothing of the one before stays
	if out.step ~= page.step or (out.choice == "solo") ~= (choice == "solo") or out.sent ~= (page.sent == true) then
		for k in pairs(out) do out[k] = nil end
	end
	out.step, out.steps, out.choice, out.sent = page.step, 3, choice, page.sent == true
	out.title = W.L["Set up driving"]
	out.portal = Portal(out.portal, page.step)
	out.back = Button(out.back, W.L["Back"], "back", page.step, W.L["Back to your driver console."])
	if page.step == 1 then
		dataOne(out, page, lock)
	elseif page.step == 3 then
		dataThree(out, page, lock)
	elseif choice == "solo" then
		dataTwoSolo(out)
	else
		dataTwo(out, page)
	end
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
	if not DR.AddPlainHelper(a.name, a.role == "lock" and "lock" or nil) then
		toast(W.Lf("Crew is full (%d players)", DR.CREW_MAX), "warn")
		return redraw(false, "full")
	end
	toast(W.Lf("%s added as a helper (without Wuber)", short(a.name)), "info")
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

function Acts.add(text)
	local page = pageNow()
	local ok, why = AddTyped(text, page.extra)
	if ok and not page.sent then page.sent, page.at = true, GetTime() end
	return ok, why
end

-- The page opens (arg 3: at "Who summons?").
function Acts.open(arg)
	Mod.page = newPage(arg, Mod.page)
	Mod.page.at = GetTime()
	return true
end

function Acts.choose(id)
	if id == "solo" and not isWarlock() then return false, "off" end
	pageNow().choice = id
	return redraw(true)
end

-- page.at: when the big button last became another one: the page opened, a step came, the offers went out. The second click of a double
-- click lands on it, or on the way back, unread: it does nothing.
local TOO_SOON = 0.5
local function unread(page) return page.at ~= nil and GetTime() - page.at < TOO_SOON end

local function go(step)
	local page = pageNow()
	page.step, page.at = step, GetTime()
	if step == 3 then readOrder(page) end
	return redraw(true)
end

-- "Next" and "Skip for now", from the step they were drawn on.
function Acts.next(step)
	local page = pageNow()
	if page.step ~= step or step >= 3 then return redraw(false, "changed") end
	if unread(page) then return false, "soon" end
	if step == 1 and not page.choice then
		toast(W.L["Pick one of the three first"], "warn")
		return false, "choice"
	end
	return go(step + 1)
end

function Acts.back(step)
	local page = pageNow()
	if page.step ~= step then return redraw(false, "changed") end
	if unread(page) then return false, "soon" end
	if step > 1 then return go(step - 1) end
	return D.ShowScreen("console")
end

function Acts.pick(a)
	pageNow().picked[a.key] = a.on
	return redraw(true)
end

-- keys: the players ticked or unanswered on the page as drawn.
function Acts.sendOffers(keys)
	local page = pageNow()
	if unread(page) then return false, "soon" end
	local asked = {}
	for _, k in ipairs(keys) do asked[k] = true end
	local n = 0
	for _, p in ipairs(wizardPeople(page)) do
		if asked[p.key] and wantsOffer(p, page) then
			offer(p.name)
			n = n + 1
		end
	end
	if n == 0 then
		toast(W.L["Pick someone first, or add a name"], "warn")
		return redraw(false, "nobody")
	end
	page.sent, page.at = true, GetTime() -- (the same button says "Next" now)
	return redraw(true)
end

function Acts.inviteCrew()
	if DR.InviteMissingCrew() then return true end
	return false, "nobody" -- (the engine said why)
end

-- After the line was posted in guild chat (UI.Share's onShared).
function Acts.guildAsked()
	lastGuildAskAt = GetTime()
	return redraw(true)
end

function Acts.findClickers()
	UI.SelectTab("Clickers")
	return true
end

function Acts.alertSettings()
	UI.OpenSettings("bell")
	return true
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

-- was: the order as drawn (keys with commas between).
function Acts.done(was)
	local page = pageNow()
	local order = page.step == 3 and drawnOrder(page, was) or nil
	if not order then return redraw(false, "changed") end
	if unread(page) then return false, "soon" end
	local c = Char()
	if c then c.wizard = true end
	if page.choice == "solo" then DR.SetCaster("") end
	if #order == 0 and isWarlock() and W.myKey then order[1] = W.myKey end
	saveOrder(order)
	readOrder(page)
	W.Sound("found")
	toast(W.L["You're set up. Press Open when you're ready."], "found")
	return D.ShowScreen("console")
end

-- for UI.Driver.Crew's data half
Mod.Button, Mod.Carry = Button, Carry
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

-- A person's second switch ("my window") has a line of its own under the row, its words at the left and the switch at the right edge: beside
-- "Remove" it left the names no room, and every row broke in another place. line:Paint(offer), nil: no such line
local OWN = { over = 7, under = 10, w = 44, h = 24 }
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
-- left: "icon" unless false; own: true: they may have a line for "my window".
local AIR = 11 -- over and under a row's words, as much with three lines as with two
local PERSON = { "title", "tone", "sub", "subTone", "icon", "num", "dot", "tip", "offer", "switch", "own", "up", "down", "name", "me" }
-- (what the Lab and the photo tour call a row's parts)
local PART = { offer = "btn", switch = "toggle", up = "up", down = "down" }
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
		if not ok and (why == "empty" or why == "badname") then return end -- (the words stay, to be put right)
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
-- The setup: three steps in one page
---------------------------------------------------------------------------

-- the portal: smaller where a list of people has to fit under it
local PORTAL, SMALL = 88, 60

-- each part is made when its step first shows
local MAKE = {}

function MAKE.tall(body) return Hero(body, PORTAL) end
function MAKE.low(body) return Hero(body, SMALL) end

local CHOICE = { "icon", "picked", "offer" }
function MAKE.choices(body)
	return T.List(body, {
		scroll = false, gap = "gap.usual", fields = CHOICE,
		build = function(host)
			local row = T.ItemRow(host, { left = "icon", air = AIR })
			function row.onClick(self)
				local o = self.wuberShown.offer
				UI.Act(still, o.act, o.arg)
			end
			return row
		end,
		paint = function(row, it)
			local o = it.offer
			row.id, row.off = it.id, o.off ~= nil
			row:Set({ icon = it.icon, picked = it.picked, title = o.label, sub = o.foot, tip = not o.off and o.tip or nil, off = o.off })
		end,
	})
end
function MAKE.people(body) return People(body, still, { "button", "switch" }) end
function MAKE.adder(body) return AddBox(body, Mod) end
function MAKE.none(body) return T.Text(body, "sub", "quiet", "CENTER", "regular") end
function MAKE.inviteCrew(body) return T.Pill(body, "", "dark") end
function MAKE.findClickers(body) return T.Pill(body, "", "dark") end
function MAKE.summoners(body) return People(body, still, { "up", "down", "switch" }) end
function MAKE.warn(body) return T.Text(body, "sub", "warn", "LEFT", "medium") end
function MAKE.any(body)
	local row = T.ItemRow(body, { left = "icon", right = { "switch" }, mod = still, air = AIR })
	function row.onClick() -- (the whole card, as its switch)
		local o = Mod.view.data.anyone
		if o then UI.Act(still, o.act, o.arg) end
	end
	return row
end
function MAKE.bell(body) return T.Pill(body, "", "ghost") end -- ("I have a second account to alert")

-- "Ready to drive": a card with a line for each check
local CHECK = { mark = 14, text = 24, air = 3 }
local CHECK_FIELDS = { "title", "tone", "icon", "iconTone", "tip" }
local function buildCheck(host)
	local f = CreateFrame("Frame", nil, host)
	f.icon = T.Icon(f, "check", CHECK.mark, "good", "ARTWORK")
	f.text = T.Text(f, "sub", "white", "LEFT", "regular")
	f.text:SetPoint("TOPLEFT", f, "TOPLEFT", CHECK.text, -CHECK.air)
	f.icon:SetPoint("CENTER", f, "TOPLEFT", CHECK.mark / 2, -CHECK.air - T.DrawnSize("sub") / 2)
	function f.Fit(self, width)
		local high = math.max(CHECK.mark, T.FitPart(self.text, width - CHECK.text)) + 2 * CHECK.air
		self:SetSize(width, high)
		return high
	end
	f:EnableMouse(true)
	T.Tip(f, function() return Mod.view.data.checksHead end, function(self) return self.wuberShown.tip end)
	return f
end
local function paintCheck(f, it)
	T.SetIcon(f.icon, it.icon)
	f.icon:SetVertexColor(T.RGB(it.iconTone or "quiet"))
	f.text:SetText(it.title)
	f.text:SetTextColor(T.RGB(it.tone or "white"))
end
function MAKE.ready(body)
	local card = CreateFrame("Frame", nil, body)
	T.Surface(card, "plain")
	local c = T.Column(card, { pad = "pad.card", gap = "gap.usual" })
	card.head = c:Add(T.Text(c.body, "body", "white", "LEFT", "bold"))
	card.checks = c:Add(T.List(c.body, { scroll = false, gap = "gap.small", fields = CHECK_FIELDS, build = buildCheck, paint = paintCheck }))
	return card
end

local function part(v, name)
	if not v[name] then v[name] = MAKE[name](v.column.body) end
	return v[name]
end

-- What stands on each step, and what is drawn on it. "find" is the second step of "Just me".
local FILL, PAINT = {}, {}
FILL[1] = function(v, c) c:Add(part(v, "choices"), { gap = ROOM.part }) end
PAINT[1] = function(v, d)
	v.choices:Set(d.choices)
	for i, row in ipairs(v.choices.order) do v.choices[i] = row end -- (the Lab finds a card by its place and its id)
end

-- The height nobody needs goes half over the portal and half under the words, so the buttons stand together at the foot.
function MAKE.over(body) return CreateFrame("Frame", nil, body) end
MAKE.under = MAKE.over
FILL.find = function(v, c)
	c:Add(part(v, "people"), { gap = ROOM.part })
	c:Add(part(v, "none"), { gap = ROOM.part })
	c:Add(part(v, "under"), { gap = 0, fill = true })
	c:Add(c:Grid({ part(v, "inviteCrew"), part(v, "findClickers") }, { cols = 2 }), { gap = ROOM.part })
end
PAINT.find = function(v, d)
	v.people:Set(d.people)
	Say(v.none, d.empty)
	v.inviteCrew:Offer(d.inviteCrew, Mod)
	v.findClickers:Offer(d.findClickers, Mod)
end

FILL[2] = function(v, c)
	c:Add(part(v, "people"), { gap = ROOM.part })
	c:Add(part(v, "none"), { gap = ROOM.part })
	c:Add(part(v, "adder"), { gap = ROOM.part })
end
PAINT[2] = function(v, d)
	v.people:Set(d.people)
	Say(v.none, d.empty)
	v.adder:Paint(d.add)
end

FILL[3] = function(v, c)
	c:Add(part(v, "summoners"), { gap = ROOM.part })
	c:Add(part(v, "warn"), { gap = "gap.big" })
	c:Add(part(v, "any"), { gap = "gap.usual" })
	c:Add(part(v, "ready"), { gap = ROOM.part })
	c:Add(part(v, "bell"), { gap = "gap.usual" })
end
PAINT[3] = function(v, d)
	v.summoners:Set(d.summoners)
	Say(v.warn, d.warn)
	v.any:SetShown(d.anyone ~= nil)
	if d.anyone then v.any:Set({ icon = "click", title = d.anyone.label, tip = d.anyone.tip, switch = d.anyone }) end
	v.ready.head:SetText(d.checksHead)
	v.ready.checks:Set(d.checks)
	v.bell:Offer(d.alert, Mod)
end

local function show(v, d, kind)
	v:Steps(d.steps, d.step)
	still:Drawn(d.people, d.summoners)
	v.hero:Paint(d.portal)
	v.head:SetText(d.head)
	v.text:SetText(d.text)
	PAINT[kind](v, d)
	v.second:Offer(d.second, Mod)
	v.main:Offer(d.main, Mod)
	-- (for the Lab and the photo tour: which of the two goes on, which sends the offers)
	local asks = d.main.act == "sendOffers"
	v.next, v.send, v.skip = asks and v.second or v.main, asks and v.main or v.second, v.second
	local was = v.askGuild:IsShown()
	UI.Share.Sync() -- (it alone shows and hides "Ask my guild")
	v.column:Layout()
	if v.askGuild:IsShown() ~= was then UI.SyncSecure() end
end

-- "Next" stands lowest on every step and "Ask my guild" over it: a second click on Next must never land on what posts in the
-- guild's chat, and nothing under that button ever changes its height.
local function fill(v, kind)
	local c = v.column
	c:Clear()
	v.hero = (kind == 1 or kind == "find") and part(v, "tall") or part(v, "low")
	if kind == "find" then c:Add(part(v, "over"), { fill = true }) end
	c:Add(v.hero, { gap = 0 })
	c:Add(v.head, { gap = "gap.big" })
	c:Add(v.text, { gap = "gap.usual" })
	FILL[kind](v, c)
	c:Foot(v.second)
	if kind == "find" then c:Foot(v.askGuild) end
	c:Foot(v.main)
	c.scroll:ScrollTo(0, true)
end

local function paint(v)
	local d = Mod.Data({ page = Mod.page }, v.data)
	local kind, from = d.step == 2 and d.choice == "solo" and "find" or d.step, v.at
	v.data, v.at = d, d.step
	if v.kind == kind then return show(v, d, kind) end
	v.kind = kind
	local function change()
		fill(v, kind)
		show(v, d, kind)
	end
	if from and from ~= d.step then v:Turn(d.step > from, change) else change() end
end

-- What the wizard remembers can be read, and set, on its page too: the Lab and the photo tour go to a step that way
-- (page.step, page.choice, then page.paint()).
local REMEMBERS = { step = true, choice = true, sent = true, picked = true, order = true, extra = true }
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
	v = UI.Page(parent, { title = W.L["Set up driving"], foot = true, tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back", v.data.back.arg)
			return true -- (D.ShowScreen puts the page away)
		end })
	remember(v)
	ScreensMod.st.wizard, Mod.view = v, v
	local c = v.column
	v.scroll = c.scroll
	v.head, v.text = Words(c, "title", "white", "CENTER", "bold"), Words(c, "sub", "quiet", "CENTER")
	v.second = T.Pill(c.foot, "", "ghost")
	v.main = T.MainButton(c.foot, W.L["Next"])
	v.askGuild = T.Pill(c.foot, W.L["Ask my guild"], "dark")
	UI.Share.Register(v.askGuild, function()
		-- (asked each time: its ten minutes end without a redraw of this page)
		return v.frame:IsVisible() and v.kind == "find" and guildLine() or nil
	end, { guild = true, label = W.L["Ask my guild"], onShared = function()
		UI.Act(Mod, "guildAsked")
		paint(v)
	end })
	-- it comes and goes with its ten minutes and the fight: the foot is laid out again
	local function placed() if v.data then c:Layout() end end
	v.askGuild:HookScript("OnShow", placed)
	v.askGuild:HookScript("OnHide", placed)
	T.Tip(v.askGuild, W.L["Ask my guild"], W.L["Posts one line in guild chat asking for clickers (at most once in 10 minutes)."])
	v.paint = function() paint(v) end
	v.update = v.paint
	v.enter = function(arg)
		UI.Act(Mod, "open", arg)
		v.at, v.kind = nil, nil -- (it opens at its step, without a slide)
		still:Moved()
	end
	return v
end

-- [end]

D.screens.wizard = open

-- for UI.Driver.Crew's drawing
Mod.Hero, Mod.People, Mod.AddBox, Mod.Words, Mod.Say, Mod.ROOM, Mod.AIR = Hero, People, AddBox, Words, Say, ROOM, AIR

-- for other modules: set at the end, when every local holds its final value
Mod.ROLE_TEXT, Mod.classRole, Mod.plainState, Mod.rosterNotCrew = ROLE_TEXT, classRole, plainState, rosterNotCrew -- UI.Driver.Crew
Mod.offer = offer -- UI.Clickers
Mod.indexOf, Mod.isWarlock, Mod.saveOrder = indexOf, isWarlock, saveOrder -- UI.Driver.Sheets

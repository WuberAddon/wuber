-- Module: UI.Driver.Crew
-- Purpose: The Crew page: how many clickers are still missing, the stations, who is in the crew and who could be, the fair split,
--   and the way out of somebody else's crew. What it says is plain data, every click a named act.
-- API: D.screens.crew
-- Internals: Data, Acts, page (see "What the page says"), view (the page as drawn)
-- Uses: UI.Driver.Screens, UI.Driver.Wizard
-- Later: UI.Window (UI.Page), UI.Driver.FindClickers (Offer, start)
-- Events: listens (none: the console draws its open page again, UI.Driver.Console); fires (none)
-- Standalone: no
-- Test: tests/ui/driver/crew_test.lua
-- From: UI_Drive.lua 879-1120 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Crew", { "UI.Driver.Screens", "UI.Driver.Wizard" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local nameOf, opts, short, st, toast = ScreensMod.nameOf, ScreensMod.opts, ScreensMod.crewName, ScreensMod.st, ScreensMod.toast
local ROLE_TEXT, rosterNotCrew = WizardMod.ROLE_TEXT, WizardMod.rosterNotCrew
local T, UI = W.Theme, W.UI

local DR, D = W.Drive, W.Driver

local N = W.Num

local function adv() return type(W.Advanced) == "function" and W.Advanced() == true end

local function whoText(st)
	local names = {}
	for _, k in ipairs(type(st.summoners) == "table" and st.summoners or {}) do names[#names + 1] = short(nameOf(k)) end
	local helpers = type(st.helpers) == "table" and #st.helpers or 0
	local t = #names > 0 and table.concat(names, ", ") or W.L["no summoner"]
	if helpers > 0 then t = t .. " + " .. W.Plural(helpers, "%d clicker", "%d clickers") end
	return t
end

---------------------------------------------------------------------------
-- What the page says and offers, as plain data
---------------------------------------------------------------------------
--   Mod.Data({ page = Mod.page }, out) -> out
--   Mod.page   made by Mod.Acts.open, kept while the game runs: extra = { { name, key } }, the names added by hand

-- [data]

local ItemAt, CutAfter, Button = UI.ItemAt, UI.CutAfter, WizardMod.Button
local Carry, Person = WizardMod.Carry, WizardMod.Person

-- The Stations card, only with 2 or more places: who stands where, and the captain's switch.
local function stationsData(card, captain)
	local list = D.Stations()
	if #list < 2 then return nil end
	card = card or { list = {} }
	card.head, card.note = W.L["Stations"], W.L["one price for all"]
	card.tip = W.L["Your crew's summoners stand in different places. Each Warlock summons riders who want the place they stand in."]
	for i, p in ipairs(list) do
		local it = ItemAt(card.list, i, p.place)
		local ready = D.StationReady(p)
		local on = p.open ~= false
		local off = p.off == true or (not on and p.away ~= true)
		local away = not off and p.away == true
		local label = W.PlaceLabel(p.place)
		it.title, it.tone = label, not on and "muted" or nil
		it.sub = whoText(p) .. (off and W.L[" · off"] or (away and W.L[" · away"] or (ready and W.L[" · ready"] or W.L[" · riders bring a clicker"])))
		it.dot = (off or away) and "off" or (ready and "good" or "muted")
		it.tip = ready and W.L["A summoner and two more to click the portal are there."]
			or W.L["Fewer than three there: riders are asked to bring a friend to click the portal."]
		if captain then
			local a = Carry(it.switch)
			a.place, a.on = p.place, off -- (the saved and sent place stays the English one)
			it.switch = Button(it.switch, W.L["Summon here"], "station", a,
				W.Lf("On: riders who want %s are summoned there. Off: they're told the places you do summon to.", label))
			it.switch.on = not off
		else
			it.switch = nil
		end
	end
	CutAfter(card.list, #list)
	return card
end

-- A member's line and whether it is bad news. With news to give, the role words go (the icon and the tooltip say the role).
local function memberLine(m, noSpell)
	local bits, bad = {}, false
	if m.captain then bits[1] = W.L["driver"] end
	if m.app == false then
		local says, tone, wuber = WizardMod.plainState(m.key, m.name)
		-- (a clicker taken with "Add anyway" may well have Wuber: one on a trial account hears but can send nothing. So only what is sure)
		local lock = m.role == "lock"
		if says or not wuber then bits[#bits + 1] = says or lock and W.L["no Wuber"] or W.L["clicks by hand"] end
		bad = tone == "red" or lock and m.silent and not wuber
	elseif WizardMod.apart(m) then
		local says, tone = WizardMod.apart(m)
		bits[#bits + 1], bad = says, tone == "red"
	elseif m.silent then
		bits[#bits + 1] = W.L["not heard lately"]
		bad = true
	end
	if m.here == false then
		bits[#bits + 1] = W.L["not in your group"]
		bad = true
	elseif DR.CrewOffline(m.key) then -- in the group but disconnected: does not count for Open
		bits[#bits + 1] = W.L["offline"]
		bad = true
	end
	if noSpell and not bad then bits[#bits + 1] = W.L["No summoning spell on this Warlock"] end
	if m.role == "lock" and N(m.shards) and not DR.NotLinked(m.key) then bits[#bits + 1] = W.Plural(m.shards, "%d shard", "%d shards") end
	return #bits > 0 and table.concat(bits, " · ") or ROLE_TEXT[m.role] or ROLE_TEXT.helper, bad and true or false
end

-- The members' cards. Returns whether one has the switch "This is my own character".
local function membersData(list, crew, captain)
	local n, anyOwn = 0, false
	for _, m in ipairs(crew) do
		if not m.me then
			n = n + 1
			local it = ItemAt(list, n, m.key)
			local remove, again = it.offer, it.again
			Person(it, m)
			local noSpell = m.warlock == true and DR.CantSummon(m.key) == true -- (they click and get no turn: the row says why until the spell is learned)
			local line, bad = memberLine(m, noSpell)
			it.sub, it.subTone = line, bad and "bad" or nil
			if m.app == false and m.role ~= "lock" and not select(3, WizardMod.plainState(m.key, m.name)) then
				it.tip = W.L["Their Wuber can't talk to yours, or they don't have it. They still count as a clicker: they click the portal themselves."]
			end
			if noSpell then it.tip = W.L["The summoning spell isn't known yet: a Warlock trainer teaches it at level 20."] end
			it.offer = captain and Button(remove, W.L["Remove"], "remove", Carry(remove, m.key, m.name),
				W.L["Takes them out of your crew. They're told, and are treated like anyone else again."]) or nil
			it.again = WizardMod.AgainButton(again, m)
			-- who gets my customer notes, and whose settings and block list this window follows too (2.9.6, DR.SteerKey): nobody without
			-- Wuber; also while Settings shares no notes
			if m.app ~= false and m.key then
				local on = DR.BookOwn(m.key)
				local a = Carry(it.own, m.key, m.name)
				a.on = not on
				it.own = Button(it.own, W.L["This is my own character"], "own", a,
					W.L["Share customer notes with this window and see the chat requests it hears. Only mark your own characters."])
				it.own.title, it.own.on = W.L["My own window"], on
				anyOwn = true
			else
				it.own = nil
			end
		end
	end
	if n == 0 then
		n = 1
		local lock = DR.IsWarlock()
		local it = ItemAt(list, 1, W.myKey or "me")
		Person(it, { name = W.Me(), key = W.myKey, role = lock and "lock" or "helper" })
		it.title = W.L["Just you"] -- (no name: nothing for Streaming hide names to number)
		it.sub = lock and W.L["You need two others in your group to click the portal before you can open."] or ROLE_TEXT.helper
		it.own, it.again = nil, nil
	end
	CutAfter(list, n)
	return anyOwn
end

-- In my group and not in the crew, then the names added by hand.
local function othersData(list, crew, extra)
	local people = rosterNotCrew()
	for _, p in ipairs(extra) do
		local known = false
		for _, q in ipairs(people) do if q.key == p.key then known = true end end
		for _, m in ipairs(crew) do if m.key == p.key then known = true end end
		if not known then people[#people + 1] = p end
	end
	for i, p in ipairs(people) do Person(ItemAt(list, i, p.key), p, "add") end
	return CutAfter(list, #people)
end

-- Fair split: the rule and, by clicks, the casters' part.
local function splitData(o)
	o = o or { rule = { choices = { {}, {} } } }
	o.head = W.L["Fair split"]
	local r = o.rule
	r.title, r.sub = W.L["How the shift's gold is split"], W.L["Shown on the end-of-shift card."]
	r.tip = W.L["By clicks: Warlocks share their part by summons, clickers by portal clicks. Equal: everyone gets the same. Wuber never moves gold: pay your clickers by trade."]
	r.act, r.value = "splitRule", opts().cutRule == "equal" and "equal" or "clicks"
	local a, b = r.choices[1], r.choices[2]
	a.id, a.value, a.label, a.tip = "clicks", "clicks", W.L["By clicks"], W.L["Warlocks share by summons, clickers by clicks."]
	b.id, b.value, b.label, b.tip = "equal", "equal", W.L["Equal"], W.L["Everyone who helped gets the same."]
	if r.value == "equal" then
		o.caster = nil
		return o
	end
	local c = o.caster or {}
	o.caster = c
	c.title, c.sub = W.L["Warlocks' part"], W.L["with the By clicks rule"]
	c.tip = W.L["How much of the shift's gold goes to the Warlocks. The rest goes to the clickers."]
	c.act, c.value = "casterPart", math.max(0, math.min(100, N(opts().cutCaster) or 40))
	c.min, c.max, c.step = 0, 100, 5
	c.label = W.Lf("%d%%", c.value)
	return o
end

-- arg: { page = Mod.page }. Everyone: title, back, captain, portal, intro, stations, membersHead, members, ownNote. The captain (also
-- somebody alone): state, othersHead and others, add, split (Advanced), find (while clickers are missing), setup. A member: leave.
function Mod.Data(arg, out)
	out = out or {}
	local page = type(arg) == "table" and arg.page or nil
	local captain = DR.IsCaptain()
	local crew = DR.Crew()
	out.title = W.L["Your crew"]
	out.back = Button(out.back, W.L["Back"], "back", nil, W.L["Back to your driver console."])
	out.captain = captain
	out.intro = captain and WizardMod.noAnswer() or not captain
		and W.Lf("You're in %s's crew: you get the call to click the portal, and their invites are accepted for you.", short(nameOf(DR.Captain()))) or nil
	out.portal = WizardMod.Portal(out.portal)
	local need = out.portal.of - out.portal.dots
	out.state = captain and DR.Mode() ~= "raid" and (need > 0 and W.Plural(need, "%d clicker to go", "%d clickers to go") or W.L["Crew ready"]) or nil
	out.stations = stationsData(out.stations, captain)
	out.membersHead = W.L["In your crew"]
	out.members = out.members or {}
	local anyOwn = membersData(out.members, crew, captain)
	out.ownNote = anyOwn and DR.BookShareOn() -- (2.9.6: the words are about the notes: only while they are shared)
		and W.L["Share customer notes with this window and see the chat requests it hears. Only mark your own characters."] or nil
	if not captain then
		out.othersHead, out.others, out.add, out.split, out.find, out.setup = nil, nil, nil, nil, nil, nil
		out.leave = Button(out.leave, W.L["Leave this crew"], "leave", DR.CaptainKey(),
			W.L["You stop helping this driver. Click twice."])
		out.leave.sure = W.L["Click again to leave"]
		return out
	end
	out.leave = nil
	out.others = othersData(out.others or {}, crew, page and page.extra or {})
	out.othersHead = #out.others > 0 and W.L["In your group"] or nil
	out.add = WizardMod.NameBox(out.add)
	out.split = adv() and splitData(out.split) or nil
	local offer = W.Mod("UI.Driver.FindClickers").Offer -- (absent until its file is loaded: a /reload after an update has not)
	out.find = need > 0 and offer and offer(out.find, "primary") or nil
	out.setup = Button(out.setup, W.L["Run the setup again"], "setup", nil,
		W.L["Shows who is with you and who is missing."])
	return out
end

-- [acts]

Mod.Acts = {
	ask = WizardMod.Acts.ask, -- a crew offer to { key, name }
	take = WizardMod.Acts.take, -- (3.0.0) one who stands here: counts at once
	addAnyway = WizardMod.Acts.addAnyway,
}
local Acts = Mod.Acts

local function redraw(ok, why)
	D.Refresh(true)
	if ok then return true end
	return false, why
end

function Acts.open()
	Mod.page = Mod.page or { extra = {} }
	return true
end

function Acts.add(text)
	Acts.open()
	return WizardMod.AddTyped(text, Mod.page.extra)
end

function Acts.remove(a)
	if not DR.IsCaptain() or not DR.CrewEntry(a.key) then return redraw(false, "changed") end
	if not DR.RemoveCrew(a.name) then return redraw(false, "failed") end
	toast(W.Lf("%s is out of your crew", short(a.name)), "info")
	return redraw(true)
end

function Acts.station(a)
	if not DR.SetStation(a.place, a.on) then return redraw(false, "changed") end
	local label = W.PlaceLabel(a.place)
	toast(a.on and W.Lf("Summoning at %s again", label) or W.Lf("No more riders for %s", label), "info")
	return redraw(true)
end

-- The other window sends and takes notes only once it has marked this one too.
function Acts.own(a)
	if DR.SetBookOwn(a.key, a.on) ~= true then return redraw(false, "changed") end
	toast(a.on and W.Lf("Notes go to %s once it marks this window too", short(a.name))
		or W.Lf("Notes no longer go to %s", short(a.name)), "info")
	return redraw(true)
end

function Acts.splitRule(rule) return redraw(DR.SetOpt("cutRule", rule) ~= nil, "failed") end
function Acts.casterPart(percent) return redraw(DR.SetOpt("cutCaster", percent) ~= nil, "failed") end
function Acts.setup() return D.ShowScreen("wizard") end
function Acts.find() return W.Mod("UI.Driver.FindClickers").Acts.start("crew") end
function Acts.back() return D.ShowScreen("console") end

-- The second click of "Leave this crew": the crew of this captain (a key), not one joined since. Never for a captain: the
-- same call breaks up a captain's own crew.
function Acts.leave(captain)
	if DR.IsCaptain() or DR.CaptainKey() ~= captain then return redraw(false, "changed") end
	DR.LeaveCrew()
	toast(W.L["You left the crew"], "info")
	return D.ShowScreen("console")
end

-- [draw]
local Hero, People, AddBox = WizardMod.Hero, WizardMod.People, WizardMod.AddBox
local Words, Say, ROOM = WizardMod.Words, WizardMod.Say, WizardMod.ROOM
local PORTAL = 120

-- Fair split: the rule, and by clicks how much of it is the casters'
local function buildSplit(parent)
	local card = CreateFrame("Frame", nil, parent)
	T.Surface(card, "plain")
	local c = T.Column(card, { pad = "pad.card", gap = "gap.small" })
	card.column = c
	local function named(gap)
		local title, sub = Words(c, "body", "white", "LEFT", "bold"), Words(c, "sub", "quiet", "LEFT")
		c:Add(title, { gap = gap })
		c:Add(sub)
		return { title = title, sub = sub }
	end
	card.rule = named()
	card.segs = c:Add(CreateFrame("Frame", nil, c.body), { gap = "gap.big" })
	function card.segs.Fit(self, width)
		local high = T.FitPart(card.seg, width)
		self:SetSize(width, high)
		return high
	end
	card.caster = named(ROOM.part)
	card:EnableMouse(true)
	T.Tip(card, function() return card.data and card.data.rule.title end, function() return card.data and card.data.rule.tip end)
	return card
end
local function paintSplit(card, d)
	local c, rule, caster = card.column, d.rule, d.caster
	card.data = d
	card.rule.title:SetText(rule.title)
	card.rule.sub:SetText(rule.sub)
	if not card.seg then
		card.seg = T.Segmented(card.segs, rule.choices, rule.value, function(v) UI.Act(Mod, card.data.rule.act, v) end, 280, 38)
		card.seg:SetPoint("TOPLEFT", card.segs, "TOPLEFT", 0, 0)
	end
	if card.seg.value ~= rule.value then card.seg:SetValue(rule.value) end
	if caster and not card.slider then
		card.slider = T.Slider(c.body, 280, {
			min = caster.min, max = caster.max, step = caster.step, value = caster.value,
			format = function(v) return W.Lf("%d%%", math.floor(v + 0.5)) end,
			onChange = function(v) UI.Act(Mod, "casterPart", v) end,
		})
		T.Tip(card.slider, function() return card.data.caster and card.data.caster.title end, function() return card.data.caster and card.data.caster.tip end)
		c:Add(card.slider.holder, { gap = "gap.usual" })
	end
	Say(card.caster.title, caster and caster.title)
	Say(card.caster.sub, caster and caster.sub)
	if card.slider then
		card.slider.holder:SetShown(caster ~= nil)
		-- (while it is dragged, or not saved yet, the hand has it)
		if caster and not card.slider.pending and card.slider.value ~= caster.value then card.slider:Set(caster.value) end
	end
end

-- A section's name, and quiet words at the right of its line
local function headLine(c, gap)
	local title, note = Words(c, "heading", "white", "LEFT", "bold"), Words(c, "sub", "quiet", "RIGHT")
	c:Add(c:Row({ title, note }, { fill = note }), { gap = gap })
	-- words: nil when the section is not there
	return { title = title, note = note, Say = function(self, words, right)
		Say(self.title, words)
		Say(self.note, right)
	end }
end

local function paint(v)
	local d = Mod.Data({ page = Mod.page }, v.data)
	v.data = d
	v.hero:Paint(d.portal)
	Say(v.state, d.state)
	Say(v.intro, d.intro)
	v.stHead:Say(d.stations and d.stations.head, d.stations and d.stations.note)
	v.stations:SetShown(d.stations ~= nil)
	if d.stations then v.stations:Set(d.stations.list) end
	v.head1:Say(d.membersHead)
	v.members:Set(d.members)
	Say(v.ownNote, d.ownNote)
	v.still:Drawn(d.stations and d.stations.list, d.members, d.others)
	v.head2:Say(d.othersHead)
	v.others:SetShown(d.othersHead ~= nil)
	v.others:Set(d.others or {})
	v.adder:SetShown(d.add ~= nil)
	if d.add then v.adder:Paint(d.add) end
	v.splitHead:Say(d.split and d.split.head)
	v.split:SetShown(d.split ~= nil)
	if d.split then paintSplit(v.split, d.split) end
	v.find:Offer(d.find, v.still)
	v.wizard:Offer(d.setup, v.still)
	v.leave:Offer(d.leave, Mod)
	v.column:Layout()
end

local function open(parent)
	local v = UI.Page(parent, { title = W.L["Your crew"], tip = { W.L["Back"], W.L["Back to your driver console."] },
		onBack = function()
			UI.Act(Mod, "back")
			return true -- (D.ShowScreen puts the page away)
		end })
	st.screens.crew, Mod.view = v, v
	local still = UI.Still(Mod) -- (every row of the page: what goes from one list moves the others)
	v.still = still
	local c = v.column
	v.scroll = c.scroll
	v.hero = c:Add(Hero(c.body, PORTAL))
	v.state, v.intro = Words(c, "title", "white", "CENTER", "bold"), Words(c, "sub", "quiet", "CENTER")
	c:Add(v.state, { gap = "gap.big" })
	c:Add(v.intro, { gap = "gap.usual" })
	v.stHead = headLine(c, ROOM.section)
	v.stations = c:Add(People(c.body, still, { "switch" }, false))
	v.head1 = headLine(c, ROOM.section)
	v.members = c:Add(People(c.body, still, { { "button", field = "again" }, "button" }, nil, true))
	v.ownNote = c:Add(Words(c, "caption", "quiet", "LEFT"))
	v.head2 = headLine(c, ROOM.section)
	v.others = c:Add(People(c.body, still, { "button" }))
	v.adder = c:Add(AddBox(c.body, still), { gap = "gap.big" })
	v.splitHead = headLine(c, ROOM.section)
	v.split = c:Add(buildSplit(c.body))
	v.find = c:Add(T.Pill(c.body, "", "primary"), { gap = "gap.big" })
	v.wizard = c:Add(T.Pill(c.body, "", "dark"), { gap = "gap.big" })
	v.leave = c:Add(T.Pill(c.body, "", "danger"), { gap = ROOM.section })
	v.enter = function()
		UI.Act(Mod, "open")
		still:Moved()
	end
	v.update = function() paint(v) end
	return v
end

-- [end]

D.screens.crew = open

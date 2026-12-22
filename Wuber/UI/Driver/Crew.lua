-- Module: UI.Driver.Crew
-- Purpose: The Crew screen.
-- API: D.screens.crew
-- Internals: version 3: Data, Acts, page (see "Version 3" below)
-- Uses: UI.Driver.Screens, UI.Driver.Wizard
-- Later: UI.Driver.Customers (D.CrewOwnMark: the "My own account" switch on member cards, round 9)
-- Events: SETTINGS
-- Standalone: no
-- Test: tests/ui/driver/crew_test.lua
-- From: UI_Drive.lua 879-1120 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Crew", { "UI.Driver.Screens", "UI.Driver.Wizard" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local WizardMod = W.Mod("UI.Driver.Wizard")
local INNER, PAD, Pool, Screen = ScreensMod.INNER, ScreensMod.PAD, ScreensMod.Pool, ScreensMod.Screen
local call, dr, nameOf, opts, para = ScreensMod.call, ScreensMod.dr, ScreensMod.nameOf, ScreensMod.opts, ScreensMod.para
local safeScript, setShown, short, st = ScreensMod.safeScript, ScreensMod.setShown, ScreensMod.crewName, ScreensMod.st
local toast = ScreensMod.toast
local ROLE_TEXT, addByName, offer, paintPerson = WizardMod.ROLE_TEXT, WizardMod.addByName, WizardMod.offer, WizardMod.paintPerson
local personRow, rosterNotCrew = WizardMod.personRow, WizardMod.rosterNotCrew
local T = W.Theme

local DR, D = W.Drive, W.Driver

local S, N = W.Str, W.Num

local function adv() return type(W.Advanced) == "function" and W.Advanced() == true end

local function setOpt(key, v)
	local d = W.Drive
	if type(d) == "table" and type(d.SetOpt) == "function" then call(d.SetOpt, key, v) else opts()[key] = v end
	W.Fire("SETTINGS", "drive." .. key)
end

local function splitCard(parent, title, desc, tip, h)
	local r = T.Card(parent, INNER, h, { colour = "card", radius = 14, shadow = false })
	r.title = T.Text(r, "body", "white", "LEFT", "bold")
	r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 14, -10)
	r.title:SetWidth(INNER - 28)
	r.title:SetText(title)
	r.desc = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.desc:SetPoint("TOPLEFT", r, "TOPLEFT", 14, -27)
	r.desc:SetWidth(INNER - 28)
	r.desc:SetText(desc)
	r:EnableMouse(true)
	T.Tip(r, title, tip)
	return r
end

---------------------------------------------------------------------------
-- Crew: who is in it (remove), who could be (add), add by name, leave (members)
---------------------------------------------------------------------------

-- The Stations card (SPEC4 2.1, only with 2+): each place a crew summoner stands, who is
-- there, a ready dot, and (for the captain) a switch to stop summoning there.
local function stationRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(INNER - 24, 44)
	r.dot = T.Circle(r, 10, "glow", "ARTWORK")
	r.dot:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -9)
	r.place = T.Text(r, "body", "white", "LEFT", "bold")
	r.place:SetPoint("TOPLEFT", r, "TOPLEFT", 20, -5)
	r.place:SetPoint("RIGHT", r, "RIGHT", -56, 0)
	r.who = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.who:SetPoint("TOPLEFT", r, "TOPLEFT", 20, -23)
	r.who:SetPoint("RIGHT", r, "RIGHT", -56, 0)
	-- (2.8.2) the names and " · riders bring a friend" run past one line in German: two lines, and the row grows (drawStations)
	T.Lines(r.who, 2)
	r.toggle = T.Toggle(r, true, function(on)
		if r.placeName then
			dr("SetStation", r.placeName, on)
			toast(on and W.Lf("Summoning at %s again", W.PlaceLabel(r.placeName)) or W.Lf("No more riders for %s", W.PlaceLabel(r.placeName)), "info")
			D.Refresh(true)
		end
	end)
	r.toggle:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	T.Tip(r.toggle, W.L["Summon here"], function()
		return W.Lf("On: riders who want %s are summoned there. Off: they're told the places you do summon to.", tostring(W.PlaceLabel(r.placeName)))
	end)
	r:EnableMouse(true)
	T.Tip(r, function() return W.PlaceLabel(r.placeName) or W.L["Station"] end, function() return r.tipText end)
	return r
end

local function whoText(st)
	local names = {}
	for _, k in ipairs(type(st.summoners) == "table" and st.summoners or {}) do names[#names + 1] = short(nameOf(k)) end
	local helpers = type(st.helpers) == "table" and #st.helpers or 0
	local t = #names > 0 and table.concat(names, ", ") or W.L["no summoner"]
	if helpers > 0 then t = t .. " + " .. W.Plural(helpers, "%d helper", "%d helpers") end
	return t
end

-- the "my account" switch and its label on a member card: the card is a little taller so the
-- label clears the bottom edge, and the pair sits 8 px further left so the label clears Remove.
local CARD_H, CARD_STEP = 60, 66
local EXTRA_H = 12 -- a news line too long for one row wraps to a second line and the card grows by this
local function fitSub(r)
	local extra = 0
	local room = N(r.sub:GetWidth()) or 0
	-- (a row not laid out yet answers 0: the room paintPerson gave the line)
	if room <= 0 then room = N(r.sub.wuberRoom) or 0 end
	local text = r.sub.wuberText or ""
	-- (the game's own width counts too: it draws some words a touch wider than measured)
	local need = math.max(T.MeasureText(text, "caption", "regular"), N(r.sub:GetStringWidth()) or 0)
	local long = room > 0 and need > room
	r.sub:SetWordWrap(long and true or false)
	if long then
		local lines, cur = 1, ""
		for word in text:gmatch("%S+") do
			local try = cur == "" and word or (cur .. " " .. word)
			if cur ~= "" and T.MeasureText(try, "caption", "regular") > room * 0.9 then lines, cur = lines + 1, word else cur = try end
		end
		-- (2.9.0, any size) as tall as its lines: from the third on a line steps by the label's own size and spacing (three lines of
		-- 12 cut the third: the long "You need two others" sentence in French, Russian, Korean and Chinese, and in Portuguese at the
		-- smallest window size); two lines keep the 12 a line they had. While the game still cuts it, a line more
		local size, gap = T.DrawnSize("caption"), T.Spacing("caption")
		local function tall(n) return n <= 2 and EXTRA_H * n or (n * size + (n - 1) * gap) end
		r.sub:SetHeight(tall(lines) + 2)
		while lines < 8 and r.sub:IsTruncated() == true do
			lines = lines + 1
			r.sub:SetHeight(tall(lines) + 2)
		end
		extra = tall(lines) - EXTRA_H
	else
		r.sub:SetHeight(12)
	end
	return extra
end
local function spaceOwn(r)
	r:SetHeight(CARD_H + fitSub(r))
	if not (r.own and r.ownLabel and r.own:IsShown()) then return end
	local right = (r.btn and r.btn:IsShown()) and ((N(r.btn:GetWidth()) or 84) + 26) or 20 -- (w4) 110 for the usual 84 wide button
	r.own:ClearAllPoints()
	r.own:SetPoint("RIGHT", r, "RIGHT", -right, 8)
	r.ownLabel:SetWidth(r.ownW or 72) -- (design 3) "my account" measures 65 at the smallest size
	r.ownLabel:ClearAllPoints()
	r.ownLabel:SetPoint("TOP", r.own, "BOTTOM", 0, -4)
end

local function drawStations(s, c, y, captain)
	local list = D.Stations and D.Stations() or {}
	if #list < 2 then
		if s.stCard then s.stCard:Hide() end
		return y
	end
	if not s.stCard then
		local card = T.Card(c, INNER, 60, { colour = "card", radius = 14, shadow = false, border = "line" })
		card.head = T.Text(card, "caption", "glow", "LEFT", "bold")
		card.head:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
		card.head:SetText(W.L["Stations"])
		card.note = T.Text(card, "caption", "muted", "RIGHT", "regular")
		card.note:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -12)
		card.note:SetWidth(200)
		card.rows = Pool(card, stationRow)
		card:EnableMouse(true)
		T.Tip(card, W.L["Stations"], W.L["Your crew's summoners stand in different places. Each Warlock summons riders who want the place they stand in."])
		s.stCard = card
	end
	local card = s.stCard
	card.note:SetText(W.L["one price for all"])
	local ry = 32
	for i, st in ipairs(list) do
		local row = card.rows.get(i)
		local ready = D.StationReady and D.StationReady(st)
		local on = st.open ~= false
		local off = st.off == true or (not on and st.away ~= true)
		local away = not off and st.away == true
		row.placeName = S(st.place)
		row.place:SetText(W.PlaceLabel(S(st.place))) -- (w4) the client's own name of a city or zone; row.placeName stays the English identity
		row.place:SetTextColor(T.RGB(on and "white" or "muted"))
		row.who:SetText(whoText(st) .. (off and W.L[" · off"] or (away and W.L[" · away"] or (ready and W.L[" · ready"] or W.L[" · riders bring a friend"]))))
		local extra = row.who.wuberWrapped and (T.DrawnSize("caption") + T.Spacing("caption")) or 0
		row:SetHeight(44 + extra)
		row.dot:SetVertexColor(T.RGB((off or away) and "off" or (ready and "glow" or "muted")))
		row.toggle:SetOn(not off)
		setShown(row.toggle, captain)
		row.tipText = ready and W.L["A summoner and two more to click the portal are there."]
			or W.L["Fewer than three there: riders are asked to bring a friend to click the portal."]
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -ry)
		row:Show()
		ry = ry + 46 + extra
	end
	card.rows.hideFrom(#list)
	card:SetHeight(ry + 6)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
	card:Show()
	return y + ry + 6 + 12
end

D.screens.crew = function(parent)
	local s = Screen(parent, W.L["Your crew"])
	st.screens.crew = s
	local c = s.content
	s.intro = para(c, "caption", "muted", INNER - 8, 2)
	s.intro:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -4)
	s.ownNote = T.Para(c, "caption", "muted", INNER - 8)
	s.ownNote:SetPara(W.L["Share customer notes with this window and see the chat requests it hears. Only mark your own characters."])
	s.ownNote:Hide()
	s.head1 = T.Text(c, "caption", "glow", "LEFT", "bold")
	s.head1:SetText(W.L["In your crew"])
	s.members = Pool(c, function(p)
		local r = personRow(p)
		safeScript(r.btn, "OnClick", function()
			if not r.person then return end
			dr("RemoveCrew", r.person.name)
			toast(W.Lf("%s is out of your crew", short(r.person.name)), "info")
			D.Refresh(true)
		end)
		T.Tip(r.btn, W.L["Remove"], W.L["Takes them out of your crew. They're told, and are treated like anyone else again."])
		return r
	end)
	s.head2 = T.Text(c, "caption", "glow", "LEFT", "bold")
	s.head2:SetText(W.L["In your group"])
	s.others = Pool(c, function(p)
		local r = personRow(p)
		safeScript(r.btn, "OnClick", function()
			if not r.person then return end
			if r.anyway then
				if dr("AddPlainHelper", r.person.name, (r.person.role or WizardMod.classRole(r.person.class)) == "lock" and "lock" or nil) then
					toast(W.Lf("%s added as a helper (without Wuber)", short(r.person.name)), "info")
				else
					toast(W.Lf("Crew is full (%d players)", tonumber(W.Drive.CREW_MAX) or 8), "warn")
				end
				D.Refresh(true)
			else
				offer(r.person.name)
			end
		end)
		T.Tip(r.btn, W.L["Add"], W.L["Sends them a crew offer. They tap Yes in their Wuber. No answer? You can add them anyway as a helper."])
		return r
	end)
	s.adder = addByName(c, function(name)
		if offer(name) then -- (AUD-224) a refused name is not listed
			s.extra = s.extra or {}
			s.extra[#s.extra + 1] = { name = name, key = W.Key(name) }
		end
	end)
	s.splitHead = T.Text(c, "caption", "glow", "LEFT", "bold")
	s.splitHead:SetText(W.L["Fair split"])
	local ruleTip = W.L["By clicks: the Warlocks who cast share their part by casts, everyone else by portal clicks. Equal: everyone who cast or clicked gets the same. Wuber never moves gold: pay your helpers by trade."]
	local rr = splitCard(c, W.L["How the shift's gold is split"], W.L["Shown on the end-of-shift card."], ruleTip, 84)
	s.cutSeg = T.Segmented(rr, {
		{ value = "clicks", label = W.L["By clicks"], tip = W.L["Casters share their part by casts; the rest by clicks."] },
		{ value = "equal", label = W.L["Equal"], tip = W.L["Everyone who cast or clicked gets the same."] },
	}, S(opts().cutRule) or "clicks", function(v)
		setOpt("cutRule", v)
		s.update()
	end, INNER - 28, 30)
	s.cutSeg:SetPoint("BOTTOMLEFT", rr, "BOTTOMLEFT", 14, 12)
	s.cutRuleRow = rr
	local casterTip = W.L["How much of the shift's gold goes to the Warlocks who cast (shared by casts); the rest goes to the clickers."]
	local function getCaster() return N(opts().cutCaster) or 40 end
	local cr = splitCard(c, W.L["Casters' part"], W.L["with the By clicks rule"], casterTip, 94)
	local csl = T.Slider(cr, INNER - 28, {
		min = 0, max = 100, step = 5, value = 40, get = getCaster,
		format = function(v) return W.Lf("%d%%", math.floor(v + 0.5)) end,
		onChange = function(v) setOpt("cutCaster", v) end,
	})
	csl.holder:SetPoint("TOPLEFT", cr, "TOPLEFT", 14, -44)
	T.Tip(csl, W.L["Casters' part"], casterTip)
	csl.get = getCaster
	cr:SetHeight(44 + (N(csl.holder:GetHeight()) or 40) + 10)
	s.cutCaster = csl
	s.cutCasterRow = cr
	s.wizard = T.Pill(c, W.L["Run the setup again"], "ghost", INNER, 32)
	s.wizard.label:SetTextColor(T.RGB("glow"))
	safeScript(s.wizard, "OnClick", function() D.ShowScreen("wizard") end)
	T.Tip(s.wizard, W.L["Run the setup again"], W.L["The three-step setup: who summons with you, your crew, the caster and a check."])
	s.leave = T.Pill(c, W.L["Leave this crew"], "danger", INNER, 40)
	safeScript(s.leave, "OnClick", function()
		if not s.sure then
			s.sure = true
			local gen = (s.sureGen or 0) + 1
			s.sureGen = gen
			s.leave:SetLabel(W.L["Click again to leave"])
			W.After(4, function()
				if s.sureGen ~= gen then return end
				s.sure = nil
				s.update()
			end)
			return
		end
		s.sure = nil
		s.sureGen = (s.sureGen or 0) + 1
		dr("LeaveCrew")
		toast(W.L["You left the crew"], "info")
		D.ShowScreen("console")
	end)
	T.Tip(s.leave, W.L["Leave this crew"], W.L["You stop helping this captain: no more portal calls, their invites aren't accepted for you. Click twice."])
	s.update = function()
		local captain = dr("IsCaptain") ~= false
		local capName = S(dr("Captain"))
		local y = 4
		s.intro:SetText(captain and W.L["Warlocks cast and click; others click the portal. Each says yes once."]
			or W.Lf("You're in %s's crew: you get the call to click the portal, and their invites are accepted for you.", nameOf(capName)))
		-- (2.8.2) the intro is three lines in German (a member's, with the captain's name): what follows starts under it
		y = y + math.max(40, (N(s.intro.paraH) or 30) + 8)
		y = drawStations(s, c, y, captain)
		s.head1:ClearAllPoints()
		s.head1:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
		y = y + 20
		local i, anyOwn = 0, false
		local crew = dr("Crew")
		if type(crew) == "table" then
			for _, m in ipairs(crew) do
				if not m.me then
					i = i + 1
					local r = s.members.get(i)
					paintPerson(r, m, captain and "member" or nil)
					local bits = { ROLE_TEXT[m.role] or ROLE_TEXT.helper }
					if m.captain then bits[#bits + 1] = W.L["captain"] end
					local says, tone, wuber
					if m.app == false then
						says, tone, wuber = WizardMod.plainState(m.key, m.name)
						if says or not wuber then bits[#bits + 1] = says or W.L["no Wuber"] end
					elseif m.silent then bits[#bits + 1] = W.L["not heard lately"] end
					-- (2.4.8) in the group but disconnected: does not count for Open
					local offline = m.here ~= false and dr("CrewOffline", m.key) == true
					if m.here == false then bits[#bits + 1] = W.L["not in your group"]
					elseif offline then bits[#bits + 1] = W.L["offline"] end
					if m.role == "lock" and N(m.shards) then bits[#bits + 1] = W.Plural(m.shards, "%d shard", "%d shards") end
					-- (round 13, I18) with news to give, the role words go (the icon and the tooltip say the role):
					-- 'Summons and clicks · not in your ...' was cut
					if #bits > 1 then table.remove(bits, 1) end
					r.sub:SetText(table.concat(bits, " · "))
					r.sub:SetTextColor(T.RGB((tone == "red" or (m.silent and not wuber) or m.here == false or offline) and "red" or "muted"))
					if D.CrewOwnMark then D.CrewOwnMark(r, m) end -- round 9: who gets my customer notes
					if r.own and r.own:IsShown() then anyOwn = true end
					-- placed before it is fitted: a row not placed yet has no width, and fitSub would never wrap its line
					r:ClearAllPoints()
					r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
					spaceOwn(r)
					y = y + CARD_STEP + (r:GetHeight() - CARD_H)
				end
			end
		end
		s.members.hideFrom(i)
		if i == 0 then
			i = 1
			local r = s.members.get(1)
			local lock = dr("IsWarlock") ~= false
			paintPerson(r, { name = W.L["Just you"], key = W.myKey, role = lock and "lock" or "helper" }, nil)
			r.sub:SetText(lock and W.L["You need two others in your group to click the portal before you can open."] or ROLE_TEXT.helper)
			if D.CrewOwnMark then D.CrewOwnMark(r, nil) end
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			spaceOwn(r)
			y = y + CARD_STEP + (r:GetHeight() - CARD_H)
		end
		s.ownNote:SetShown(anyOwn)
		if anyOwn then
			s.ownNote:ClearAllPoints()
			s.ownNote:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
			y = y + math.max(14, tonumber(s.ownNote.paraH) or 14) + 8
		end
		-- (2.5.0) "Ask for clickers" and the offers heard (UI.Clickers), only while the crew is short
		if D.ClickersCrew then y = D.ClickersCrew(s, c, y, captain) end
		local j = 0
		if captain then
			local list = rosterNotCrew()
			for _, p in ipairs(s.extra or {}) do
				local dup = false
				for _, q in ipairs(list) do if q.key == p.key then dup = true end end
				for _, m in ipairs(type(crew) == "table" and crew or {}) do if m.key == p.key then dup = true end end
				if not dup then list[#list + 1] = p end
			end
			if #list > 0 then
				s.head2:ClearAllPoints()
				s.head2:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -(y + 6))
				s.head2:Show()
				y = y + 26
				for _, p in ipairs(list) do
					j = j + 1
					local r = s.others.get(j)
					paintPerson(r, p, "add")
					r:ClearAllPoints()
					r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
					-- (w4) a row that grew for a wrapped line moves the next one down; a row of one line steps 56 as it always did
					y = y + math.max(56, (N(r:GetHeight()) or 50) + 6)
				end
			else
				s.head2:Hide()
			end
			s.adder:ClearAllPoints()
			s.adder:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -(y + 6))
			s.adder:Show()
			y = y + 50
			if adv() then
				local rule = S(opts().cutRule) or "clicks"
				if rule ~= "equal" then rule = "clicks" end
				if s.cutSeg.value ~= rule then s.cutSeg:SetValue(rule) end
				s.splitHead:ClearAllPoints()
				s.splitHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -(y + 6))
				s.splitHead:Show()
				y = y + 26
				s.cutRuleRow:ClearAllPoints()
				s.cutRuleRow:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
				s.cutRuleRow:Show()
				y = y + (N(s.cutRuleRow:GetHeight()) or 84) + 8
				if rule == "clicks" then
					local caster = math.max(0, math.min(100, getCaster()))
					if s.cutCaster.value ~= caster then s.cutCaster:Set(caster) end
					s.cutCasterRow:ClearAllPoints()
					s.cutCasterRow:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
					s.cutCasterRow:Show()
					y = y + (N(s.cutCasterRow:GetHeight()) or 94) + 8
				else
					s.cutCasterRow:Hide()
				end
			else
				s.splitHead:Hide()
				s.cutRuleRow:Hide()
				s.cutCasterRow:Hide()
			end
			s.wizard:ClearAllPoints()
			s.wizard:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -(y + 4))
			s.wizard:Show()
			s.leave:Hide()
			y = y + 44
		else
			s.head2:Hide()
			s.adder:Hide()
			s.splitHead:Hide()
			s.cutRuleRow:Hide()
			s.cutCasterRow:Hide()
			s.wizard:Hide()
			s.leave:ClearAllPoints()
			s.leave:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -(y + 10))
			if not s.sure then s.leave:SetLabel(W.L["Leave this crew"]) end
			s.leave:Show()
			y = y + 56
		end
		s.others.hideFrom(j)
		s.scroll:SetContentHeight(y + 10)
	end
	return s
end

W.Listen("SETTINGS", function(key)
	if key ~= nil and key ~= "advanced" and key ~= "drive.cutRule" and key ~= "drive.cutCaster" then return end
	local s = st.screens.crew
	if s and s.update then call(s.update) end
end)

---------------------------------------------------------------------------
-- Version 3: what the page says and offers, as plain data, and what a click does. Nothing here draws; the page above is still
-- today's drawing and uses none of it yet.
--   Mod.Data({ page = Mod.page }, out) -> out
--   Mod.page   made by Mod.Acts.open, kept while the game runs: extra = { { name, key } }, the names added by hand
---------------------------------------------------------------------------

-- [data]

local Item, Cut, Button = WizardMod.Item, WizardMod.Cut, WizardMod.Button
local Carry, Person = WizardMod.Carry, WizardMod.Person

-- The Stations card, only with 2 or more places: who stands where, and the captain's switch.
local function stationsData(card, captain)
	local list = D.Stations()
	if #list < 2 then return nil end
	card = card or { list = {} }
	card.head, card.note = W.L["Stations"], W.L["one price for all"]
	card.tip = W.L["Your crew's summoners stand in different places. Each Warlock summons riders who want the place they stand in."]
	for i, p in ipairs(list) do
		local it = Item(card.list, i, p.place)
		local ready = D.StationReady(p)
		local on = p.open ~= false
		local off = p.off == true or (not on and p.away ~= true)
		local away = not off and p.away == true
		local label = W.PlaceLabel(p.place)
		it.title, it.tone = label, not on and "muted" or nil
		it.sub = whoText(p) .. (off and W.L[" · off"] or (away and W.L[" · away"] or (ready and W.L[" · ready"] or W.L[" · riders bring a friend"])))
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
	Cut(card.list, #list)
	return card
end

-- A member's line and whether it is bad news. With news to give, the role words go (the icon and the tooltip say the role).
local function memberLine(m)
	local bits, bad = {}, false
	if m.captain then bits[1] = W.L["captain"] end
	if m.app == false then
		local says, tone, wuber = WizardMod.plainState(m.key, m.name)
		if says or not wuber then bits[#bits + 1] = says or W.L["no Wuber"] end
		bad = tone == "red" or (m.silent and not wuber)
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
	if m.role == "lock" and N(m.shards) then bits[#bits + 1] = W.Plural(m.shards, "%d shard", "%d shards") end
	return #bits > 0 and table.concat(bits, " · ") or ROLE_TEXT[m.role] or ROLE_TEXT.helper, bad and true or false
end

-- The members' cards. Returns whether one has the "my window" switch.
local function membersData(list, crew, captain)
	local n, anyOwn = 0, false
	for _, m in ipairs(crew) do
		if not m.me then
			n = n + 1
			local it = Item(list, n, m.key)
			local remove = it.offer
			Person(it, m)
			local line, bad = memberLine(m)
			it.sub, it.subTone = line, bad and "bad" or nil
			it.offer = captain and Button(remove, W.L["Remove"], "remove", Carry(remove, m.key, m.name),
				W.L["Takes them out of your crew. They're told, and are treated like anyone else again."]) or nil
			-- who gets my customer notes: nobody without Wuber, and not while Settings shares none
			if m.app ~= false and DR.BookShareOn() then
				local on = DR.BookOwn(m.key)
				local a = Carry(it.own, m.key, m.name)
				a.on = not on
				it.own = Button(it.own, W.L["my window"], "own", a,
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
		local it = Item(list, 1, W.myKey or "me")
		Person(it, { name = W.Me(), key = W.myKey, role = lock and "lock" or "helper" })
		it.title = W.L["Just you"] -- (no name: nothing for Streaming hide names to number)
		it.sub = lock and W.L["You need two others in your group to click the portal before you can open."] or ROLE_TEXT.helper
		it.own = nil
	end
	Cut(list, n)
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
	for i, p in ipairs(people) do Person(Item(list, i, p.key), p, "add") end
	return Cut(list, #people)
end

-- Fair split: the rule and, by clicks, the casters' part.
local function splitData(o)
	o = o or { rule = { choices = { {}, {} } } }
	o.head = W.L["Fair split"]
	local r = o.rule
	r.title, r.sub = W.L["How the shift's gold is split"], W.L["Shown on the end-of-shift card."]
	r.tip = W.L["By clicks: the Warlocks who cast share their part by casts, everyone else by portal clicks. Equal: everyone who cast or clicked gets the same. Wuber never moves gold: pay your helpers by trade."]
	r.act, r.value = "splitRule", opts().cutRule == "equal" and "equal" or "clicks"
	local a, b = r.choices[1], r.choices[2]
	a.id, a.value, a.label, a.tip = "clicks", "clicks", W.L["By clicks"], W.L["Casters share their part by casts; the rest by clicks."]
	b.id, b.value, b.label, b.tip = "equal", "equal", W.L["Equal"], W.L["Everyone who cast or clicked gets the same."]
	if r.value == "equal" then
		o.caster = nil
		return o
	end
	local c = o.caster or {}
	o.caster = c
	c.title, c.sub = W.L["Casters' part"], W.L["with the By clicks rule"]
	c.tip = W.L["How much of the shift's gold goes to the Warlocks who cast (shared by casts); the rest goes to the clickers."]
	c.act, c.value = "casterPart", math.max(0, math.min(100, N(opts().cutCaster) or 40))
	c.min, c.max, c.step = 0, 100, 5
	c.label = W.Lf("%d%%", c.value)
	return o
end

-- arg: { page = Mod.page }. Everyone: title, back, captain, intro, stations, membersHead, members, ownNote. The captain (also
-- somebody alone): othersHead and others, add, split (Advanced), setup. A member: leave.
function Mod.Data(arg, out)
	out = out or {}
	local page = type(arg) == "table" and arg.page or nil
	local captain = DR.IsCaptain()
	local crew = DR.Crew()
	out.title = W.L["Your crew"]
	out.back = Button(out.back, W.L["Back"], "back", nil, W.L["Back to your driver console."])
	out.captain = captain
	out.intro = captain and W.L["Warlocks cast and click; others click the portal. Each says yes once."]
		or W.Lf("You're in %s's crew: you get the call to click the portal, and their invites are accepted for you.", short(nameOf(DR.Captain())))
	out.stations = stationsData(out.stations, captain)
	out.membersHead = W.L["In your crew"]
	out.members = out.members or {}
	out.ownNote = membersData(out.members, crew, captain)
		and W.L["Share customer notes with this window and see the chat requests it hears. Only mark your own characters."] or nil
	if not captain then
		out.othersHead, out.others, out.add, out.split, out.setup = nil, nil, nil, nil, nil
		out.leave = Button(out.leave, W.L["Leave this crew"], "leave", DR.CaptainKey(),
			W.L["You stop helping this captain: no more portal calls, their invites aren't accepted for you. Click twice."])
		out.leave.sure = W.L["Click again to leave"]
		return out
	end
	out.leave = nil
	out.others = othersData(out.others or {}, crew, page and page.extra or {})
	out.othersHead = #out.others > 0 and W.L["In your group"] or nil
	out.add = WizardMod.NameBox(out.add)
	out.split = adv() and splitData(out.split) or nil
	out.setup = Button(out.setup, W.L["Run the setup again"], "setup", nil,
		W.L["The three-step setup: who summons with you, your crew, the caster and a check."])
	return out
end

-- [acts]

Mod.Acts = {
	ask = WizardMod.Acts.ask, -- a crew offer to { key, name }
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
function Acts.back() return D.ShowScreen("console") end

-- The second click of "Leave this crew": the crew of this captain (a key), not one joined since. Never for a captain: the
-- same call breaks up a captain's own crew.
function Acts.leave(captain)
	if DR.IsCaptain() or DR.CaptainKey() ~= captain then return redraw(false, "changed") end
	DR.LeaveCrew()
	toast(W.L["You left the crew"], "info")
	return D.ShowScreen("console")
end

-- [end]

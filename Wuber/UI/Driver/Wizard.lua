-- Module: UI.Driver.Wizard
-- Purpose: The crew wizard (3 steps), people rows reused by Crew, summoner order (D.SaveSummoners).
--   (design 2, N) the next step is pushed in from the right, a step back popped (A.Push, A.PopPage).
-- API: D.SaveSummoners, D.screens.wizard
-- Internals: ROLE_TEXT, classRole, addByName, indexOf, isWarlock, offer, paintPerson, personRow, plainState, rosterNotCrew,
--   saveOrder; version 3: Data, Acts, page (see "Version 3" below), Item, Cut, Button, Carry, Person, NameBox, AddTyped
-- Uses: UI.Driver.Screens
-- Later: (none)
-- Events: listens Listen FOLD; fires (none)
-- Standalone: no
-- Test: tests/ui/driver/wizard_test.lua
-- From: UI_Drive.lua 164-878 (Wuber 2.2.1)
--
local _, W = ...
local Mod = W.Module("UI.Driver.Wizard", { "UI.Driver.Screens" })
local ScreensMod = W.Mod("UI.Driver.Screens")
local Char, INNER, PAD, Pool = ScreensMod.Char, ScreensMod.INNER, ScreensMod.PAD, ScreensMod.Pool
local Screen, call, dr, nameOf = ScreensMod.Screen, ScreensMod.call, ScreensMod.dr, ScreensMod.nameOf
local para, safeScript, setShown = ScreensMod.para, ScreensMod.safeScript, ScreensMod.setShown
local short, st, toast = ScreensMod.crewName, ScreensMod.st, ScreensMod.toast
local T = W.Theme
local A = T.Animate
local Try = T.Try
local UI = W.UI

local DR = W.Drive
local D = W.Driver

local K = D.kit or {}

local S, N = W.Str, W.Num

local GUILD_ASK_COOLDOWN = 600 -- 10 minutes between guild clicker asks
local lastGuildAskAt = nil

---------------------------------------------------------------------------
-- The crew wizard: 1 Who summons with you? 2 Pick your crew 3 Caster and checks
---------------------------------------------------------------------------

local CHOICES = W.LWords(function() return {
	{ id = "solo", title = W.L["Just me"], glyph = "summon",
		text = W.L["You need two others in your group to click."],
		tip = W.L["You need two others in your group to click the portal before you can open."] },
	{ id = "friends", title = W.L["My friends help"], glyph = "ride",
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
	{ id = "friends", title = W.L["A Warlock friend"], glyph = "ride",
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

local function setShown(f, on) if on then f:Show() else f:Hide() end end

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

-- a person row: name, role line or live offer state, a toggle (pick) or a button
local function personRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(INNER, 50)
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0)
	r.disc = T.Circle(r, 30, "panel", "ARTWORK")
	r.disc:SetPoint("LEFT", r, "LEFT", 10, 0)
	r.icon = T.Icon(r, "summon", 15, "glow", "OVERLAY")
	r.icon:SetPoint("CENTER", r.disc, "CENTER")
	r.name = T.Text(r, "body", "white", "LEFT", "bold")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 50, -9)
	r.name:SetPoint("RIGHT", r, "RIGHT", -100, 0)
	r.sub = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.subTop = 9 + T.DrawnSize("body") + 4 -- under the name's line (it sits 9 down), 4 clear
	r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 50, -r.subTop)
	r.sub:SetPoint("RIGHT", r, "RIGHT", -12, 0)
	r.toggle = T.Toggle(r, true, function(on)
		r.picked = on
		if r.picks and r.person and r.person.key then r.picks[r.person.key] = on end -- (AUD-193) kept by person, not by pooled row
	end)
	r.toggle:SetPoint("RIGHT", r, "RIGHT", -12, 0)
	T.Tip(r.toggle, W.L["In my crew"], W.L["On: this person gets a crew offer when you tap Send offers. They must tap Yes on their side."])
	r.btn = T.Pill(r, W.L["Add"], "dark", 84, 28)
	r.btn:SetPoint("RIGHT", r, "RIGHT", -10, 0)
	r.btn.fill:SetColor("raised")
	r.btn:HookScript("OnLeave", function(self) if not self.inactive then self.fill:SetColor("raised") end end)
	r:EnableMouse(true)
	T.Tip(r, function() local n = r.person and S(r.person.name) return n and W.ShowName(n, "driver", "as") or W.L["Crew"] end, function() return r.tipText end)
	return r
end

local function paintPerson(r, p, mode, picks)
	r.person = p
	r.picks = picks
	r.name:SetText(W.ShowName(S(p.name) or "?", "driver", "as"))
	local role = p.role or classRole(p.class)
	if role == "lock" and p.key and dr("CantSummon", p.key) == true then role = "helper" end -- (too low for the summoning spell: clicks)
	T.SetIcon(r.icon, role == "lock" and "summon" or "ride")
	r.icon:SetVertexColor(T.RGB(role == "lock" and "glow" or "white"))
	local live, colour, anyway = offerState(p.key, p.name)
	-- (AUD-147) the line stops left of the button when one shows; it shrinks, then wraps, never runs behind it
	local btnShown = mode == "add" or mode == "member" or (mode == "pick" and live and anyway and true or false)
	-- "Add anyway" is the longest label: its pill is wider so the words are whole (AUD-147, found by the layout scene)
	local wide = btnShown and (anyway == true) and mode ~= "member"
	-- (w4) a word the pill cuts even at the smallest size grows the pill from these widths (the kit's box), the line the rest
	local btnW = wide and 104 or 84
	r.btn:SetWidth(btnW)
	if btnShown then
		local word = mode == "member" and W.L["Remove"] or (anyway and W.L["Add anyway"] or (live and W.L["Ask again"] or W.L["Add"]))
		T.GrowPill(r.btn)
		r.btn:SetLabel(word)
		btnW = N(r.btn:GetWidth()) or btnW
	end
	-- (text fit group 6) a button wider than the word Add (its longer forms in French, Spanish...) takes a line of its own under the
	-- words, at the right: the name and its line keep the row's width
	local under = btnShown and (btnW > 104 or (anyway == true and T.poppins == false))
	r.btn:ClearAllPoints()
	if under then r.btn:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -10, 8) else r.btn:SetPoint("RIGHT", r, "RIGHT", -10, 0) end
	local right = (btnShown and not under) and -(btnW + 16) or -12
	r.name:SetPoint("RIGHT", r, "RIGHT", btnShown and right or -100, 0)
	r.sub:SetPoint("RIGHT", r, "RIGHT", right, 0)
	r.sub.wuberRoom = INNER - 50 + right
	r.sub:SetText(live or ROLE_TEXT[role])
	r.sub.wuberShrinkFirst = nil -- wrap onto a second line instead of shrinking to one with SetWordWrap(false)
	T.Lines(r.sub, 2) -- (again each paint: a line given more lines below starts from two)
	if r.sub.wuberLines and not r.sub.wuberWrapped and T.poppins == false then D.WrapLines(r.sub, r.sub.wuberLines) end
	-- (w4) a line the two lines still cut (a wider button leaves it less room) takes the lines it needs, up to 4
	local need = r.sub.wuberWrapped and math.min(6, N(T.ParaLines(r.sub.wuberText or "", "caption", "regular", N(r.sub.wuberRoom) or 1e4, 1)) or 2) or 1
	if need > 2 then D.WrapLines(r.sub, need) end
	-- (text fit group 6) the game's own answer: still cut (a client font runs wider than counted): a line more, 6 at most
	while (N(r.sub.wuberLines) or 2) < 6 and Try(r.sub, "IsTruncated") == true do D.WrapLines(r.sub, (N(r.sub.wuberLines) or 2) + 1) end
	-- a line that wraps to two (or more) is taller by the spacing: the row grows with it, never cuts it
	local subLines = r.sub.wuberWrapped and math.max(2, N(r.sub.wuberLines) or 2) or 1
	local subH = subLines * T.DrawnSize("caption") + (subLines - 1) * T.Spacing("caption")
	-- (2.9.0, any size) and never less than the game draws them: a line the count took for one that the game wrapped to two (its
	-- letters land on whole screen pixels, wider at some window sizes) stood on the button under it
	subH = math.max(subH, math.ceil(N(Try(r.sub, "GetStringHeight")) or 0))
	r:SetHeight(math.max(50, r.subTop + subH + 2) + (under and 36 or 0))
	r.sub:SetTextColor(T.RGB(colour or "muted"))
	r.tipText = role == "lock" and W.L["A Warlock: summons and clicks the portal."] or W.L["Any other class: clicks the portal."]
	r.anyway = anyway
	local showBtn, showToggle = false, false
	if mode == "pick" then
		if live then
			if anyway then
				r.btn:SetLabel(W.L["Add anyway"])
				showBtn = true
			end
		else
			if picks and p.key then r.picked = picks[p.key] else r.picked = nil end
			if r.picked == nil then r.picked = true end
			r.toggle:SetOn(r.picked)
			showToggle = true
		end
	elseif mode == "add" then
		r.btn:SetLabel(anyway and W.L["Add anyway"] or (live and W.L["Ask again"] or W.L["Add"]))
		showBtn = true
	elseif mode == "member" then
		r.btn:SetLabel(W.L["Remove"])
		showBtn = true
	end
	setShown(r.toggle, showToggle)
	setShown(r.btn, showBtn)
	r:Show()
end

-- "Add by name": a field and an Add pill; onAdd(name)
local function addByName(parent, onAdd)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(INNER, 36)
	local function submit()
		-- (the ends are trimmed for the player; a double space inside is still refused, so ValidName gets the text as typed)
		local typed = tostring(box.field:Text() or ""):gsub("^%s+", ""):gsub("%s+$", "")
		local name = W.Clean(typed, 48)
		if name == "" then toast(W.L["Type a name first"], "warn") return end
		if dr("ValidName", typed) == false then
			toast(W.L["That isn't a player's name. Type the name as the game shows it (each part 2 to 12 letters), with -Realm for another realm."], "warn")
			return
		end
		box.field:SetText("")
		pcall(box.field.edit.ClearFocus, box.field.edit)
		onAdd(name)
	end
	-- (text fit, a row that flows) Add grows from the right edge to hold its word (the kit's box, at most half the row) and
	-- the name box ends 8 before Add's left edge, whatever width that is
	box.add = T.Pill(box, W.L["Add"], "dark", 84, 34)
	box.add:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	box.field = T.Field(box, INNER - 8 - 84, 34, { placeholder = W.L["Name or Name-Realm"], max = 48, onEnter = submit })
	box.field:SetPoint("LEFT", box, "LEFT", 0, 0)
	box.field:SetPoint("RIGHT", box.add, "LEFT", -8, 0)
	T.Box(box.add.label, box.add, { min = 84, max = math.floor(INNER / 2), pad = 34, flow = true,
		onGrow = function(p) box.field:SetWidth(INNER - 8 - (N(p:GetWidth()) or 84)) end })
	safeScript(box.add, "OnClick", submit)
	T.Tip(box.add, W.L["Add by name"], W.L["Sends a crew offer to this player. They tap Yes in their Wuber. Someone without Wuber can be added anyway as a helper."])
	T.Tip(box.field.edit, W.L["Add by name"], W.L["A player who isn't in your group yet: type their name (with -Realm if they're on another realm)."])
	return box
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

local function stepOne(w, c)
	local y = 4
	w.q1 = T.Text(c, "title", "white", "LEFT", "bold")
	w.q1:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	w.q1:SetText(W.L["Who summons with you?"])
	y = y + 30
	local sub = para(c, "caption", "muted", INNER - 8, 2)
	sub:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	sub:SetText(W.L["You and two who click the portal. You can change this later."])
	w.q1sub = sub
	y = y + 40
	w.choices = {}
	for i, ch in ipairs(CHOICES) do
		local b = T.ListButton(c, INNER, 78, ch.title, nil, ch.glyph, i == 2 and "glow" or "glow")
		b:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		b.sub2 = para(b, "caption", "muted", INNER - 66, 2)
		b.sub2:SetPoint("TOPLEFT", b, "TOPLEFT", 50, -38)
		b.sub2:SetText(ch.text)
		b.label:ClearAllPoints()
		b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 50, -16)
		b.label:SetPoint("RIGHT", b, "RIGHT", -40, 0)
		b.disc:ClearAllPoints()
		b.disc:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -12)
		b.edge = T.EdgeGlow(b, "glow", 0)
		b.tick = T.Icon(b, "check", 14, "ink", "OVERLAY")
		b.tick:SetPoint("TOPRIGHT", b, "TOPRIGHT", -14, -16)
		b.tick:Hide()
		b.id = ch.id
		safeScript(b, "OnClick", function(self)
			if self.off then
				toast(self.offText or W.L["Pick another one"], "info")
				return
			end
			w.choice = self.id
			w.paint()
		end)
		T.Tip(b, function(self) return self.label.wuberText end, function(self) return self.offText or self.tipText end)
		-- the card's own OnLeave goes back to plain; a picked card keeps its lighter colour
		b:HookScript("OnLeave", function(self) self.bg:SetColor(self.id == w.choice and "glow" or "card") end)
		b:HookScript("OnEnter", function(self) if self.id == w.choice then self.bg:SetColor("glow") end end)
		w.choices[i] = b
		y = y + 86
	end
	-- the words for this character's class (any class can run a service)
	function w.paintOne()
		local lock = isWarlock()
		w.q1:SetText(lock and W.L["Who summons with you?"] or W.L["Who casts?"])
		w.q1sub:SetText(lock and W.L["You and two who click the portal. You can change this later."]
			or W.L["One Warlock casts. Two more click the portal."])
		-- (2.8.2) a question line that wraps to three lines (German) moves the cards down with it; two lines keep 74
		local y = math.max(74, 34 + (N(w.q1sub.paraH) or 30) + 8)
		for i, b in ipairs(w.choices) do
			local ch = lock and CHOICES[i] or CHOICES_OTHER[i]
			b.label:SetText(ch.title)
			local sub = ch.text or ""
			b.sub2:SetText(sub)
			setShown(b.sub2, sub ~= "")
			-- (2.8.2) a card's line that wraps past two lines (a longer language) makes the card taller, never runs out of it
			local bh = sub == "" and 54 or math.max(78, 38 + (N(b.sub2.paraH) or 32) + 6)
			b:SetHeight(bh)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			b.tipText = ch.tip or ch.text
			b.off = ch.off == true
			b.offText = ch.off and (ch.tip or ch.text) or nil
			b:SetAlpha(b.off and 0.45 or 1)
			y = y + bh + 8
		end
		if w.choice and not lock and w.choice == "solo" then w.choice = nil end
		return y
	end
	return y
end

local function stepTwo(w, c)
	local y = 4
	w.q2 = T.Text(c, "title", "white", "LEFT", "bold")
	w.q2:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	w.q2:SetText(W.L["Pick your crew"])
	y = y + 30
	w.q2sub = para(c, "caption", "muted", INNER - 8, 2)
	w.q2sub:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	y = y + 40
	w.top2 = y
	w.people = Pool(c, personRow)
	w.none = para(c, "sub", "muted", INNER - 8, 3)
	w.adder = addByName(c, function(name)
		if offer(name) then -- (AUD-224) a refused name is not listed
			w.extra = w.extra or {}
			w.extra[#w.extra + 1] = { name = name, key = W.Key(name) }
			w.sent = true
		end
		w.paint()
	end)
	w.inviteCrew = T.Pill(c, W.L["Invite my crew"], "primary", INNER, 34)
	safeScript(w.inviteCrew, "OnClick", function() dr("InviteMissingCrew") end)
	T.Tip(w.inviteCrew, W.L["Invite my crew"], W.L["Fills in /invite for each saved crew member not in your group yet."])
	w.inviteCrew:Hide()

	w.askGuild = T.Pill(c, W.L["Ask my guild"], "dark", INNER, 34)
	if W.UI and W.UI.Share and type(W.UI.Share.Register) == "function" then
		call(W.UI.Share.Register, w.askGuild, function()
			if not (w.frame and w.frame:IsVisible() and w.step == 2 and w.choice == "solo") then return nil end
			if not (type(IsInGuild) == "function" and W.Plain(call(IsInGuild))) then return nil end
			local now = type(GetTime) == "function" and GetTime() or 0
			if lastGuildAskAt and now - lastGuildAskAt < GUILD_ASK_COOLDOWN then return nil end
			return W.Lf("Looking for 2 clickers for Warlock summons!")
		end, {
			guild = true,
			label = W.L["Ask my guild"],
			onShared = function()
				lastGuildAskAt = type(GetTime) == "function" and GetTime() or 0
				D.Refresh()
			end,
		})
	end
	T.Tip(w.askGuild, W.L["Ask my guild"], W.L["Posts one line in guild chat asking for clickers (at most once in 10 minutes)."])
	w.askGuild:Hide()

	w.findClickers = T.Pill(c, W.L["Find clickers"], "dark", INNER, 34)
	safeScript(w.findClickers, "OnClick", function()
		if W.UI and W.UI.SelectTab then W.UI.SelectTab("Clickers") end
	end)
	T.Tip(w.findClickers, W.L["Find clickers"], W.L["Open the Clickers tab to find players who offered to click."])
	w.findClickers:Hide()
	-- (Design 2) on the page's bar, not in the scrolling step: the main button's place until the offers are sent, then a link above Next
	w.send = T.MainButton(w.bar, W.L["Send offers"])
	w.send:Hide()
	safeScript(w.send, "OnClick", function()
		local n = 0
		for _, r in ipairs(w.people.list) do
			if r:IsShown() and r.person and r.toggle:IsShown() and r.picked then
				offer(r.person.name)
				n = n + 1
			end
		end
		-- (AUD-207) those who have not answered (waiting, or no answer) get the offer again, as Crew's Ask again does
		for _, r in ipairs(w.people.list) do
			local p = r:IsShown() and r.person or nil
			local o = p and p.key and type(DR.offers) == "table" and DR.offers[p.key] or nil
			if type(o) == "table" and o.state ~= "yes" and o.state ~= "no" and not r.toggle:IsShown() then
				offer(p.name)
				n = n + 1
			end
		end
		if n == 0 then toast(W.L["Pick someone first, or add a name"], "warn") return end
		w.sent = true
		w.paint()
	end)
	T.Tip(w.send, W.L["Send offers"], W.L["Each person you picked gets one card: \"Join your summoning crew?\" They tap Yes or No thanks. Nobody joins without their own click."])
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

local function paintTwo(w, c)
	if w.choice == "solo" then
		w.q2:SetText(W.L["Find two clickers"])
		w.q2sub:SetText(W.L["Two others in your group click the portal. Invite your crew, ask your guild, or find clickers on the board."])
		w.adder:Hide()
		local y = math.max(w.top2, 34 + (w.q2sub.paraH or 30) + 12)
		local list = {}
		if type(W.Clickers) == "table" and type(W.Clickers.AvailList) == "function" then
			for _, r in ipairs(W.Clickers.AvailList()) do
				list[#list + 1] = { name = r.name, key = r.key, role = "helper", place = r.place }
			end
		end
		for i, p in ipairs(list) do
			local r = w.people.get(i)
			paintPerson(r, p, "add")
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			if r.modeWired ~= "solo" then
				r.modeWired = "solo"
				r.wired = nil
				safeScript(r.btn, "OnClick", function()
					if r.person then
						offer(r.person.name)
						w.paint()
					end
				end)
			end
			y = y + math.max(56, (N(r:GetHeight()) or 50) + 6)
		end
		w.people.hideFrom(#list)
		setShown(w.none, #list == 0)
		if #list == 0 then
			w.none:ClearAllPoints()
			w.none:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
			w.none:SetText(W.L["No clickers on the board right now."])
			y = y + (w.none.paraH or 30) + 12
		end
		w.inviteCrew:ClearAllPoints()
		w.inviteCrew:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		setShown(w.inviteCrew, true)
		y = y + 42
		if W.UI and W.UI.Share and type(W.UI.Share.Sync) == "function" then
			call(W.UI.Share.Sync)
		end
		if w.askGuild:IsShown() then
			w.askGuild:ClearAllPoints()
			w.askGuild:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
			y = y + 42
		end
		if W.UI and type(W.UI.SyncSecure) == "function" then
			call(W.UI.SyncSecure)
		end
		w.findClickers:ClearAllPoints()
		w.findClickers:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		setShown(w.findClickers, true)
		y = y + 42
		return y + 10
	end
	w.q2:SetText(W.L["Pick your crew"])
	setShown(w.adder, true)
	setShown(w.inviteCrew, false)
	setShown(w.askGuild, false)
	setShown(w.findClickers, false)
	local multi = w.choice == "multi"
	w.q2sub:SetText(multi and W.L["Your other characters in this group. Each window shows a card: tap Yes there once."]
		or W.L["People in your group now. Warlocks summon and click; anyone else clicks the portal."])
	-- (2.8.2) the line above wraps to three in German: the list starts under it (two lines keep w.top2)
	local y = math.max(w.top2, 34 + (N(w.q2sub.paraH) or 30) + 8)
	local list = wizardPeople(w)
	for i, p in ipairs(list) do
		local r = w.people.get(i)
		w.picked = w.picked or {}
		paintPerson(r, p, "pick", w.picked)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		if r.anyway and not r.wired then
			r.wired = true
			r.modeWired = "pick"
			safeScript(r.btn, "OnClick", function()
				if r.person then
					if dr("AddPlainHelper", r.person.name, (r.person.role or classRole(r.person.class)) == "lock" and "lock" or nil) then
						toast(W.Lf("%s added as a helper (without Wuber)", short(r.person.name)), "info")
					else
						toast(W.Lf("Crew is full (%d players)", tonumber(W.Drive.CREW_MAX) or 8), "warn")
					end
					D.Refresh(true)
					w.paint()
				end
			end)
			T.Tip(r.btn, W.L["Add anyway"], W.L["Trusts them on this window only: they're never treated as a rider. They don't get the portal call."])
		end
		-- a row that grew for a wrapped status line moves the next one down with it (the usual 50 px row still steps 56)
		y = y + math.max(56, (N(r:GetHeight()) or 50) + 6)
	end
	w.people.hideFrom(#list)
	if #list == 0 then
		w.none:ClearAllPoints()
		w.none:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
		w.none:SetText(multi and W.L["Nobody in your group yet. Invite your other characters, then they show here."]
			or W.L["Nobody in your group yet. Invite your friends, then they show here. Or add a name below."])
		w.none:Show()
		-- (2.8.2) its height follows its lines (three in German), so Add by name sits under it
		y = y + math.max(50, (N(w.none.paraH) or 30) + 12)
	else
		w.none:Hide()
	end
	w.adder:ClearAllPoints()
	w.adder:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -(y + 4))
	y = y + 48
	w.send:SetLabel(w.sent and W.L["Send offers again"] or W.L["Send offers"])
	return y + 10
end

-- Step 3, "Who summons?": the crew's Warlocks (and me, if I am one) with a tick
-- each and arrows for the order; the first ticked is the main caster. Then the checks.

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

-- an arrow button (the "back" chevron turned up or down)
local function arrow(parent, up)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(24, 24)
	b:RegisterForClicks("LeftButtonUp")
	b.bg = T.Circle(b, 22, "panel", "BACKGROUND")
	b.bg:SetPoint("CENTER", b, "CENTER")
	b.icon = T.Icon(b, "back", 10, "white", "OVERLAY")
	b.icon:SetPoint("CENTER", b, "CENTER")
	Try(b.icon, "SetRotation", up and (-math.pi / 2) or (math.pi / 2))
	safeScript(b, "OnEnter", function(self) self.bg:SetVertexColor(T.RGB("hover")) end)
	safeScript(b, "OnLeave", function(self) self.bg:SetVertexColor(T.RGB("panel")) end)
	T.Press(b, { fill = b.bg })
	return b
end

-- one summoner row: order number, name, what we know, the tick, up / down
local function summonerRow(parent, onTick, onMove)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(INNER, 50)
	r.bg = T.Rounded(r, "card", 12, "BACKGROUND", 0)
	r.disc = T.Circle(r, 30, "panel", "ARTWORK")
	r.disc:SetPoint("LEFT", r, "LEFT", 10, 0)
	r.num = T.Text(r, "body", "white", "CENTER", "bold")
	r.num:SetPoint("CENTER", r.disc, "CENTER", 0, 0)
	r.icon = T.Icon(r, "summon", 15, "muted", "OVERLAY")
	r.icon:SetPoint("CENTER", r.disc, "CENTER")
	r.name = T.Text(r, "body", "white", "LEFT", "bold")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 50, -9)
	r.name:SetPoint("RIGHT", r, "RIGHT", -112, 0)
	r.sub = T.Text(r, "caption", "muted", "LEFT", "regular")
	r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 50, -27)
	r.sub:SetPoint("RIGHT", r, "RIGHT", -112, 0)
	r.sub.wuberRoom = INNER - 50 - 112
	T.FitOrWrap(r.sub) -- (one line while a smaller size holds the words, else two: every later SetText)
	r.toggle = T.Toggle(r, false, function(on) onTick(r, on) end)
	r.toggle:SetPoint("RIGHT", r, "RIGHT", -10, 0)
	T.Tip(r.toggle, W.LC("caster toggle", "Summons"), function()
		return (r.p and r.p.me) and W.L["On: you cast summons too (first in the list = the main caster)."]
			or W.L["On: this Warlock casts summons. The first in the list casts; when they can't (no shard, away), the next one does."]
	end)
	r.up = arrow(r, true)
	r.up:SetPoint("RIGHT", r.toggle, "LEFT", -6, 0)
	safeScript(r.up, "OnClick", function() onMove(r, -1) end)
	T.Tip(r.up, W.L["Earlier"], W.L["Move up the order: the first one casts first."])
	r.down = arrow(r, false)
	r.down:SetPoint("RIGHT", r.up, "LEFT", -2, 0)
	safeScript(r.down, "OnClick", function() onMove(r, 1) end)
	T.Tip(r.down, W.L["Later"], W.L["Move down the order: casts only when the ones above can't."])
	r:EnableMouse(true)
	T.Tip(r, function() local n = r.p and S(r.p.name) return n and W.ShowName(n, "driver", "as") or W.L["Warlock"] end, function() return r.tipText end)
	return r
end

local function stepThree(w, c)
	local q = T.Text(c, "title", "white", "LEFT", "bold")
	q:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -4)
	q:SetText(W.L["Who summons?"])
	w.q3sub = para(c, "caption", "muted", INNER - 8, 2)
	w.q3sub:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -34)
	w.q3sub:SetText(W.L["Tick the Warlocks who cast. The first one is the main caster; when they can't, the next one does."])
	w.order = {}
	local function onTick(r, on)
		if not r.p then return end
		w.allIn = nil -- (the driver's own ticks from here on)
		local i = indexOf(w.order, r.p.key)
		if on and not i then w.order[#w.order + 1] = r.p.key end
		if not on and i then table.remove(w.order, i) end
		saveOrder(w.order)
		w.paint()
	end
	local function onMove(r, d)
		local i = r.p and indexOf(w.order, r.p.key)
		if not i or not w.order[i + d] then return end
		w.order[i], w.order[i + d] = w.order[i + d], w.order[i]
		saveOrder(w.order)
		w.paint()
	end
	w.summoners = Pool(c, function(parent) return summonerRow(parent, onTick, onMove) end)
	w.noLock = para(c, "caption", "red", INNER - 8, 3)
	w.any = T.ListButton(c, INNER, 44, W.L["Whoever clicks first"], nil, "ride", "glow")
	w.any.tick = T.Icon(w.any, "check", 14, "ink", "OVERLAY")
	w.any.tick:SetPoint("RIGHT", w.any, "RIGHT", -16, 0)
	safeScript(w.any, "OnClick", function()
		local cv = S((Char() or {}).caster) or ""
		if cv == "-" then
			local first = w.order[1]
			dr("SetCaster", (not first or first == W.myKey) and "" or nameOf(first))
		else
			dr("SetCaster", "-")
		end
		w.paint()
	end)
	w.any:HookScript("OnLeave", function(self)
		self.bg:SetColor(S((Char() or {}).caster) == "-" and "glow" or "card")
	end)
	w.any:HookScript("OnEnter", function(self)
		if S((Char() or {}).caster) == "-" then self.bg:SetColor("glow") end
	end)
	T.Tip(w.any, W.L["Whoever clicks first"], W.L["On: no main caster. Any ticked Warlock casts when they click their big button first. Click again for the order above."])
	w.checkHead = T.Text(c, "caption", "glow", "LEFT", "bold")
	w.checkHead:SetText(W.L["Ready to drive"])
	w.checks = Pool(c, function(parent)
		local l = CreateFrame("Frame", nil, parent)
		l:SetSize(INNER - 8, 30)
		l.icon = T.Icon(l, "check", 13, "glow", "OVERLAY")
		l.icon:SetPoint("LEFT", l, "LEFT", 0, 0)
		l.text = T.Text(l, "caption", "white", "LEFT", "regular")
		l.text:SetPoint("LEFT", l, "LEFT", 22, 0)
		l.text:SetWidth(INNER - 32)
		T.Lines(l.text, 2)
		l:EnableMouse(true)
		T.Tip(l, W.L["Ready to drive"], function(self) return self.tipText end)
		return l
	end)
	w.bell = T.Pill(c, W.L["I have a second account to alert"], "ghost", INNER, 30)
	w.bell.label:SetTextColor(T.RGB("glow"))
	safeScript(w.bell, "OnClick", function()
		if UI.OpenSettings then call(UI.OpenSettings, "bell") end
	end)
	T.Tip(w.bell, W.L["Alert character"], W.L["A character on another account that flashes and beeps when one of your windows needs a click. Set it in Settings."])
end

-- keep Step 3 true to the engine: when the summoners change while it is open (a Warlock
-- says Yes, someone leaves), take over what changed in the engine's order; drop keys that can no longer summon
local function syncOrder(w, list)
	local now = summonerOrder()
	local seen = table.concat(now, ",")
	if seen ~= w.orderSeen then
		-- take over only what changed in the engine since the last read; the captain's own
		-- unsaved ticks and order stay as they are
		local was, isNow = {}, {}
		for k in string.gmatch(w.orderSeen or "", "[^,]+") do was[k] = true end
		for _, k in ipairs(now) do isNow[k] = true end
		for i = #w.order, 1, -1 do
			if was[w.order[i]] and not isNow[w.order[i]] then table.remove(w.order, i) end
		end
		for _, k in ipairs(now) do
			if not was[k] and indexOf(w.order, k) == nil then w.order[#w.order + 1] = k end
		end
		w.orderSeen = seen
	end
	local can = {}
	for _, p in ipairs(list) do can[p.key] = true end
	for i = #w.order, 1, -1 do
		if not can[w.order[i]] then table.remove(w.order, i) end
	end
	-- nothing was ever chosen and no tick touched: a Warlock who says Yes while the page is open is ticked as well
	if w.allIn then
		for _, p in ipairs(list) do
			if indexOf(w.order, p.key) == nil then w.order[#w.order + 1] = p.key end
		end
	end
end

local function paintThree(w, c)
	local y = 34 + (w.q3sub.paraH or 30) + 10
	local list = summonerChoices()
	syncOrder(w, list)
	-- the ticked ones first, in their order, then the others
	local pos = {}
	for i, k in ipairs(w.order) do pos[k] = i end
	table.sort(list, function(a, b)
		local pa, pb = pos[a.key] or 99, pos[b.key] or 99
		if pa ~= pb then return pa < pb end
		return (a.name or "") < (b.name or "")
	end)
	for i, p in ipairs(list) do
		local r = w.summoners.get(i)
		r.p = p
		local n = pos[p.key]
		r.name:SetText(p.me and W.Lf("You (%s)", short(p.name)) or short(p.name))
		local bits = {}
		if n == 1 then bits[#bits + 1] = W.L["main caster"] elseif n then bits[#bits + 1] = (n == 2 and W.L["casts second"]) or (n == 3 and W.L["casts third"]) or W.Lf("casts %s", W.UI.Ordinal(n)) end
		if not p.app then bits[#bits + 1] = W.L["no Wuber"] end
		if N(p.shards) and p.app then bits[#bits + 1] = W.Plural(p.shards, "%d shard", "%d shards") end
		if p.silent and p.app then bits[#bits + 1] = W.L["not heard lately"] end
		-- (w4) one line while a smaller size holds the words, two only when it would still be cut: the row grows with it
		-- (the label fits itself: T.FitOrWrap at build)
		r.sub:SetText(#bits > 0 and table.concat(bits, " · ") or W.L["Tick to summon"])
		if r.sub.wuberLines and not r.sub.wuberWrapped and T.poppins == false then D.WrapLines(r.sub, r.sub.wuberLines) end
		local subLines = r.sub.wuberWrapped and math.max(2, N(r.sub.wuberLines) or 2) or 1
		r:SetHeight(math.max(50, 27 + subLines * T.DrawnSize("caption") + (subLines - 1) * T.Spacing("caption") + 2))
		r.sub:SetTextColor(T.RGB(n and "glow" or "muted"))
		r.num:SetText(n and tostring(n) or "")
		setShown(r.icon, not n)
		r.toggle:SetOn(n ~= nil)
		setShown(r.up, n ~= nil and n > 1)
		setShown(r.down, n ~= nil and w.order[n + 1] ~= nil)
		r.tipText = p.app and W.L["A Warlock with Wuber: their big button casts when it's their turn."]
			or W.L["A Warlock without Wuber: when it's their turn, your big button asks them in party chat to summon the rider."]
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		r:Show()
		y = y + math.max(56, (N(r:GetHeight()) or 50) + 6)
	end
	w.summoners.hideFrom(#list)
	if #list == 0 or (#w.order == 0 and not isWarlock()) then
		w.noLock:ClearAllPoints()
		w.noLock:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
		w.noLock:SetText(#list == 0 and W.L["No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here."]
			or W.L["Tick at least one Warlock: someone has to cast."])
		w.noLock:Show()
		y = y + (w.noLock.paraH or 30) + 8
	else
		w.noLock:Hide()
	end
	-- "Whoever clicks first": with two or more ticked
	local cv = S((Char() or {}).caster) or ""
	if #w.order >= 2 then
		w.any:ClearAllPoints()
		w.any:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -y)
		setShown(w.any.tick, cv == "-")
		w.any.bg:SetColor(cv == "-" and "glow" or "card")
		w.any.label:SetTextColor(T.RGB(cv == "-" and "ink" or "white"))
		w.any:Show()
		y = y + 52
	else
		w.any:Hide()
	end
	y = y + 6
	w.checkHead:ClearAllPoints()
	w.checkHead:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
	y = y + 22
	local lines = dr("Readiness")
	local i = 0
	if type(lines) == "table" then
		for _, l in ipairs(lines) do
			if type(l) == "table" and S(l.text) then
				i = i + 1
				local row = w.checks.get(i)
				local bad = l.ok == false
				T.SetIcon(row.icon, bad and "close" or (l.ok and "check" or "star"))
				row.icon:SetVertexColor(T.RGB(bad and "red" or (l.ok and "glow" or "muted")))
				row.text:SetText(l.text)
				row.tipText = bad and W.Lf("%s Fix it on your console's Ready card.", l.text) or l.text
				row.text:SetTextColor(T.RGB(bad and "red" or "white"))
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", c, "TOPLEFT", PAD + 4, -y)
				row:Show()
				y = y + 32
			end
		end
	end
	w.checks.hideFrom(i)
	w.bell:ClearAllPoints()
	w.bell:SetPoint("TOPLEFT", c, "TOPLEFT", PAD, -(y + 6))
	return y + 44
end

D.screens.wizard = function(parent)
	local w = Screen(parent, W.L["Set up driving"], 64)
	st.wizard = w
	w.step = 1
	w.dots = {}
	for i = 1, 3 do
		local d = T.Circle(w.frame, 8, "line", "OVERLAY")
		d:SetPoint("RIGHT", w.frame, "TOPRIGHT", -16 - (3 - i) * 14, -24)
		w.dots[i] = d
	end
	w.right:Hide()
	w.pages = {}
	for i = 1, 3 do
		local pg = CreateFrame("Frame", nil, w.content)
		pg:SetAllPoints(w.content)
		pg:Hide()
		w.pages[i] = pg
	end
	stepOne(w, w.pages[1])
	stepTwo(w, w.pages[2])
	stepThree(w, w.pages[3])
	-- (Design 2) one main button at the bottom: Next (Send offers on step 2 until they are sent); the way back is the
	-- chevron at the top (Screen's s.back, which asks w.onBack), so there is no Back button here any more
	w.next = T.MainButton(w.bar, W.L["Next"])
	w.skip = T.Pill(w.bar, W.L["Skip for now"], "ghost", 200, 30)
	w.skip:SetPoint("BOTTOM", w.bar, "BOTTOM", 0, T.MAIN.foot + T.MAIN.h + 6)
	w.skip.label:SetTextColor(T.RGB("muted"))
	w.skip:Hide()
	T.Tip(w.skip, W.L["Skip for now"], W.L["Skip this. You can set it up later on the Drive tab."])
	-- step 3 starts from the saved order. Nothing saved yet: me, then every Warlock of the crew (w.allIn, syncOrder), as they
	-- all summon before any setup; "Just me": me alone
	local function loadOrder()
		w.order = summonerOrder()
		w.orderSeen = table.concat(w.order, ",")
		w.allIn = nil
		if #w.order == 0 and isWarlock() and W.myKey then
			w.order = { W.myKey }
			w.allIn = w.choice ~= "solo" or nil
		end
	end
	-- (design 2, N) the next step comes in from the right over the one before, a step back is the mirror (A.Push,
	-- A.PopPage), cut off by the scroll area. Only one step is on screen during the move (opts.single): the step that goes is
	-- hidden when it starts. (w.leaving stays nil: w.paint shows the current step only.)
	local function go(step)
		local from = w.pages[w.step]
		local back = step < w.step
		local clip = Try(w.content, "GetParent") or w.scroll
		A.StopPage(clip)
		w.step = step
		if step == 3 then loadOrder() end
		w.scroll:ScrollTo(0, true)
		local leaving = from ~= w.pages[step] and from or nil
		w.leaving = nil
		w.paint()
		if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
		local opts = { clip = clip, secure = true, single = true, onDone = function()
			w.leaving = nil
			w.paint()
			if W.UI and type(W.UI.SyncSecure) == "function" then call(W.UI.SyncSecure) end
		end }
		if not leaving then
			A.Push(w.pages[step], nil, opts)
		elseif back then
			A.PopPage(from, w.pages[step], opts)
		else
			A.Push(w.pages[step], from, opts)
		end
	end
	w.onBack = function()
		if w.step > 1 then
			go(w.step - 1)
			return true
		end
		return false
	end
	safeScript(w.skip, "OnClick", function() go(3) end)
	safeScript(w.next, "OnClick", function()
		if w.step == 1 then
			if not w.choice then toast(W.L["Pick one of the three first"], "warn") return end
			go(2)
		elseif w.step == 2 then
			go(3)
		else
			local c = Char()
			if c then c.wizard = true end
			if w.choice == "solo" then dr("SetCaster", "") end
			if #w.order == 0 and isWarlock() and W.myKey then w.order = { W.myKey } end
			saveOrder(w.order)
			call(DR.Changed)
			W.Sound("found")
			toast(W.L["You're set up. Press Open when you're ready."], "found")
			D.ShowScreen("console")
		end
	end)
	T.Tip(w.next, function() return w.step == 3 and W.L["Done"] or W.L["Next"] end, function()
		if w.step == 3 then
			if #w.order == 0 and not isWarlock() then return W.L["Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose."] end
			return W.L["Finish the setup and go back to your console. Press Open there to take riders."]
		end
		return W.L["The next step."]
	end)
	-- (language rounds) the step dots stand left of the header's round buttons: at 16 from the right they lay under
	-- the window's x, which only a dot's edge peeked out of (folded the buttons are over this page; unfolded, 0)
	-- (2.9.0, any size) placed again whenever the header's buttons change, not only at a paint: the page is painted before
	-- it shows, while the cog still stands there, and the cog steps aside as it shows (UI.HeadPush), so the dots stood
	-- 40 too far left, over the end of a long title ("Configurar la conducción"). And the title has the room up to the
	-- dots and no more: one line while a smaller size holds it, else two (T.FitOrWrap), so it never runs under them.
	local TITLE_X, TITLE_W, TITLE_GAP = 14 + 32 + 12, 196, 8 -- the title's left edge (Screen: the chevron and 12), its usual width
	local function placeHead()
		local headRoom = type(W.UI.HeadRoom) == "function" and N(W.UI.HeadRoom()) or 0
		local dotsX = headRoom > 0 and -(headRoom + 4) or -16
		local fw = N(w.frame:GetWidth()) or 0
		local key = dotsX .. ":" .. fw
		if w.headKey == key then return end
		w.headKey, w.dotsX = key, dotsX
		for i = 1, 3 do
			w.dots[i]:ClearAllPoints()
			w.dots[i]:SetPoint("RIGHT", w.frame, "TOPRIGHT", dotsX - (3 - i) * 14, -24)
		end
		if fw > 0 then
			-- the first dot's left edge: three dots of 8, 14 apart, ending at dotsX from the page's right edge
			local room = (fw + dotsX - 2 * 14 - 8) - TITLE_GAP - TITLE_X
			w.title:SetWidth(math.max(60, math.min(TITLE_W, room)))
		end
	end
	T.FitOrWrap(w.title)
	w.frame:HookScript("OnShow", placeHead)
	w.frame:HookScript("OnSizeChanged", placeHead)
	-- the fold button comes and goes between two draws (UI.HeadLayout): looked at again on the next frame
	W.Listen("FOLD", function() W.After(0, function() if w.frame:IsVisible() then placeHead() end end) end)
	function w.paint()
		placeHead()
		for i = 1, 3 do
			setShown(w.pages[i], i == w.step or (w.leaving ~= nil and w.pages[i] == w.leaving))
			w.dots[i]:SetVertexColor(T.RGB(i == w.step and "glow" or (i < w.step and "muted" or "line")))
		end
		local h = 300
		local pre2 = w.step == 2 and w.choice ~= "solo" and not w.sent -- step 2, nobody asked yet: Send offers is the main button
		local room = (w.step == 2 and w.choice ~= "solo") and 98 or 64
		w.bar:SetHeight(room)
		w.scroll:ClearAllPoints()
		w.scroll:SetPoint("TOPLEFT", w.frame, "TOPLEFT", 0, -50)
		w.scroll:SetPoint("BOTTOMRIGHT", w.frame, "BOTTOMRIGHT", 0, room)
		setShown(w.next, not pre2)
		setShown(w.skip, pre2)
		setShown(w.send, w.step == 2 and w.choice ~= "solo")
		if w.step == 2 and w.choice ~= "solo" and w.sent then
			-- already asked: "Send offers again" is a link above Next
			w.send:SetStyle("ghost")
			w.send:ClearAllPoints()
			w.send:SetPoint("BOTTOM", w.bar, "BOTTOM", 0, T.MAIN.foot + T.MAIN.h + 6)
			w.send:SetSize(200, 30)
		elseif w.step == 2 and w.choice ~= "solo" then
			w.send:SetStyle("primary")
			w.send:ClearAllPoints()
			w.send:SetPoint("BOTTOMLEFT", w.bar, "BOTTOMLEFT", T.MAIN.side, T.MAIN.foot)
			w.send:SetPoint("BOTTOMRIGHT", w.bar, "BOTTOMRIGHT", -T.MAIN.side, T.MAIN.foot)
			w.send:SetHeight(T.MAIN.h)
		end
		w.next:SetStyle("primary")
		if w.step == 1 then
			h = w.paintOne()
			for _, b in ipairs(w.choices) do
				local on = b.id == w.choice
				b.edge:SetColor("glow", on and 0.9 or 0)
				b.bg:SetColor(on and "glow" or "card")
				b.label:SetTextColor(T.RGB(on and "ink" or "white"))
				b.sub2:SetTextColor(T.RGB(on and "ink" or "muted"))
				setShown(b.tick, on)
			end
			w.next:SetLabel(W.L["Next"])
			w.next:SetActive(w.choice ~= nil)
		elseif w.step == 2 then
			h = paintTwo(w, w.pages[2])
			w.next:SetLabel(W.L["Next"])
			w.next:SetActive(true)
		else
			h = paintThree(w, w.pages[3])
			w.next:SetLabel(W.L["Done"])
			w.next:SetActive(true)
		end
		w.scroll:SetContentHeight(h + 10)
	end
	-- enter(3): straight to "Who summons?" (the console's "Choose who summons" fix)
	w.enter = function(arg)
		w.step = 1
		w.sent = nil
		w.picked = {}
		local c = Char()
		local n = 0
		local crew = dr("Crew")
		if type(crew) == "table" then for _, m in ipairs(crew) do if not m.me then n = n + 1 end end end
		w.choice = n > 0 and "friends" or ((c and c.wizard and isWarlock()) and "solo" or nil)
		if tonumber(arg) == 3 then
			w.step = 3
			w.choice = w.choice or "friends"
		end
		loadOrder()
		w.scroll:ScrollTo(0, true)
	end
	w.update = function() w.paint() end
	return w
end

---------------------------------------------------------------------------
-- Version 3: what the two pages say and offer, as plain data, and what a click does. Nothing here draws; the pages above
-- are still today's drawing and use none of it yet.
--   Mod.Data({ page = Mod.page }, out) -> out   the wizard as it stands (no page: as it would open now)
--   Mod.page   what the wizard remembers, made by Mod.Acts.open and changed only by an act:
--     step, choice, picked = { [key] = false }, extra = { { name, key } }, sent, order = { keys }, seen, allIn
--   Item, Cut, Button, Carry, Person: the makers UI.Driver.Crew uses too
---------------------------------------------------------------------------

-- [data]

-- Entry i of a list for this id: last time's table for the same id, wherever it stood, else a new one.
local function Item(list, i, id)
	for j = i, #list do
		if list[j].id == id then
			list[i], list[j] = list[j], list[i]
			return list[i]
		end
	end
	local it = { id = id }
	table.insert(list, i, it)
	return it
end

-- The list ends after n entries.
local function Cut(list, n)
	for i = #list, n + 1, -1 do list[i] = nil end
	return list
end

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
	it.title = W.ShowName(name, "driver", "as")
	it.sub = live or (lock and ROLE_TEXT.lock or ROLE_TEXT.helper)
	it.subTone = TONE[colour or ""]
	it.icon = lock and "summon" or "ride"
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

local function nextButton(o, out, off)
	return Button(o, W.L["Next"], "next", out.step, W.L["The next step."], off)
end

local function dataOne(out, page, lock)
	out.head = lock and W.L["Who summons with you?"] or W.L["Who casts?"]
	out.text = lock and W.L["You and two who click the portal. You can change this later."]
		or W.L["One Warlock casts. Two more click the portal."]
	out.choices = out.choices or {}
	for i, ch in ipairs(lock and CHOICES or CHOICES_OTHER) do
		local it = Item(out.choices, i, ch.id)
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
		Person(Item(out.people, i, r.key), r, "add")
	end
	Cut(out.people, #list)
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
		Person(Item(out.people, i, p.key), p, "pick", page.picked)
		if wantsOffer(p, page) then
			n = n + 1
			ask[n] = p.key
		end
	end
	Cut(out.people, #list)
	Cut(ask, n)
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
		local it = Item(out.summoners, i, p.key)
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
	Cut(out.summoners, #list)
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
			local it = Item(out.checks, n, l.text)
			local bad = l.ok == false
			it.title = l.text
			it.tone = bad and "bad" or nil
			it.icon = bad and "close" or (l.ok and "check" or "star")
			it.iconTone = bad and "bad" or (l.ok and "good" or nil)
			it.tip = bad and W.Lf("%s Fix it on your console's Ready card.", l.text) or l.text
		end
	end
	Cut(out.checks, n)
	out.alert = Button(out.alert, W.L["I have a second account to alert"], "alertSettings", nil,
		W.L["A character on another account that flashes and beeps when one of your windows needs a click. Set it in Settings."])
	out.alert.title = W.L["Alert character"]
	out.main = Button(out.main, W.L["Done"], "done", was,
		#order == 0 and not lock and W.L["Finish the setup. Nobody is ticked to summon yet: your console will ask you to choose."]
		or W.L["Finish the setup and go back to your console. Press Open there to take riders."])
end

-- arg: { page = Mod.page }. step and steps are the dots; head and text the step's own words; main is the big button and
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
	if ok then page.sent = true end
	return ok, why
end

-- The page opens (arg 3: at "Who summons?").
function Acts.open(arg)
	Mod.page = newPage(arg, Mod.page)
	return true
end

function Acts.choose(id)
	if id == "solo" and not isWarlock() then return false, "off" end
	pageNow().choice = id
	return redraw(true)
end

local function go(step)
	local page = pageNow()
	page.step = step
	if step == 3 then readOrder(page) end
	return redraw(true)
end

-- "Next" and "Skip for now", from the step they were drawn on.
function Acts.next(step)
	local page = pageNow()
	if page.step ~= step or step >= 3 then return redraw(false, "changed") end
	if step == 1 and not page.choice then
		toast(W.L["Pick one of the three first"], "warn")
		return false, "choice"
	end
	return go(step + 1)
end

function Acts.back(step)
	if pageNow().step ~= step then return redraw(false, "changed") end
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
	page.sent = true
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
Mod.Item, Mod.Cut, Mod.Button, Mod.Carry = Item, Cut, Button, Carry
Mod.Person, Mod.NameBox, Mod.AddTyped = Person, NameBox, AddTyped
-- [end]

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.ROLE_TEXT = ROLE_TEXT
Mod.classRole = classRole
Mod.addByName = addByName
Mod.indexOf = indexOf
Mod.isWarlock = isWarlock
Mod.offer = offer
Mod.paintPerson = paintPerson
Mod.plainState = plainState
Mod.personRow = personRow
Mod.rosterNotCrew = rosterNotCrew
Mod.saveOrder = saveOrder

-- tests/v3_foundation/controls_test.lua: the buttons and small parts of Theme/Widgets.lua and Theme/Forms.lua as version 3 uses
-- them: a button as data (Offer, SetOff, Say, sure), a switch that goes back, Fit of every part, colours that follow the theme,
-- T.MayMove, soft edges that sleep, sheets that cover the slots and are as tall as what is in them.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local function real(loc, fn)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = 1080 / 1082, "round", "round", 1
	if loc then TL.LF.installCaseModel() end
	local went, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	TL.LF.removeCaseModel()
	if not went then error(err, 0) end
end

-- a player with a bare page over everything; did: what UI.Act was asked, said: the toasts, covers: UI.Cover's calls
local function world(loc)
	local w = T.newWorld()
	if loc then w:setLocale(loc) end
	local c = w:addClient("Contra", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = loc, languageOn = loc ~= nil,
		allowMissing = not T.HAVE_UI })
	T.settle(w)
	c.W.db.helperNudgeOff = true -- (the card about the Helper comes after a while and says that it covers something, too)
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 60, -20)
	page:SetSize(360, 640)
	page:SetFrameStrata("FULLSCREEN_DIALOG")
	local did, said, covers = {}, {}, {}
	c.W.UI.Act = function(mod, name, arg)
		did[#did + 1] = { mod = mod, act = name, arg = arg }
		return c.answer == nil or c.answer
	end
	c.W.UI.Toast = function(text) said[#said + 1] = text end
	c.W.UI.Cover = function(f, on) covers[#covers + 1] = { f, on } end
	return w, c, c.W.Theme, page, did, said, covers
end
local function at(part, page, y) part:ClearAllPoints() part:SetPoint("TOPLEFT", page, "TOPLEFT", 10, -(y or 10)) return part end
local function near(a, b, by) return math.abs(a - b) <= (by or 0.02) end
-- the colour a part is drawn in, whatever its kind
local function colourOf(t)
	t = t.parts and (t.parts.M or t.parts[2] or t.parts[1]) or t[2] or t
	return { t:GetVertexColor() }
end
local function same(t, Th, name)
	local a, r, g, b = colourOf(t), Th.RGB(name)
	return near(a[1], r) and near(a[2], g) and near(a[3], b)
end
-- the same for a fill with a gradient, at its upper end
local function topIs(t, Th, name)
	local g, r, gr, b = T.H.state[t.parts.TL].gradient, Th.RGB(name)
	return g ~= nil and near(g[3].r, r) and near(g[3].g, gr) and near(g[3].b, b)
end

---------------------------------------------------------------------------
-- A button as data
---------------------------------------------------------------------------

test("v3 offer: a pill, a main button, a round button, a list button and a switch each run their act with a copy of the arg", function()
	local w, c, Th, page, did = world()
	local mod = { name = "a screen" }
	local made = { Th.Pill(page, "", "dark"), Th.MainButton(page, "", {}), Th.RoundButton(page, "close", 30, "card"),
		Th.ListButton(page, 300, 56, "", "", "ride") }
	for i, b in ipairs(made) do
		at(b, page, 10 + 60 * i)
		local arg = { key = "a" .. i, price = 5 }
		b:Offer({ label = "Do it", act = "go", arg = arg }, mod)
		arg.key = "somebody else" -- (the screen fills its table again before it draws)
		c:clickOn(b)
		eq(#did, i, "part " .. i)
		eq(did[i].act, "go")
		eq(did[i].mod, mod)
		eq(did[i].arg.key, "a" .. i, "the click carries what was drawn")
		b:Offer(nil)
		ok(not b:IsShown(), "nil hides it")
	end
	T.clean(w)
end)

test("v3 offer: a list button whose offer is the one picked gets the violet edge, and loses it", function()
	local w, c, Th, page = world()
	local b = at(Th.ListButton(page, 300, 56, "", "", "ride"), page)
	b:Offer({ label = "Just me", foot = "Nobody else", act = "pick", on = true })
	ok(b.pickedLine and b.pickedLine.parts.TL:IsShown())
	eq(b.sub:GetText(), "Nobody else")
	b:Offer({ label = "Just me", foot = "Nobody else", act = "pick", on = false })
	ok(not b.pickedLine.parts.TL:IsShown())
	T.clean(w)
end)

test("v3 offer: off looks off, still takes the click, says why and does nothing; inactive goes with it", function()
	local w, c, Th, page, did, said = world()
	local b = at(Th.Pill(page, "", "primary"), page)
	b:Offer({ label = "Share", act = "share", off = "Share after combat", tip = "Tells your party" })
	eq(b.inactive, true)
	ok(same(b.fill, Th, Th.Look("off.solid")), "in the off colours")
	c:clickOn(b)
	eq(#did, 0)
	eq(said[1], "Share after combat")
	b:Offer({ label = "Share", act = "share" })
	eq(b.inactive, false)
	ok(same(b.fill, Th, Th.Look("primary.fill")), "its own colours again")
	c:clickOn(b)
	eq(#did, 1)
	b:SetOff("Not now")
	c:clickOn(b)
	eq(said[2], "Not now")
	b:SetOff(nil)
	c:clickOn(b)
	eq(#did, 2)
	T.clean(w)
end)

test("v3 offer: a click that is someone else's (a slot's) stays theirs, off or not", function()
	local w, c, Th, page, did, said = world()
	local b, slot = at(Th.Pill(page, "", "primary"), page), 0
	b:Offer({ label = "Request" }) -- (no act: the slot brings the click)
	b:SetScript("OnClick", function(self) if not self.inactive then slot = slot + 1 end end)
	c:clickOn(b)
	eq(slot, 1)
	b:SetOff("She has paused")
	c:clickOn(b)
	eq(slot .. " " .. tostring(said[1]), "1 She has paused", "the reason is told")
	b:Offer({ label = "Request" })
	c:clickOn(b)
	eq(slot, 2, "and the click is the slot's still")
	eq(#did, 0)
	eq(#said, 1)
	T.clean(w)
end)

test("v3 offer: sure asks first, forgets the question after four seconds, and when it is offered something else", function()
	local w, c, Th, page, did = world()
	local b = at(Th.Pill(page, "", "danger", 200), page)
	local offer = { label = "Remove", act = "remove", arg = "a", sure = "Sure?" }
	b:Offer(offer)
	c:clickOn(b)
	eq(b.label:GetText(), "Sure?")
	eq(#did, 0)
	for _, gap in ipairs({ 0, 0.15, 0.2 }) do
		w:advance(gap)
		c:clickOn(b)
		eq(#did, 0, "the second half of a double click is no answer")
		eq(b.label:GetText(), "Sure?", "and the question stands")
	end
	w:advance(0.1)
	c:clickOn(b)
	eq(#did, 1)
	eq(b.label:GetText(), "Remove")
	c:clickOn(b)
	w:advance(4.2)
	eq(b.label:GetText(), "Remove", "too late")
	c:clickOn(b)
	eq(#did, 1, "asks again")
	b:Offer({ label = "Remove", act = "remove", arg = "b", sure = "Sure?" })
	eq(b.label:GetText(), "Remove", "another one: no question is open")
	c:clickOn(b)
	w:advance(0.5)
	c:clickOn(b)
	eq(did[2].arg, "b")
	T.clean(w)
end)

test("v3 offer: a click that began on another act does nothing", function()
	local w, c, Th, page, did = world()
	local b = at(Th.Pill(page, "", "dark", 200), page)
	b:Offer({ label = "Buy", act = "buy", arg = "a" })
	local r = H.rect(b)
	c:hold(r.l + 20, r.b + 10, 0.1, "LeftButton", function() b:Offer({ label = "Buy", act = "buy", arg = "b" }) end)
	eq(#did, 0)
	c:clickOn(b)
	eq(did[1].arg, "b")
	T.clean(w)
end)

test("v3 offer: Say shows other words for a time, or until the fight ends, then what the button says by then", function()
	local w, c, Th, page = world()
	local b = at(Th.Pill(page, "Save", "dark", 200), page)
	b:Say("Saved", 1)
	eq(b.label:GetText(), "Saved")
	b:SetLabel("Save again")
	eq(b.label:GetText(), "Saved", "not yet")
	w:advance(1.2)
	eq(b.label:GetText(), "Save again")
	w:enterCombat(c)
	b:Say("After combat", "fight")
	w:advance(5)
	eq(b.label:GetText(), "After combat")
	w:leaveCombat(c)
	w:advance(0.1)
	eq(b.label:GetText(), "Save again")
	b:Say("After combat", "fight")
	eq(b.label:GetText(), "Save again", "no fight: nothing to wait for")
	T.clean(w)
end)

test("v3 offer: a switch turns only when its act says yes", function()
	local w, c, Th, page, did = world()
	local t = at(Th.Toggle(page, false), page)
	t:Offer({ label = "Crew", act = "crew", on = false, arg = { on = true } })
	c.answer = false
	c:clickOn(t)
	eq(#did, 1)
	eq(did[1].arg.on, true)
	eq(t.on, false, "a no: it goes back")
	c.answer = true
	c:clickOn(t)
	eq(t.on, true)
	local old = at(Th.Toggle(page, false, function(on) return on ~= true end), page, 60)
	c:clickOn(old)
	eq(old.on, false, "onChange answered false")
	local broken = at(Th.Toggle(page, false, function() end), page, 110)
	c:clickOn(broken)
	eq(broken.on, true, "no answer is a yes, as ever")
	T.clean(w)
end)

test("v3 offer: a button that is off is quieter than one that is on, its words and its edge, in every theme", function()
	local w, c, Th, page = world()
	local function over(back, r, g, b, a) return { back[1] + (r - back[1]) * a, back[2] + (g - back[2]) * a, back[3] + (b - back[3]) * a } end
	for _, glass in ipairs({ false, true }) do
		Th.GlassWindow(glass)
		for theme in pairs(Th.THEMES) do
			Th.SetTheme(theme)
			local card = { Th.RGB("card") }
			for _, style in ipairs({ "primary", "dark", "danger", "ghost" }) do
				local b = at(Th.Pill(page, "Pause", style, 160, 44), page)
				local what = ("%s in %s%s"):format(style, theme, glass and " on glass" or "")
				-- how far its edge stands out from the card it lies on (0: it has none)
				local function edge()
					local e = b.pillEdge and b.pillEdge.parts.TL
					return e and e:IsShown() and Th.Contrast(over(card, e:GetVertexColor()), card) - 1 or 0
				end
				local on = edge()
				b:SetActive(false)
				ok(edge() <= on * 0.75, ("the edge of %s: %.2f off, %.2f on"):format(what, edge(), on))
				if not glass then
					local words = { b.label:GetTextColor() }
					ok(Th.Contrast(words, over(card, b.fill.rect.parts.M:GetVertexColor())) >= 4.5, "its words can be read: " .. what)
					ok(Th.Contrast(words, card) < Th.Contrast("white", card) * 0.6, "and are clearly quieter than a word that is on: " .. what)
				end
				b:SetActive(true)
				ok(math.abs(edge() - on) < 0.001, "on again: " .. what)
				b:Hide()
			end
		end
	end
	T.clean(w)
end)

test("v3 offer: nothing of the offer before stays: its style, its picked edge, its reason", function()
	local w, c, Th, page, did = world()
	local b = at(Th.Pill(page, "", "dark", 200), page)
	b:Offer({ label = "Leave", act = "leave", style = "danger" })
	eq(b.style, "danger")
	b:Offer({ label = "Share", act = "share" })
	eq(b.style, "dark", "the style it was made with")
	b:SetStyle("violet")
	b:Offer({ label = "Leave", act = "leave", style = "danger" })
	b:Offer({ label = "Share", act = "share" })
	eq(b.style, "violet", "or the one its screen gave it")
	local list = at(Th.ListButton(page, 300, 56, "", "", "ride"), page, 80)
	local function picked() return list.pickedLine ~= nil and list.pickedLine.parts.TL:IsShown() end
	list:Offer({ label = "A", act = "x", on = true })
	ok(picked())
	list:Offer({ label = "B", act = "y" })
	ok(not picked(), "an offer that says nothing about it is not picked")
	list:Offer({ label = "A", act = "x", on = true })
	list:Offer(nil)
	list:Offer({ label = "B", act = "y" })
	ok(not picked(), "nor after none at all")
	list:SetPicked(true)
	list:Offer({ label = "B", act = "z" })
	ok(picked(), "an edge its screen gave it by hand is the screen's")
	-- a switch that was off as an offer is a plain switch again when the offer is gone
	local turned = 0
	local t = at(Th.Toggle(page, false, function() turned = turned + 1 end), page, 160)
	t:Offer({ label = "Crew", act = "crew", on = false, off = "Not now" })
	c:clickOn(t)
	t:Offer(nil)
	t:Show()
	eq(t.inactive, false)
	c:clickOn(t)
	eq(turned .. " " .. #did .. " " .. tostring(t.on), "1 0 true")
	T.clean(w)
end)

test("v3 offer: a button keeps the tooltip it had when the offer brings none, and gets its offer's back after anybody else's", function()
	local w, c, Th, page = world()
	local function tip(b)
		c:hoverOn(page)
		c:hoverOn(b)
		if not b.wuberTipShown then return "none" end
		local all = {}
		for _, fs in ipairs(c.env.WuberTip.shown) do all[#all + 1] = fs:GetText() end
		return table.concat(all, " / ")
	end
	local b = at(Th.Pill(page, "", "dark", 200), page)
	Th.Tip(b, "Share", "Sends the line")
	b:Offer({ label = "Share", act = "share" })
	eq(tip(b), "Share / Sends the line")
	b:Offer({ label = "Share", act = "share", off = "Not now" })
	eq(tip(b), "Share / Not now / Sends the line")
	b:Offer({ label = "Post", act = "share", tip = "Posts it" })
	eq(tip(b), "Post / Posts it")
	Th.Tip(b, "Something", "else")
	b:Offer({ label = "Post", act = "share", tip = "Posts it" })
	eq(tip(b), "Post / Posts it")
	b:Offer(nil)
	b:Show()
	eq(tip(b), "Something / else", "without an offer it is the button's own")
	T.clean(w)
end)

test("v3 offer: a switch and a cross have no words: the question and what they say stand in the tooltip, or in a toast", function()
	local w, c, Th, page, did, said = world()
	local parts = { Th.Toggle(page, false), Th.RoundButton(page, "close", 30, "card") }
	for i, b in ipairs(parts) do
		at(b, page, 60 * i)
		b:Offer({ label = "Leave", act = "leave", arg = i, sure = "Really?", on = false })
		local before = #did
		c:hoverOn(b)
		c:clickOn(b)
		eq(#did, before, "the first click only asks")
		ok(b.wuberTipShown and c.env.WuberTip.shown[1]:GetText() == "Really?", "and the question can be read, part " .. i)
		w:advance(0.5) -- (sooner it would be a double click)
		c:clickOn(b)
		eq(#did, before + 1)
		eq(c.env.WuberTip.shown[1]:GetText(), "Leave", "answered")
		c:clickOn(b)
		w:advance(4.2)
		eq(c.env.WuberTip.shown[1]:GetText(), "Leave", "too late")
		b:Say("Saved", 1)
		eq(c.env.WuberTip.shown[1]:GetText(), "Saved")
		w:advance(1.2)
		eq(c.env.WuberTip.shown[1]:GetText(), "Leave")
		c:hoverOn(page)
		eq(#said, i - 1)
		b:Say("Saved", 1)
		eq(said[i], "Saved", "the mouse is elsewhere: a toast")
		w:advance(1.2)
	end
	-- one that never had an offer says it too, and has its own tooltip afterwards
	local plain = at(Th.Toggle(page, false), page, 200)
	Th.Tip(plain, "Crew", "Shows the crew")
	c:hoverOn(plain)
	plain:Say("Saved", 1)
	eq(c.env.WuberTip.shown[1]:GetText(), "Saved")
	w:advance(1.2)
	eq(c.env.WuberTip.shown[1]:GetText(), "Crew")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The measuring rule
---------------------------------------------------------------------------

local LONG = { enUS = "Summon me", deDE = "Beschwörung anfragen und Gruppe benachrichtigen", ruRU = "Запросить призыв и предупредить группу" }
for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
	test("v3 parts: every part takes the width it is given and grows until no word is cut: " .. loc, function()
		real(loc ~= "enUS" and loc or nil, function()
			local w, c, Th, page = world(loc ~= "enUS" and loc or nil)
			local L, words = c.W.L, LONG[loc]
			local col = Th.Column(page)
			local made = {}
			local function add(name, part, labels) made[#made + 1] = { name = name, part = col:Add(part), labels = labels } return part end
			local pill = Th.Pill(page, "", "dark")
			pill:Offer({ label = words, foot = L["Danger nearby · riders are warned"], act = "x" })
			add("pill", pill, { pill.label, pill.footLine })
			local main = Th.MainButton(page, "", {})
			main:Offer({ label = words .. " · Booty Bay", act = "x" })
			add("main", main, { main.label })
			local list = Th.ListButton(page, 300, 56, words, L["Danger nearby · riders are warned"], "ride")
			add("list button", list, { list.label, list.sub })
			local seg = Th.Segmented(page, { { value = 1, label = L["On the house"] }, { value = 2, label = words }, { value = 3, label = L["Danger nearby"] } }, 1, nil, 300, 32)
			add("segments", seg, { seg.buttons[1].label, seg.buttons[2].label, seg.buttons[3].label })
			local card = Th.AlertCard(page, 300, 80)
			card:SetAlert(words, L["Danger nearby · riders are warned"] .. " " .. words .. " " .. words)
			add("alert", card, { card.head, card.body })
			local chip, badge, tag = Th.Chip(page, words), Th.Badge(page, words, "gold"), Th.Tag(page, words, { icon = "clock" })
			local row = col:Row({ chip, badge, tag }, { breaks = true })
			for _, one in ipairs({ chip, badge, tag }) do made[#made + 1] = { name = "small part", part = one, labels = { one.label }, narrow = true } end
			local rows = Th.RowGroup(page, 300)
			local r1 = rows:Row({ icon = "ride", title = words, sub = L["Danger nearby · riders are warned"], right = "switch", on = true, onChange = function() end })
			add("rows", rows, { r1.title, r1.sub })
			local s = Th.Slider(page, 300, { min = 0, max = 10, step = 1, value = 3, format = function(v) return v .. " " .. words end })
			local slider = add("slider", s.holder, {})
			local field, bar = add("field", Th.Field(page, 300, 34, { placeholder = "x" }), {}), add("bar", Th.Bar(page, 300, 8), {})
			local bad = {}
			for _, width in ipairs({ 360, 220, 520, 360 }) do
				page:SetSize(width, 2000)
				col:Layout(width)
				for i, one in ipairs(made) do
					local box = H.rect(one.part)
					if not one.narrow and not near(box.w, width - 36, 0.6) then bad[#bad + 1] = ("%s is %.1f wide in %d"):format(one.name, box.w, width - 36) end
					if one.narrow and box.w > width - 36 + 0.6 then bad[#bad + 1] = ("%s sticks out: %.1f in %d"):format(one.name, box.w, width - 36) end
					for _, fs in ipairs(one.labels) do
						local r = H.rect(fs)
						-- (a settings row keeps its switch beside its words: at 184 wide its longest word has 60)
						if fs:IsTruncated() and not (one.name == "rows" and width < 300) then bad[#bad + 1] = ("%s cut at %d: %s"):format(one.name, width, fs:GetText()) end
						if r.b < box.b - 0.6 or r.b + r.h > box.b + box.h + 0.6 or r.l < box.l - 0.6 or r.l + r.w > box.l + box.w + 0.6 then
							bad[#bad + 1] = ("%s: its words leave it at %d: %s (%.1f,%.1f %.1fx%.1f in %.1f,%.1f %.1fx%.1f)"):format(one.name, width, fs:GetText(), r.l, r.b, r.w, r.h, box.l, box.b, box.w, box.h)
						end
					end
					for k = i + 1, #made do
						local b = H.rect(made[k].part)
						if math.min(box.b + box.h, b.b + b.h) - math.max(box.b, b.b) > 0.6 and math.min(box.l + box.w, b.l + b.w) - math.max(box.l, b.l) > 0.6 then
							bad[#bad + 1] = ("%s lies over %s at %d"):format(one.name, made[k].name, width)
						end
					end
				end
			end
			eq(#bad, 0, table.concat(bad, "\n  "))
			ok(row and slider and field and bar)
			T.clean(w)
		end)
	end)
end

-- a button's words are another text for a while: the question of its offer, "After combat". Where it stands in a column nobody
-- lays the page out again for that
for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU" }) do
	test("v3 parts: the question and what a button says are whole in a column, and the button does not move for the question: " .. loc, function()
		real(loc ~= "enUS" and loc or nil, function()
			local w, c, Th, page, did = world(loc ~= "enUS" and loc or nil)
			local L = c.W.L
			local col = Th.Column(page)
			local leave, share, wide, list = Th.Pill(page, "", "dark"), Th.Pill(page, "", "dark"), Th.Pill(page, "", "dark"), Th.ListButton(page, 300, 56, "", "", "ride")
			col:Row({ leave, share })
			col:Add(wide)
			col:Add(list)
			local under = col:Add(Th.Text(col.body, "body", "white", "LEFT"))
			under:SetText("Under them")
			for _, width in ipairs({ 360, 200 }) do
				page:SetWidth(width)
				local where = " at " .. width
				leave:Offer({ label = L["Leave"], act = "leave", sure = L["Click again to leave"] })
				share:Offer({ label = L["Share"], act = "share" })
				wide:Offer({ label = L["Leave"], act = "leave", sure = L["Click again to leave"] .. " · " .. L["Click again to leave"] })
				list:Offer({ label = L["Leave"], foot = L["Saved"], act = "leave", sure = L["Click again to leave"] .. " · " .. L["Click again to leave"] })
				col:Layout(width)
				local function whole(b, words, when)
					eq(b.label:GetText(), words, when .. where)
					ok(not b.label:IsTruncated(), "cut: " .. words .. ", " .. when .. where)
					local px = select(2, b.label:GetFont())
					local r, box = H.rect(b.label), H.rect(b)
					ok(r.b >= box.b - 0.6 and r.b + r.h <= box.b + box.h + 0.6 and r.l >= box.l - 0.6 and r.l + r.w <= box.l + box.w + 0.6,
						("outside its button: %s, %s%s"):format(words, when, where))
					ok(box.l + box.w <= H.rect(page).l + width + 0.6, "the button is on the page: " .. when .. where)
					local below = H.rect(under)
					ok(below.b + below.h <= box.b + 0.6, "nothing lies under it: " .. when .. where)
					return px
				end
				for _, b in ipairs({ leave, wide, list }) do
					local before, n, px = H.rect(b), #did, whole(b, L["Leave"], "at rest")
					c:clickOn(b)
					local asked = whole(b, b.wuberOffer.sure, "asked")
					-- (a pill has four lines at most: twice the question at 200 wide needs five in French, and is drawn a little smaller)
					if b ~= wide or width > 200 then eq(asked, px, "in its own size" .. where) end
					local r = H.rect(b)
					ok(near(r.l, before.l, 0.1) and near(r.b, before.b, 0.1) and near(r.w, before.w, 0.1) and near(r.h, before.h, 0.1),
						"the second click finds it where the first one did" .. where)
					w:advance(0.5) -- (sooner it would be a double click)
					c:clickOn(b)
					eq(#did, n + 1)
				end
				local before = H.rect(share)
				share:Say(L["Click again to leave"], 2)
				whole(share, L["Click again to leave"], "said")
				share:Say(L["After combat"], 2)
				whole(share, L["After combat"], "said again")
				w:advance(2.2)
				whole(share, L["Share"], "its own words")
				ok(near(H.rect(share).w, before.w, 0.1), "and its own width" .. where)
			end
			T.clean(w)
		end)
	end)
end

test("v3 parts: a second Fit with nothing changed sets nothing; other words, the look and the size of the window do", function()
	real(nil, function()
		local w, c, Th, page = world()
		local b = at(Th.Pill(page, "Summon me and tell the whole group about it", "dark"), page)
		local tall = b:Fit(160)
		ok(tall > 44, "it grew: " .. tall)
		local n = 0
		for _, name in ipairs({ "SetWidth", "SetHeight", "SetSize" }) do
			local set = b[name]
			b[name] = function(...) n = n + 1 return set(...) end
		end
		eq(b:Fit(160), tall)
		eq(n, 0, "nothing was set")
		b:SetLabel("Request")
		eq(b:Fit(160), 44, "one line, its own height")
		ok(n > 0)
		b:Offer({ label = "Request", foot = "a small line under it", act = "x" })
		ok(b:Fit(160) >= 40)
		ok(H.rect(b.footLine).b >= H.rect(b).b and H.rect(b.label).b > H.rect(b.footLine).b, "the small line is under the words, inside the pill")
		T.clean(w)
	end)
end)

test("v3 parts: a field cuts at the most bytes the game takes, after a whole letter", function()
	local w, c, Th, page = world()
	local typed
	local f = at(Th.Field(page, 300, 34, { maxBytes = 9, onChange = function(v) typed = v end }), page)
	c:type(f.edit, "Grüße äöü")
	eq(f:Text(), "Grüße ", "9 bytes would end in the middle of a letter")
	eq(typed, "Grüße ")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Colours, motion, soft edges
---------------------------------------------------------------------------

test("v3 parts: the soft shadow under a tall card of glass is even: no paler place in its middle", function()
	local w, c, Th, page = world()
	Th.GlassWindow(true)
	Th.SetLook("glass")
	ok(Th.HasArt(), "with the new pictures")
	local card = at(Th.Card(page, 300, 500, { kind = "float" }), page)
	w:advance(0.1)
	local p = card.surface.shadow.parts
	ok(p.M and p.M:IsShown(), "the shadow has a middle")
	local m, tl, foot = H.rect(p.M), H.rect(p.TL), H.rect(p.BR)
	ok(m.w > 50 and m.h > 200, "as wide and as tall as the corners leave it: " .. m.w .. " x " .. m.h)
	ok(near(m.l, tl.l + tl.w, 1) and near(m.b, foot.b + foot.h, 1), "it begins where they end")
	local co = H.state[p.M].texCoord
	eq(co[1], co[2], "one place of the picture, stretched") eq(co[3], co[4])
	eq(co[1], H.state[p.T].texCoord[1], "the place where the sides end") eq(co[3], H.state[p.L].texCoord[3])
	for i, v2 in ipairs({ p.M:GetVertexColor() }) do ok(near(v2, select(i, p.TL:GetVertexColor())), "in the shadow's own colour") end
	T.clean(w)
end)

test("v3 parts: in a light theme a list's soft edge on glass draws no band across its card, over snow nor at night", function()
	local w, c, Th, page = world()
	Th.GlassWindow(true)
	local seen, over = {}, function(under, r, g, b, a) return { under[1] + (r - under[1]) * a, under[2] + (g - under[2]) * a, under[3] + (b - under[3]) * a } end
	local card = c.env.CreateFrame("Frame", nil, page)
	card:SetPoint("TOPLEFT", page, "TOPLEFT", 10, -10)
	card:SetSize(300, 300)
	Th.Surface(card, "plain")
	local on, bare = Th.Scroll(c.env.CreateFrame("Frame", nil, card)), Th.Scroll(page)
	for name, s in pairs({ card = on, bare = bare }) do
		s.edgeFade.bottom.SetGradient = function(_, _, low) seen[name] = low end
	end
	local glassOf, cardOf = {}, {}
	for _, theme in ipairs({ "daylight", "daylight_deluxe", "parchment", "rose" }) do
		for look in pairs(Th.LOOKS) do
			Th.SetTheme(theme)
			Th.SetLook(look)
			w:advance(0.1)
			local low = Th.Look("win.low")
			for world, k in pairs({ snow = 1, night = 0.02 }) do
				local glass = over({ k, k, k }, low[1], low[2], low[3], low[4] or 1)
				local r, g, b = Th.RGB(Th.Look("plain.low") or Th.Look("plain.fill"))
				glassOf[1], cardOf[1] = glass, over(glass, r, g, b, Th.Look("plain.alpha"))
				for name, under in pairs({ card = cardOf[1], bare = glassOf[1] }) do
					local e = seen[name]
					local band, off = over(under, e.r, e.g, e.b, e.a), 0
					for i = 1, 3 do off = math.max(off, math.abs(band[i] - under[i]) * 255) end
					ok(off <= (name == "card" and 9 or 22) and (world == "night" or off <= 6),
						("%s, %s, %s, %s: the edge is %.1f of 255 off what is behind it"):format(theme, look, world, name, off))
				end
			end
		end
	end
	T.clean(w)
end)

test("v3 parts: once the window is glass, sheets and the older cards are drawn as the look's kinds; before that as ever", function()
	local w, c, Th, page = world()
	local function corner(s) return s.parts.TL:GetWidth() end
	local sheet, alone = Th.Sheet(page, 300, "Sheet"), Th.SheetCard(page, 300, 200, "Alone")
	local group, card, mine = Th.RowGroup(page, 300), Th.Card(page, 300, 60), Th.RowGroup(page, 300, { colour = "raised" })
	Th.FlatCard(card)
	-- how solid a list's soft edge gets: the most of the gradient it was given
	local bare, named = Th.Scroll(page), Th.Scroll(page, { colour = "panel" }) -- (one says what it lies on)
	local most = {}
	for name, t in pairs({ foot = bare.edgeFade.bottom, head = bare.edgeFade.top, named = named.edgeFade.bottom }) do
		t.SetGradient = function(_, _, low, high) most[name] = math.max(low.a, high.a) end
	end
	local console = Th.FlatCard(Th.Card(page, 300, 60), nil, { surface = "panel", alpha = 0 })
	local function older(when)
		eq(sheet.card.bg.colour, "panel", when .. ": the sheet") eq(corner(sheet.card.bg), 14, when .. ": its corner")
		eq(alone.card.bg.colour, "panel", when .. ": the card that stands alone")
		eq(group.bg.colour, "card", when .. ": a group of rows")
		eq(card.bg.colour, "panel", when .. ": a flat card") eq(card.edge.colour, "line", when .. ": its edge")
		eq(card.flatColour, "panel", when .. ": where a hover goes back to")
		ok(sheet.card.bg.parts.TL:IsShown(), when .. ": the sheet's fill shows")
	end
	older("no glass")
	eq(sheet.card.surface, nil, "nothing more is made for it")
	local flat = sheet.card.bg
	Th.GlassWindow(true)
	-- (the new pictures cut a corner on a whole screen pixel: the look's corner to the nearest one)
	local function cornerIs(s, name, what)
		local k = Th.PixelScale(page)
		eq(math.floor(corner(s) * k + 0.001), math.floor(Th.Look(name) * k + 0.5), what)
	end
	cornerIs(sheet.card.bg, "sheet.radius", "glass: the sheet has the window's own corner")
	ok(topIs(sheet.card.bg, Th, Th.Look("sheet.fill")), "glass: and the look's colour")
	ok(not flat.parts.TL:IsShown(), "glass: the older fill is gone")
	ok(sheet.card.surface.edge.parts.TL:IsShown(), "glass: the line round it")
	cornerIs(alone.card.bg, "float.radius", "glass: a card that stands alone floats")
	eq(most.foot, 0.5, "glass: a list's soft edge is a shade the glass shows through")
	ok(most.head < most.foot, "a lighter one under the header, where it would draw a line")
	eq(most.named, 1, "a list whose maker says what it lies on fades into that")
	ok(alone.card.surface.shadow, "glass: with its shadow")
	eq(group.bg.colour, Th.Look("plain.fill"), "glass: a group of rows") eq(group.bg.alpha, Th.Look("plain.alpha"))
	eq(card.bg.colour, Th.Look("plain.fill"), "glass: a flat card") eq(card.edge.colour, Th.Look("plain.border"), "glass: its edge")
	eq(card.flatAlpha, Th.Look("plain.alpha"), "glass: where a hover goes back to")
	eq(mine.bg.colour, "raised", "a colour the caller named stays") eq(console.bg.alpha, 0, "and so does its strength")
	Th.SetTheme("daylight")
	ok(topIs(sheet.card.bg, Th, Th.Look("sheet.fill")), "glass, another theme")
	local late = Th.Sheet(page, 300, "Late")
	cornerIs(late.card.bg, "sheet.radius", "one built under glass")
	Th.GlassWindow(false)
	older("glass off again")
	eq(most.foot, 1, "and a list fades into its page again")
	ok(not sheet.card.surface.edge.parts.TL:IsShown(), "and the line is gone")
	T.clean(w)
end)

-- (3.0.0) a cut "Y" of the page's next heading stood in the corner of a sheet, and the whole heading showed faintly through it
test("v3 parts: on glass nothing of the page shows through a sheet nor beside its round corners, in every look and theme", function()
	local w, c, Th, page = world()
	local sheet, head = Th.Sheet(page, 300, "Sheet"), Th.Sheet(page, 300, "Whole", { head = 40 })
	sheet:Open()
	eq(sheet.card.bed, nil, "no glass: nothing more is made") eq(sheet.card.corners, nil)
	Th.GlassWindow(true)
	sheet:Open() head:Open()
	for _, look in ipairs({ "mix", "phone", "glass", "slab" }) do
		Th.SetLook(look)
		for _, theme in ipairs({ "daylight", "classic" }) do
			Th.SetTheme(theme)
			local where = look .. ", " .. theme .. ": "
			local card = sheet.card
			ok(card.corners and card.corners:IsShown(), where .. "the two corners are filled")
			eq(colourOf(card.corners)[4], 1, where .. "and nothing shows through there")
			ok(near(card.corners:GetHeight(), Th.Look("sheet.radius")), where .. "as high as the round corner")
			ok(near(card.corners:GetBottom(), card:GetBottom()) and near(card.corners:GetWidth(), card:GetWidth()), where .. "at the sheet's foot")
			if Th.Look("sheet.alpha") < 1 then
				ok(card.bed and card.bed.parts.TL:IsShown(), where .. "its own colour lies whole under the fill")
			end
			ok(not (head.card.corners and head.card.corners:IsShown()), where .. "a sheet over the whole window has the window's corners")
		end
	end
	T.clean(w)
end)

test("v3 parts: another theme repaints the badge, the alert card's ring, a row's disc and a switch", function()
	local w, c, Th, page = world()
	local badge, card = Th.Badge(page, "Founder", "gold"), Th.AlertCard(page, 300, 80)
	local group = Th.RowGroup(page, 300)
	local row = group:Row({ icon = "ride", title = "One" })
	Th.SetTheme("daylight")
	ok(same(card.ring, Th, "red"), "the ring")
	ok(same(card.bg, Th, Th.Look("alert.fill")), "the alert's fill")
	ok(same(row.disc, Th, "accent") and near(colourOf(row.disc)[4], 0.18), "the disc, as light as it was")
	ok(same(badge.edge or badge.fill, Th, "gold"), "the badge")
	Th.SetTheme("classic")
	ok(same(card.ring, Th, "red") and same(row.disc, Th, "accent"), "and back")
	T.clean(w)
end)

test("v3 parts: T.MayMove counts the setting, Reduce motion, a fight and whether the frame is on screen", function()
	local w, c, Th, page = world()
	c.W.db.fx = "full"
	eq(Th.MayMove(page), "full")
	c.W.db.fx = "light"
	eq(Th.MayMove(page), "calm")
	eq(Th.MayMove(), "calm")
	page:Hide()
	eq(Th.MayMove(page), "off", "nobody sees it")
	page:Show()
	w:enterCombat(c)
	eq(Th.MayMove(page), "off", "a fight")
	w:leaveCombat(c)
	eq(Th.MayMove(page), "calm")
	c.W.db.fx = "off"
	eq(Th.MayMove(page), "off")
	T.clean(w)
end)

test("v3 parts: soft edges without managed sleep by themselves, and wake when the list moves", function()
	local w, c, Th, page = world()
	local view = c.env.CreateFrame("Frame", nil, page)
	view:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	view:SetSize(300, 200)
	local content = c.env.CreateFrame("Frame", nil, view)
	content:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
	content:SetSize(300, 600)
	for i = 1, 6 do
		local kid = c.env.CreateFrame("Frame", nil, content)
		kid:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -100 * (i - 1))
		kid:SetSize(300, 90)
	end
	local fd = Th.EdgeFade(view, { content = content })
	w:advance(1)
	ok(not fd.holder:GetScript("OnUpdate"), "asleep")
	ok(fd.bottom:IsShown(), "there is more below")
	content:ClearAllPoints()
	content:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 400)
	w:advance(1)
	ok(not fd.bottom:IsShown() and fd.top:IsShown(), "it woke, looked and drew the other edge")
	ok(not fd.holder:GetScript("OnUpdate"), "and sleeps again")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Sheets
---------------------------------------------------------------------------

test("v3 sheet: made without a height it is as tall as what is in it, and scrolls when the page is too low", function()
	real(nil, function()
		local w, c, Th, page = world()
		local sh = Th.Sheet(page, nil, "A title")
		local col = sh.column
		local a = col:Add(Th.Text(col.body, "body", "white", "LEFT"))
		a:SetText("One line")
		sh:MainButton("Fine", function() end)
		sh:Open()
		w:advance(1)
		local low = sh.card:GetHeight()
		ok(low > 100 and low < 240, "as tall as its words and its button: " .. low)
		ok(H.rect(a).b > H.rect(sh.card.mainBtn).b + H.rect(sh.card.mainBtn).h, "the words stand over the button")
		ok(H.rect(a).b + H.rect(a).h < H.rect(sh.title).b, "and under the title")
		a:SetText(("Many words about it. "):rep(20))
		col:Layout()
		ok(sh.card:GetHeight() > low + 40, "it grows with them")
		eq(col.scroll.max, 0)
		a:SetText(("Many words about it. "):rep(150))
		col:Layout()
		ok(sh.card:GetHeight() <= 640 - 40 + 0.5, "never over the page: " .. sh.card:GetHeight())
		ok(col.scroll.max > 0, "it scrolls")
		sh:Close(true)
		T.clean(w)
	end)
end)

test("v3 sheet: it covers the slots while it is in sight, and says who closed it", function()
	local w, c, Th, page, _, _, covers = world()
	local sh = Th.Sheet(page, 300, "A title")
	local who = {}
	sh.onClose = function(byPlayer) who[#who + 1] = tostring(byPlayer) end
	sh:Open()
	eq(#covers, 1)
	ok(covers[1][1] == sh and covers[1][2] == true)
	w:advance(1)
	page:Hide()
	eq(covers[2][2], false, "its page went: it covers nothing")
	page:Show()
	eq(covers[3][2], true, "it came back with the page")
	eq(#who, 0, "that was no close")
	sh:Close()
	w:advance(1)
	eq(who[1], "false", "Wuber closed it")
	eq(covers[#covers][2], false)
	sh:Open()
	w:advance(1)
	c:clickOn(sh.close)
	w:advance(1)
	eq(who[2], "true", "the x")
	eq(covers[#covers][2], false)
	sh:Open()
	w:advance(1)
	sh:Hide()
	eq(who[3], "true", "Escape")
	eq(covers[#covers][2], false)
	eq(#who, 3)
	eq(#covers % 2, 0, "each on has its off")
	T.clean(w)
end)

test("v3 sheet: a card of its own does the same, also when it closes at once, and is as tall as what is in it", function()
	local w, c, Th, page, _, _, covers = world()
	local card = Th.SheetCard(c.env.UIParent, 300, nil, "A title")
	card:SetPoint("CENTER", c.env.UIParent, "CENTER", 0, 0)
	card:SetFrameStrata("FULLSCREEN_DIALOG")
	local who, tall = {}, nil
	card.onClose = function(byPlayer) who[#who + 1] = tostring(byPlayer) end
	card.onSize = function(h) tall = h end
	local box = c.env.CreateFrame("Frame", nil, card.column.body)
	box:SetSize(10, 150)
	card.column:Add(box)
	card:Open()
	w:advance(1)
	ok(card:GetHeight() > 150 and near(card:GetHeight(), tall, 0.6), "its height is told: " .. tostring(tall))
	card:Close(true)
	eq(who[1], "false", "closed at once is closed too")
	eq(covers[#covers][2], false)
	card:Open()
	w:advance(1)
	c:clickOn(card.close)
	w:advance(1)
	eq(who[2], "true")
	eq(#covers, 4)
	T.clean(w)
end)

test("v3 sheet: a title, a line under it, a main button or a link that comes after Open finds its room, on both kinds", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE")
		page:SetSize(320, 640)
		local card = Th.SheetCard(c.env.UIParent, 320, nil, "Titel")
		card:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 460, -20)
		card:SetFrameStrata("FULLSCREEN_DIALOG")
		for i, sh in ipairs({ Th.Sheet(page, nil, "Titel"), card }) do
			local col = sh.column
			local a, b = col:Add(Th.Pill(col.body, "Eins", "dark")), col:Add(Th.Pill(col.body, "Zwei", "dark"))
			local f = col:Foot(Th.Text(col.foot, "caption", "muted", "LEFT"))
			f:SetText("Unten")
			sh:Open()
			w:advance(1)
			local function stands(when)
				when = when .. ", kind " .. i
				local top, first = H.rect(sh.sub:GetText() and sh.sub:GetText() ~= "" and sh.sub or sh.title), H.rect(a)
				ok(first.b + first.h <= top.b + 0.6, ("the title is free: %s (%.1f / %.1f)"):format(when, first.b + first.h, top.b))
				eq(col.scroll.max, 0, "all of it is in view: " .. when)
				local low = H.rect(f).b
				ok(H.rect(b).b >= low + H.rect(f).h - 0.6, "its foot is under its parts: " .. when)
				for _, one in ipairs({ sh.card.mainBtn or false, sh.card.linkBtn or false }) do
					if one then ok(H.rect(one).b + H.rect(one).h <= low + 0.6, "and its buttons under that: " .. when) end
				end
				ok(H.rect(sh.card).h <= 640 - 40 + 0.5)
				return H.rect(sh.card).h
			end
			local h = stands("as opened")
			sh:SetTitle("Beschwörung nach Beutebucht jetzt gleich anfragen", "bis zu 60 Silber")
			local h2 = stands("another title")
			ok(h2 > h + 10, "the sheet grew")
			sh:MainButton("Senden", function() end)
			local h3 = stands("a main button")
			ok(h3 > h2 + 40)
			sh:Link("Später", function() end)
			ok(stands("a link") > h3 + 10)
			sh:SetTitle("Titel")
			ok(stands("a short title again") < h3 + 30.5)
			sh:Close(true)
		end
		-- a sheet with a height of its own keeps it
		local typed = Th.Sheet(page, 300, "Titel")
		typed:Open()
		typed:SetTitle("Titel", "Zeile")
		typed:MainButton("Senden", function() end)
		eq(typed.card:GetHeight(), 300)
		T.clean(w)
	end)
end)

test("v3 sheet: a main button and a link given as offers keep their tooltip and their reason at every redraw", function()
	local w, c, Th, page, did, said = world()
	local sh = Th.Sheet(page, nil, "A title")
	sh:Open()
	w:advance(1)
	local function tip(b)
		c:hoverOn(sh.title)
		c:hoverOn(b)
		local all = {}
		for _, fs in ipairs(b.wuberTipShown and c.env.WuberTip.shown or {}) do all[#all + 1] = fs:GetText() end
		return table.concat(all, " / ")
	end
	for i = 1, 3 do
		local off = i == 3 and "Not now" or nil
		sh:MainButton(""):Offer({ label = "Send", act = "send", tip = "It sends", off = off })
		sh:Link(""):Offer({ label = "Later", act = "later", tip = "Another day" })
		eq(tip(sh.card.mainBtn), i == 3 and "Send / Not now / It sends" or "Send / It sends", "redraw " .. i)
		eq(tip(sh.card.linkBtn), "Later / Another day", "redraw " .. i)
		eq(sh.card.mainBtn.label:GetText(), "Send")
		c:clickOn(sh.card.mainBtn)
	end
	eq(#did, 2)
	eq(said[1], "Not now")
	sh:MainButton("Fine", function() did[#did + 1] = { act = "fine" } end, "The older way")
	eq(tip(sh.card.mainBtn), "Fine / The older way", "words, a click and a tooltip given by hand still win")
	T.clean(w)
end)

test("v3 sheet: one that closes while its page goes away is gone when the page comes back", function()
	local w, c, Th, page, _, _, covers = world()
	for _, kind in ipairs({ "sheet", "card" }) do
		local s = kind == "sheet" and Th.Sheet(page, 300, "A title") or Th.SheetCard(page, 300, 200, "A title")
		if kind == "card" then s:SetPoint("CENTER", page, "CENTER", 0, 0) end
		for _, first in ipairs({ "close", "hide" }) do
			local when = kind .. ", first " .. first
			s:Open()
			w:advance(1)
			if first == "close" then s:Close() page:Hide() else page:Hide() s:Close() end
			w:advance(30)
			page:Show()
			ok(not s:IsShown(), "it does not come back: " .. when)
			eq(covers[#covers][2], false, "and covers nothing: " .. when)
			s:Open()
			w:advance(1)
			ok(s:IsVisible() and near(s:GetAlpha(), 1), "and opens again whole: " .. when)
			eq(covers[#covers][2], true, when)
			s:Close(true)
		end
	end
	T.clean(w)
end)

test("v3 sheet: a caller that sets its own OnShow and OnHide takes neither the cover nor the close away", function()
	local w, c, Th, page, _, _, covers = world()
	for _, kind in ipairs({ "sheet", "card" }) do
		local s = kind == "sheet" and Th.Sheet(page, 300, "A title") or Th.SheetCard(page, 300, 200, "A title")
		if kind == "card" then s:SetPoint("CENTER", page, "CENTER", 0, 0) end
		local who, theirs = {}, 0
		s.onClose = function(byPlayer) who[#who + 1] = tostring(byPlayer) end
		s:SetScript("OnShow", function() theirs = theirs + 1 end)
		s:SetScript("OnHide", function() theirs = theirs + 1 end)
		for n = 1, 2 do
			local from = #covers
			s:Open()
			w:advance(1)
			eq(#covers, from + 1, kind .. ", opened " .. n)
			ok(covers[#covers][1] == s and covers[#covers][2] == true)
			page:Hide()
			eq(covers[#covers][2], false, kind .. ": its page went")
			page:Show()
			eq(covers[#covers][2], true, kind .. ": and came back")
			if n == 1 then s:Close() else s:Hide() end
			w:advance(1)
			eq(covers[#covers][2], false, kind .. ", closed " .. n)
		end
		eq(table.concat(who, " "), "false true", kind .. ": Wuber closed it, then Escape")
		eq(theirs, 8, "their scripts ran as ever")
	end
	T.clean(w)
end)

test("v3 controls: after a text refresh the choices and a slider are measured again, and moved only when their words ask for other room", function()
	local w, _, Th, page = world()
	local s = at(Th.Segmented(page, { { value = 1, label = "All" }, { value = 2, label = "Fares only" }, { value = 3, label = "None" } }, 1, nil, 300, 32), page)
	local d = Th.Slider(page, 300, { min = 0, max = 10, step = 1, value = 3 })
	at(d.holder, page, 100)
	s:Fit(300)
	d:Fit(300)
	local moved = 0
	for _, f in ipairs({ s.buttons[1], s.buttons[2], s.buttons[3], d, d.track }) do
		for _, name in ipairs({ "SetPoint", "SetWidth", "SetHeight" }) do
			local was = f[name]
			f[name] = function(...) moved = moved + 1 return was(...) end
		end
	end
	Th.textEpoch = Th.textEpoch + 1
	eq(s:Fit(300), 32, "as tall as it was")
	eq(d:Fit(300), 24)
	eq(moved, 0, "the same words in the same room: nothing is moved")
	s.buttons[2].label:SetText("Fares and tips only, please")
	s:Fit(300)
	ok(moved > 0 and s.stacked == (H.rect(s.buttons[3]).b < H.rect(s.buttons[2]).b - 1), "longer words: placed anew")
	moved = 0
	s:Fit(420)
	d:Fit(420)
	ok(moved > 0 and near(H.rect(s).w, 420) and near(H.rect(d).w + 4 + H.rect(d.label).w, 420, 1), "another width: placed anew")
	T.clean(w)
end)

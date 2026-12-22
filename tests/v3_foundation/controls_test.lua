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
		c:click(b)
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
	ok(same(b.fill, Th, Th.Look("off.fill")), "in the off colours")
	c:click(b)
	eq(#did, 0)
	eq(said[1], "Share after combat")
	b:Offer({ label = "Share", act = "share" })
	eq(b.inactive, false)
	ok(same(b.fill, Th, Th.Look("primary.fill")), "its own colours again")
	c:click(b)
	eq(#did, 1)
	b:SetOff("Not now")
	c:click(b)
	eq(said[2], "Not now")
	b:SetOff(nil)
	c:click(b)
	eq(#did, 2)
	T.clean(w)
end)

test("v3 offer: a click that is someone else's (a slot's) stays theirs, off or not", function()
	local w, c, Th, page, did, said = world()
	local b, slot = at(Th.Pill(page, "", "primary"), page), 0
	b:Offer({ label = "Request" }) -- (no act: the slot brings the click)
	b:SetScript("OnClick", function(self) if not self.inactive then slot = slot + 1 end end)
	c:click(b)
	eq(slot, 1)
	b:SetOff("She has paused")
	c:click(b)
	eq(slot .. " " .. tostring(said[1]), "1 She has paused", "the reason is told")
	b:Offer({ label = "Request" })
	c:click(b)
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
	c:click(b)
	eq(b.label:GetText(), "Sure?")
	eq(#did, 0)
	c:click(b)
	eq(#did, 1)
	eq(b.label:GetText(), "Remove")
	c:click(b)
	w:advance(4.2)
	eq(b.label:GetText(), "Remove", "too late")
	c:click(b)
	eq(#did, 1, "asks again")
	b:Offer({ label = "Remove", act = "remove", arg = "b", sure = "Sure?" })
	eq(b.label:GetText(), "Remove", "another one: no question is open")
	c:click(b)
	c:click(b)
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
	c:click(b)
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
	c:click(t)
	eq(#did, 1)
	eq(did[1].arg.on, true)
	eq(t.on, false, "a no: it goes back")
	c.answer = true
	c:click(t)
	eq(t.on, true)
	local old = at(Th.Toggle(page, false, function(on) return on ~= true end), page, 60)
	c:click(old)
	eq(old.on, false, "onChange answered false")
	local broken = at(Th.Toggle(page, false, function() end), page, 110)
	c:click(broken)
	eq(broken.on, true, "no answer is a yes, as ever")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The measuring rule
---------------------------------------------------------------------------

local LONG = { enUS = "Request summon", deDE = "Beschwörung anfragen und Gruppe benachrichtigen", ruRU = "Запросить призыв и предупредить группу" }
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

test("v3 parts: a second Fit with nothing changed sets nothing; other words, the look and the size of the window do", function()
	real(nil, function()
		local w, c, Th, page = world()
		local b = at(Th.Pill(page, "Request summon and tell the whole group about it", "dark"), page)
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

test("v3 parts: once the window is glass, sheets and the older cards are drawn as the look's kinds; before that as ever", function()
	local w, c, Th, page = world()
	local function corner(s) return s.parts.TL:GetWidth() end
	local sheet, alone = Th.Sheet(page, 300, "Sheet"), Th.SheetCard(page, 300, 200, "Alone")
	local group, card, mine = Th.RowGroup(page, 300), Th.Card(page, 300, 60), Th.RowGroup(page, 300, { colour = "raised" })
	Th.FlatCard(card)
	-- how solid a list's soft edge gets: the most of the gradient it was given
	local list, most = Th.Scroll(page, { colour = "panel" }), nil
	list.edgeFade.bottom.SetGradient = function(_, _, low, high) most = math.max(low.a, high.a) end
	local function edgeAt() return most end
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
	eq(corner(sheet.card.bg), Th.Look("sheet.radius"), "glass: the sheet has the window's own corner")
	ok(same(sheet.card.bg, Th, Th.Look("sheet.fill")), "glass: and the look's colour")
	ok(not flat.parts.TL:IsShown(), "glass: the older fill is gone")
	ok(sheet.card.surface.edge.parts.TL:IsShown(), "glass: the line round it")
	eq(corner(alone.card.bg), Th.Look("float.radius"), "glass: a card that stands alone floats")
	eq(edgeAt(), 0.5, "glass: a list's soft edge is a shade the glass shows through")
	ok(alone.card.surface.shadow, "glass: with its shadow")
	eq(group.bg.colour, Th.Look("plain.fill"), "glass: a group of rows") eq(group.bg.alpha, Th.Look("plain.alpha"))
	eq(card.bg.colour, Th.Look("plain.fill"), "glass: a flat card") eq(card.edge.colour, Th.Look("plain.border"), "glass: its edge")
	eq(card.flatAlpha, Th.Look("plain.alpha"), "glass: where a hover goes back to")
	eq(mine.bg.colour, "raised", "a colour the caller named stays") eq(console.bg.alpha, 0, "and so does its strength")
	Th.SetTheme("daylight")
	ok(same(sheet.card.bg, Th, Th.Look("sheet.fill")), "glass, another theme")
	local late = Th.Sheet(page, 300, "Late")
	eq(corner(late.card.bg), Th.Look("sheet.radius"), "one built under glass")
	Th.GlassWindow(false)
	older("glass off again")
	eq(edgeAt(), 1, "and a list fades into its page again")
	ok(not sheet.card.surface.edge.parts.TL:IsShown(), "and the line is gone")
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
	c:click(sh.close)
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
	c:click(card.close)
	w:advance(1)
	eq(who[2], "true")
	eq(#covers, 4)
	T.clean(w)
end)

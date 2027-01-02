-- tests/v3_foundation/controls_list_test.lua: T.ItemRow and T.List (Theme/Forms.lua). One full driver row (a gold card, Danger, GLOW UP, a
-- medal, the founder's mark, a long name, a price, the heart, a button) in English, German and Russian with the real fonts'
-- widths: no cut word, nothing over anything else. A list whose order changes, a row that is used again, the place that is
-- kept, the "more" line, and nothing that runs while it stands still.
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

local function world(loc, width, height)
	local w = T.newWorld()
	if loc then w:setLocale(loc) end
	local c = w:addClient("Rowa", { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = loc, languageOn = loc ~= nil,
		allowMissing = not T.HAVE_UI })
	T.settle(w)
	local Th = c.W.Theme
	local page = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 100, -20)
	page:SetSize(width or 340, height or 600)
	page:SetFrameStrata("FULLSCREEN_DIALOG")
	return w, c, Th, page
end
-- what UI.Act is asked to do, whether or not this tree has it already
local function acts(c)
	local got = {}
	c.W.UI.Act = function(mod, name, arg)
		got[#got + 1] = { mod = mod, act = name, arg = arg }
		return true
	end
	return got
end

local NAME = "Christophelina Brunnenwächterin"
-- one driver with everything a driver's row can show
local function driver(W, id, over)
	local L = W.L
	local d = { id = id or "a", kind = "gold", name = NAME, place = L["Booty Bay"] .. " · " .. W.Lf("%d rides", 1234), price = 123456, fav = true,
		badge = "flame", stars = 4,
		offer = { label = L["Request"], act = "open", arg = { key = id or "a", price = 123456 } },
		chips = {
			{ id = "title", icon = "title:grand_summoner", tip = L["Founder"] },
			{ id = "glow", icon = "glow:4", tip = "GLOW UP" },
			{ id = "new", text = L["New"], tone = "caution" },
			{ id = "danger", text = L["Danger"], icon = "shield", tone = "danger2", tip = L["Danger at the landing spot"] },
			{ id = "founder", text = L["Founder"], tone = "founder" },
			{ id = "hour", text = L["WUBER HOUR"], icon = "ms_clock", tone = "fare" },
		} }
	for k, v in pairs(over or {}) do d[k] = v end
	return d
end
local FIELDS = { "id", "kind", "name", "place", "price", "fav", "badge", "stars", "offer", "chips", "off", "picked", "tip" }
local function paint(row, d)
	row:Set({ kind = d.kind, title = d.name, sub = d.place, who = d.name, icon = d.badge, chips = d.chips, price = d.price, fav = d.fav,
		stars = d.stars, offer = d.offer, off = d.off, picked = d.picked, tip = d.tip })
end

-- everything drawn in a row: its words, and every part of its own, with where they are
local function drawn(row)
	local texts, parts = {}, {}
	local function walk(f, top)
		for _, r in ipairs({ f:GetRegions() }) do
			if r:GetObjectType() == "FontString" and r:IsVisible() and (r:GetText() or ""):find("%S") then
				texts[#texts + 1] = r
				if top then parts[#parts + 1] = r end
			end
		end
		for _, k in ipairs({ f:GetChildren() }) do
			if k:IsVisible() then
				if top then parts[#parts + 1] = k end
				walk(k)
			end
		end
	end
	walk(row, true)
	for _, c in ipairs(row.controls or {}) do
		if c.on and c.kind == "chevron" then parts[#parts + 1] = c.frame end
	end
	return texts, parts
end
local function says(r) return r.GetText and r:GetText() or r.label and r.label:GetText() or tostring(r) end
local function faults(row, out)
	local texts, parts = drawn(row)
	local box = H.rect(row)
	for _, fs in ipairs(texts) do
		local r = H.rect(fs)
		if fs:IsTruncated() then out[#out + 1] = "cut: " .. fs:GetText() end
		if r.l < box.l - 0.6 or r.l + r.w > box.l + box.w + 0.6 or r.b < box.b - 0.6 or r.b + r.h > box.b + box.h + 0.6 then
			out[#out + 1] = ("outside its row: %s (%d,%d %dx%d in %d,%d %dx%d)"):format(fs:GetText(), r.l, r.b, r.w, r.h, box.l, box.b, box.w, box.h)
		end
	end
	for i = 1, #parts do
		local a = H.rect(parts[i])
		if a.l < box.l - 0.6 or a.l + a.w > box.l + box.w + 0.6 or a.b < box.b - 0.6 then out[#out + 1] = "a part outside its row: " .. says(parts[i]) end
		for k = i + 1, #parts do
			local b = H.rect(parts[k])
			local x = math.min(a.l + a.w, b.l + b.w) - math.max(a.l, b.l)
			local y = math.min(a.b + a.h, b.b + b.h) - math.max(a.b, b.b)
			if x > 0.6 and y > 0.6 then out[#out + 1] = ("%s lies over %s by %.1f x %.1f"):format(says(parts[i]), says(parts[k]), x, y) end
		end
	end
	return texts, parts
end

for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
	test("v3 list: one full driver row has no cut word and nothing over anything else, at every width, in " .. loc, function()
		real(loc ~= "enUS" and loc or nil, function()
			local w, c, Th, page = world(loc ~= "enUS" and loc or nil)
			acts(c)
			local bad = {}
			for _, right in ipairs({ { "price", "heart", "chevron" }, { "price", "heart", "button" }, { "price", "heart", "stars", "button", "chevron" } }) do
				local l = Th.List(page, { scroll = false, fields = FIELDS, paint = paint, build = function(p) return Th.ItemRow(p, { left = "badge", right = right }) end })
				l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
				l:SetWidth(340)
				eq(l:Set({ driver(c.W, "a"), driver(c.W, "b", { kind = "plain", name = "Mia", chips = false }),
					driver(c.W, "c", { kind = "founder", place = "" }) }), 3, "three rows")
				for _, width in ipairs({ 340, 300, 240, 420, 640 }) do
					local h = l:Fit(width)
					local sum = 0
					for _, id in ipairs({ "a", "b", "c" }) do
						local before = #bad
						local texts = faults(l:Row(id), bad)
						for i = before + 1, #bad do bad[i] = width .. " " .. #right .. " " .. id .. ": " .. bad[i] end
						if id == "a" then
							local all = {}
							for _, fs in ipairs(texts) do all[#all + 1] = fs:GetText() end
							all = table.concat(all, "|")
							for _, need in ipairs({ NAME, c.W.L["New"], c.W.L["Danger"], c.W.L["Founder"], c.W.Money(123456) }) do
								ok(all:find(need, 1, true), "the row says " .. need .. " at " .. width .. ": " .. all)
							end
						end
						sum = sum + l:Row(id):GetHeight()
					end
					ok(math.abs(h - (sum + 2 * Th.Look("gap.usual"))) < 1.5, "the list is as tall as its rows at " .. width .. ": " .. h .. " / " .. sum)
				end
				l:Hide()
			end
			eq(#bad, 0, table.concat(bad, "\n  "))
			T.clean(w)
		end)
	end)
end

test("v3 list: every word of a row reads 4.5 to 1 on every kind of card, in every theme and on snow under the glass", function()
	local w, c, Th, page = world()
	acts(c)
	local row = Th.ItemRow(page, { left = "badge", right = { "price", "heart" } })
	row.onClick = function() end
	-- what lies behind the words: one layer after another, each { r, g, b, strength }
	local function over(back, r, g, b, a)
		return { back[1] + (r - back[1]) * a, back[2] + (g - back[2]) * a, back[3] + (b - back[3]) * a }
	end
	local seen = 0
	local function check(theme, how)
		for _, kind in ipairs({ "plain", "raised", "gold", "founder", "alert", "warn" }) do
			paint(row, driver(c.W, "a", { kind = kind }))
			row:Fit(340)
			-- the world at its worst (snow, in a light theme night) through the window's glass and the shade under the words
			local light = Th.IsLight()
			local world = light and { 0, 0, 0 } or { 1, 1, 1 }
			local r, g, b, a = Th.RGB(Th.Look("win.top"))
			local glass = over(over(world, r, g, b, a), Th.RGB(Th.Look("text.shade")))
			local card = over(glass, row.bg.parts.M:GetVertexColor())
			local words = { { "title", row.title, card }, { "sub", row.sub, card }, { "price", row.controls[1].frame, card } }
			for _, chip in ipairs(row.chips) do
				if chip:IsShown() and (chip.label:GetText() or "") ~= "" then
					words[#words + 1] = { "chip " .. chip.label:GetText(), chip.label, over(card, chip.fill.parts[2]:GetVertexColor()) }
				end
			end
			ok(#words >= 5, "a row with chips")
			for _, x in ipairs(words) do
				local ratio = Th.Contrast({ x[2]:GetTextColor() }, x[3])
				seen = seen + 1
				ok(ratio >= 4.5, ("%s on %s in %s, %s: %.2f"):format(x[1], kind, theme, how, ratio))
			end
		end
	end
	for theme in pairs(Th.THEMES) do
		Th.SetTheme(theme)
		check(theme, "at rest")
		row:GetScript("OnEnter")(row)
		check(theme, "under the mouse")
		row:GetScript("OnLeave")(row)
	end
	ok(seen >= 9 * 2 * 7 * 5, "themes, kinds and words: " .. seen)
	T.clean(w)
end)

local function three(c, page, opts)
	local Th = c.W.Theme
	local made, painted, opened = 0, {}, {}
	local o = { fields = FIELDS, gap = "gap.small", build = function(p)
		made = made + 1
		local row = Th.ItemRow(p, { left = "avatar", right = { "price", "heart", "button" } })
		row.onClick = function(self, button) opened[#opened + 1] = self.wuberShown.id .. ":" .. button end
		return row
	end, paint = function(row, d) painted[#painted + 1] = d.id paint(row, d) end }
	for k, v in pairs(opts or {}) do o[k] = v end
	local l = Th.List(page, o)
	return l, function() return made end, painted, opened
end
local function short(W, id, over)
	local d = { id = id, name = "Driver " .. id, place = "Ratchet", price = 5000 }
	for k, v in pairs(over or {}) do d[k] = v end
	return d
end
local function many(W, n, from)
	local t = {}
	for i = from or 1, n do t[#t + 1] = short(W, ("d%02d"):format(i)) end
	return t
end

test("v3 list: a row keeps its frame when the order changes, only changed rows are painted, and a click opens the row's own", function()
	local w, c, Th, page = world()
	acts(c)
	local l, made, painted, opened = three(c, page, { scroll = false })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(340)
	local a, b, d = short(c.W, "a"), short(c.W, "b"), short(c.W, "d")
	eq(l:Set({ a, b, d }), 3)
	eq(made(), 3)
	eq(#painted, 3)
	local rowA, rowB = l:Row("a"), l:Row("b")
	eq(l:Set({ a, b, d }), 3)
	eq(#painted, 3, "nothing changed, nothing is painted")
	b.price = 7000 -- (the screen fills its own table again)
	eq(l:Set({ d, b, a }), 3)
	eq(#painted, 4, "one changed")
	eq(painted[4], "b")
	eq(l:Row("a"), rowA, "the same frame for the same driver")
	eq(l:Row("b"), rowB)
	eq(made(), 3)
	ok(H.rect(l:Row("d")).b > H.rect(rowB).b and H.rect(rowB).b > H.rect(rowA).b, "in the new order")
	c:clickOn(rowA.title)
	c:clickOn(rowB.title and rowB, "RightButton")
	eq(table.concat(opened, " "), "a:LeftButton b:RightButton")
	b.id, b.name = "z", "Somebody else" -- (filled again, not drawn yet)
	c:clickOn(rowB.title)
	eq(opened[3], "b:LeftButton", "a click means what is drawn")
	T.clean(w)
end)

test("v3 list: a row whose driver went is used again clean, and a click that began on the one before does nothing", function()
	local w, c, Th, page = world()
	local did = acts(c)
	local l, made, _, opened = three(c, page, { scroll = false })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(340)
	local offer = { label = "Remove", act = "remove", arg = { key = "a" }, sure = "Sure?" }
	l:Set({ driver(c.W, "a", { offer = offer, picked = true, off = "Paused", tip = "a tip" }) })
	local row = l:Row("a")
	local pill = row.controls[3].frame
	eq(math.floor(row:GetAlpha() * 100 + 0.5), 55, "looks off")
	c:clickOn(pill)
	eq(pill.label:GetText(), "Sure?")
	c:hoverOn(row.title)
	ok(row.wuberTipShown, "its tooltip shows")
	-- the mouse goes down on a, a goes and another takes the row, the mouse comes up
	local r = H.rect(row.title)
	c:hold(r.l + 5, r.b + r.h / 2, 0.1, "LeftButton", function()
		l:Set({ short(c.W, "b", { offer = { label = "Remove", act = "remove", arg = { key = "b" }, sure = "Sure?" } }) })
	end)
	eq(l:Row("b"), row, "the same frame, for somebody else")
	eq(made(), 1)
	eq(#opened, 0, "the click that began on a opened nothing")
	eq(#did, 0)
	eq(row:GetAlpha(), 1)
	eq(row.cardKind, "plain")
	ok(not (row.pickedLine and row.pickedLine.parts.TL:IsShown()), "not picked")
	ok(not row.wuberTipShown, "the tooltip went")
	for _, chip in ipairs(row.chips) do ok(not chip:IsShown(), "no chip is left") end
	eq(row.controls[2].on, false, "no heart: b has none")
	eq(pill.label:GetText(), "Remove", "no question is left either")
	c:clickOn(pill)
	eq(#did, 0, "the first click only asks")
	w:advance(0.5) -- (sooner it would be a double click)
	c:clickOn(pill)
	eq(did[1].arg.key, "b", "and the second one means b")
	c:clickOn(row.title)
	eq(opened[1], "b:LeftButton")
	T.clean(w)
end)

test("v3 list: the place in the list is kept when rows come, go and change places above it", function()
	local w, c, Th, page = world(nil, 340, 300)
	acts(c)
	local l = three(c, page)
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetSize(340, 300)
	local list = many(c.W, 20)
	eq(l:Set(list), 20)
	local s = l.scroll
	ok(s.max > 0, "it scrolls")
	local function topOf(id) return H.rect(l).b + H.rect(l).h - H.rect(l:Row(id)).b - H.rect(l:Row(id)).h end
	s:ScrollTo(l.spans[8].top, true)
	eq(math.floor(topOf("d08") + 0.5), 0, "the eighth is at the top")
	table.insert(list, 1, short(c.W, "new1"))
	table.insert(list, 1, short(c.W, "new2"))
	l:Set(list)
	eq(math.floor(topOf("d08") + 0.5), 0, "two more above: the eighth stays")
	table.remove(list, 1)
	l:Set(list)
	eq(math.floor(topOf("d08") + 0.5), 0, "one gone above")
	-- the one at the top of the view goes to the far end: the others stay
	local at = topOf("d10")
	for i, d in ipairs(list) do if d.id == "d08" then list[#list + 1] = table.remove(list, i) break end end
	l:Set(list)
	ok(math.abs(topOf("d10") - at) < 1, "one moved away, the rest stays: " .. topOf("d10") .. " / " .. at)
	s:ScrollTo(0, true)
	table.insert(list, 1, short(c.W, "new3"))
	l:Set(list)
	eq(math.floor(topOf("new3") + 0.5), 0, "at the top it stays at the top, and shows what is new")
	l:Set(many(c.W, 2))
	eq(s.offset, 0)
	eq(s.max, 0, "two rows do not scroll")
	T.clean(w)
end)

test("v3 list: the more line has a place of its own, counts what is under the edge, and no row is ever half in view", function()
	local w, c, Th, page = world(nil, 340, 300)
	acts(c)
	local l = three(c, page, { max = 20, more = function(n, cut) return (cut and "search for %d" or "%d further down"):format(n) end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetSize(340, 300)
	local function whole()
		local view, n = H.rect(l.scroll.clip), 0
		for i, row in ipairs(l.order) do
			local r = H.rect(row)
			local over = math.min(r.b + r.h, view.b + view.h) - math.max(r.b, view.b)
			if over > 0.6 then
				ok(over >= r.h - 0.6, "row " .. i .. " is whole or not there: " .. over .. " of " .. r.h)
				n = n + 1
			end
		end
		ok(H.rect(l.line).b + H.rect(l.line).h <= view.b + 0.6, "the line is under every row")
		return n
	end
	eq(l:Set(many(c.W, 25)), 20, "no more than its most")
	local inView = whole()
	eq(l.line:GetText(), (25 - inView) .. " further down")
	for _ = 1, 3 do
		c:wheelOn(l, -1)
		w:advance(1)
		whole()
	end
	eq(l.line:GetText(), (25 - inView - 3) .. " further down")
	for _ = 1, 30 do c:wheelOn(l, -1) end
	w:advance(2)
	whole()
	eq(l.line:GetText(), "search for 5", "at the end: what was not drawn")
	eq(l:Set(many(c.W, 3)), 3)
	ok(not l.line:IsShown(), "three fit: no line")
	T.clean(w)
end)

test("v3 list: empty shows its own part, made when first needed, and goes when a row comes", function()
	real(nil, function()
		local w, c, Th, page = world()
		acts(c)
		local made = 0
		local l = three(c, page, { scroll = false, empty = function(p)
			made = made + 1
			local fs = Th.Text(p, "body", "muted", "LEFT")
			fs:SetText("Nobody is here right now. Drivers show here as soon as one goes online, and this text is long enough for two lines.")
			return fs
		end })
		l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
		l:SetWidth(300)
		eq(l:Set({ short(c.W, "a") }), 1)
		eq(made, 0)
		eq(l:Set({}), 0)
		eq(made, 1)
		ok(l.none:IsShown() and l.none:GetNumLines() >= 2 and l:GetHeight() >= l.none:GetHeight() - 1, "it wraps and has its room: " .. l.none:GetNumLines() .. " lines, " .. l:GetHeight() .. " / " .. l.none:GetHeight())
		eq(l:Set(nil), 0, "nil is nothing")
		eq(l:Set({ short(c.W, "a") }), 1)
		ok(not l.none:IsShown())
		eq(made, 1)
		T.clean(w)
	end)
end)

test("v3 list: items without an id, two with one, a build or a paint that breaks: told, and the other rows are right", function()
	local w, c, Th, page = world()
	acts(c)
	local errors = {}
	c.W.Error = function(where, err) errors[#errors + 1] = tostring(where) .. " " .. tostring(err) end
	local l = Th.List(page, { scroll = false, fields = { "id", "name" }, build = function(p) return Th.ItemRow(p, {}) end, paint = function(row, d)
		if d.name == "bad" then error("boom") end
		row:Set({ title = d.name })
	end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(300)
	eq(l:Set({ { id = "a", name = "one" }, { name = "nobody" }, { id = "a", name = "again" }, { id = "b", name = "bad" }, { id = "c", name = "three" } }), 2)
	eq(#errors, 2, "told once for each kind: " .. table.concat(errors, " / "))
	ok(not errors[1]:find("nobody") and not errors[1]:find(" a$"), "without saying who")
	eq(l:Row("b"), nil, "no row that shows one and means another")
	eq(l:Row("c").title:GetText(), "three")
	eq(l:Set({ { id = "b", name = "good" } }), 1)
	eq(l:Row("b").title:GetText(), "good")
	T.clean(w)
end)

test("v3 list: nothing runs while it stands still or is hidden, and a second Set with the same makes no garbage to speak of", function()
	local w, c, Th, page = world(nil, 340, 300)
	acts(c)
	local l = three(c, page, { more = function(n) return n .. " more" end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetSize(340, 300)
	local list = many(c.W, 20)
	l:Set(list)
	w:advance(3)
	local function running(f, out)
		if f:GetScript("OnUpdate") and f:IsVisible() then out[#out + 1] = tostring(f:GetName() or f) end
		for _, k in ipairs({ f:GetChildren() }) do running(k, out) end
		return out
	end
	eq(#running(l, {}), 0, "still: nothing asks for a frame")
	c:wheelOn(l, -1)
	ok(#running(l, {}) > 0, "it moves")
	w:advance(3)
	eq(#running(l, {}), 0, "and sleeps again")
	local sets = 0
	for _, row in ipairs(l.order) do
		local set = row.SetHeight
		row.SetHeight = function(...) sets = sets + 1 return set(...) end
		local size = row.SetSize
		row.SetSize = function(...) sets = sets + 1 return size(...) end
	end
	l:Set(list)
	l:Fit(340)
	eq(sets, 0, "no row is sized again")
	T.clean(w)
end)

test("v3 list: in a column a list that fills gets the height the others leave, and one in a scrolling page is as tall as its rows", function()
	local w, c, Th, page = world(nil, 360, 500)
	acts(c)
	local col = Th.Column(page)
	local head = col:Add(Th.Text(col.body, "title", "white", "LEFT"))
	head:SetText("Drivers")
	local l = three(c, page, { more = function(n) return n .. " more" end })
	col:Add(l, { fill = true })
	l:Set(many(c.W, 20))
	col:Layout(360)
	local top = H.rect(head)
	ok(math.abs(H.rect(l).h - (500 - 2 * 18 - top.h - 8)) < 1.5, "it fills: " .. H.rect(l).h)
	ok(l.scroll.max > 0 and l.line:IsShown())
	l.scroll:ScrollTo(l.spans[5].top, true)
	local at = l.scroll.offset
	col:Layout(360)
	eq(l.scroll.offset, at, "a layout moves nothing")
	page:SetSize(300, 400)
	col:Layout(300)
	ok(math.abs(H.rect(l).h - (400 - 2 * 18 - top.h - 8)) < 1.5 and math.abs(H.rect(l).w - 264) < 0.6, "another size of the page: " .. H.rect(l).w .. " x " .. H.rect(l).h)

	local page2 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	page2:SetPoint("TOPLEFT", c.env.UIParent, "TOPLEFT", 500, -20)
	page2:SetSize(360, 300)
	local col2 = Th.Column(page2, { scroll = true })
	local l2 = three(c, page2, { scroll = false })
	col2:Add(l2)
	local under = col2:Add(Th.Text(col2.body, "body", "white", "LEFT"))
	under:SetText("Under the list")
	l2:Set(many(c.W, 9))
	local _, full = col2:Layout(360)
	ok(full > 9 * 44, "all nine")
	ok(math.abs(H.rect(l2).b - (H.rect(under).b + H.rect(under).h) - 8) < 1, "the next part starts under the last row")
	l2:Set(many(c.W, 2))
	col2:Layout(360)
	ok(math.abs(H.rect(l2).b - (H.rect(under).b + H.rect(under).h) - 8) < 1, "and moves up with it")
	T.clean(w)
end)

test("v3 row: the heart, the switch, the arrows and the button are their own click targets; a no puts them back", function()
	local w, c, Th, page = world()
	local did = acts(c)
	local mod = { name = "a screen" }
	local row = Th.ItemRow(page, { left = "icon", mod = mod, right = { "up", "down", { "switch", field = "own", caption = "my window" }, "switch", "heart", "button" } })
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local clicks, answer = 0, false
	row.onClick = function() clicks = clicks + 1 end
	row.onHeart = function(_, on) did[#did + 1] = { act = "heart", arg = on } return answer end
	row.onSwitch = function(_, on) did[#did + 1] = { act = "switch", arg = on } return answer end
	row:Set({ title = "Mia", sub = "in your group", num = 2, dot = "good", fav = false, on = true, up = { label = "Up", act = "up", arg = 2 },
		down = { label = "Down", act = "down", arg = 2, off = "She is the last one" }, own = { on = false, label = "Mine", act = "own", arg = { on = true } },
		offer = { label = "Remove", act = "remove", arg = "Mia" } })
	row:Fit(420)
	eq(row.lead.letter:GetText(), "2")
	ok(row.dot:IsShown())
	local bad = {}
	faults(row, bad)
	eq(#bad, 0, table.concat(bad, "\n  "))
	local by = {}
	for _, k in ipairs(row.controls) do by[k.field] = k.frame end
	c:clickOn(by.fav)
	eq(did[1].act .. tostring(did[1].arg), "hearttrue")
	eq(by.fav.on, false, "a no: it goes back")
	answer = nil
	c:clickOn(by.fav)
	eq(by.fav.on, true)
	answer = false
	c:clickOn(by.switch)
	eq(did[3].act .. tostring(did[3].arg), "switchfalse")
	eq(by.switch.on, true, "the switch goes back too")
	c:clickOn(by.up)
	eq(did[4].act, "up")
	eq(did[4].mod, mod, "the screen's own acts")
	c:clickOn(by.down)
	eq(#did, 4, "off: only its reason")
	c:clickOn(by.offer)
	eq(did[5].act .. did[5].arg, "removeMia")
	c:clickOn(by.own)
	eq(did[6].act, "own")
	eq(did[6].arg.on, true)
	eq(clicks, 0, "none of these is a click on the row")
	c:clickOn(row.title)
	eq(clicks, 1)
	T.clean(w)
end)

test("v3 row: held for half a second it does onHold and no click; let go sooner it is a click", function()
	local w, c, Th, page = world()
	local row = Th.ItemRow(page, { left = "avatar" })
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local held, clicks = 0, 0
	row.onHold = function(self) held = held + 1 end
	row.onClick = function() clicks = clicks + 1 end
	row:Set({ title = "Mia", who = "Mia" })
	row:Fit(340)
	local r = H.rect(row)
	c:hold(r.l + 60, r.b + r.h / 2, 0.8)
	eq(held .. " " .. clicks, "1 0")
	c:hold(r.l + 60, r.b + r.h / 2, 0.2)
	w:advance(1)
	eq(held .. " " .. clicks, "1 1")
	T.clean(w)
end)

test("v3 row: a chip shows its own tooltip, and the row under it still lights and is clicked", function()
	local w, c, Th, page = world()
	acts(c)
	local row = Th.ItemRow(page, { left = "badge", right = { "price" } })
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local clicks = {}
	row.onClick = function(_, button) clicks[#clicks + 1] = button end
	paint(row, driver(c.W))
	row:Fit(340)
	local danger = row.chips[4]
	ok(danger:IsShown())
	c:hoverOn(danger)
	ok(danger.wuberTipShown, "its own words")
	ok(row.wuberOver, "the row is lit under it")
	c:clickOn(danger)
	c:clickOn(danger, "RightButton")
	eq(table.concat(clicks, " "), "LeftButton RightButton")
	c:hoverOn(row.chips[2])
	ok(row.chips[2].wuberTipShown, "a picture without words has its tooltip too")
	T.clean(w)
end)

test("v3 row: what it was given is copied, and its colours follow the theme", function()
	local w, c, Th, page = world()
	local did = acts(c)
	local row = Th.ItemRow(page, { left = "avatar", right = { "price", "button" } })
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local d = { title = "Mia", who = "Mia", price = 5000, kind = "gold", offer = { label = "Request", act = "open", arg = { key = "mia" } },
		chips = { { id = "x", text = "Danger", tone = "danger2" } } }
	row:Set(d)
	row:Fit(340)
	d.offer.arg.key, d.title, d.price = "other", "Other", 1
	eq(row.wuberShown.title, "Mia")
	eq(row.wuberShown.offer.arg.key, "mia")
	c:clickOn(row.controls[2].frame)
	eq(did[1].arg.key, "mia", "the click carries what was drawn")
	local before = { row.bg.parts.M:GetVertexColor() }
	Th.SetTheme("daylight")
	local r, g, b = Th.RGB(Th.Look("gold.fill"))
	local nr, ng, nb = row.bg.parts.M:GetVertexColor()
	ok(math.abs(nr - r) + math.abs(ng - g) + math.abs(nb - b) < 0.02, "the fill is the new theme's")
	ok(math.abs(nr - before[1]) + math.abs(ng - before[2]) + math.abs(nb - before[3]) > 0.05, "and another than before")
	eq(row.title:GetText(), "Mia")
	eq(row.chips[1].label:GetText(), "Danger")
	T.clean(w)
end)

-- words that are longer than the row has room for beside the others: a question in place of the button's label, "After combat", a
-- button that needs two lines, a chip that is wider than the row, a price or a value in words
for _, loc in ipairs({ "enUS", "deDE", "frFR", "ruRU" }) do
	test("v3 row: the question and what its button says are whole, the row grows with them and pushes the next one down: " .. loc, function()
		real(loc ~= "enUS" and loc or nil, function()
			local w, c, Th, page = world(loc ~= "enUS" and loc or nil)
			local did = acts(c)
			local L, bad = c.W.L, {}
			-- in a list, in a list in a column, in a column by itself, and placed by hand
			local col = Th.Column(page)
			local function build(p) return Th.ItemRow(p, { left = "avatar", right = { "price", "button" } }) end
			local inList = Th.List(page, { scroll = false, fields = FIELDS, paint = paint, build = build })
			inList:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
			local inColumn = col:Add(Th.List(col.body, { scroll = false, fields = FIELDS, paint = paint, build = build }))
			local alone = col:Add(build(col.body))
			local under = col:Add(Th.Text(col.body, "body", "white", "LEFT"))
			under:SetText("Under them")
			local byHand = build(page)
			byHand:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -400)
			for _, width in ipairs({ 340, 240 }) do
				for _, words in ipairs({ { L["Share"], L["Click again to leave"] }, { L["Leave"], L["Click again to leave"] } }) do
					local function one(id)
						return { id = id, name = "Mia", place = L["Booty Bay"], price = 5000, offer = { label = words[1], act = "go", arg = id, sure = words[2] } }
					end
					page:SetWidth(width)
					inList:SetWidth(width)
					inList:Set({ one("a"), one("b") })
					inColumn:Set({ one("a"), one("b") })
					paint(alone, one("a"))
					paint(byHand, one("a"))
					byHand:Fit(width)
					col:Layout(width)
					local places = {
						list = { inList:Row("a"), inList:Row("b") }, column = { inColumn:Row("b"), alone }, alone = { alone, under }, hand = { byHand },
					}
					for name, place in pairs(places) do
						local row, below = place[1], place[2]
						inList:SetShown(name == "list") -- (they lie over each other)
						col:SetShown(name == "column" or name == "alone")
						byHand:SetShown(name == "hand")
						local b = row.controls[2].frame
						local function look(when, text)
							eq(b.label:GetText(), text, when)
							local before = #bad
							faults(row, bad)
							if below then
								local r, n = H.rect(row), H.rect(below)
								if n.b + n.h > r.b + 0.6 then bad[#bad + 1] = ("the next one lies over it by %.1f"):format(n.b + n.h - r.b) end
							end
							for i = before + 1, #bad do bad[i] = ("%s, %s, %d: %s"):format(name, when, width, bad[i]) end
						end
						look("at rest", words[1])
						local was, px, n = H.rect(b), select(2, b.label:GetFont()), #did
						c:clickOn(b)
						look("asked", words[2])
						local r = H.rect(b)
						ok(math.abs(r.l - was.l) + math.abs(r.b - was.b) + math.abs(r.w - was.w) + math.abs(r.h - was.h) < 0.1, "the question moves nothing under the mouse")
						eq(select(2, b.label:GetFont()), px, "in its own size")
						w:advance(0.5) -- (sooner it would be a double click)
						c:clickOn(b)
						eq(#did, n + 1)
						b:Say(L["After combat"] .. ", " .. L["Click again to leave"], 2)
						look("said", L["After combat"] .. ", " .. L["Click again to leave"])
						b:Say(L["After combat"], 2)
						look("said again", L["After combat"])
						w:advance(2.2)
						look("over", words[1])
						r = H.rect(b)
						ok(math.abs(r.l - was.l) + math.abs(r.b - was.b) + math.abs(r.w - was.w) + math.abs(r.h - was.h) < 0.1, "and all stands as before")
					end
				end
			end
			eq(#bad, 0, table.concat(bad, "\n  "))
			T.clean(w)
		end)
	end)
end

test("v3 list: a card with a column of its own gets the room for what its button says, and the next card moves down", function()
	real("deDE", function()
		local w, c, Th, page = world("deDE", 200)
		acts(c)
		local L = c.W.L
		local l = Th.List(page, { scroll = false, fields = { "id", "label" }, build = function(p)
			local card = Th.Card(p, 200, 60, { kind = "plain" })
			card.column = Th.Column(card)
			card.button = card.column:Add(Th.Pill(card.column.body, "", "dark"))
			return card
		end, paint = function(card, d) card.button:Offer({ label = d.label, act = "go" }) end })
		l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
		l:SetWidth(200)
		eq(l:Set({ { id = "a", label = L["Share"] }, { id = "b", label = L["Leave"] } }), 2)
		local a, b = l:Row("a"), l:Row("b")
		local h = a:GetHeight()
		local function apart(when)
			ok(math.abs(H.rect(a).b - H.rect(b).b - H.rect(b).h - Th.Look("gap.usual")) < 0.6, "the gap between the cards, " .. when)
			ok(H.rect(a.button).b >= H.rect(a).b and not a.button.label:IsTruncated(), "the button is in its card, whole, " .. when)
		end
		apart("at rest")
		a.button:Say(L["Click again to leave"] .. ", " .. L["Click again to leave"] .. ", " .. L["After combat"], 2)
		ok(a:GetHeight() > h + 10, "it grew")
		apart("said")
		w:advance(2.2)
		eq(a:GetHeight(), h)
		apart("over")
		T.clean(w)
	end)
end)

local LONG = { -- (made up: a button, its small line, a chip, a price and a value that no line of a row holds)
	enUS = { "Summon me from this driver now please", "up to 60 silver, leaves your group", "Somebody died at this very landing spot a minute ago",
		"Pays whatever the driver asks for when she lands", "Last seen in Stranglethorn Vale three hours ago" },
	deDE = { "Beschwörung nach Beutebucht jetzt gleich anfragen", "bis zu 60 Silber, verlässt deine Gruppe", "Vor einer Minute ist genau hier am Landeplatz jemand gestorben",
		"Zahlt nach der Landung, was die Fahrerin verlangt", "Zuletzt vor drei Stunden im Schlingendorntal gesehen" },
	ruRU = { "Запросить призыв у этого водителя прямо сейчас", "до 60 серебра, выходит из группы", "Минуту назад прямо здесь, на месте высадки, кто-то погиб",
		"Платит сколько попросит водитель после прибытия", "Последний раз в Тернистой долине три часа назад" },
}
for _, loc in ipairs({ "enUS", "deDE", "ruRU" }) do
	test("v3 row: a long button, chip, price or value wraps inside its row and the row is as tall as all of it: " .. loc, function()
		real(loc ~= "enUS" and loc or nil, function()
			local w, c, Th, page = world(loc ~= "enUS" and loc or nil)
			acts(c)
			local say, bad = LONG[loc], {}
			local l = Th.List(page, { scroll = false, fields = { "id", "offer", "chips", "price", "value", "fav" }, build = function(p)
				return Th.ItemRow(p, { left = "avatar", right = { "value", "price", "heart", "button" } })
			end, paint = function(row, d) row:Set({ title = "Mia", sub = "Ratchet", who = "Mia", offer = d.offer, chips = d.chips, price = d.price, value = d.value, fav = d.fav }) end })
			l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
			local chip = { { id = "x", text = "NEW", tone = "caution" }, { id = "long", text = say[3], icon = "shield", tone = "danger2" }, { id = "y", text = "GLOW", tone = "fare" } }
			local offer = { label = say[1], foot = say[2], act = "go" }
			local items = {
				{ id = "button", offer = offer }, { id = "chips", chips = chip, fav = true }, { id = "price", price = say[4], fav = false }, { id = "value", value = say[5] },
				{ id = "all", offer = offer, chips = chip, price = say[4], value = say[5], fav = true }, { id = "last", price = 5000 },
			}
			local first = {}
			for turn, width in ipairs({ 340, 300, 260, 240, 600, 240, 340 }) do
				page:SetWidth(width)
				l:SetWidth(width)
				eq(l:Set(items), #items)
				l:Fit(width)
				for i, d in ipairs(items) do
					local before, row = #bad, l:Row(d.id)
					faults(row, bad)
					local r = H.rect(row)
					if i > 1 then
						local up = H.rect(l:Row(items[i - 1].id))
						if r.b + r.h > up.b + 0.6 then bad[#bad + 1] = "it lies over the row above" end
					end
					for k = before + 1, #bad do bad[k] = ("%d %s: %s"):format(width, d.id, bad[k]) end
					if turn == 1 then first[d.id] = r.h elseif turn == 7 then ok(math.abs(r.h - first[d.id]) < 0.6, "the same again at the same width: " .. d.id) end
				end
			end
			ok(l:Row("button"):GetHeight() > 60, "it grew: " .. l:Row("button"):GetHeight())
			ok(l:Row("last"):GetHeight() < 60, "and one with little in it did not")
			-- the same width of button, but now a small line under its words
			items[1] = { id = "button", offer = { label = "Go", act = "go" } }
			l:Set(items)
			local low = l:Row("button"):GetHeight()
			items[1] = { id = "button", offer = { label = "Go", foot = "x", act = "go" } }
			l:Set(items)
			faults(l:Row("button"), bad)
			ok(l:Row("button"):GetHeight() >= low)
			eq(#bad, 0, table.concat(bad, "\n  "))
			T.clean(w)
		end)
	end)
end

test("v3 row: a row used again for a plain switch, or for an offer without a style, has nothing of the offers before", function()
	local w, c, Th, page = world()
	local did = acts(c)
	local l = Th.List(page, { scroll = false, fields = { "id", "sw", "offer", "leave" }, build = function(p)
		local row = Th.ItemRow(p, { right = { "switch", "button" } })
		row.onSwitch = function(self, on) did[#did + 1] = { act = "plain", arg = on } end
		return row
	end, paint = function(row, d)
		local offer = d.offer
		if d.leave then offer = { label = offer.label, act = offer.act, style = "danger" } end
		row:Set({ title = d.id, switch = d.sw, offer = offer })
	end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(340)
	l:Set({ { id = "a", sw = { label = "Crew", act = "one", off = "Not now", tip = "of a" }, offer = { label = "Leave", act = "leave" }, leave = true } })
	local row = l:Row("a")
	local switch, pill = row.controls[1].frame, row.controls[2].frame
	eq(pill.style, "danger")
	l:Set({ { id = "b", sw = false, offer = { label = "Open", act = "open" } } })
	eq(l:Row("b"), row, "the same frame")
	eq(pill.style, "dark")
	eq(switch.inactive, false)
	c:clickOn(switch)
	eq(did[1].act .. tostring(did[1].arg), "plaintrue")
	eq(switch.on, true)
	ok(not switch.wuberTipShown, "nor its tooltip")
	-- and without another item between them: the same row, first one kind of switch, then the other
	l:Set({ { id = "b", sw = { label = "Crew", act = "two", off = "Not now" }, offer = { label = "Open", act = "open" } } })
	l:Set({ { id = "b", sw = true, offer = { label = "Open", act = "open" } } })
	c:clickOn(switch)
	eq(did[2].act .. tostring(did[2].arg), "plainfalse")
	T.clean(w)
end)

test("v3 row: a theme change keeps the heart and the switch as they were clicked, and the next redraw shows what the data says", function()
	local w, c, Th, page = world()
	local did = acts(c)
	local l = Th.List(page, { scroll = false, fields = { "id", "fav", "on", "own" }, build = function(p)
		local row = Th.ItemRow(p, { right = { "heart", "switch", { "switch", field = "own" } } })
		row.onHeart, row.onSwitch = function() return true end, function() return true end
		return row
	end, paint = function(row, d) row:Set({ title = d.id, fav = d.fav, on = d.on, own = d.own }) end })
	l:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	l:SetWidth(340)
	local data = { { id = "a", fav = false, on = false, own = { label = "Mine", act = "own", on = false } } }
	-- (T.Changed does not take an offer with "on" yet, so the row is drawn by hand here)
	local row = Th.ItemRow(page, { right = { "heart", "switch", { "switch", field = "own" } } })
	row.onHeart, row.onSwitch = function() return true end, function() return true end
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -200)
	row:Set({ title = "a", fav = false, on = false, own = data[1].own })
	row:Fit(340)
	for _, k in ipairs(row.controls) do c:clickOn(k.frame) end
	eq(#did, 1)
	local function all(r) return tostring(r.controls[1].frame.on) .. tostring(r.controls[2].frame.on) .. tostring(r.controls[3].frame.on) end
	eq(all(row), "truetruetrue")
	Th.SetTheme("fel")
	eq(all(row), "truetruetrue", "another theme changes colours only")
	eq(data[1].own.on, false, "the page's own table is not written in")
	-- in a list: what the engine says at the next redraw counts, also when it is what it said before
	data[1].own = nil
	l:Set(data)
	local inList = l:Row("a")
	c:clickOn(inList.controls[1].frame)
	c:clickOn(inList.controls[2].frame)
	Th.SetTheme("classic")
	eq(tostring(inList.controls[1].frame.on) .. tostring(inList.controls[2].frame.on), "truetrue")
	l:Set(data)
	eq(tostring(inList.controls[1].frame.on) .. tostring(inList.controls[2].frame.on), "falsefalse", "the engine took neither")
	T.clean(w)
end)

test("v3 row: nothing to draw is an empty row, and a number that came as text is a number", function()
	local w, c, Th, page = world()
	acts(c)
	local row = Th.ItemRow(page, { left = "avatar", right = { "stars", "price", "button" } })
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	row:Set({ title = "Mia", who = "Mia", stars = "4", price = 5000, offer = { label = "Go", act = "go" } })
	row:Fit(340)
	local lit = 0
	local r, g, b = Th.RGB("gold")
	for _, star in ipairs(row.controls[1].frame.stars) do
		local sr, sg, sb = star:GetVertexColor()
		if math.abs(sr - r) + math.abs(sg - g) + math.abs(sb - b) < 0.02 then lit = lit + 1 end
	end
	eq(lit, 4)
	row:Set(nil)
	row:Fit(340)
	eq(row.title:GetText() or "", "")
	ok(not row.lead:IsShown(), "no letter")
	for _, k in ipairs(row.controls) do ok(not k.frame:IsShown(), "no " .. k.kind) end
	eq(next(row.wuberShown), nil)
	row:Set({ title = "Mia" })
	eq(row.title:GetText(), "Mia")
	T.clean(w)
end)

test("v3 row: one that is off says why at a click instead of opening; one that is only dim still opens", function()
	local w, c, Th, page = world()
	acts(c)
	local said, clicks = {}, 0
	c.W.UI.Toast = function(text) said[#said + 1] = text end
	local row = Th.ItemRow(page, { left = "avatar" })
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	row.onClick = function() clicks = clicks + 1 end
	row:Set({ title = "Mia", who = "Mia", off = "She is in a dungeon" })
	row:Fit(340)
	c:hoverOn(row.title)
	eq(row.bg.colour, Th.Look("plain.fill"), "it does not light up under the mouse")
	c:clickOn(row.title)
	eq(clicks .. " " .. tostring(said[1]), "0 She is in a dungeon")
	row:Set({ title = "Mia", who = "Mia", off = true })
	c:clickOn(row.title)
	eq(clicks .. " " .. #said, "1 1")
	row:Set({ title = "Mia", who = "Mia" })
	c:clickOn(row.title)
	eq(clicks .. " " .. #said, "2 1")
	T.clean(w)
end)

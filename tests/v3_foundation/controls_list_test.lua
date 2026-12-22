-- tests/v3_foundation/controls_list_test.lua: T.ItemRow and T.List (Theme/Forms.lua). One full driver row (VIG, Danger, GLOW UP, a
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
	local d = { id = id or "a", kind = "vig", name = NAME, place = L["Booty Bay"] .. " · " .. W.Lf("%d rides", 1234), price = 123456, fav = true,
		badge = "flame", stars = 4,
		offer = { label = L["Request"], act = "open", arg = { key = id or "a", price = 123456 } },
		chips = {
			{ id = "title", icon = "title:grand_summoner", tip = L["Founder"] },
			{ id = "glow", icon = "glow:4", tip = "GLOW UP" },
			{ id = "vig", text = L["VIG"], tone = "vig" },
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
							for _, need in ipairs({ NAME, c.W.L["VIG"], c.W.L["Danger"], c.W.L["Founder"], c.W.Money(123456) }) do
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
		for _, kind in ipairs({ "plain", "raised", "vig", "gold", "founder", "alert", "warn" }) do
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
	c:click(rowB.title and rowB, "RightButton")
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
	c:click(pill)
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
	c:click(pill)
	eq(#did, 0, "the first click only asks")
	c:click(pill)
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
	c:click(by.fav)
	eq(did[1].act .. tostring(did[1].arg), "hearttrue")
	eq(by.fav.on, false, "a no: it goes back")
	answer = nil
	c:click(by.fav)
	eq(by.fav.on, true)
	answer = false
	c:click(by.switch)
	eq(did[3].act .. tostring(did[3].arg), "switchfalse")
	eq(by.switch.on, true, "the switch goes back too")
	c:click(by.up)
	eq(did[4].act, "up")
	eq(did[4].mod, mod, "the screen's own acts")
	c:click(by.down)
	eq(#did, 4, "off: only its reason")
	c:click(by.offer)
	eq(did[5].act .. did[5].arg, "removeMia")
	c:click(by.own)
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
	c:click(row.controls[2].frame)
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

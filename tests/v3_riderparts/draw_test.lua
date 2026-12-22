-- The shared pieces of a rider's pages as they are drawn (Wuber/UI/Rider/Booking.lua, "-- [draw]"), with the real widths of the
-- fonts: each is as tall as its words, nothing cut, at every width a page may give it, in the longest languages.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local inRealWords = dofile(T.dir .. "/v3_riderparts/realwords.lua")

local function world(o, loc)
	local w = T.newWorld()
	if loc then w:setLocale(loc) end
	local r = loc and w:addClient("Wuber Rocks", { spot = "Orgrimmar", class = "MAGE", locale = loc, languageOn = true }) or T.rider(w, nil, o)
	T.settle(w)
	return w, r, r.W, r.W.Mod("UI.Rider.Booking")
end
local function put(r, f)
	f:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 40, -40)
	return f
end
local function words(f, out)
	out = out or {}
	for _, x in ipairs({ f:GetRegions() }) do
		if x:GetObjectType() == "FontString" and H.visible(x) and (x:GetText() or "") ~= "" then out[#out + 1] = x end
	end
	for _, c in ipairs({ f:GetChildren() }) do if c:IsShown() then words(c, out) end end
	return out
end
-- every word shown stands whole inside the part, and none on another
local function clean(f, what)
	local box, all = H.rect(f), {}
	for _, fs in ipairs(words(f)) do
		local m, said = H.metricLayout(fs), what .. ": " .. fs:GetText()
		ok(not fs:IsTruncated(), "cut, " .. said)
		local x = H.rect(fs)
		ok(x.l >= box.l - 0.5 and x.l + x.w <= box.l + box.w + 0.5, "sideways out of the part, " .. said)
		ok(x.b >= box.b - 0.5 and x.b + x.h <= box.b + box.h + 0.5, "out of the part, " .. said)
		ok((m.height or 0) * H.effScale(fs) <= x.h + 1, "taller than its room, " .. said)
		for _, o in ipairs(all) do
			local apart = x.l >= o.l + o.w - 0.5 or o.l >= x.l + x.w - 0.5 or x.b >= o.b + o.h - 0.5 or o.b >= x.b + x.h - 0.5
			ok(apart, "over another word, " .. said)
		end
		all[#all + 1] = x
	end
	ok(#all > 0, what .. ": has words")
end
local function real(name, fn) test(name, function() inRealWords(T, fn) end) end

local LONG = { flySecs = 5400, flyAbout = true, flightCost = 123456, fare = 234567, wait = 600, ready = 30, waitKnown = true, timeSaved = 4800, rate = 100000 }

real("v3 riderparts: Fly or summon holds its words at every width, in English, German and Russian", function()
	for _, loc in ipairs({ false, "deDE", "ruRU" }) do
		local w, r, W, Mod = world(nil, loc or nil)
		local dial = put(r, Mod.Dial(r.env.UIParent, 324, 88))
		local own = { fare = 20000, wait = 45, ready = 30, waitKnown = true, timeSaved = 1035, flySecs = 1080, own = { state = "walk", from = "Thunder Bluff", flight = 420, ride = 660, total = 1080 }, flyHead = W.L["On your own"] }
		for _, info in ipairs({ LONG, own, { flightCost = 7350, fare = 5000, timeSaved = 0 } }) do
			dial:Set(info)
			for _, width in ipairs({ 324, 260, 180, 400 }) do
				local h = W.Theme.FitPart(dial, width)
				eq(h, dial:GetHeight(), "as tall as it says")
				clean(dial, (loc or "enUS") .. " " .. width)
				ok(dial.scale:IsShown(), "with its scale")
			end
			for _, h in ipairs({ 62, 88, 96 }) do
				dial:SetSize(324, h)
				eq(dial:GetHeight(), h + dial.extra, "a height the page keeps, and what is missing")
				clean(dial, (loc or "enUS") .. " kept " .. h)
			end
		end
		T.clean(w)
	end
end)

test("v3 riderparts: the knob stands where the better way is, and fills the scale from the middle", function()
	local w, r, W, Mod = world()
	local dial = put(r, Mod.Dial(r.env.UIParent, 324, 88))
	dial:Fit(324)
	local function set(o) -- a new card has its knob at once
		dial.p = nil
		dial:Set(o)
		w:advance(1)
		local s, k, f = H.rect(dial.scale), H.rect(dial.knob), H.rect(dial.fill)
		return k.l + k.w / 2 - (s.l + s.w / 2), f.l + f.w / 2 - (s.l + s.w / 2), s
	end
	local at, fill = set({ fare = 5000, flySecs = 900, timeSaved = 870, wait = 30, waitKnown = true })
	ok(at > 60 and fill > 30, "a summon: to the right (" .. at .. ", " .. fill .. ")")
	at, fill = set({ fare = 90000, flightCost = 1000, flySecs = 120, timeSaved = 60, wait = 60, waitKnown = true })
	ok(at < -60 and fill < -30, "a flight: to the left (" .. at .. ", " .. fill .. ")")
	at = set({ fare = 0, timeSaved = 0, flySecs = 30 })
	ok(math.abs(at) < 1 and not dial.fill:IsShown(), "even: in the middle, nothing filled")
	T.clean(w)
end)

test("v3 riderparts: the better side's time is bright, the other one quiet, in dark and in light", function()
	local w, r, W, Mod = world()
	local Th = W.Theme
	local dial = put(r, Mod.Dial(r.env.UIParent, 324, 96))
	local function is(fs, role)
		local a, b, c = fs:GetTextColor()
		local x, y, z = Th.RGB(role)
		return math.abs(a - x) + math.abs(b - y) + math.abs(c - z) < 0.02
	end
	for _, theme in ipairs({ "midnight_neon", "daylight_deluxe" }) do
		Th.SetTheme(theme)
		dial:Set({ fare = 5000, flySecs = 900, timeSaved = 870, wait = 30, waitKnown = true })
		ok(is(dial.summonText, "white") and is(dial.flyText, "quiet"), theme .. ": the summon wins")
		dial:Set({ fare = 90000, flightCost = 1000, flySecs = 120, timeSaved = 60, wait = 60, waitKnown = true })
		ok(is(dial.flyText, "white") and is(dial.summonText, "quiet"), theme .. ": flying wins")
		dial:Set({ fare = 90000, flightCost = 1000, timeSaved = 0 })
		ok(is(dial.flyText, "fare"), theme .. ": a price alone is a price")
	end
	T.clean(w)
end)

real("v3 riderparts: the route is whole at every width, with and without its pill", function()
	local w, r, W, Mod = world()
	local h = put(r, Mod.RouteHeader(r.env.UIParent, 324))
	for _, bare in ipairs({ false, true }) do
		h:SetBare(bare)
		eq(h.surface.fill == nil or not h.surface.hidden, not bare, "the pill")
		for _, via in ipairs({ false, "zeppelin" }) do
			h:Set("Feathermoon Stronghold", "Light's Hope Chapel", via or nil)
			for _, width in ipairs({ 420, 324, 204, 162, 140 }) do
				eq(h:Fit(width), h:GetHeight())
				ok(h:GetWidth() <= width + 0.5, "no wider than it may be")
				clean(h, (bare and "bare " or "pill ") .. width .. (via and " with its crossing" or ""))
			end
		end
	end
	h:Fit(324)
	h:Set("Brill", "Undercity")
	ok(h:flowNeed() < 200 and math.abs(h:GetWidth() - h:flowNeed()) < 0.5, "a short one is as wide as its words")
	T.clean(w)
end)

real("v3 riderparts: time is gold in a column leaves nothing out; its rate opens the setting", function()
	local w, r, W, Mod = world({ spot = "Orgrimmar", faction = "Horde" })
	local card = put(r, Mod.GoldCard(r.env.UIParent, 324))
	eq(card:Fit(324), 0, "nothing yet")
	local model = { rows = { { text = "On your own: fly to Thunder Bluff, about 7 min, then ride at least 11 min.", style = "muted", drop = 2 },
		{ text = "Saves at least 17 min", style = "head" }, { text = "At most 12s for each minute saved", style = "muted", drop = 3 },
		{ text = "Costs more than the time it saves, at your rate", style = "verdict" } }, rate = Mod.RateLine() }
	local h, lost = card:Set(model)
	ok(h and not lost, "all of it")
	for _, width in ipairs({ 324, 240, 180 }) do
		eq(card:Fit(width), card:GetHeight())
		clean(card, "gold " .. width)
		ok(#words(card) == 5, "four lines and the rate")
	end
	card:Fit(324)
	h, lost = card:Set(model, card:GetHeight() - 5)
	eq(lost, 3, "a page without room: the least wanted line goes first")
	clean(card, "gold, one line less")
	eq(card:Set(model, 20), nil, "no room for its short form: hidden") ok(not card:IsShown())
	card:Set(model)
	local opened
	W.UI.OpenSettings = function(at) opened = at end
	r:clickOn(card.link)
	eq(opened, "worth")
	T.clean(w)
end)

real("v3 riderparts: the level chip is as wide as its words and shows its medal", function()
	local w, r, W, Mod = world()
	W.SetAdvanced(true)
	local tier = 0
	W.Tier = function() return tier end
	local c = put(r, Mod.tierChip(r.env.UIParent))
	c:Update()
	ok(not c:IsShown(), "none before Bronze")
	local seen = {}
	for i, name in ipairs({ "Bronze rider", "Silver rider", "Gold rider" }) do
		tier = i
		c:Update()
		ok(c:IsShown())
		eq(c.label:GetText(), name)
		ok(not seen[c.medal:GetTexture()], "a medal of its own")
		seen[c.medal:GetTexture()] = true
		clean(c, name)
	end
	T.clean(w)
end)

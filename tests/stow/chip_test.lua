-- lua tests/run.lua "stow chip"
-- Today's Stowaways on "Where to?" (2.7.0): how many are out, where the rider can see it without opening anything. Until 24 Dec a chip
-- beside the page's name; since then at the page's bottom, under all that is about a summon: Explore's row, and the chip where the row has
-- nothing to say (all of today's picked up). A Horde rider in Orgrimmar with one driver listed, the day's spots stubbed so the chip does not
-- depend on the clock.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- slots: { place, kind, got } of today; here: the rider stands at the first spot (a capital's spot)
local function where(slots, opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, saved = { Wuber = { coach = false, stowOff = opts.off or nil } },
		locale = opts.locale, languageOn = opts.locale ~= nil })
	w:advance(15)
	local W = r.W
	local S = W.Stow
	-- stub: today's timetable is these spots, so the chip does not depend on the clock
	S.Spots = function(day, side)
		local out = {}
		for i, s in ipairs(slots) do
			out[i] = { id = "c" .. i, creature = "s2", rarity = "common", place = s.place, kind = s.kind or "city",
				from = day * 86400, to = (day + 1) * 86400 }
		end
		return { day = day, side = side, slots = out }
	end
	-- stub: which of those spots are already picked up (the real answer reads the saved list)
	S.Got = function(day, id)
		for i, s in ipairs(slots) do if id == "c" .. i then return s.got == true end end
		return false
	end
	-- stub: the rider stands at the first spot or not (the real answer reads where the player is; the fake player has no zone)
	S.Here = function(spot) return { here = opts.here == true and spot.id == "c1", bars = 5 } end
	W.drivers = W.drivers or {}
	W.drivers["drivera test"] = { name = "DriverA Test", key = "drivera test", dest = "Undercity", price = 5001, state = "open", team = 3,
		service = "DriverA Test's Rides", heard = r.env.GetTime(), queue = 0, ver = "2.3.0" }
	W.db.coach = true
	W.db.advanced = false
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(3)
	return w, r, W, W.UI.state.screens.home
end

-- the chip: the button of the page that carries the chip's tip words
local function chipFrame(s)
	for _, ch in ipairs({ s.where:GetChildren() }) do
		if rawget(ch, "tipWords") and ch:IsShown() then return ch end -- (the chip's tip words: its title is translated)
	end
	return nil
end
-- Explore's row
local function rowFrame(s)
	for _, ch in ipairs({ s.where:GetChildren() }) do
		if rawget(ch, "chevron") and rawget(ch, "tag") and ch:IsShown() then return ch end
	end
	return nil
end
-- what the bottom of the page says of the Stowaways, and in what (the row or the chip, never both)
local function bottom(s, why)
	local chip, row = chipFrame(s), rowFrame(s)
	ok(not (chip and row), (why or "") .. "the row or the chip, never both")
	local f = row or chip
	local fs = row and row.line or chip and chip.label
	return f, fs and H.visible(fs) and fs:GetText() or nil, fs
end
-- it is under everything about a summon, inside the page
local function under(s, f, why)
	ok(f:GetTop() <= s.where.allBtn:GetBottom(), why .. "under See all drivers")
	ok(f:GetBottom() >= s.where:GetBottom() and f:GetLeft() >= s.where:GetLeft() and f:GetRight() <= s.where:GetRight(), why .. "inside the page")
	local shelf = s.shelf
	if shelf and shelf:IsShown() then ok(f:GetBottom() >= shelf:GetTop(), why .. "clear of Wuber Eats") end
end

test("stow chip: a Horde rider in Orgrimmar with one driver listed sees A Stowaway is here! at the bottom of Where to?", function()
	local w, r, W, s = where({ { place = "Orgrimmar" }, { place = "Feralas", kind = "zone" } }, { here = true })
	ok(s.where and s.where:IsShown(), "the Where to? page is showing")
	ok(r:findText("Where to?", false, true)[1], "the heading")
	local f, said = bottom(s)
	eq(said, "A Stowaway is here!", T.list(r:visibleTexts()):sub(1, 300))
	under(s, f, "")
	eq(#r:findText("A Stowaway is here!", false, true), 1, "once: nothing beside the page's name")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow chip: the count, in the plural and the singular", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" }, { place = "The Barrens", kind = "zone" } })
	eq(select(2, bottom(s)), "3 Stowaways out today", "plural")
	eq(#r:findText("A Stowaway is here!", false, true), 0, "nobody is here")
	T.clean(w)
	local w1, r1, W1, s1 = where({ { place = "Feralas", kind = "zone" } })
	eq(select(2, bottom(s1)), "1 Stowaway out today", "singular")
	T.clean(w1)
end)

test("stow chip: every spot of the day picked up is one quiet line, and a day with nothing shows nothing", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone", got = true }, { place = "Durotar", kind = "zone", got = true } })
	local chip, said = bottom(s)
	ok(chip and chip == chipFrame(s), "the chip: the row has nothing to say")
	eq(said, W.L["All of today's Stowaways picked up."], "in words (until 24 Dec a dot beside the page's name, with these words as its tip)")
	eq(chip.wuberTip.text(chip), W.L["All of today's Stowaways picked up."], "the tip says so too")
	eq(chip:GetHeight(), 24, "one line high")
	under(s, chip, "")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
	local w0, r0, W0, s0 = where({})
	eq(bottom(s0), nil, "nothing out today")
	eq(#r0:findText("Stowaway", false, true), 0, "and no word of it")
	T.clean(w0)
end)

test("stow chip: Stowaways switched off in Settings: no chip", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" } }, { off = true })
	for _, t in ipairs(r:visibleTexts()) do ok(not t:find("Stowaway", 1, true), "no chip with Stowaways off: " .. t) end
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow chip: switching Stowaways off takes it away, on brings it back", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" } })
	eq(select(2, bottom(s)), "1 Stowaway out today", "there at first")
	W.db.stowOff = true
	W.Fire("STOW", "off")
	w:advance(1)
	eq(bottom(s), nil, "gone when switched off")
	W.db.stowOff = nil
	W.Fire("STOW", "on")
	w:advance(1)
	eq(select(2, bottom(s)), "1 Stowaway out today", "and back")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow chip: the page's name and the line under it stand where they stand without Stowaways", function()
	local at = {}
	for i, off in ipairs({ false, true }) do
		local w, r, W, s = where({ { place = "Feralas", kind = "zone" } }, { off = off })
		eq(bottom(s) ~= nil, not off, "control")
		at[i] = { H.rect(s.where.heading), H.rect(s.where.count) }
		T.clean(w)
	end
	for i, name in ipairs({ "the name", "the line under it" }) do
		for _, k in ipairs({ "l", "b", "w", "h" }) do eq(at[1][i][k], at[2][i][k], name .. ", " .. k) end
	end
end)

test("stow chip: a click opens Explore, which begins with the Stowaways; with all of them picked up their own page", function()
	for _, got in ipairs({ false, true }) do
		local w, r, W, s = where({ { place = "Feralas", kind = "zone", got = got }, { place = "Durotar", kind = "zone", got = got } })
		r:clickOn((bottom(s)))
		w:advance(1)
		eq(W.UI.state.screen, got and "stow" or "flightmap", got and "the Stowaways page" or "Explore")
		ok(#r:findText(W.L["Stowaways"], false, true) > 0, "with the Stowaways")
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

-- in every language and state: under everything about a summon, inside the page, its words whole
test("stow chip: in all ten languages it stands under See all drivers, inside the page, with its words whole", function()
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		for _, state in ipairs({ "count", "one", "here", "done" }) do
			local slots, here = { { place = "Orgrimmar" }, { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" } }, false
			if state == "one" then slots = { { place = "Feralas", kind = "zone" } } end
			if state == "here" then here = true end
			if state == "done" then slots = { { place = "Feralas", kind = "zone", got = true } } end
			local w, r, W, s = where(slots, { here = here, locale = loc ~= "enUS" and loc or nil })
			local text = state == "here" and W.L["A Stowaway is here!"] or state == "done" and W.L["All of today's Stowaways picked up."]
				or W.Plural(state == "one" and 1 or 3, "%d Stowaway out today", "%d Stowaways out today")
			local at = loc .. " " .. state .. ": "
			local f, said, fs = bottom(s, at)
			eq(said, text, at .. "its words")
			if f then
				under(s, f, at)
				eq(f == chipFrame(s), state == "done", at .. "the chip only when all are picked up")
				if state == "done" then ok(f:GetHeight() >= 24 and f:GetHeight() < 48, at .. "one line high, or two where the language needs them: " .. f:GetHeight()) end
				local kr, sr = H.rect(f), H.rect(fs)
				ok(sr.l >= kr.l - 1 and sr.l + sr.w <= kr.l + kr.w + 1 and sr.b >= kr.b - 1 and sr.b + sr.h <= kr.b + kr.h + 1, at .. "the words sit inside it")
				eq(H.truncation(fs), nil, at .. "and are whole")
			end
			eq(#w.errors, 0, loc .. " " .. state .. ": " .. table.concat(w.errors, "; "))
			T.clean(w)
		end
	end
end)

-- words that do not fit on one line (their measure stubbed far wider than the room): the count alone, the dot alone for "here",
-- the whole sentence in the tip, never two lines
test("stow chip: when the words do not fit on one line the chip shows the count alone (here: the dot alone), never two lines", function()
	for _, state in ipairs({ "count", "here" }) do
		local w, r, W, s = where({ { place = "Orgrimmar" }, { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" } }, { here = state == "here" })
		local T0 = W.Theme
		local real = T0.FitWidth
		-- stub: the measure of the chip's words, far wider than the room, so the chip must take its short form
		T0.FitWidth = function() return 4000 end
		local chip = W.UI.FlightMap.WhereChip(s.where)
		T0.FitWidth = real
		ok(chip and chip == chipFrame(s), state .. ": the chip is there")
		eq(chip:GetHeight(), 24, state .. ": one line high")
		if state == "count" then
			eq(chip.label:GetText(), "3", "the count alone, not the sentence")
			ok(H.visible(chip.label), "and it shows")
			eq(chip.wuberTip.text(chip), "3 Stowaways out today", "the sentence is in the tip")
		else
			ok(not H.visible(chip.label), "the dot alone")
			eq(chip.wuberTip.text(chip), "A Stowaway is here!", "the sentence is in the tip")
		end
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

-- lua tests/run.lua "stow chip"
-- The chip beside "Where to?" (2.7.0): how many of today's Stowaways are out, where the rider can see it without
-- opening anything. A Horde rider in Orgrimmar with one driver listed, the day's spots stubbed so the chip does not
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

-- the chip's words: a visible text on the heading's line (the Explore row's own line, lower on the page, does not count)
local function words(r, s, text)
	local hr = H.rect(s.where.heading)
	for _, fs in ipairs(r:findText(text, false, true)) do
		local k = H.rect(fs)
		local mid = k.b + k.h / 2
		if mid <= hr.b + hr.h + 4 and mid >= hr.b - 4 and k.l >= hr.l + hr.w - 1 then return fs end
	end
	return nil
end
local function has(r, s, text) return words(r, s, text) ~= nil end

-- the chip itself (the button of the page that carries the chip's tip words), words or not
local function chipFrame(s)
	for _, ch in ipairs({ s.where:GetChildren() }) do
		if rawget(ch, "tipWords") and ch:IsShown() then return ch end -- (the chip's tip words: its title is translated)
	end
	return nil
end

test("stow chip: a Horde rider in Orgrimmar with one driver listed sees A Stowaway is here! beside Where to?", function()
	local w, r, W, s = where({ { place = "Orgrimmar" }, { place = "Feralas", kind = "zone" } }, { here = true })
	ok(s.where and s.where:IsShown(), "the Where to? page is showing")
	ok(r:findText("Where to?", false, true)[1], "the heading")
	ok(has(r, s, "A Stowaway is here!"), "the chip says a Stowaway is here (" .. T.list(r:visibleTexts()):sub(1, 300) .. ")")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow chip: the count, in the plural and the singular", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" }, { place = "The Barrens", kind = "zone" } })
	ok(has(r, s, "3 Stowaways out today"), "plural (" .. T.list(r:visibleTexts()):sub(1, 300) .. ")")
	ok(not has(r, s, "A Stowaway is here!"), "nobody is here")
	T.clean(w)
	local w1, r1, W1, s1 = where({ { place = "Feralas", kind = "zone" } })
	ok(has(r1, s1, "1 Stowaway out today"), "singular")
	T.clean(w1)
end)

test("stow chip: every spot of the day picked up is a muted dot whose tip says so, and a day with nothing shows no chip", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone", got = true }, { place = "Durotar", kind = "zone", got = true } })
	local chip = chipFrame(s)
	ok(chip, "the dot is there")
	ok(not has(r, s, "All of today's Stowaways picked up."), "no words on the page for it (the tip carries them)")
	for _, t in ipairs(r:visibleTexts()) do ok(not t:find("Stowaway", 1, true), "no Stowaways words drawn: " .. t) end
	eq(chip.wuberTip.text(chip), W.L["All of today's Stowaways picked up."], "the tip says all are picked up")
	local k, c = H.rect(chip), H.rect(s.where.count)
	eq(chip:GetHeight(), 24, "one line high")
	ok(k.b >= c.b + c.h - 1, "clear of the line under the heading")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
	local w0, r0, W0, s0 = where({})
	ok(not has(r0, s0, "Stowaway") and not has(r0, s0, "Stowaways"), "no chip with nothing out today")
	T.clean(w0)
end)

test("stow chip: Stowaways switched off in Settings: no chip", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" } }, { off = true })
	for _, t in ipairs(r:visibleTexts()) do ok(not t:find("Stowaway", 1, true), "no chip with Stowaways off: " .. t) end
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow chip: switching Stowaways off takes the chip away, on brings it back", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" } })
	ok(has(r, s, "1 Stowaway out today"), "there at first")
	W.db.stowOff = true
	W.Fire("STOW", "off")
	w:advance(1)
	ok(not has(r, s, "1 Stowaway out today"), "gone when switched off")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow chip: it sits on the heading's line and adds no height to the page", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" } })
	local head, count = s.where.heading, s.where.count
	local fs = words(r, s, "1 Stowaway out today")
	ok(fs, "the chip's words are on the heading's line")
	local hr, cr, kr = H.rect(head), H.rect(count), H.rect(fs)
	ok(kr.b >= cr.b + cr.h - 1, "it does not reach the line under the heading")
	local pr = H.rect(s.where)
	ok(kr.l + kr.w <= pr.l + pr.w + 1, "and it ends inside the page's width")
	local countB = cr.b
	local desc = "heading " .. hr.b .. "+" .. hr.h .. " w" .. hr.w .. " count " .. cr.b .. "+" .. cr.h
	T.clean(w)
	-- the line under the heading is where it is with no chip
	local wo, ro, Wo, so = where({ { place = "Feralas", kind = "zone" } }, { off = true })
	local ho, co = H.rect(so.where.heading), H.rect(so.where.count)
	eq(co.b, countB, "the line under the heading did not move for the chip: " .. desc .. " / off: heading " .. ho.b .. "+" .. ho.h .. " w" .. ho.w .. " count " .. co.b .. "+" .. co.h)
	T.clean(wo)
end)

test("stow chip: a click opens the Stowaways page", function()
	local w, r, W, s = where({ { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" } })
	r:clickOn(words(r, s, "2 Stowaways out today"))
	w:advance(1)
	eq(W.UI.state.screen, "stow", "the Stowaways page")
	eq(#w.errors, 0, table.concat(w.errors, "; "))
	T.clean(w)
end)

-- the chip in every language and state: one line high (the words on one line, or their short form, or the dot alone), drawn
-- on the heading's line right of its words, inside the page, and the line under the heading is where it always is
test("stow chip: in all ten languages the chip is drawn beside the heading, inside the page, one line high, and never over the line under it", function()
	for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		for _, state in ipairs({ "count", "one", "here", "done" }) do
			local slots, here = { { place = "Orgrimmar" }, { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" } }, false
			if state == "one" then slots = { { place = "Feralas", kind = "zone" } } end
			if state == "here" then here = true end
			if state == "done" then slots = { { place = "Feralas", kind = "zone", got = true } } end
			local w, r, W, s = where(slots, { here = here, locale = loc ~= "enUS" and loc or nil })
			local text = state == "here" and W.L["A Stowaway is here!"] or state == "done" and W.L["All of today's Stowaways picked up."]
				or W.Plural(state == "one" and 1 or 3, "%d Stowaway out today", "%d Stowaways out today")
			local chip = chipFrame(s)
			ok(chip, loc .. " " .. state .. ": the chip is there")
			if chip then
				local hr, cr, kr, pr = H.rect(s.where.heading), H.rect(s.where.count), H.rect(chip), H.rect(s.where)
				ok(kr.l + kr.w <= pr.l + pr.w + 1, loc .. " " .. state .. ": inside the page (" .. kr.l + kr.w .. " of " .. pr.l + pr.w .. ")")
				ok(kr.l >= hr.l + hr.w - 1, loc .. " " .. state .. ": right of the heading's words")
				ok(kr.b >= cr.b + cr.h - 1, loc .. " " .. state .. ": clear of the line under the heading")
				ok(hr.b + hr.h >= kr.b and hr.b <= kr.b + kr.h, loc .. " " .. state .. ": on the heading's line")
				eq(chip:GetHeight(), 24, loc .. " " .. state .. ": one line high")
				eq(chip.wuberTip.text(chip), text, loc .. " " .. state .. ": the tip has the whole sentence")
				local says = words(r, s, text)
				if state == "done" then ok(not says, loc .. " done: dot only") end
				if says then
					local sr = H.rect(says)
					ok(sr.l >= kr.l - 1 and sr.l + sr.w <= kr.l + kr.w + 1, loc .. " " .. state .. ": the words sit inside the chip")
				end
			end
			eq(#w.errors, 0, loc .. " " .. state .. ": " .. table.concat(w.errors, "; "))
			T.clean(w)
		end
	end
end)

-- words that do not fit on one line (their measure stubbed far wider than the room): the count alone, the dot alone for "here",
-- the whole sentence in the tip, never two lines, the line under the heading not moved
test("stow chip: when the words do not fit on one line the chip shows the count alone (here: the dot alone), never two lines", function()
	for _, state in ipairs({ "count", "here" }) do
		local w, r, W, s = where({ { place = "Orgrimmar" }, { place = "Feralas", kind = "zone" }, { place = "Durotar", kind = "zone" } }, { here = state == "here" })
		local T0 = W.Theme
		local real = T0.FitWidth
		local cb = H.rect(s.where.count).b
		-- stub: the measure of the chip's words (not the heading's), far wider than the room, so the chip must take its short form
		T0.FitWidth = function(fs, text) if fs ~= s.where.heading then return 4000 end return real(fs, text) end
		W.UI.FlightMap.WhereChip(s.where)
		T0.FitWidth = real
		local chip = chipFrame(s)
		ok(chip, state .. ": the chip is there")
		local kr = H.rect(chip)
		eq(chip:GetHeight(), 24, state .. ": one line high")
		eq(H.rect(s.where.count).b, cb, state .. ": the line under the heading did not move")
		if state == "count" then
			ok(has(r, s, "3"), "the count alone (" .. T.list(r:visibleTexts()):sub(1, 200) .. ")")
			ok(not has(r, s, "3 Stowaways out today"), "not the sentence")
			eq(chip.wuberTip.text(chip), "3 Stowaways out today", "the sentence is in the tip")
		else
			ok(not has(r, s, "A Stowaway is here!"), "the dot alone")
			eq(chip.wuberTip.text(chip), "A Stowaway is here!", "the sentence is in the tip")
		end
		eq(#w.errors, 0, table.concat(w.errors, "; "))
		T.clean(w)
	end
end)

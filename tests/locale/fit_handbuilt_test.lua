-- Text fit for the hand-built buttons (the text-fit design, group 2): seven controls built with CreateFrame or sized by
-- hand, each now bound to its box with T.Box(label, button, { min = <its English width>, pad = ... }):
--   the console's Skip (UI/Driver/Build.lua), the guide card's Skip tips (UI/Coach.lua), the Trips page's "Scroll for
--   your trips" cue (UI/Rider/Trips.lua), the pay card's tip keys (UI/Rider/Ride.lua), Home's "Why?" (UI/Rider/Home.lua),
--   the bird card's Book pill (UI/Bird.lua) and the crew offer's "Hide them" (UI/Driver/Mini.lua).
-- In each of the nine other languages every one of them shows its whole words: the label is not cut (the fake game's
-- per-language fonts), a label hung on one point lies inside its button, and the button stays on its card. English keeps
-- the size each one always had: the same rule runs in English (2.6.0), and the English words fit the typed width.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "fit handbuilt"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local NODES = { { name = "Thunder Bluff, Mulgore", type = "CURRENT" }, { name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 } }

-- the layout check's text model (tests/layout/run.lua): the shipped fonts' metrics at 1920x1080, each language's fonts and its
-- margin (8% for the five Latin languages, 15% for the stand-in fonts), so "cut" here is "cut" in the gate's languages pass
local TL = dofile(H.root .. "/tools/preview/textlayout.lua")
local FitKnown = assert(loadfile(H.root .. "/tools/layout-check.lua"))("--fit-lib")
local function sweepText(loc)
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH }
	H.textMetrics = TL
	TL.PX = 1080 / 768
	TL.SNAP, TL.SIZE_SNAP = "round", "round"
	TL.STRETCH = loc and FitKnown.STRETCH[loc] and (1 + FitKnown.STRETCH[loc] / 100) or 1
	if loc then TL.LF.installCaseModel() end
	return function()
		H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
		TL.LF.removeCaseModel()
	end
end

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in loc (the language pack, the saved test switch on), or English (nil)
-- (coachDone: the guide card has been seen, so it is not over the screen a probe reads)
local function client(w, name, class, loc, spot, coachNew)
	-- (the layout check's game window: 1920x1080 at UI scale 1, 768 units high)
	local opts = { spot = spot or "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI,
		saved = { Wuber = { coach = not coachNew or nil } }, screenW = 1920 / 1080 * 768, screenH = 768, physW = 1920, physH = 1080 }
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved.Wuber.languageTest = true
		opts.prepare = function(env) env.GetLocale = function() return loc end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return c
end

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- one control as the player sees it: its width, its words, whether they are cut or run out of it or off its card
local function read(name, b, lab, card)
	local br, lr = H.rect(b), H.rect(lab)
	-- cut: the layout check's own rule (tests/layout/engine.lua): the game says the string is cut short (and Wuber did not cut
	-- it on purpose), or it was laid out before its font loaded
	local okT, isT = pcall(lab.IsTruncated, lab)
	local tr = H.truncation(lab)
	local cut = (tr and tr.stale and "stale") or (okT and isT and not rawget(lab, "wuberEllipsis") and "cut") or nil
	local out = { name = name, w = b:GetWidth(), text = plain(lab:GetText()), cut = cut, shown = H.visible(b) }
	out.info = ("[size %s of %s, room %s, game width %s, lines %s]"):format(tostring(lab.wuberPx), tostring(lab.wuberBase),
		tostring(H.textRoom(lab) and math.floor(H.textRoom(lab)) or "-"), tostring(math.floor(tonumber(lab:GetStringWidth()) or 0)),
		tostring(lab.wuberLines or "-"))
	if br and lr and lr.w and lr.w > 0 and (lab:GetNumPoints() or 0) < 2 then
		out.spill = lr.l < br.l - 0.5 or lr.l + lr.w > br.l + br.w + 0.5
	end
	local cr = card and H.rect(card)
	if br and cr then out.off = br.l < cr.l - 0.5 or br.l + br.w > cr.l + cr.w + 0.5 end
	return out
end

-- the two rectangles share some area (both axes; 0.5 of rounding allowed)
local function over(a, b)
	return a and b and a.l < b.l + b.w - 0.5 and a.l + a.w > b.l + 0.5 and a.b < b.b + b.h - 0.5 and a.b + a.h > b.b + 0.5
end

local PROBES = {}

-- the console's Skip: (2.9.1, the compact card) at the status line's right end, in the place of today's take while it
-- shows (UI/Driver/Build.lua buildSlot, placeStatus); it was in the hero card's top band, 12 inside its right edge
PROBES[#PROBES + 1] = { name = "console Skip", english = { 58 }, run = function(loc)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", loc, nil, true)
	T.openDrive(d)
	w:advance(1)
	local v = d.W.Driver.ui.console
	local st = v.status
	local o = read("Skip", v.skip, v.skip.label, st)
	local sr, tr = H.rect(v.skip), H.rect(st)
	if sr and tr then
		-- in the game's units, as tests/locale/rounds_m_test.lua reads them (H.rect is in screen pixels)
		local right = (tonumber(st:GetRight()) or 0) - (tonumber(v.skip:GetRight()) or 0) + 1e-6
		local left = (tonumber(v.skip:GetLeft()) or 0) - (tonumber(st:GetLeft()) or 0) + 1e-6
		local pts = {}
		for i = 1, v.skip:GetNumPoints() do
			local p, rel, rp, x, y = v.skip:GetPoint(i)
			pts[#pts + 1] = ("%s>%s %s %s,%s"):format(tostring(p), rel == st and "status" or tostring(rel and (rel.GetName and rel:GetName()) or rel), tostring(rp), tostring(x), tostring(y))
		end
		o.info = (o.info or "") .. (" [in the line? right %.1f, left %.1f, line %.0f wide, drawn %.1f wide, scale %s, points %s]"):format(right, left, tr.w, sr.w,
			tostring(v.skip:GetScale()), table.concat(pts, "; "))
		if right < 0 or left < 0 then o.under = "the status line's edge (Skip ends at it) " .. o.info end
	end
	local out = { o }
	T.clean(w)
	return out
end }

-- the guide card, at every tip: Skip tips
PROBES[#PROBES + 1] = { name = "guide Skip tips", english = { 90 }, run = function(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc, nil, true)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(2.5)
	W.UI.ReplayCoach()
	w:advance(1)
	local b = W.UI.state.coach
	local out = {}
	for i = 1, b and #W.UI.COACH or 0 do
		W.UI.CoachStep(i)
		w:advance(0.5)
		if b:IsShown() then
			local o = read("Skip tips (tip " .. i .. ")", b.skip, b.skip.label, b)
			if over(H.rect(b.skip), H.rect(b.next)) then o.under = "Next" end
			out[#out + 1] = o
		end
	end
	T.clean(w)
	return out
end }

-- the Trips page with more trips than it shows: the scroll cue
PROBES[#PROBES + 1] = { name = "Trips cue", run = function(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc)
	local W = r.W
	local rides, t = {}, r.env.time and r.env.time() or 1800000000
	for i = 1, 30 do
		rides[i] = { dest = i % 2 == 0 and "Ratchet" or "Undercity", driver = "Mia Runner", driverKey = "mia runner", price = 5000,
			saved = 600, stars = 5, at = t - i * 86400 }
	end
	W.db.rides = rides
	if type(W.RebuildTotals) == "function" then pcall(W.RebuildTotals) end
	W.UI.Toggle(true)
	w:advance(2.5)
	W.UI.SelectTab("Trips")
	w:advance(2)
	-- the cue: the frame whose label says "Scroll for your trips" (or "Scroll for more")
	local words = { [W.L["Scroll for your trips"]] = true, [W.L["Scroll for more"]] = true }
	local cue
	local function find(f, depth)
		if cue or depth > 8 or not f then return end
		if f.label and f.fill and words[f.label:GetText() or ""] and f:IsShown() then cue = f return end
		for _, c in ipairs({ f:GetChildren() }) do find(c, depth + 1) end
	end
	find(W.UI.state.win, 0)
	local out = {}
	if cue then out[1] = read("Scroll cue", cue, cue.label, cue:GetParent()) end
	T.clean(w)
	return out
end }

-- the pay card, arrived: the four tip keys
PROBES[#PROBES + 1] = { name = "tip keys", run = function(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc)
	local W = r.W
	w:advance(10)
	W.db.tipPct = 20 -- (as the layout check's arrived shot)
	W.InGroup = function() return true end
	local MIA = "Mia Runner"
	W.ride = { id = "r6", driver = MIA, driverKey = key(MIA), dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	local s = W.UI.state.screens.found
	local out = {}
	for i, b in ipairs(s.tipKeys) do
		if b:IsShown() then out[#out + 1] = read("tip key " .. i, b, b.top, s.pay) end
	end
	T.clean(w)
	return out
end }

-- Home, nobody online: Why can't I see anyone? (324 px pill inside More)
PROBES[#PROBES + 1] = { name = "Home Why?", english = { 324 }, run = function(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.Show("home")
	w:advance(2)
	local out = {}
	local function find(f, depth)
		if depth > 6 or not f then return end
		if f.why and f.why.label then out[#out + 1] = read("Why?", f.why, f.why.label, nil) return end
		for _, c in ipairs({ f:GetChildren() }) do find(c, depth + 1) end
	end
	find(W.UI.state.win, 0)
	T.clean(w)
	return out
end }

-- the flight map open: the bird card's Book pill, alone on its row (the card has no Don't show again link any more)
PROBES[#PROBES + 1] = { name = "bird Book", run = function(loc)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", loc, "Thunder Bluff")
	local W = r.W
	w:advance(10)
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3,
		service = "Wuber", heard = r.env.GetTime() }
	w:advance(5)
	w:openTaxiMap(r, NODES)
	w:advance(1)
	local c = W.Mod("UI.Bird").Card()
	local out = {}
	if c and H.visible(c) then
		local o = read("Book", c.open, c.open.label, c)
		local pr, xr = H.rect(c.open), H.rect(c.x)
		if over(pr, xr) then o.under = "the x" end
		out[1] = o
	end
	T.clean(w)
	return out
end }

-- a crew offer: Hide them
-- (2.6.0) Hide them spans the bottom row's room left of No thanks in every language (Mini.lua offerRow): no typed English width
PROBES[#PROBES + 1] = { name = "crew offer Hide them", run = function(loc)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", loc)
	local W = d.W
	w:advance(2)
	W.UI.CrewOffer("Bob Stone", "Bob's Rides")
	w:advance(0.5)
	local f
	for _, ch in ipairs({ d.env.UIParent:GetChildren() }) do
		if ch.yes and ch.no and ch.never then f = ch end
	end
	local out = {}
	if f and H.visible(f) then
		local o = read("Hide them", f.never, f.never.text, f)
		local tr, nor = H.rect(f.never.text), H.rect(f.no)
		o.info = (o.info or "") .. (" [No thanks %.0f wide from %.0f; card from %.0f]"):format(nor and nor.w or 0, nor and nor.l or 0, (H.rect(f) or {}).l or 0)
		if over(tr, nor) then o.under = ("No thanks (words %.0f..%.0f, No thanks from %.0f)"):format(tr.l, tr.l + tr.w, nor.l) end
		out[1] = o
	end
	T.clean(w)
	return out
end }

-- Red today for a reason outside these controls, by language and control: the test passes while each still fails and FAILS
-- once it fits ("now fits: take it off the list"), so the list only shrinks.
-- frFR tip key 1: "Sans pourboire" at the kit's smallest step (11 px) in the key's 60 px room breaks "pourboire" in two and takes
-- three lines where the key holds two. The same before this change (French ran the kit's fit already); the layout check's pay
-- shots draw it whole. The four keys fill their row, so a wider key is that row's layout.
local EXPECTED_RED = {
	["frFR tip key 1"] = true,
}
local NOW_FITS = "now fits: take it off the list (EXPECTED_RED)"

local function problems(loc, list, red)
	local bad = {}
	for _, o in ipairs(list) do
		local tag = ("%s %s '%s' (%d px)"):format(loc, o.name, o.text, o.w or 0)
		local listed = EXPECTED_RED[loc .. " " .. o.name]
		local mine = {}
		local function add(s) mine[#mine + 1] = s end
		if o.cut then add(tag .. ": " .. (o.cut == "stale" and "laid out before its font loaded" or "cut") .. " " .. (o.info or "")) end
		if o.spill then add(tag .. ": the words run out of the button") end
		if o.off then add(tag .. ": the button reaches past its card") end
		if o.under then add(tag .. ": runs under " .. o.under) end
		if listed then
			if red then red[loc .. " " .. o.name] = #mine > 0 end
		else
			for _, s in ipairs(mine) do bad[#bad + 1] = s end
		end
	end
	return bad
end

test("fit handbuilt: English keeps every hand-built button's width (its words fit it) and shows its words whole", function()
	local bad = {}
	for _, p in ipairs(PROBES) do
		local undo = sweepText(nil)
		local okR, list = pcall(p.run, nil)
		undo()
		if not okR then bad[#bad + 1] = p.name .. ": the probe failed: " .. tostring(list) list = {} end
		if okR and #list == 0 then bad[#bad + 1] = p.name .. ": the control did not show" end
		for _, o in ipairs(list) do
			if p.english and o.w ~= p.english[1] then
				bad[#bad + 1] = ("%s: %s px, it was %d px"):format(o.name, tostring(o.w), p.english[1])
			end
		end
		for _, b in ipairs(problems("enUS", list)) do bad[#bad + 1] = b end
	end
	eq(#bad, 0, "English:\n  " .. table.concat(bad, "\n  "))
end)

-- one test per language (the shard plan spreads them; together they run every probe in all nine, as the single test did)
for _, loc in ipairs(NINE) do
	test("fit handbuilt: in the nine other languages Skip, Skip tips, the tip keys, the trips cue, Why?, Book and Hide them show their whole words: " .. loc, function()
		local bad, missing, red = {}, {}, {}
		for _, p in ipairs(PROBES) do
			local undo = sweepText(loc)
			local okR, list = pcall(p.run, loc)
			undo()
			if not okR then bad[#bad + 1] = loc .. " " .. p.name .. ": the probe failed: " .. tostring(list) list = {} end
			if okR and #list == 0 then missing[#missing + 1] = loc .. " " .. p.name end
			for _, b in ipairs(problems(loc, list, red)) do bad[#bad + 1] = b end
		end
		for k in pairs(EXPECTED_RED) do
			if k:sub(1, #loc + 1) == loc .. " " then
				if red[k] == false then bad[#bad + 1] = k .. ": " .. NOW_FITS end
				if red[k] == nil then missing[#missing + 1] = k .. " (on EXPECTED_RED)" end
			end
		end
		table.sort(bad)
		eq(#missing, 0, "controls that did not show:\n  " .. table.concat(missing, "\n  "))
		eq(#bad, 0, #bad .. " hand-built buttons do not hold their words:\n  " .. table.concat(bad, "\n  "))
	end)
end

-- the crew offer's Hide them, in each of the nine other languages: its words lie wholly inside the button's click area (f.never,
-- so a click on any of them hides the player) and end before No thanks; they are not cut. (The words: the label's left, the width
-- and height the game lays them out in.)
local function hideThem(loc)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", loc)
	local W = d.W
	w:advance(2)
	W.UI.CrewOffer("Bob Stone", "Bob's Rides")
	w:advance(0.5)
	local f
	for _, ch in ipairs({ d.env.UIParent:GetChildren() }) do
		if ch.yes and ch.no and ch.never then f = ch end
	end
	local out
	if f and H.visible(f) then
		local lab = f.never.text
		local br, lr, nor = H.rect(f.never), H.rect(lab), H.rect(f.no)
		local e = H.effScale(lab)
		local ww, wh = (tonumber(lab:GetStringWidth()) or 0) * e, (tonumber(lab:GetStringHeight()) or 0) * e
		local cy = lr and (lr.b + lr.h / 2)
		out = { text = plain(lab:GetText()), b = br, no = nor, lines = lab.wuberLines }
		if lr then out.words = { l = lr.l, r = lr.l + ww, b = cy - wh / 2, t = cy + wh / 2 } end
		local okT, isT = pcall(lab.IsTruncated, lab)
		out.cut = okT and isT and not rawget(lab, "wuberEllipsis")
	end
	T.clean(w)
	return out
end

test("fit handbuilt: in the nine other languages the Hide them words lie inside its click area and end before No thanks", function()
	local bad = {}
	for _, loc in ipairs(NINE) do
		local undo = sweepText(loc)
		local okR, o = pcall(hideThem, loc)
		undo()
		if not okR then
			bad[#bad + 1] = loc .. ": the probe failed: " .. tostring(o)
		elseif not (o and o.words and o.b and o.no) then
			bad[#bad + 1] = loc .. ": the crew offer did not show"
		else
			local wd, b, no = o.words, o.b, o.no
			local tag = ("%s '%s' (words %.0f..%.0f x %.0f..%.0f, button %.0f..%.0f x %.0f..%.0f, No thanks from %.0f)"):format(loc, o.text,
				wd.l, wd.r, wd.b, wd.t, b.l, b.l + b.w, b.b, b.b + b.h, no.l)
			if wd.l < b.l - 0.5 or wd.r > b.l + b.w + 0.5 or wd.b < b.b - 0.5 or wd.t > b.b + b.h + 0.5 then
				bad[#bad + 1] = tag .. ": the words reach outside the click area"
			end
			if wd.r > no.l + 0.5 then bad[#bad + 1] = tag .. ": the words run under No thanks" end
			if b.l + b.w > no.l + 0.5 then bad[#bad + 1] = tag .. ": the click area runs under No thanks" end
			if o.cut then bad[#bad + 1] = tag .. ": cut" end
		end
	end
	eq(#bad, 0, #bad .. " languages:\n  " .. table.concat(bad, "\n  "))
end)

-- (2.9.15) The crew offer of somebody on the player's own blocked list has a sentence more: the card grows with it, its words are
-- whole and end above the buttons.
test("fit handbuilt: in every language the crew offer that names a blocked player shows its words whole, above its buttons", function()
	local bad = {}
	for i = 0, #NINE do
		local loc = NINE[i]
		local undo = sweepText(loc)
		local okR, err = pcall(function()
			local w = T.newWorld()
			local d = client(w, "Lockale", "WARLOCK", loc)
			w:advance(2)
			local before = d.W.L["%s is on your blocked list. Yes takes them off it."]
			ok(loc == nil or before ~= "%s is on your blocked list. Yes takes them off it.", tostring(loc) .. ": translated")
			d.W.Drive.db.blocklist["wilhelmina thunderstrike"] = { reason = "you left without paying last time", at = "1" }
			d.W.UI.CrewOffer("Wilhelmina Thunderstrike", "")
			w:advance(0.5)
			local f = d.env.WuberCrewOffer
			local t, y = H.rect(f.text), H.rect(f.yes)
			local foot = t.b + t.h - (tonumber(f.text:GetStringHeight()) or 0) * H.effScale(f.text) -- the last line's
			if f.text:IsTruncated() == true then bad[#bad + 1] = (loc or "enUS") .. ": cut: " .. f.text:GetText() end
			if foot < y.b + y.h then bad[#bad + 1] = ("%s: the words end at %.0f, the buttons begin at %.0f"):format(loc or "enUS", foot, y.b + y.h) end
			T.clean(w)
		end)
		undo()
		if not okR then bad[#bad + 1] = (loc or "enUS") .. ": " .. tostring(err) end
	end
	eq(#bad, 0, table.concat(bad, "\n  "))
end)

-- (2.9.15) The languages whose letters stand taller (koKR, zhCN, zhTW): a long name takes the title to two lines, and the words under it
-- begin below them, on the ordinary card and on the one that names a blocked player. A title on one line leaves the card as it always was.
test("fit handbuilt: in every language the crew offer's words begin under its title, also when a long name takes two lines", function()
	local bad = {}
	for i = 0, #NINE do
		local loc = NINE[i]
		local undo = sweepText(loc)
		local okR, err = pcall(function()
			local w = T.newWorld()
			local d = client(w, "Lockale", "WARLOCK", loc)
			w:advance(2)
			for _, o in ipairs({ { "Bo Li" }, { "Wilhelmina Thunderstrike" }, { "Wilhelmina Thunderstrike", true } }) do
				d.W.Drive.db.blocklist["wilhelmina thunderstrike"] = o[2] and { reason = "you left without paying last time", at = "1" } or nil
				d.W.UI.CrewOffer(o[1], "")
				w:advance(0.5)
				local f = d.env.WuberCrewOffer
				local a, t = H.rect(f.title), H.rect(f.text)
				local what = (loc or "enUS") .. ": " .. o[1] .. (o[2] and ", blocked" or "")
				if o[1] ~= "Bo Li" then ok(f.title.wuberWrapped, what .. ": setup, two lines") end
				if a.b < t.b + t.h then bad[#bad + 1] = ("%s: the title ends at %.1f, the words begin at %.1f"):format(what, a.b, t.b + t.h) end
				local _, _, _, _, y = f.text:GetPoint(1)
				if not f.title.wuberWrapped and y ~= -72 then bad[#bad + 1] = ("%s: one line, and the words moved to %.1f"):format(what, y) end
			end
			T.clean(w)
		end)
		undo()
		if not okR then bad[#bad + 1] = (loc or "enUS") .. ": " .. tostring(err) end
	end
	eq(#bad, 0, table.concat(bad, "\n  "))
end)

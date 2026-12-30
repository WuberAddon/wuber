-- Version 3, Trips, the trophy shelf and the month's story: what stands a little wrong is asked here as numbers: words of one row in one
-- line, lines of one thickness, no line without its row, no square corner under a round card. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

-- with the true widths of the shipped font, as the layout check measures (the fake game's plain measure is narrower)
local TL = dofile("tools/preview/textlayout.lua")
local function trueWidths(fn)
	local keep = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP }
	TL.PX, TL.SNAP, TL.SIZE_SNAP, H.textMetrics = 1, "round", "round", TL
	local good, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = keep[1], keep[2], keep[3], keep[4]
	if not good then error(err, 0) end
end

local PLACES, CREW = { "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff" }, { "Mia Runner", "Nia Walker" }

-- the Trips tab open in the glass window, for a rider with n trips. o: wide, day (of this month; the trips are the month's before)
local function rider(n, o)
	o = o or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W, env = r.W, r.env
	W.SetAdvanced(true)
	W.db.coach = true
	W.db.fold = { v = 1, pages = {}, narrow = not o.wide }
	W.db.rides, W.db.milestones, W.db.tierSeen, W.db.wrapped = {}, {}, nil, nil
	local now, today = env.GetServerTime(), env.date("*t", env.GetServerTime())
	for i = 1, n do
		W.db.rides[i] = { at = now - (n - i + 1) * 43200, dest = PLACES[i % 4 + 1], driver = CREW[i % 2 + 1], price = 5000, saved = 600,
			stars = i % 3 == 0 and 5 or nil }
		if o.day then W.db.rides[i].at = env.time({ year = today.year, month = today.month - 1, day = i, hour = 12 }) end
	end
	if o.day then
		local real = env.date
		today.day = o.day
		env.date = function(fmt, at) if fmt == "*t" and at == nil then return today end return real(fmt, at) end
	end
	W.RebuildTotals()
	W.CheckMilestones(true)
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(3)
	return w, W, W.UI.trips, today
end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end
local function oneLine(W, fs) return W.Theme.LineExtra(fs) == 0 end

test("v3 trips finish: three habits beside each other, each with its name in one line", function() trueWidths(function()
	for _, wide in ipairs({ false, true }) do
		local w, W, tr = rider(40, { wide = wide })
		local n = 0
		for _, f in ipairs(tr.habits) do
			if f:IsVisible() then
				n = n + 1
				ok(oneLine(W, f.label), f.label.wuberText .. " " .. W.Theme.FitWidth(f.label, f.label.wuberText) .. " in " .. f:GetWidth() .. (wide and " wide" or "") .. " " .. f.label:GetStringWidth())
			end
		end
		eq(n, 3, "control: all of them")
		-- (and at other sizes of the window, where the letters round to other widths)
		for _, scale in ipairs({ 0.6, 0.8, 1.15, 1.3 }) do
			W.db.scale = scale
			W.Fire("SETTINGS", "scale")
			w:advance(2)
			for _, f in ipairs(tr.habits) do ok(oneLine(W, f.label), f.label.wuberText .. " at " .. scale .. (wide and " wide" or "")) end
		end
		done(w)
	end
end) end)

test("v3 trips finish: the lines between two trips are whole pixels, all as thick", function()
	local w, W, tr = rider(20)
	for i, row in ipairs(tr.rows) do
		local px = row.line:GetHeight() * W.Theme.PixelScale(row)
		ok(px >= 0.99 and math.abs(px - math.floor(px + 0.5)) < 0.01, "trip " .. i .. ": " .. px .. " pixels")
	end
	done(w)
end)

test("v3 trips finish: a line goes with the trip over it: none is left alone under the page's edge", function()
	local w, _, tr = rider(40)
	local scroll, cut = tr.column.scroll, 0
	for at = 0, scroll.max, 17 do
		scroll:ScrollTo(at, true)
		for i = 2, #tr.rows do
			local over, row = tr.rows[i - 1], tr.rows[i]
			if row.line:IsShown() then
				ok(math.abs(row.line:GetAlpha() - over:GetAlpha()) < 0.01, "at " .. at .. ", trip " .. i)
				if over:GetAlpha() == 0 and row:GetAlpha() == 1 then cut = cut + 1 end
			end
		end
	end
	ok(cut > 0, "control: some were gone over one that is there")
	done(w)
end)

test("v3 shelf finish: wide it is a round card, also after another theme; its bar ends over the round corner", function()
	for _, wide in ipairs({ true, false }) do
		local w, W = rider(40, { wide = wide })
		local Th = W.Theme
		local sheet = W.UI.OpenShelf()
		w:advance(1)
		local function corners() return sheet.card.corners ~= nil and sheet.card.corners:IsShown() end
		if Th.GlassWindow() then eq(corners(), not wide, wide and "page all round it" or "on the tab strip") end
		Th.SetTheme("daylight")
		w:advance(0.5)
		if wide then eq(corners(), false, "another theme") end
		-- where the bar stands, the round corner begins this far over the card's foot
		local R, inset = Th.Look("sheet.radius"), sheet.card:GetRight() - sheet.scroll.edgeFade.track:GetRight()
		local round = inset < R and R - math.sqrt(R * R - (R - inset) * (R - inset)) or 0
		ok(sheet.scroll.edgeFade.track:GetBottom() - sheet.card:GetBottom() >= round + 4, "the bar is inside the corner")
		done(w)
	end
end)

test("v3 recap finish: the month's card says it in one line in both widths", function() trueWidths(function()
	for _, wide in ipairs({ false, true }) do
		local w, W, tr = rider(12, { wide = wide, day = 3 })
		ok(tr.wrapCard and tr.wrapCard:IsVisible(), "control: the card")
		ok(oneLine(W, tr.wrapCard.title), "one line: " .. tr.wrapCard.title.wuberText)
		done(w)
	end
end) end)

test("v3 recap finish: wide, the month's list ends where the Share button ends; a page's bar begins as a round dot", function()
	local w, W, _, today = rider(12, { wide = true, day = 3 })
	local Mod = W.Mod("UI.Rider.Wrapped")
	Mod.Open(today.year, today.month - 1)
	local st = Mod.Story()
	for i, bar in ipairs(st.bars) do
		ok(bar.fill:GetWidth() >= bar.fill:GetHeight(), "bar " .. i .. ": " .. bar.fill:GetWidth() .. " wide")
	end
	w:advance(1)
	ok(math.abs(Mod.Summary().card:GetBottom() - st.share:GetBottom()) < 0.5, "one line at the foot")
	done(w)
end)

test("v3 recap finish: no fact of a week or a month wears the sign of danger", function()
	local w, W, tr = rider(1)
	local card = W.Mod("UI.Rider.Wrapped").Facts(tr.body)
	local sign = W.Theme.Icon(tr.body, "shield", 14, "quiet", "ARTWORK")
	for _, id in ipairs({ "places", "saved", "driver", "drove", "gold", "riders", "rides", "summons", "gained" }) do
		card:Set(nil, { { id = id, value = "9", label = "What it is" } })
		ok(table.concat({ card.rows[1].icon:GetTexCoord() }, " ") ~= table.concat({ sign:GetTexCoord() }, " "), id)
	end
	done(w)
end)

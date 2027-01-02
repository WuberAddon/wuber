-- The rows of the drivers' list (Wuber/UI/Rider/Cards.lua): a row painted through many drivers looks exactly like a row painted once
-- with the last of them (shown, size, anchors, text, colours), at every width and name length, with Daylight UI loaded; and a refresh
-- of a long list that changes nothing leaves the rows alone. (3.0.0: the rows are drawn anew; the same promises.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")
local Row = dofile(T.dir .. "/v3_drivers/row.lua")

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	Daylight.attach(T.H, w, r, { unitFrames = true, flightTimer = false })
	local favs = {}
	r.W.IsFav = function(key) return favs[key] == true end
	return w, r, favs
end

local STEPS = {
	{ },
	{ fav = true },
	{ fav = true, badge = "bolt" },
	{ fav = true, badge = "bolt", danger = 1 },
	{ badge = "star", danger = 2, rank = 3 },
	{ badge = "star", danger = 2, rank = 3, hour = true },
	{ badge = "star", danger = 2, rank = 3, hour = true, creator = true },
	{ creator = true, state = "paused" },
	{ danger = 1 },
	{ },
}

local NAMES = { "Ann", "Farra's Rides", "A Very Long Service Name For Drivers", "A Very Long Service Name For Drivers That Wraps Twice Over On A Narrow Card" }

local function driver(step, name)
	return { name = "Farra Way", dest = "Ratchet", price = 5000, service = name, heard = 1000000, badge = step.badge, danger = step.danger,
		rank = step.rank, wuberHour = step.hour, creator = step.creator, state = step.state }
end
local function look(host) return CC.look(CC.collect(host)) end

test("perf cards: a row painted through many states looks like a row painted once with the last, at every width and name", function()
	local w, r, favs = setup()
	for _, wide in ipairs({ 340, 260, 200 }) do
		local used
		for ni, name in ipairs(NAMES) do
			for si, step in ipairs(STEPS) do
				favs["farra way"] = step.fav == true
				local d = driver(step, name)
				used = Row(r, d, used, wide)
				used = Row(r, d, used, wide) -- and again, as a refresh does
				local twin = Row(r, d, nil, wide)
				eq(look(used), look(twin), ("name %d, step %d, width %d"):format(ni, si, wide))
				twin:Hide()
			end
		end
		used:Hide()
	end
	T.clean(w)
end)

test("perf cards: nothing on a row lies over something else or leaves the row, at every width and name", function()
	local w, r, favs = setup()
	local H = T.H
	for _, wide in ipairs({ 340, 324, 260 }) do
		for ni, name in ipairs(NAMES) do
			for si, step in ipairs(STEPS) do
				favs["farra way"] = true
				local row = Row(r, driver(step, name), nil, wide)
				local parts = {}
				for _, part in ipairs({ "avatar", "title", "medal", "glow", "shield", "tag", "heart", "price", "ride", "sub" }) do
					local f = row[part]
					if f and f:IsShown() then
						local b = H.rect(f)
						-- (words are as wide as they are drawn; the heart's button is larger than its picture)
						local wd, x = b.w, b.l
						if f.GetStringWidth and part ~= "price" then wd = math.min(b.w, f:GetStringWidth()) end
						if part == "heart" then x, wd = b.l + b.w / 2 - 6, 12 b = { l = b.l, w = b.w, b = b.b + b.h / 2 - 6, h = 12 } end
						parts[#parts + 1] = { part, x, x + wd, b.b, b.b + b.h }
					end
				end
				local R = H.rect(row)
				for i, a in ipairs(parts) do
					local at = ("%s: name %d, step %d, width %d"):format(a[1], ni, si, wide)
					ok(a[2] >= R.l - 1 and a[3] <= R.l + R.w + 1, "inside sideways, " .. at)
					ok(a[4] >= R.b - 1 and a[5] <= R.b + R.h + 1, "inside in height, " .. at)
					for k = i + 1, #parts do
						local b = parts[k]
						ok(math.min(a[3], b[3]) - math.max(a[2], b[2]) <= 0.6 or math.min(a[5], b[5]) - math.max(a[4], b[4]) <= 2.1, "over the " .. b[1] .. ", " .. at)
					end
				end
				row:Hide()
			end
		end
	end
	T.clean(w)
end)

test("perf cards: a refresh of a list of 20 that changes nothing leaves every row alone; one new fare paints one row", function()
	local w, r = setup()
	local W = r.W
	W.SetAdvanced(true)
	for key in pairs(W.drivers) do W.drivers[key] = nil end
	for i = 1, 20 do
		local d = driver(STEPS[(i - 1) % #STEPS + 1], "Rides " .. i)
		d.name = "Farra" .. string.char(96 + i) .. " Way"
		d.key, d.queue, d.price, d.heard = W.Key(d.name), 0, 5000 + i, r.env.GetTime()
		W.drivers[d.key] = d
	end
	local List = W.Mod("UI.Rider.ListBar")
	local Cards = W.Mod("UI.Rider.Cards")
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(324, 900)
	host:SetPoint("CENTER")
	local list = W.Theme.List(host, { build = Cards.BuildRow, paint = Cards.PaintRow, fields = Cards.ROW_FIELDS, gap = "gap.small", scroll = false })
	list:SetPoint("TOPLEFT")
	list:SetWidth(324)
	local allocKB = dofile(T.dir .. "/lib/alloc.lua")(T.H)
	local data = List.Data()
	list:Set(data.items)
	list:Set(List.Data(nil, data).items)
	-- (2.8.2: 20.3 KB for the 20 cards of a refresh, no more than 26. Now: the rows, their data and the order 12 KB; UI.Drivers, which
	-- makes the views of all drivers for every page that asks, 29 KB more)
	local still = allocKB(function() list:Set(List.Data(nil, data).items) end)
	for _, d in pairs(W.drivers) do d.heard = d.heard - 1 end -- a tick of the clock: only how long ago they were heard is new
	local tick = allocKB(function() list:Set(List.Data(nil, data).items) end)
	local real, views = W.UI.Drivers, W.UI.Drivers()
	W.UI.Drivers = function() return views end
	local own = allocKB(function() list:Set(List.Data(nil, data).items) end)
	W.UI.Drivers = real
	local drawn = allocKB(function() list:Set(data.items) end)
	print(("perf cards: 20 rows: %.1f KB garbage a refresh, %.1f KB when the clock moves; %.1f KB without UI.Drivers, %.1f KB the rows alone"):format(still, tick, own, drawn))
	ok(own < 15, ("garbage per refresh, the list's own: %.1f KB"):format(own))
	ok(drawn < 2, ("garbage of the rows alone: %.1f KB"):format(drawn))
	ok(still < 46, ("garbage per refresh, all of it: %.1f KB"):format(still))
	ok(tick < 46, ("garbage per tick: %.1f KB"):format(tick))
	local objs = {}
	for _, it in ipairs(data.items) do for _, x in ipairs(CC.collect(list:Row(it.id))) do objs[#objs + 1] = x end end
	local n = CC.count(objs)
	local painted, paint = 0, W.Theme.SetFont
	n.on = true
	for _ = 1, 5 do list:Set(List.Data(nil, data).items) end
	n.on = false
	print(("perf cards: 5 refreshes of 20 rows with nothing new: %d calls, %d of them words or colours"):format(n.all, (n.SetText or 0) + (n.SetTextColor or 0) + (n.SetVertexColor or 0)))
	-- (2.8.2 painted every row again: 309 calls a refresh)
	eq((n.SetText or 0) + (n.SetTextColor or 0) + (n.SetVertexColor or 0) + (n.SetTexture or 0), 0, "no words, colours or pictures are set again")
	ok(n.all <= 5 * 240, "calls: " .. n.all)
	eq(n.SetAlpha or 0, 0, "no alpha is written again")
	for _, d in pairs(W.drivers) do d.heard = d.heard - 1 end
	n.all, n.on = 0, true
	list:Set(List.Data(nil, data).items)
	n.on = false
	print(("perf cards: a tick of the clock: %d calls"):format(n.all))
	ok(n.all <= 240, "calls of a tick: " .. n.all)
	eq((n.SetText or 0) + (n.SetTextColor or 0) + (n.SetVertexColor or 0) + (n.SetTexture or 0), 0, "and it draws nothing")
	W.Theme.SetFont = function(...) painted = painted + 1 return paint(...) end
	data.items[7].view.raw = nil
	W.drivers[data.items[7].key].price = 7777
	local id = data.items[7].id
	n.SetText, n.on = 0, true
	list:Set(List.Data(nil, data).items)
	n.on = false
	W.Theme.SetFont = paint
	ok(painted > 0 and n.SetText > 0 and n.SetText <= 5, "one row's words: " .. n.SetText)
	eq(list:Row(id).priceText, W.Money(7777))
	T.clean(w)
end)

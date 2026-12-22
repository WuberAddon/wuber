-- Version 3, the driver list: the rule for the words on a row. In every language, with long prices and long places: the words under the
-- name end before the fare begins, no two texts touch, and two that stand over each other are at least 3 apart. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local Row = dofile(T.dir .. "/v3_drivers/row.lua")
local APART, AIR, RIM = 3, 3, 5 -- (RIM: over and under the words of a row that lies on a card)

local PLACES = { "Undercity", "Orgrimmar", "Thunder Bluff", "Light's Hope Chapel", "Feathermoon Stronghold", "Booty Bay" }
local PRICES = { 5000, 10000, 17500, 125000, 1234567 }
local NAMES = { "Lou's Rides", "A Very Long Service Name For Drivers", "Farraswonderfulsummons" }
local KINDS = { -- (the first three are what most lists are made of)
	{},
	{ avgSummon = 45 },
	{ state = "busy", queue = 12 },
	{ team = 1 },
	{ state = "busy", queue = 12, team = 1 },
	{ avgSummon = 45, wuberHour = true },
	{ rank = 5400, danger = 2, state = "busy", queue = 3 },
	{ team = 1, note = "Whisper me when you are ready" },
	{ state = "paused", creator = true, rank = 60 },
	{ summoner = "Ivy Moss", vig = true, rank = 700, seats = 0 },
	{ team = 1, danger = 1, listed = true, note = "Back at eight" },
	{ note = "Back at eight" }, -- (this one has room in every language)
}
-- the letters of a text as drawn: left, right, bottom, top. (One line: as tall as its size. A font for Chinese has a taller line, with
-- empty room over and under the letters.)
local function ink(W, fs)
	local b = H.rect(fs)
	local i = E.inkOf(fs, { l = b.l, b = b.b, w = b.w, h = b.h, r = b.l + b.w, t = b.b + b.h })
	local out = { l = i.l, r = i.r, b = i.b, t = i.t }
	if fs:GetNumLines() <= 1 then
		local mid, half = (i.t + i.b) / 2, W.Theme.TextHeight(fs, 1) / 2
		out.b, out.t = mid - half, mid + half
	end
	return out
end
local TEXTS = { "title", "sub", "more", "price", "tag" }

local function check(W, row, wide, at)
	local R = H.rect(row)
	local top, bottom = R.b + R.h, R.b
	local inks = {}
	for _, name in ipairs(TEXTS) do
		local fs = row[name]
		if fs and fs:IsShown() and (fs.wuberText or fs:GetText() or "") ~= "" then inks[#inks + 1] = { name, ink(W, fs) } end
	end
	local high, low = -1e9, 1e9
	for i, a in ipairs(inks) do
		local x = a[2]
		ok(x.l >= R.l - 0.5 and x.r <= R.l + wide + 0.5, a[1] .. " inside the row, " .. at)
		high, low = math.max(high, x.t), math.min(low, x.b)
		for k = i + 1, #inks do
			local b, y = inks[k][1], inks[k][2]
			if math.min(x.r, y.r) - math.max(x.l, y.l) > 0 then
				local apart = math.max(x.b - y.t, y.b - x.t)
				ok(apart >= APART - 0.01, ("%s and %s are %.1f apart, %s"):format(a[1], b, apart, at))
			else -- (beside each other)
				local apart = math.max(y.l - x.r, x.l - y.r)
				local level = math.min(x.t, y.t) - math.max(x.b, y.b) > 0
				ok(not level or apart >= 2.99, ("%s and %s are %.1f from each other, %s"):format(a[1], b, apart, at))
			end
		end
	end
	local air = row.kind and RIM or AIR
	ok(top - high >= air - 0.01 and low - bottom >= air - 0.01, ("air over %.1f and under %.1f, %s"):format(top - high, low - bottom, at))
	ok(math.abs((top - high) - (low - bottom)) <= 2.01, ("the same over and under: %.1f and %.1f, %s"):format(top - high, low - bottom, at))
	local price = H.rect(row.price)
	for _, t in ipairs(inks) do
		if t[1] == "sub" then ok(t[2].r <= price.l - 3, "the second line ends where the fare begins, " .. at) end
	end
	local ride = row.ride:IsShown() and H.rect(row.ride) or nil
	for _, t in ipairs(inks) do
		if ride then ok(t[2].r <= ride.l - 3, t[1] .. " ends before Ride, " .. at) end
		ok(t[2].l >= H.rect(row.avatar).l + H.rect(row.avatar).w + 3, t[1] .. " starts after the picture, " .. at)
	end
end

for _, loc in ipairs({ "enUS", "deDE", "ruRU", "frFR", "zhCN" }) do
	test("v3 drivers layout: no words run under the fare or touch each other, " .. loc, function()
		H.textMetrics = TL
		local ran, why = pcall(function()
			local w = T.newWorld()
			local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080, locale = loc })
			w:advance(15)
			local W = r.W
			local listed
			W.GroupFinder.ListedZone = function() return listed and "Orgrimmar" or nil end
			local n, usual, short, quiet, host, used = 0, 0, 0, false, nil, nil
			local noted = 0
			W.DriverList.Quiet = function() return quiet end
			for _, wide in ipairs({ 324, 420 }) do
				for ki, kind in ipairs(KINDS) do
					for _, place in ipairs(PLACES) do
						for _, price in ipairs(PRICES) do
							for _, name in ipairs(NAMES) do
								listed, quiet = kind.listed, price == 5000
								local d = { dest = place, price = price, name = "Lou Quill", service = name, key = "lou quill" }
								for k, v in pairs(kind) do d[k] = v end
								used, _, host = Row(r, d, used, wide)
								host:SetWidth(wide)
								n = n + 1
								local at = ("%s, %d wide, kind %d, %s, %s, %s: %s"):format(loc, wide, ki, place, used.priceText, name, tostring(used.subText))
								check(W, used, wide, at)
								if kind.note then -- (whole or not at all, and never for a line more)
									local says, high = used.subText, used:GetHeight()
									local whole = says:find(kind.note, 1, true) ~= nil
									ok(whole or not says:find(kind.note:match("^%S+"), 1, true), "half a note, " .. at)
									if whole then noted = noted + 1 end
									d.note = nil
									used = Row(r, d, used, wide)
									eq(high, used:GetHeight(), "the note costs no line, " .. at)
								end
								if ki <= 3 and name == "Lou's Rides" and not quiet and price < 1000000 then
									usual = usual + 1
									if used:GetHeight() <= 34 then short = short + 1 end
								end
							end
						end
					end
				end
			end
			ok(n >= 1000, "rows: " .. n)
			ok(noted > 0, "some notes find room")
			-- (a wait at the longest place names takes a line more)
			ok(short >= usual * 0.9, ("an ordinary row is 34 high: %d of %d"):format(short, usual))
			used:Hide()
			eq(#w.errors, 0, tostring(w.errors[1]))
			T.clean(w)
		end)
		H.textMetrics = nil
		if not ran then error(why, 0) end
	end)
end

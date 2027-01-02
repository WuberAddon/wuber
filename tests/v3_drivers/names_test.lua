-- Version 3, the driver list: a driver under their own name, up to the longest the game takes (twelve letters and twelve), with every mark a
-- row can have at once. In every language, folded and wide, on Home and in the list for one place: the name is on one line, the fare stands
-- beside Ride, the words start under the name, no mark touches a word, and nothing is squeezed into a column. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local TL = dofile(T.dir .. "/../tools/preview/textlayout.lua")
local Row = dofile(T.dir .. "/v3_drivers/row.lua")

local NAMES = { "Tamm Forrest", "Nerethis Shadowvale", "Bartholomewx Strongarmers", "Wolfgangster Shadowmender" }
local PRICES = { 5000, 30000, 125000, 1250000 }
local KINDS = {
	{ rank = 12, glow = 2, danger = 2, avgSummon = 28 },
	{ rank = 5400, glow = 4, creator = true, wuberHour = true, avgSummon = 28 },
	{ rank = 5400, glow = 4, creator = true, wuberHour = true, danger = 2, avgSummon = 28 },
	{ rank = 640, glow = 1, danger = 1, state = "busy", queue = 3, team = 1 },
	{ rank = 33, danger = 2, state = "paused", team = 1 },
}

local function rectOf(f)
	local b = H.rect(f)
	return { l = b.l, r = b.l + b.w, b = b.b, t = b.b + b.h }
end
-- a text as wide as its letters, and as tall as they are on one line
local function letters(W, fs)
	local b = rectOf(fs)
	local wide = math.min(b.r - b.l, fs:GetStringWidth())
	if fs:GetJustifyH() == "RIGHT" then b.l = b.r - wide else b.r = b.l + wide end
	if fs:GetNumLines() <= 1 then
		local mid, half = (b.t + b.b) / 2, W.Theme.TextHeight(fs, 1) / 2
		b.b, b.t = mid - half, mid + half
	end
	return b
end
local function middle(b) return (b.t + b.b) / 2 end

local function check(W, row, at)
	local title, price, ride = letters(W, row.title), letters(W, row.price), row.ride:IsShown() and rectOf(row.ride) or nil
	eq(1, row.title:GetNumLines(), "the name is on one line, " .. at)
	ok(not H.truncation(row.title), "the whole name, " .. at)
	eq(1, row.price:GetNumLines(), "the fare is on one line, " .. at)
	local things = { { "the name", title }, { "the fare", price } }
	if ride then -- (a paused driver's row has no Ride)
		things[3] = { "Ride", ride }
		ok(math.abs(middle(price) - middle(ride)) <= 1 and price.r <= ride.l and ride.l - price.r <= 8, "the fare stands beside Ride, " .. at)
	end
	for _, name in ipairs({ "sub", "more" }) do
		local fs = row[name]
		if fs and fs:IsShown() then
			local b = letters(W, fs)
			things[#things + 1] = { name, b }
			-- (a busy driver's words may need a second line in the longest languages, but then as wide as the row: never a column)
			local lines, wide = fs:GetNumLines(), b.r - b.l
			ok(lines <= 1 or name == "more" and lines == 2 and wide >= 200, ("%s takes %d lines, %.0f wide, %s"):format(name, lines, wide, at))
			local beside = math.abs(middle(b) - middle(title)) <= 1 -- (a quiet row has its words beside the name)
			ok(beside or math.abs(b.l - title.l) <= 0.6, ("%s starts %.1f from the name's edge, %s"):format(name, b.l - title.l, at))
		end
	end
	local signs = 0
	for _, sign in ipairs(row.signs) do
		if sign:IsShown() then
			signs = signs + 1
			local b = rectOf(sign)
			b.r = math.min(b.r, b.l + sign.wide)
			things[#things + 1] = { "sign " .. signs, b }
		end
	end
	local heart, mid = rectOf(row.heart), nil
	mid = (heart.l + heart.r) / 2
	things[#things + 1] = { "the heart", { l = mid - 6.5, r = mid + 6.5, b = middle(heart) - 6.5, t = middle(heart) + 6.5 } }
	local all = rectOf(row)
	for i, a in ipairs(things) do
		local x = a[2]
		ok(x.l >= all.l - 0.5 and x.r <= all.r + 0.5 and x.b >= all.b - 0.5 and x.t <= all.t + 0.5, a[1] .. " is inside the row, " .. at)
		for k = i + 1, #things do
			local y = things[k][2]
			local over = math.min(math.min(x.r, y.r) - math.max(x.l, y.l), math.min(x.t, y.t) - math.max(x.b, y.b))
			ok(over <= 0.01, ("%s and %s lie %.1f over each other, %s"):format(a[1], things[k][1], over, at))
		end
	end
	return signs
end

for _, loc in ipairs({ "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	test("v3 drivers names: the longest name with every mark is read at a glance, " .. loc, function()
		H.textMetrics = TL
		local ran, why = pcall(function()
			local w = T.newWorld()
			local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", screenW = 1920, screenH = 1080, locale = loc })
			w:advance(15)
			local W = r.W
			local Cards = W.Mod("UI.Rider.Cards")
			local glow, most, n = 0, 0, 0
			W.GlowOf = function() return glow end
			W.DriverList.Quiet = function(d) return d.price == 5000 end
			local row, host
			for _, wide in ipairs({ 324, 420 }) do
				for ki, kind in ipairs(KINDS) do
					for _, name in ipairs(NAMES) do
						for _, price in ipairs(PRICES) do
							for _, place in ipairs({ "", "Gadgetzan" }) do
								glow = kind.glow or 0
								local d = { dest = "Gadgetzan", price = price, name = name, who = name, service = name, key = W.Key(name) }
								for k, v in pairs(kind) do d[k] = v end
								if not row then row, _, host = Row(r, d, nil, wide) end
								host:SetWidth(wide)
								d.state, d.team, d.queue, d.heard = d.state or "open", d.team or 3, d.queue or 0, r.env.GetTime()
								Cards.PaintRow(row, Cards.RowInto({ id = d.key }, d, place ~= "" and place or nil))
								row.heart:Show()
								row:Fit(wide)
								n = n + 1
								most = math.max(most, check(W, row, ("%s, %d wide, kind %d, %s, %s, %s: %s"):format(loc, wide, ki, name, row.priceText,
									place, tostring(row.subText))))
							end
						end
					end
				end
			end
			ok(n == 320 and most == 4, ("rows %d, marks at once %d"):format(n, most))
			row:Hide()
			eq(#w.errors, 0, tostring(w.errors[1]))
			T.clean(w)
		end)
		H.textMetrics = nil
		if not ran then error(why, 0) end
	end)
end

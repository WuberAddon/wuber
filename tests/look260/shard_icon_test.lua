-- (2.6.0) The driver status strip shows the soul shard as its picture plus the number, no word "shards": players see it is a shard
-- from the picture (Media/soulshard.tga, the maintainer's design C, still at every effects setting). The words are the gauge's
-- tooltip (the one it always had, extended), and they come back on the strip when the picture cannot be made. The red warning
-- colour stays on the number, and the picture never gives way to a long fare (the fare finds its room another way).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the real strip of a Warlock with this many shards; before (a function of the client) runs before the console is built
local function strip(locale, shards, before)
	local w = T.newWorld()
	local opts = { spot = "Ratchet", class = "WARLOCK", shards = shards }
	if locale then opts.locale, opts.languageOn = locale, true end
	local c = w:addClient("Anita", opts)
	local W = c.W
	local now = { place = "Ratchet", rides = 3, copper = 0 }
	W.Drive.Dest = function() return now.place end
	W.Drive.Today = function() return now.rides, now.copper end
	W.Driver.Today = W.Drive.Today
	if before then before(c) end
	T.openDrive(c)
	W.UI.ShowDrive("console")
	w:advance(2)
	local function put(place, price, rides, copper)
		now.place, now.rides, now.copper = place, rides, copper
		W.Drive.char().price = price
	end
	put("Ratchet", 5000, 3, 0)
	W.Driver.RefreshNow()
	return w, c, W.Driver.ui.console, put
end

local function pictureShown(g) return g.crystal ~= nil and g.crystal:IsShown() and true or false end
local function value(v, frame) if type(v) == "function" then return v(frame) end return v end
local function near(a, b) return math.abs(a - b) < 0.01 end

for _, locale in ipairs({ false, "deDE" }) do
	local name = locale or "enUS"

	test("shard icon 1: the strip shows the number and the picture, no word for shards (" .. name .. ")", function()
		for _, n in ipairs({ 20, 12, 1 }) do
			local w, c, v = strip(locale, n)
			local W = c.W
			local g = v.status.fuel
			local words = W.Plural(n, "%d shard", "%d shards")
			ok(words:find("%d"), name .. ": setup: the count words carry the number (" .. words .. ")")
			eq(g.num.wuberText, tostring(n), name .. ", " .. n .. " shards: the strip says the number alone")
			ok(pictureShown(g), name .. ", " .. n .. " shards: the picture shows")
			local path = g.crystal.GetTextureFilePath and g.crystal:GetTextureFilePath()
			local base = type(path) == "string" and (path:match("([^\\/]+)$") or path) or nil
			if base == "icons" and W.Theme.ATLAS.soulshard then
				local l, r, t, b = g.crystal:GetTexCoord()
				local c = W.Theme.ATLAS.soulshard
				ok(math.abs(l - c[1]) < 1e-4 and math.abs(r - c[2]) < 1e-4 and math.abs(t - c[3]) < 1e-4 and math.abs(b - c[4]) < 1e-4, name .. ": it is the soul shard picture")
			else
				eq(base, "soulshard", name .. ": it is the soul shard picture")
			end
			eq(g.w, g.textW + 5 + g.ch + 3, name .. ": the gauge's width is the number, a gap, the picture and a spare 3")
			-- the count's own word appears nowhere on the strip
			local word = words:gsub("%d+", ""):gsub("^%s+", ""):gsub("%s+$", "")
			ok(word ~= "", name .. ": setup: the count words have a word")
			for _, fs in ipairs({ g.num, v.status.word, v.status.rides, v.status.gold, v.fare.text }) do
				local text = fs:GetText() or ""
				ok(not text:find(word, 1, true), name .. ": '" .. text .. "' on the strip has no '" .. word .. "'")
			end
			-- the picture is the label at the gauge's right end, after the number, clear of the fare
			ok(g.crystal:GetLeft() >= g.num:GetLeft() + 4, name .. ": the picture after the number")
			ok(g.crystal:GetRight() <= g:GetRight() + 0.01 and g.crystal:GetLeft() >= g:GetLeft() - 0.01, name .. ": the picture inside the gauge")
			ok(g.crystal:GetRight() + 2 <= v.fare:GetLeft() + 0.01, name .. ": clear of the fare")
			eq(#w.errors, 0, name .. ": no Lua errors")
			T.clean(w)
		end
	end)

	test("shard icon 2: the gauge's one tooltip carries the count in words (" .. name .. ")", function()
		local w, c, v = strip(locale, 12)
		local W = c.W
		local g = v.status.fuel
		local tip = g.wuberTip
		ok(type(tip) == "table", name .. ": the gauge has a tooltip")
		local words = W.Plural(12, "%d shard", "%d shards")
		eq(value(tip.title, g), words, name .. ": its title is the count in words, the same translated words as before")
		local text = value(tip.text, g)
		ok(type(text) == "string" and text ~= "", name .. ": and it says what the count is made of: " .. tostring(text))
		ok(text:find("12", 1, true), name .. ": with the number (" .. tostring(text) .. ")")
		-- one count, one tooltip: the same words after a new count, and the plain heading for an unknown one
		local D = W.Driver
		local real = D.FuelInfo
		D.FuelInfo = function() return 1, "red", "tip", 0.1 end
		D.PaintFuel(g)
		eq(value(tip.title, g), W.Plural(1, "%d shard", "%d shards"), name .. ": 1 shard says the singular")
		D.FuelInfo = function() return nil, "off", "unknown", 0 end
		D.PaintFuel(g)
		eq(value(tip.title, g), W.L["Soul Shards"], name .. ": an unknown count has the heading")
		D.FuelInfo = real
		D.PaintFuel(g)
		eq(g.wuberTip, tip, name .. ": still the one tooltip")
		-- the gauge is not secure: no secure template, mouse over it works in a fight too
		eq(g:GetObjectType(), "Frame", name .. ": a plain frame")
		w:enterCombat(c)
		D.PaintFuel(g)
		eq(value(tip.title, g), words, name .. ": in a fight the tooltip still has the words")
		w:leaveCombat(c)
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)

	test("shard icon 3: with no picture the words come back: the count is never a bare number (" .. name .. ")", function()
		local w, c, v = strip(locale, 12, function(client)
			local Th = client.W.Theme
			local orig = Th.Tex
			Th.Tex = function(parent, tex, ...) if tex == "soulshard" then return nil end return orig(parent, tex, ...) end
		end)
		local W = c.W
		local g = v.status.fuel
		eq(g.crystalOn, false, name .. ": the picture could not be made")
		eq(g.num.wuberText, W.Plural(12, "%d shard", "%d shards"), name .. ": the words are on the strip")
		ok(not pictureShown(g), name .. ": no picture")
		eq(g.w, g.textW, name .. ": the gauge is as wide as the words")
		ok(v.fare.text:IsTruncated() ~= true and v.status.gold:IsTruncated() ~= true, name .. ": the rest of the strip is whole")
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)

	test("shard icon 4: the picture never gives way: a long fare and a full day's take change the rest of the strip, not the shard (" .. name .. ")", function()
		local w, c, v, put = strip(locale, 12)
		local D = c.W.Driver
		local g = v.status.fuel
		local w0 = g.w
		for _, place in ipairs({ "Ratchet", "Thunder Bluff", "Feathermoon Stronghold" }) do
			for _, price in ipairs({ 5000, 999999999 }) do
				for _, take in ipairs({ { 3, 0 }, { 9999, 999999999 } }) do
					put(place, price, take[1], take[2])
					D.RefreshNow()
					local what = name .. ": " .. place .. ", price " .. price .. ", take " .. take[2]
					ok(pictureShown(g) and g.crystalOn, what .. ": the picture is there")
					eq(g.num.wuberText, "12", what .. ": and the number")
					eq(g.w, w0, what .. ": the gauge keeps its width")
					ok(g.crystal:GetRight() <= g:GetRight() + 0.01, what .. ": the picture inside the gauge")
					ok(v.fare.text:IsTruncated() ~= true and v.status.gold:IsTruncated() ~= true, what .. ": the fare and the take are whole")
				end
			end
		end
		-- the long fare gave up its place's name (3.0.0: no row of its own under the strip); the picture did not leave to make room
		put("Feathermoon Stronghold", 999999999, 9999, 999999999)
		D.RefreshNow()
		ok(not v.fare.text:GetText():find("Feathermoon", 1, true), name .. ": the long fare is the price alone")
		ok(pictureShown(g), name .. ": and the picture stays")
		-- in a fight as well
		w:enterCombat(c)
		D.RefreshNow()
		ok(pictureShown(g) and g.num.wuberText == "12", name .. ": in a fight")
		w:leaveCombat(c)
		eq(#w.errors, 0, name .. ": no Lua errors")
		T.clean(w)
	end)

	test("shard icon 5: the warning colour stays on the number: red at the warning count, white above it (" .. name .. ")", function()
		local function rgb(fs) local r, g, b = fs:GetTextColor() return { r, g, b } end
		local function same(a, b) return near(a[1], b[1]) and near(a[2], b[2]) and near(a[3], b[3]) end
		local w, c, v = strip(locale, 2)
		local R = c.W.Theme.RGB
		local g = v.status.fuel
		eq(g.num.wuberText, "2", name .. ": the number")
		ok(same(rgb(g.num), { R("red") }), name .. ": 2 shards (at or below the warning): the number is red")
		eq(g.colour, "red", name .. ": the gauge says it warns")
		ok(pictureShown(g), name .. ": the picture shows with it")
		T.clean(w)
		w, c, v = strip(locale, 20)
		R = c.W.Theme.RGB
		g = v.status.fuel
		ok(same(rgb(g.num), { R("white") }), name .. ": 20 shards: the number is white")
		ok(g.colour ~= "red", name .. ": the gauge does not warn")
		T.clean(w)
	end)
end

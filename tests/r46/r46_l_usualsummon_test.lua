-- Round 46 group L: the usual summon time a driver sends (D field 21, d.avgSummon) on the rider's side. It used to stand at the end of
-- the booking card's grey line and on the driver's row; (3.0.0) nothing says it any more, and the lines are whole without it.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function find(f, text)
	for _, rg in ipairs({ f:GetRegions() }) do
		if rg.GetText and rg:GetText() == text and (not rg.IsVisible or rg:IsVisible()) then return rg end
	end
	for _, ch in ipairs({ f:GetChildren() }) do
		local got = find(ch, text)
		if got then return got end
	end
end

-- (design 2) a driver is a row now: the state words end the row's second line ("Ratchet · Group full"); a crew that is complete is not said (24 Dec)
local function inRow(f, tail)
	for _, rg in ipairs({ f:GetRegions() }) do
		local t = rg.GetText and rg:GetText()
		if type(t) == "string" then t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end -- (3.0.0: the row's line has its words in two tones)
		if type(t) == "string" and t:find("^Ratchet") and t:sub(-#tail) == tail and (not rg.IsVisible or rg:IsVisible()) then return rg end
	end
	for _, ch in ipairs({ f:GetChildren() }) do
		local got = inRow(ch, tail)
		if got then return got end
	end
end

-- any shown text with "sually about" in it (either place, either case)
local function anyUsual(f, out)
	out = out or {}
	for _, rg in ipairs({ f:GetRegions() }) do
		local t = rg.GetText and rg:GetText()
		if type(t) == "string" and t:find("sually about", 1, true) and (not rg.IsVisible or rg:IsVisible()) then out[#out + 1] = t end
	end
	for _, ch in ipairs({ f:GetChildren() }) do anyUsual(ch, out) end
	return out
end

local function world(fields)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	local d = { name = "Mia Runner", key = "mia runner", dest = "Ratchet", price = 5000, state = "open",
		team = 3, service = "Mia's Rides", heard = r.env.GetTime(), queue = 0 }
	for k, v in pairs(fields or {}) do if v == false then d[k] = nil else d[k] = v end end
	W.drivers["mia runner"] = d
	return w, r, W
end

local function confirm(fields)
	local w, r, W = world(fields)
	W.UI.Show("confirm", "mia runner")
	w:advance(2)
	return w, r, W
end

local function home(fields)
	local w, r, W = world(fields)
	W.UI.Show("home")
	if W.UI.RefreshNow then W.UI.RefreshNow() end
	w:advance(2)
	return w, r, W
end

test("r46 l: the booking card's grey line is the same whatever usual summon the driver sends", function()
	for _, case in ipairs({
		{ {}, "Ready to summon", "none sent" },
		{ { avgSummon = 45 }, "Ready to summon", "45 s" },
		{ { avgSummon = 59 }, "Ready to summon", "59 s" },
		{ { avgSummon = 900 }, "Ready to summon", "900 s" },
		{ { avgSummon = 45, queue = 2 }, "Ready to summon", "open but 2 waiting" },
		{ { avgSummon = 45, state = "busy", queue = 1 }, "Busy · 1 waiting", "busy" },
	}) do
		local w, r = confirm(case[1])
		ok(find(r.env.UIParent, case[2]), case[3] .. ": the line")
		eq(#anyUsual(r.env.UIParent), 0, case[3] .. ": nothing says usually")
		T.clean(w)
	end
end)

test("r46 l: the longest place and two friends to bring: the line is whole, and clear of the driver's card", function()
	local w, r = confirm({ avgSummon = 59, dest = "Feathermoon Stronghold", team = 1 })
	local fs = find(r.env.UIParent, "Bring 2 clickers · Open")
	ok(fs, "the whole line is there")
	ok(fs and not (fs.IsTruncated and fs:IsTruncated()), "never cut")
	-- (3.0.0: under the big words, which name the place, and over the driver's card)
	local s = r.W.UI.state.screens.confirm
	local box, card = T.H.rect(fs), T.H.rect(s.card)
	ok(box.b >= card.b + card.h + 8, "it stands clear of the driver's card: " .. box.b .. " over " .. card.b + card.h)
	T.clean(w)
end)

test("r46 l: a driver's row in the list is the same whatever usual summon they send", function()
	for _, case in ipairs({
		{ {}, "Ratchet", "none sent" },
		{ { avgSummon = 45 }, "Ratchet", "45 s" },
		{ { avgSummon = 120 }, "Ratchet", "120 s" },
		{ { avgSummon = 45, seats = 0 }, " · Group full", "group full" },
	}) do
		local w, r = home(case[1])
		ok(find(r.env.UIParent, "Mia's Rides"), case[3] .. ": control, the row is listed")
		ok(inRow(r.env.UIParent, case[2]), case[3] .. ": the row's words")
		eq(#anyUsual(r.env.UIParent), 0, case[3] .. ": nothing says usually")
		T.clean(w)
	end
end)

-- Round 33 group h: HUNT-118, the grey line on a busy driver's booking card is never cut.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local LINE = "Bring 2 clickers · Busy · about 2 min" -- (3.0.0: the place is in the title over it)

local function find(f, text)
	for _, rg in ipairs({ f:GetRegions() }) do
		if rg.GetText and rg:GetText() == text then return rg end
	end
	for _, ch in ipairs({ f:GetChildren() }) do
		local got = find(ch, text)
		if got then return got end
	end
end

local function card(state, team)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Crossroads", price = 5000, state = state,
		queue = 0, team = team, service = "Mia's Rides", heard = r.env.GetTime() }
	W.UI.Show("confirm", "mia runner")
	w:advance(2)
	return w, r, W
end

-- (the words wrap as in the game)
local function inRealWords(fn) return function() dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, fn) end end
test("r33 h: HUNT-118: a busy driver's long grey line is whole, on as many lines as it needs, and the driver begins under it", inRealWords(function()
	for _, narrow in ipairs({ false, true }) do
		local w, r = card("busy", 1)
		local fs = find(r.env.UIParent, LINE)
		ok(fs, "the grey line is there, in full")
		local s = r.W.UI.state.screens.confirm
		if narrow then -- (as in a language with longer words)
			fs:SetText(LINE .. " · " .. LINE)
			s.Lay()
			ok(fs:GetStringHeight() > r.W.Theme.TextHeight(fs, 1) * 1.5, "control: it needs a second line: " .. fs:GetStringHeight() .. " of " .. fs:GetWidth() .. " " .. tostring(fs:GetText()))
		end
		ok(fs:IsTruncated() ~= true, "not truncated")
		local line, driver = H.rect(fs), H.rect(s.card)
		ok(line.b >= driver.b + driver.h - 0.5, "the driver begins under its last line: " .. line.b .. " over " .. driver.b + driver.h)
		T.clean(w)
	end
end))

test("r33 h: HUNT-118: control, a short grey line stays on one line and is not truncated", function()
	local w, r = card("open", 3)
	local fs = find(r.env.UIParent, "Ready to summon")
	ok(fs, "the short line is there")
	ok(fs:GetStringHeight() < r.W.Theme.TextHeight(fs, 1) * 1.5, "one line")
	ok(fs:IsTruncated() ~= true, "not truncated")
	T.clean(w)
end)

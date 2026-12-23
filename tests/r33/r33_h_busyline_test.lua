-- Round 33 group h: HUNT-118, the grey line on a busy driver's booking card is never cut.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local LINE = "Crossroads · Bring 2 friends · Busy · about 2 min"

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

test("r33 h: HUNT-118: a busy driver's long grey line wraps to a second line, whole, and the card grows", function()
	local w0, r0 = card("open", 3)
	local fs0 = find(r0.env.UIParent, "Crossroads · Crew ready · Open")
	ok(fs0, "setup: short line present")
	local shortH = fs0:GetParent():GetHeight()
	T.clean(w0)
	local w, r = card("busy", 1)
	local fs = find(r.env.UIParent, LINE)
	ok(fs, "the grey line is there, in full")
	ok(fs.wuberWrapped, "it wraps instead of being cut")
	ok(fs:IsTruncated() ~= true, "not truncated")
	local row = fs:GetParent()
	local busyH = row:GetHeight()
	-- (3.0.0) the card holds two lines at the height it keeps; it grows when they need more. The same air over and under its words
	ok(busyH >= shortH and busyH <= shortH + 24, "the driver card holds a line more (" .. busyH .. " vs " .. shortH .. ")")
	local _, _, _, _, y = fs:GetPoint(1)
	local Th = r.W.Theme
	ok(-y + Th.TextHeight(fs, 2) <= busyH - 10, "both lines stand inside it, with air under them: " .. -y .. " + " .. Th.TextHeight(fs, 2) .. " in " .. busyH)
	T.clean(w)
end)

test("r33 h: HUNT-118: control, a short grey line stays on one line and is not truncated", function()
	local w, r = card("open", 3)
	local fs = find(r.env.UIParent, "Crossroads · Crew ready · Open")
	ok(fs, "the short line is there")
	ok(not fs.wuberWrapped, "one line")
	ok(fs:IsTruncated() ~= true, "not truncated")
	local row = fs:GetParent()
	ok(row:GetHeight() >= (fs:GetStringHeight() or 0), "row holds its text")
	T.clean(w)
end)

-- Round 46 group S: REV-r46-1, the booking card's headline for the longest place is never cut: it wraps
-- to a second line, and what sits under it moves down; a short place keeps one line. (3.0.0: the page's big words)
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function find(f, text)
	for _, rg in ipairs({ f:GetRegions() }) do
		if rg.GetText and rg:GetText() == text then return rg end
	end
	for _, ch in ipairs({ f:GetChildren() }) do
		local got = find(ch, text)
		if got then return got end
	end
end

local function card(dest, opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = (opts and opts.screenW) or 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = dest, price = 5000, state = "open",
		team = 3, service = "Mia's Rides", heard = r.env.GetTime() }
	W.UI.Show("confirm", "mia runner")
	w:advance(2)
	return w, r, W, W.UI.state.screens.confirm
end

test("r46 s: REV-r46-1: the longest place's headline is whole, and what stands under it is clear of it", function()
	local w, r, W, s = card("Feathermoon Stronghold")
	local fs = s.title
	eq(fs:GetText(), "Summon to Feathermoon Stronghold", "the words are whole")
	ok(fs:IsTruncated() ~= true, "not truncated")
	local hb, line, row = H.rect(fs), H.rect(s.sub), H.rect(s.card)
	ok(line.b + line.h <= hb.b + 0.5, "the grey line starts under the headline: " .. (line.b + line.h) .. " headline bottom " .. hb.b)
	ok(row.b + row.h <= line.b + 0.5, "and the driver's card under both")
	T.clean(w)
end)

test("r46 s: REV-r46-1: control, a short place keeps one line at the big size", function()
	local w, r, W, s = card("Undercity")
	local fs = s.title
	eq(fs:GetText(), "Summon to Undercity")
	ok(not fs.wuberWrapped, "one line")
	local w2, r2, W2, s2 = card("Feathermoon Stronghold")
	ok(H.rect(s2.title).h >= H.rect(fs).h - 0.5, "the long place has no less room")
	T.clean(w); T.clean(w2)
end)

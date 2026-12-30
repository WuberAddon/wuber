-- Design round 3, group R3 (the fix wave), as version 3 draws it: a rider's row over the game (44 high) stays 44 high at every width, for
-- what its tooltip or Options say as well (3.0.0: before, its chips took a third line below 295 wide). Options is 22 high in every row
-- and nothing lies on it. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = assert(loadfile(T.dir .. "/layout/engine.lua"))(H)
local function toBox(f)
	local r = H.rect(f)
	return r and { l = r.l, b = r.b, r = r.l + r.w, t = r.b + r.h } or nil
end

local function setup()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.Drive.GetAppState = function() return "ok" end
	W.Drive.RideCount = function() return 1 end
	local parent = a.env.CreateFrame("Frame", nil, a.env.UIParent)
	parent:SetSize(400, 300)
	parent:SetPoint("CENTER")
	parent:Show()
	w.W = W
	return w, W.Driver, parent
end

local function row(D, parent, wdt, base, c)
	local r = D.Row(parent, wdt)
	r:SetHeight(base)
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	D.PaintRow(r, c or { name = "Dan Rider", state = "joined", source = "whisper", at = 1000 }, 1000)
	return r
end

test("d3 r3 rows: a mini console row stays compact at every width, nothing on Options (280 to 420)", function()
	local w, D, parent = setup()
	local both, less = 0, 0
	for wdt = 280, 420, 4 do
		local r = row(D, parent, wdt, 44)
		eq(r:GetHeight(), 44, "two lines at " .. wdt)
		local rbox, shown = toBox(r), 0
		ok(E.inside(toBox(r.more), rbox, E.K.SLOP), "Options inside row at " .. wdt)
		ok(not r.more.label:IsTruncated(), "Options not cut at " .. wdt)
		ok(r.more:GetHeight() >= r.more.label:GetStringHeight(), "the button holds its word at " .. wdt)
		for _, part in ipairs({ r.again or false, r.getapp or false }) do
			if part and part:IsShown() then
				shown = shown + 1
				ok(E.inside(toBox(part), rbox, E.K.SLOP), "inside the row at " .. wdt)
				local iw, ih = E.inter(toBox(r.more), toBox(part))
				ok(iw <= E.K.SLOP or ih <= E.K.SLOP, "clear of Options at " .. wdt)
			end
		end
		if shown == 2 then both = both + 1 else less = less + 1 end
		r:Hide()
	end
	ok(less > 0, "setup: at some width there is no room for both (" .. less .. ")")
	T.clean(w)
end)

test("d3 r3 rows: the Options button is 22 high in every row, in the middle of the first two lines", function()
	local w, D, parent = setup()
	for _, base in ipairs({ 44, 52 }) do
		local r = row(D, parent, 340, base)
		local top = r.more:GetTop()
		eq(r.more:GetHeight(), 22, base .. ": 22")
		ok(math.abs((r:GetTop() - (top + r.more:GetBottom()) / 2) - base / 2) < 0.01, base .. ": in the middle")
		D.PaintRaidRow(r, { name = "Ivy Moss", asked = 990, state = "queued", tries = 0 }, 1000)
		eq(r.more:GetHeight(), 22, base .. ": a raid row: 22")
		eq(r:GetHeight(), base, base .. ": and as high as the list made it")
		eq(r.more:GetTop(), top, base .. ": at the same place")
		r:Hide()
	end
	T.clean(w)
end)

test("d3 r3 rows: in the console what does not fit the line takes a third one", function()
	local w, D, parent = setup()
	w.W.Drive.GetAppState = function() return "queued" end -- (3.0.0: the row has the button only while it waits)
	local real = D.Stations
	D.Stations = function() return { "Undercity", "Orgrimmar" } end
	local r = row(D, parent, 300, 52, { name = "Dan Rider", state = "joined", source = "whisper", at = 1000, station = "Undercity" })
	ok(r.station:IsShown() and r.again:IsShown() and r.getapp:IsShown(), "setup: the place, the rides and the button")
	ok(r:GetHeight() > 52, "the row grew (" .. r:GetHeight() .. ")")
	local rbox = toBox(r)
	for _, part in ipairs({ r.station, r.again, r.getapp }) do
		local iw, ih = E.inter(toBox(r.more), toBox(part))
		ok(iw <= E.K.SLOP or ih <= E.K.SLOP, "clear of Options")
		ok(E.inside(toBox(part), rbox, E.K.SLOP), "inside the row")
	end
	D.Stations = real
	T.clean(w)
end)

test("d3 r3 rows: a small row with a place and rides stays two lines, both clear of Options", function()
	local w, D, parent = setup()
	local real = D.Stations
	D.Stations = function() return { "Undercity", "Orgrimmar" } end
	local seen = 0
	for wdt = 268, 420, 4 do
		local r = row(D, parent, wdt, 44, { name = "Dan Rider", state = "joined", source = "whisper", at = 1000, station = "Undercity" })
		eq(r:GetHeight(), 44, "two lines at " .. wdt)
		local rbox = toBox(r)
		for _, part in ipairs({ r.station or false, r.again or false }) do
			if part and part:IsShown() then
				seen = seen + 1
				local iw, ih = E.inter(toBox(r.more), toBox(part))
				ok(iw <= E.K.SLOP or ih <= E.K.SLOP, "clear of Options at " .. wdt)
				ok(E.inside(toBox(part), rbox, E.K.SLOP), "inside the row at " .. wdt)
			end
		end
		r:Hide()
	end
	D.Stations = real
	ok(seen > 0, "setup: at some width there is room for one of them")
	T.clean(w)
end)

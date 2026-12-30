-- Home's destination chips (Wuber/UI/Rider/ListBar.lua, the block "search"): filled again for the same drivers and filter,
-- the chips are left alone, with fewer game calls. What must not change: a chip row filled through many lists (few
-- places, many places that no longer fit the roomy look, a searched place, none) looks exactly like a fresh row filled
-- once with the last of them. Daylight UI is on.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local PLACES = { "Undercity", "Orgrimmar", "Ratchet", "Thunder Bluff", "Booty Bay", "Gadgetzan", "Everlook", "Tarren Mill",
	"Crossroads", "Stonard", "Brill", "Razor Hill", "Splintertree Post", "Sepulcher", "Hammerfall", "Shadowprey Village",
	"Camp Taurajo", "Freewind Post", "Bloodhoof Village", "Sun Rock Retreat" }

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	Daylight.attach(T.H, w, r, { unitFrames = true, flightTimer = false })
	return w, r
end

local function newRow(r)
	local sheet = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	sheet:SetSize(400, 200)
	sheet:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	local s = { sheet = sheet, wide = r.W.Mod("UI.Kit").INNER }
	function s.fill()
		local part = r.W.UI.BlockPart("home", "search", sheet)
		if not s.part then part:SetPoint("TOPLEFT", sheet, "TOPLEFT", 16, -74) end
		s.part, s.chips = part, part.chips
		part:Fit(s.wide) -- (as the page's column does)
	end
	return s
end

local function drivers(n, paused)
	local out = {}
	for i = 1, n do
		out[#out + 1] = { key = "d" .. i, dest = PLACES[(i - 1) % #PLACES + 1], state = (paused and i % 3 == 0) and "paused" or "open" }
	end
	return out
end

local STEPS = {
	{ n = 3 },
	{ n = 9 },
	{ n = 9, filter = { place = "Ratchet" } },
	{ n = 20, paused = true },
	{ n = 20, filter = { place = "Everlook" } },
	{ n = 5, filter = { place = "Nowhere Yet" } },
	{ n = 0 },
	{ n = 4 },
}

local function fill(r, s, step)
	local list = drivers(step.n, step.paused)
	r.W.DriversSorted = function() return list end
	r.W.UI.BlockArg("home", step.filter or {})
	s.fill()
end

test("perf chips: a chip row filled through many lists looks like a fresh row filled once with the last", function()
	local w, r = setup()
	local used = newRow(r)
	for round = 1, 2 do
		for si, step in ipairs(STEPS) do
			fill(r, used, step)
			fill(r, used, step) -- and again, as a refresh does
			local twin = newRow(r)
			fill(r, twin, step)
			eq(CC.look(CC.collect(used.chips)), CC.look(CC.collect(twin.chips)), ("step %d, round %d"):format(si, round))
			twin.chips:Hide()
		end
	end
	T.clean(w)
end)

test("perf chips: filling the chips again for the same drivers makes far fewer game calls", function()
	local w, r = setup()
	local s = newRow(r)
	local step = { n = 20, paused = true }
	fill(r, s, step)
	local objs = CC.collect(s.chips)
	for _, c in ipairs(s.chips.list) do for _, x in ipairs(CC.collect(c)) do objs[#objs + 1] = x end end
	local n = CC.count(objs)
	n.on = true
	for _ = 1, 10 do fill(r, s, step) end
	n.on = false
	print(("perf chips: 10 fills of the same 20 drivers (%d chips): %d calls (%d per fill)"):format(#s.chips.list, n.all, n.all / 10))
	-- 2.8.0: 2000 calls for 10 fills (200 each); 2.8.1: 730 (73 each: the tight look measured every chip again, the roomy look
	-- having overwritten its kept width); 2.8.2: 90 (a width is kept for each padding)
	ok(n.all <= 120, "calls: " .. n.all)
	T.clean(w)
end)

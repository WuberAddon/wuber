-- Home's Sort and Open now chips (Wuber/UI/Rider/ListBar.lua, the block "sort"): laid out again with the same words, colours and
-- place, the bar leaves its chips alone, with fewer game calls. What must not change: a bar laid out through many
-- states (sort order, Open now on and off, moved down the page, hidden and back) looks exactly like a bar laid out once
-- for the last of them. Daylight UI is on.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Daylight = dofile(T.dir .. "/lib/fakes_daylight.lua")

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	w:advance(15)
	Daylight.attach(T.H, w, r, { unitFrames = true, flightTimer = false })
	r.W.db.listButtons = true -- (else there is no bar)
	return w, r, r.W.Mod("UI.Rider.ListBar")
end

local function newBar(r, LB)
	local content = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	content:SetSize(400, 900)
	content:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 40, -40)
	content:Show()
	return { r = r, content = content }
end

local STEPS = {
	{ order = "ready", free = false, y = 100 },
	{ order = "best", free = false, y = 100 },
	{ order = "best", free = true, y = 100 },
	{ order = "price", free = true, y = 160 },
	{ order = "price", free = false, y = 160 },
	{ order = "ready", free = true, y = 40 },
	{ hidden = true },
	{ order = "ready", free = true, y = 40 },
}

local function apply(LB, s, step)
	local W = s.r.W
	W.UI.Drivers = function() return step.hidden and {} or { { name = "Mia Runner", key = "mia runner", dest = "Ratchet", price = 10000, state = "open", team = 3 } } end
	if step.order then
		LB.SetOrder(step.order)
		LB.SetFreeOnly(step.free)
	end
	local part = W.UI.BlockPart("home", "sort", s.content)
	s.listBar = part or s.listBar
	if not part then return 0 end
	if s.y ~= step.y then -- (the page's part of it)
		s.y = step.y
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", s.content, "TOPLEFT", 14, -step.y)
	end
	return part:Fit(W.Mod("UI.Kit").INNER)
end

test("perf listbar: a bar laid out through many states looks like a bar laid out once for the last", function()
	local w, r, LB = setup()
	local used = newBar(r, LB)
	for round = 1, 2 do
		for si, step in ipairs(STEPS) do
			local h = apply(LB, used, step)
			eq(apply(LB, used, step), h, "same height again")
			local twin = newBar(r, LB)
			apply(LB, twin, step)
			if step.hidden then
				ok(not used.listBar:IsShown() and twin.listBar == nil, "hidden, and never made for a page that never showed it")
			else
				eq(CC.look(CC.collect(used.listBar)), CC.look(CC.collect(twin.listBar)), ("step %d, round %d"):format(si, round))
				twin.listBar:Hide()
			end
		end
	end
	T.clean(w)
end)

test("perf listbar: laying the bar out again with nothing changed makes far fewer game calls", function()
	local w, r, LB = setup()
	local s = newBar(r, LB)
	local step = { order = "best", free = true, y = 100 }
	apply(LB, s, step)
	local n = CC.count(CC.collect(s.listBar))
	n.on = true
	for _ = 1, 10 do apply(LB, s, step) end
	n.on = false
	print(("perf listbar: 10 layouts of a bar that did not change: %d calls (%d per layout)"):format(n.all, n.all / 10))
	-- before this change: 220 calls for 10 layouts (22 each); after: 0. (3.0.0: a block of the page, which UI.Block shows once at every redraw)
	eq(n.Show, 10, "UI.Block shows its part")
	eq(n.all - n.Show, 0, "calls of the bar itself")
	T.clean(w)
end)

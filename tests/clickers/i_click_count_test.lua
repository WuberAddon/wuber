-- Click count (2.6.4 step 05a): W.db.clicker.all counts every portal click this character really made (DRIVE_RITUAL "h" with
-- helper == me and caster ~= me, once per summon), starting from n on old saved data. W.ClickTotal() reads it, and (24 Dec, the board of
-- clickers is gone) so do the clicker medals. Loaded by tests/run.lua with T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Clicker"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("click count: every own click counts, for any Warlock; the caster's own cast does not; the same summon once", function()
	local w = T.newWorld()
	local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE" })
	local a = w:addClient(ANA, { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)

	eq(type(d.W.ClickTotal), "function", "W.ClickTotal exists")
	eq(d.W.ClickTotal(), 0, "starts at 0")

	-- 1. A click for the Warlock ANA
	d.W.Fire("DRIVE_RITUAL", "Rider One", "h", { helper = key(DAN), caster = key(ANA), ride = "r1" })
	eq(d.W.ClickTotal(), 1, "a click raises the total to 1")
	eq(d.W.Stats().clicks, 1, "and the medals read it")

	-- 2. Second report for the same summon -> counts once
	d.W.Fire("DRIVE_RITUAL", "Rider One", "h", { helper = key(DAN), caster = key(ANA), ride = "r1" })
	eq(d.W.ClickTotal(), 1, "duplicate summon report counts once")

	-- 3. Click for the Warlock BEA
	d.W.Fire("DRIVE_RITUAL", "Rider Two", "h", { helper = key(DAN), caster = key(BEA), ride = "r2" })
	eq(d.W.ClickTotal(), 2, "a click for another Warlock raises it to 2")
	eq(d.W.Stats().clicks, 2)

	-- 4. Caster's own cast, somebody else's click -> nothing
	a.W.Fire("DRIVE_RITUAL", "Rider Three", "h", { helper = key(ANA), caster = key(ANA), ride = "r3" })
	eq(a.W.ClickTotal(), 0, "caster's own cast is no click")
	d.W.Fire("DRIVE_RITUAL", "Rider Four", "h", { helper = key(BEA), caster = key(ANA), ride = "r4" })
	eq(d.W.ClickTotal(), 2, "nor is another clicker's")

	T.clean(w)
end)

test("click count: saved clicks of 2.9 count on: a medal they reach is marked without a pop-up, the next one is earned", function()
	-- (n: the clicks for Warlocks from the board, which the medals of 2.9 read; all: every click)
	for _, saved in ipairs({ { n = 12, via = {} }, { n = 0, all = 12, via = { ["old warlock"] = 1 } } }) do
		local w = T.newWorld()
		local d = w:addClient(DAN, { spot = "Orgrimmar", class = "MAGE", saved = { Wuber = { clicker = saved, milestones = {} } } })
		local told = 0
		d.W.Listen("MILESTONE", function() told = told + 1 end)
		T.settle(w)

		eq(d.W.ClickTotal(), 12, "the saved clicks")
		eq(d.W.Stats().clicks, 12)
		d.W.CheckMilestones()
		ok(d.W.db.milestones and d.W.db.milestones.click10 ~= nil, "10 Clicks at 12")
		eq(d.W.db.milestones.click50, nil, "50 Clicks not")
		eq(told, 0, "nothing pops up after the update")

		for i = 1, 38 do
			d.W.Fire("DRIVE_RITUAL", "Rider", "h", { helper = key(DAN), caster = key(BEA), ride = "nb" .. i })
		end
		eq(d.W.ClickTotal(), 50, "total reaches 50 after 38 more clicks")
		ok(d.W.db.milestones.click50 ~= nil, "50 Clicks is earned by them")
		eq(told, 1, "and said once")
		T.clean(w)
	end
end)

-- Cases taken out of tests/mutation/google_b3_driver_build_guards_test.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openConsole(w, a, raid)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	w:advance(1)
	if raid then
		a.W.Drive.SetMode("raid")
		w:advance(1)
	end
	a.W.Driver.RefreshNow()
	w:advance(1)
	return a.W.Driver.ui.console
end

-- guards Wuber/UI/Driver/Build.lua:554 (== to ~= on m.app == false in crewChip tooltip)
test("mutation b3 driver build: crew chip tooltip does not claim a Wuber crewmate lacks Wuber", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANA, { spot = "Orgrimmar" })
	T.settle(w)
	openConsole(w, a)
	local st = (T.H and T.H.state) or T.state
	local function tip(row)
		if st[row].scripts.OnLeave then st[row].scripts.OnLeave(row) end
		st[row].scripts.OnEnter(row)
		local out = {}
		for i, l in ipairs(st[a.env.GameTooltip].tipLines or {}) do out[i] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
		return table.concat(out, "\n")
	end
	local function has(words, part) return words:find(part, 1, true) ~= nil end
	local bea = { name = T.BEA, key = "bea jones", role = "helper", app = true }
	-- the chip (no page lays it since 3.0.0; Build.lua still offers it)
	local chip = a.W.Mod("UI.Driver.Build").crewChip(a.W.Driver.ui.root)
	chip.m = bea
	ok(has(tip(chip), "A clicker in your crew."), "control: the tooltip is read: " .. tip(chip))
	eq(has(tip(chip), "can't hear theirs"), false, "a crewmate with Wuber: the tooltip does not say that theirs isn't heard")
	-- (3.0.0) one taken with "Add anyway" may have Wuber on a trial account: the tooltip says only what is sure
	bea.app = false
	ok(has(tip(chip), "Your Wuber can't hear theirs: they click by hand and are never treated as a rider."), "not heard, and what that means: " .. tip(chip))
	eq(has(tip(chip), "Doesn't have Wuber"), false, "nobody knows that")
	-- the row that the Drive page lays: a Warlock's says why nobody knows their shards, a clicker's nothing about it
	local D, row = a.W.Driver, nil
	row = D.SideChip(a.W.Driver.ui.root)
	D.PaintSideChip(row, bea, nil)
	ok(has(tip(row), "Clicks the portal."), "control: the row's tooltip is read: " .. tip(row))
	eq(has(tip(row), "Wuber"), false, "a clicker's row claims nothing about Wuber: " .. tip(row))
	bea.role = "lock"
	D.PaintSideChip(row, bea, nil)
	ok(has(tip(row), "Your Wuber can't hear theirs: nobody sees their Soul Shards."), "a Warlock's: " .. tip(row))
	eq(has(tip(row), "No Wuber"), false, "nobody knows that")
	bea.app = true
	D.PaintSideChip(row, bea, nil)
	eq(has(tip(row), "can't hear theirs"), false, "a Warlock with Wuber: " .. tip(row))
	T.clean(w)
end)

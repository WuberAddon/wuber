local T = ...
local gfOn = dofile(T.dir .. "/lib/group_finder_on.lua")

-- 20261220-082011-H-Wuber-Net-GroupFinder-lua
do
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle disabling groupFinder clears pending search and stops its timeout", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	gfOn(c.W)
	local GF = c.W.GroupFinder
	c.env.C_LFGList = { Search = function() end }
	GF.CATEGORY = 6
	c.W.db.groupFinder = true

	local started, why = GF.Search()
	ok(started, "search starts: " .. tostring(why))
	eq(GF.Pending(), true, "search is pending")

	-- Player turns the feature off while the search is in flight.
	local firedWhileOff = 0
	c.W.Listen("GROUPFINDER", function()
		if not GF.On() then firedWhileOff = firedWhileOff + 1 end
	end)
	c.W.db.groupFinder = false
	c.W.Fire("SETTINGS", "groupFinder")

	-- Turning it back on should not still be stuck pending/busy from the old search.
	c.W.db.groupFinder = true
	c.W.Fire("SETTINGS", "groupFinder")
	eq(GF.Pending(), false, "pending was cleared when groupFinder was turned off")
	local again, why2 = GF.Search()
	ok(again, "a fresh search is allowed after toggling off and on: " .. tostring(why2))

	-- Turning it off again: the give-up timer must not fire GROUPFINDER while off.
	c.W.db.groupFinder = false
	c.W.Fire("SETTINGS", "groupFinder")
	w:advance(16)
	eq(firedWhileOff, 0, "no GROUPFINDER event fires while groupFinder is off")

	T.clean(w)
end)
end

-- 20261219-053154-H-Wuber-Net-GroupFinder-lua
do
local test = T.test

test("pitrickle GroupFinder.Search re-resolves category before searching", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	gfOn(c.W)
	c.W.db.groupFinder = true

	local activeId = 100
	local searchedCat
	c.env.C_LFGList = {
		HasActiveEntryInfo = function() return true end,
		GetActiveEntryInfo = function() return { activityIDs = { activeId } } end,
		GetActivityInfoTable = function(id)
			if id == 100 then return { categoryID = 6 } end
			if id == 200 then return { categoryID = 9 } end
		end,
		Search = function(cat) searchedCat = cat end,
	}

	local GF = c.W.GroupFinder
	T.eq(GF.SearchCategory(), 6, "initial category comes from active entry")

	activeId = 200
	local started, why = GF.Search()
	T.ok(started, "search starts: " .. tostring(why))
	T.eq(searchedCat, 9, "search re-resolves category before calling C_LFGList.Search")

	T.clean(w)
end)
end

-- Layout scenes for the 2.6.0 taxi ideas (A: the "Sort: Best" chip; B: a Clickers tab row with the Warlock's suggested
-- split; C: the Price and place sheet with what open drivers ask now). Installed by tests/layout/extra_screens.lua at its
-- end (X.install calls this file's install) ONLY while WUBER_LAYOUT_TAXI260=1 is set (the Lab's Auto check and the
-- button probe gate list every extra scene, so these stay out of the standing sweep, like driverlist_b_screens.lua):
--   WUBER_LAYOUT_TAXI260=1 lua5.1 tools/layout-check.lua --screen home_list_best,clickers_split,sheet_market --locales all
-- (the ids follow the word budget kinds of tests/layout/words.lua: sheet_ and clickers_ are Reading, home_ Working)
--   home_list_best        Home's driver list sorted Best: the chip reads "Sort: Best"
--   clickers_split   the Clickers tab: two Warlocks with the longest place, one by clicks, one equal shares
--   sheet_market     the Price and place sheet: "Open drivers now: lowest, middle, highest" with the widest sums
--   sheet_market_one the same with one open driver ("One open driver asks ... now")
-- Returns install(L, W): adds the screens, returns the ids it added.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W.DriverList) ~= "table" or type(W.DriverList.PriceRange) ~= "function" then return added end
	local K = L.PhotoKit
	local function base(id)
		for _, s in ipairs(L.PHOTO_SCREENS) do if s.id == id then return s end end
	end
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	-- a scene on top of a lab screen: prepare(w) runs after the base screen and returns true or why not
	local function scene(id, baseId, title, prepare)
		local b = base(baseId)
		if not (b and type(b.run) == "function") then return end
		local e = {}
		for k, v in pairs(b) do e[k] = v end
		e.id, e.title = id, title
		e.run = function(w, view)
			local r = b.run(w, view)
			if r ~= true then return r end
			return prepare(w)
		end
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = e
		added[#added + 1] = id
	end

	scene("home_list_best", "home", "Rider home: the list sorted Best (Sort: Best)", function(w)
		shotStub(w.db, "ui", { driverSort = "best" })
		if w.UI.RefreshNow then w.UI.RefreshNow() else w.UI.Refresh(true) end
		return true
	end)

	if type(W.Clickers) == "table" and W.Clickers.Built and W.Clickers.Built() then
		local ROWS = {
			{ key = "wolfgangbert", name = "Wolfgangbert", place = "Feathermoon Stronghold", mapID = 0, need = 2, age = 540,
				offered = false, split = { rule = "clicks", caster = 40 } },
			{ key = "annabellette", name = "Annabellette", place = "Feathermoon Stronghold", mapID = 0, need = 1, age = 30,
				offered = false, split = { rule = "equal" } },
		}
		scene("clickers_split", "home", "Clickers tab: two Warlocks asking, each with a suggested split", function(w)
			shotStub(w.Clickers, "List", function() return ROWS end)
			if not (w.UI.SelectTab and w.UI.SelectTab("Clickers")) then return "the Clickers tab did not open" end
			local UB = w.UI.ClickersBoard
			if not (UB and UB.Board and UB.Board()) then return "no Clickers board" end
			UB.Update()
			return true
		end)
	end

	local function sheet(lo, mid, hi, n)
		return function(w)
			shotStub(w.DriverList, "PriceRange", function() return lo, mid, hi, n end)
			if not (w.Driver and w.Driver.ShowSheet) then return "no ShowSheet" end
			w.Driver.ShowSheet("sheet")
			local s = w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.sheet
			if not (s and s.market) then return "no price and place card with the market line" end
			if (s.market:GetText() or "") == "" then return "the market line is empty" end
			return true
		end
	end
	scene("sheet_market", "console_open", "Price and place card: what open drivers ask now (the widest sums)",
		sheet(15000, 1234500, 9999900, 12))
	scene("sheet_market_one", "console_open", "Price and place card: one open driver's price", sheet(9999900, 9999900, 9999900, 1))
	return added
end

return X

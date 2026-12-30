-- Layout scenes for 2.6.3 step 05a ("For you" suggestions row on Ride home + Simple "Where to?" tiles):
--   home_foryou_0   Advanced Home with 0 suggestions (For you row hidden)
--   home_foryou_1   Advanced Home with 1 suggestion (Home · Orgrimmar · Bob 50s)
--   home_foryou_3   Advanced Home with 3 suggestions (hand-in, Next stop, quests nobody yet)
--   where_to_foryou Simple Home Where to? with suggestions choosing & labeling tiles (263-D21)
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W) ~= "table" or type(W.ForYou) ~= "function" then return added end
	local K = L.PhotoKit
	local function shotStub(tbl, key, value)
		local t = K and type(K.tour) == "function" and K.tour()
		if not (t and type(K.stub) == "function") then return false end
		t.shotStubs = t.shotStubs or {}
		t.shotStubs[#t.shotStubs + 1] = { tbl, key, tbl[key] }
		return K.stub(tbl, key, value)
	end
	local function addScreen(s)
		table.insert(L.PHOTO_SCREENS, s)
		added[#added + 1] = s.id
	end

	local function showForYouHome(w, opts)
		local okBd, Bd = pcall(w.Mod, "UI.Bird")
		if okBd and type(Bd) == "table" and type(Bd.Hide) == "function" then Bd.Hide() end
		local okFP, FP = pcall(w.Mod, "UI.FlightPins")
		if okFP and type(FP) == "table" and type(FP.Hide) == "function" then FP.Hide() end
		if w.db then
			shotStub(w.db, "coach", true)
			shotStub(w.db, "advanced", opts.simple ~= true)
			shotStub(w.db, "suggestions", true)
			shotStub(w.db, "groupFinder", false)
		end
		local okC, Coach = pcall(w.Mod, "UI.Coach")
		if okC and type(Coach) == "table" and type(Coach.stopCoachForNow) == "function" then Coach.stopCoachForNow() end
		local c = type(w.Char) == "function" and w.Char() or nil
		if type(c) == "table" then shotStub(c, "forYouDismissed", {}) end
		if shotStub(w, "ForYou", function() return opts.items end) == false then
			return "no shot stub (L.PhotoKit)"
		end
		shotStub(w.UI, "Drivers", function()
			local list = {
				{ key = "bob", name = "Bob", service = "Bob", dest = "Orgrimmar", price = 5000, state = "open", team = 3 },
				{ key = "vex", name = "Vex", service = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3 },
			}
			if opts.usual then
				list[#list + 1] = { key = "mia", name = "Mia", service = "Mia", dest = "Undercity", price = 5000, state = "open", team = 3 }
			end
			return list
		end)
		shotStub(w, "Usual", function() return opts.usual end)
		if w.UI and w.UI.state then
			w.UI.state.homeList = false
			w.UI.state.wherePlace = nil
			w.UI.state.filter = nil
			w.UI.state.frontDoorTried = true
		end
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and type(w.UI.EndCoach) == "function" and type(w.UI.state) == "table" and w.UI.state.coaching then pcall(w.UI.EndCoach) end
		if w.UI and type(w.UI.SelectTab) == "function" and type(w.UI.state) == "table" and w.UI.state.tab ~= "Ride" then
			w.UI.SelectTab("Ride")
		end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("home") end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens.home
		if not (s and s.frame and s.frame:IsVisible()) then return "home screen not visible" end
		if opts.simple then
			if not (s.where and s.where:IsVisible()) then return "Where to? view not visible" end
		elseif opts.expectRow then
			local row = s.forYou
			for _, f in ipairs({ s.content:GetChildren() }) do if f.chips and f:IsVisible() then row = f end end -- (3.0.0: a block of the page)
			if not (row and row:IsVisible()) then return "Next stop row not visible" end
		end
		return true
	end

	addScreen({
		id = "home_foryou_0",
		side = "rider",
		title = "Advanced Home with 0 next-stop offers (row hidden)",
		run = function(w) return showForYouHome(w, { items = {} }) end,
	})
	addScreen({
		id = "home_foryou_1",
		side = "rider",
		title = "Advanced Home with home/quest clutter filtered out (row hidden)",
		run = function(w)
			return showForYouHome(w, {
				items = {
					{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
				},
			})
		end,
	})
	addScreen({
		id = "home_foryou_3",
		side = "rider",
		title = "Advanced Home with 1 clean Summon me button (quest clutter filtered out)",
		run = function(w)
			return showForYouHome(w, {
				expectRow = true,
				items = {
					{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
					{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
					{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
				},
			})
		end,
	})
	addScreen({
		id = "where_to_foryou",
		side = "rider",
		title = "Simple Home Where to? with plain tiles (no quest/guide labels)",
		run = function(w)
			return showForYouHome(w, {
				simple = true,
				items = {
					{ kind = "home", place = "Orgrimmar", count = 1, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
					{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
					{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
				},
			})
		end,
	})
	addScreen({
		id = "home_folded_usual_foryou",
		side = "rider",
		title = "Folded Home with Your usual and 1 clean Summon me button",
		run = function(w)
			return showForYouHome(w, {
				expectRow = true,
				usual = { dest = "Undercity", driverKey = "mia" },
				items = {
					{ kind = "handin", place = "Orgrimmar", count = 2, driver = { key = "bob", name = "Bob", service = "Bob", price = 5000, state = "open" } },
					{ kind = "next", place = "Booty Bay", driver = { key = "vex", name = "Vex", service = "Vex", price = 10000, state = "open" } },
					{ kind = "quests", place = "Tanaris", count = 4, driver = nil },
				},
			})
		end,
	})

	return added
end

return X

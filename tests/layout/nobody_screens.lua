-- Layout scenes for 2.6.3 step 03c ("Nobody could take it right now" / "No driver is open to %s right now."):
--   sorry_nobody_asked  all asked drivers declined or timed out ("Nobody could take it right now", pinned wish, Unpin, bell)
--   sorry_nobody_open   no open driver at all ("No driver is open to Booty Bay right now.", pinned wish, Unpin, bell)
-- Installed by tests/layout/extra_screens.lua.
local X = {}

function X.install(L, W)
	local added = {}
	if type(W) ~= "table" or type(W.Booking) ~= "table" then return added end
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

	local function showNobody(w, opts)
		local okBd, Bd = pcall(w.Mod, "UI.Bird")
		if okBd and type(Bd) == "table" then
			if type(Bd.Hide) == "function" then Bd.Hide() end
			local card = type(Bd.Card) == "function" and Bd.Card()
			if card and card.Hide then card:Hide() end
		end
		local okFP, FP = pcall(w.Mod, "UI.FlightPins")
		if okFP and type(FP) == "table" and type(FP.Hide) == "function" then FP.Hide() end
		if shotStub(w, "Booking", {
			ON = true,
			State = function()
				return {
					active = false,
					place = opts.place,
					list = opts.asked and { { key = "mia", name = "Mia" } } or {},
					declined = {},
					status = "nobody",
				}
			end,
		}) == false then
			return "no shot stub (L.PhotoKit)"
		end
		shotStub(w.UI, "BountyMine", function()
			return { place = opts.place, copper = 5000 }
		end)
		shotStub(w.UI, "IsWatching", function() return false end)
		shotStub(w, "ride", {
			id = opts.id,
			driver = "",
			driverKey = "",
			dest = opts.place,
			price = 0,
			state = "declined",
			at = 1,
		})
		if w.db then shotStub(w.db, "selfPinAt", {}) end
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("sorry") end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens.sorry
		if not (s and s.frame and s.frame:IsShown()) then return "sorry screen not shown" end
		if not (s.unpin and s.unpin:IsShown()) then return "Unpin button not shown" end
		if not (s.watch and s.watch:IsShown()) then return "bell button not shown" end
		return true
	end

	addScreen({
		id = "sorry_nobody_asked",
		side = "rider",
		title = "Sorry screen when all asked drivers declined or timed out (2.6.3 03c)",
		run = function(w)
			return showNobody(w, { id = "shot-nobody-asked", place = "Booty Bay", asked = true })
		end,
	})

	addScreen({
		id = "sorry_nobody_open",
		side = "rider",
		title = "Sorry screen when no driver is open to the place (2.6.3 03c)",
		run = function(w)
			return showNobody(w, { id = "shot-nobody-open", place = "Booty Bay", asked = false })
		end,
	})

	-- (2.7.0) why a driver said no: helping them already (the title says so), on their crew, or held a while
	local function showWhy(w, reason)
		shotStub(w, "Booking", { ON = false })
		shotStub(w, "ride", {
			id = "shot-why-" .. reason, driver = "Morgrim Ashvale", driverKey = "morgrim ashvale", short = "Morgrim",
			dest = "Booty Bay", price = 0, state = "declined", reason = reason ~= "unreached" and reason or "closed", unreached = reason == "unreached" or nil, at = 1,
		})
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("sorry") end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens.sorry
		if not (s and s.frame and s.frame:IsShown()) then return "sorry screen not shown" end
		return true
	end
	-- (busy-decline) the invite could not reach them: declined, or they are in another group
	-- (2.9.14) unreached: the game knew no player of that name, the driver never got the question
	for _, reason in ipairs({ "helper", "crew", "hold", "invite", "group", "unreached" }) do
		addScreen({
			id = "sorry_why_" .. reason,
			side = "rider",
			title = "Sorry screen: the driver's reason is '" .. reason .. "' (2.7.0)",
			run = function(w) return showWhy(w, reason) end,
		})
	end


	-- (nobody drives here: the big button and the small window of a driver's scene before this one would stand beside the page)
	local function noDriver(w)
		local DR = w.Drive
		if type(DR) ~= "table" or type(DR.Active) ~= "function" then return end
		shotStub(DR, "Active", function() return false end)
		if type(DR.Button) == "table" and type(DR.Button.Refresh) == "function" then DR.Button.Refresh() end
		if type(w.Driver) == "table" and type(w.Driver.RefreshNow) == "function" then w.Driver.RefreshNow() end
	end

	-- (2.7.0) a summon that is finishing with no box yet, and one that did not go through
	local function showSummonNote(w, extra)
		shotStub(w, "Booking", { ON = false })
		noDriver(w)
		local ride = { id = "shot-note", driver = "Morgrim Ashvale", driverKey = "morgrim ashvale", short = "Morgrim",
			dest = "Booty Bay", price = 0, at = 1, grouped = true }
		for k, v in pairs(extra) do ride[k] = v end
		shotStub(w, "ride", ride)
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show("found") end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens.found
		if not (s and s.frame and s.frame:IsShown()) then return "ride screen not shown" end
		return true
	end
	for _, v in ipairs({
		{ "ride_finishing", "the driver's summon is finishing", { state = "summoning", finishing = true } },
		{ "ride_summon_failed", "the summon did not go through", { state = "ingroup", summonFailed = true } },
	}) do
		addScreen({
			id = v[1],
			side = "rider",
			title = "Ride screen: " .. v[2] .. " (2.7.0)",
			run = function(w) return showSummonNote(w, v[3]) end,
		})
	end
	-- (2.7.0) a crew ride: the ride card and the end screen say "Crew ride" instead of a fare and a rating
	local function showCrew(w, state, screen)
		shotStub(w, "Booking", { ON = false })
		noDriver(w)
		shotStub(w, "ride", {
			id = "shot-crew-" .. state, driver = "Morgrim Ashvale", driverKey = "morgrim ashvale", short = "Morgrim",
			dest = "Booty Bay", price = 0, state = state, crewRide = true, at = 1,
		})
		if w.UI and type(w.UI.Toggle) == "function" then w.UI.Toggle(true) end
		if w.UI and w.UI.state and w.UI.state.splashing and type(w.UI.EndSplash) == "function" then w.UI.EndSplash() end
		if w.UI and type(w.UI.Show) == "function" then w.UI.Show(screen) end
		if w.UI and type(w.UI.RefreshNow) == "function" then w.UI.RefreshNow() end
		local s = w.UI and w.UI.state and w.UI.state.screens and w.UI.state.screens[screen]
		if not (s and s.frame and s.frame:IsShown()) then return screen .. " screen not shown" end
		return true
	end
	for _, v in ipairs({ { "crew_ride", "ingroup", "found" }, { "crew_ride_done", "done", "done" } }) do
		addScreen({ id = v[1], side = "rider", title = "Crew ride: the " .. v[3] .. " screen says so (2.7.0)",
			run = function(w) return showCrew(w, v[2], v[3]) end })
	end

	return added
end

return X

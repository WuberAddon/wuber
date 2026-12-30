-- Driver: two players who could click stand in the group and are not in the crew. What the Drive tab says about them and the one button
-- beside it: closed (the Ready card), open and held up (the red card and the header), with a rider on the page, and in the check sheet.
local function roster(d, W, DR)
	local list = {}
	for i, name in ipairs(d.here or { "Bea Jones", "Cal Brown" }) do
		local key = name:lower()
		list[i] = { unit = "party" .. i, name = name, key = key, class = "MAGE" }
		DR.units[key] = "party" .. i
		if d.offer then DR.offers[key] = { name = name, at = GetTime and GetTime() or 0, state = d.offer } end
	end
	DR.Roster = function() return list end
	DR.SyncRoster, DR.OfferTick = function() end, function() end
	W.InGroup = function() return true end
	DR.Online, DR.IsLeader, DR.CanInvite = function() return true end, function() return true end, function() return true end
end
local ASK, NO = "In your group but not in your crew yet: %s.", "%s said no"
return {
	id = "driveparts_crewhere",
	title = "Drive console: players in the group who are not in the crew",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Build.lua", "UI/Driver/Reach.lua", "UI/Driver/Draw.lua" },
	words = { folded = 230, unfolded = 260 },
	data = function(g)
		local W, d = g.W, g.data or {}
		local DR, D, ch = W.Drive, W.Driver, W.Char()
		W.SetAdvanced(true)
		W.db.holdTip = true
		ch.crew, ch.wizard, ch.welcomed, ch.youDecide, ch.price, ch.pioneerRaceHidden = {}, true, true, D.SETUP_VERSION, 10000, true
		roster(d, W, DR)
		if d.wanted then -- (one of them drives, and this player stands on that driver's list)
			DR.CantSummon = function() return true end
			DR.WantedBy = function() return "bea jones", "Bea Jones" end
		end
		DR.CrewShort = function() return DR.Mode() == "sell" and DR.CrewHere() < DR.CREW_NEED end
		DR.IsOpen = function() return d.open == true end
		DR.Shards = function() return 12 end
		local riders = {}
		if d.rider then
			riders[1] = { name = "Dan Rider", key = "dan rider", state = "queued", source = "whisper", at = g.env.GetTime() - 40, price = 10000, paid = 0, order = 1 }
			DR.customers["dan rider"] = riders[1]
		end
		DR.Sorted = function() return riders end
		DR.LeftEarlyList = function() return {} end
		-- (the channel works: the crew is all that is wrong)
		local read = D.ReachFacts
		D.ReachFacts = function(t)
			local f = read(t)
			f.live, f.joinedLive, f.echoLive, f.echoOn, f.listed, f.bstate, f.seats = "WuberRideH", true, true, "WuberRideH", not f.open, nil, nil
			return f
		end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		g.W.Driver.RefreshNow()
		g.wait(1)
		if g.data.sheet then
			g.click(g.W.Driver.ui.console.reach)
			g.wait(1)
		end
	end,
	frame = function(g)
		local s = g.data.sheet and g.UI.drive.screens.reach
		return s and s.frame.card or g.W.Driver.ui.console
	end,
	states = {
		{ id = "closed", title = "closed: who is here, and Add to crew", data = {}, shows = { ASK, "Add to crew", "Crew" } },
		{ id = "waiting", title = "closed: asked, no answer yet: the click still takes them", data = { offer = "waiting" }, shows = { ASK, "Add to crew", "Crew" } },
		{ id = "anyway", title = "closed: no Wuber answered: the same button", data = { offer = "noapp" }, shows = { ASK, "Add to crew" } },
		{ id = "no", title = "closed: they said no: named, and no button for them", data = { offer = "no" }, shows = { NO, "Crew" } },
		{ id = "many", title = "closed: three of them", data = { here = { "Bea Jones", "Cal Brown", "Dee White" } }, shows = { ASK, "Add to crew" } },
		{ id = "open", title = "open and held up: the red card names them, the buttons under it", data = { open = true }, shows = { ASK, "Add to crew" } },
		{ id = "rider", title = "the same with a rider on the page: the header names them", data = { open = true, rider = true }, shows = { "RIDERS CANNOT SEE YOU: crew not complete.", ASK, "Add to crew" } },
		{ id = "wanted", title = "one of them drives and has this player on the list: that driver's question, and nobody to add", data = { wanted = true }, shows = { "Join %s's summoning crew?", "Yes", "No thanks" } },
		{ id = "sheet", title = "the check sheet: fix this first, with the button", data = { open = true, sheet = true }, views = { "folded" }, shows = { "Fix first", ASK, "Add to crew", "Check again", "Close" } },
	},
	allow = {
		{ kind = "clipped", state = "sheet", locale = "frFR", words = { "on %s" }, reason = "the list scrolls here, and the line over the buttons says so" },
		{ kind = "clipped", state = "sheet", locale = "koKR,zhCN,zhTW", words = { "Other Wuber heard", "not yet this shift" }, reason = "the list scrolls here, and the line over the buttons says so" },
	},
}

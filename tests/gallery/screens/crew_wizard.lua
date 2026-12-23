-- Driver: the setup in three steps (UI/Driver/Wizard.lua), reached by the buttons a driver presses.
local Made = assert(loadfile("tests/v3_crew/scene.lua"))()
local function view(g) return g.W.Driver.ui.subs.wizard end
-- walk(choice, steps, last, to, less): picks a way (1 to 3), goes on so many steps, does last(g) and scrolls to the part to(view), or to
-- less(view) where the page's heading has gone then
local function walk(choice, steps, last, to, less)
	return function(g)
		if choice then
			local v = view(g)
			local card, s = v.choices.order[choice], v.column.scroll
			if (card:GetBottom() or 0) < (s:GetBottom() or 0) then Made.reveal(g, v.column, card) end -- (words that wrap push it down)
			g.click(card)
			g.wait(0.5)
		end
		for _ = 1, steps or 0 do
			local v = view(g)
			g.click(v.second:IsShown() and v.data.step == 2 and not v.data.sent and v.second or v.main)
			g.wait(1)
		end
		if last then last(g) g.wait(1) end
		local v = view(g)
		Made.reveal(g, v.column, to and to(v))
		if less and (v.head:GetTop() or 0) > (v.column.scroll:GetTop() or 0) then
			v.column.scroll:ScrollTo(0, true)
			Made.reveal(g, v.column, less(v))
		end
	end
end
local HEAD = "Set up driving"
local BEA, CAL, HAL = { "Bea Jones", "lock", { shards = 12 } }, { "Cal Brown", "lock", { app = false } }, { "Hal Birch", "lock" }
local CHECKS = { { ok = true, text = "Knows the summoning spell." }, { ok = false, text = "Crew: 1 of 3 in your group - invite them." },
	{ text = "You lead the group: this window invites riders." } }
local GROUP = { { "Dan Pike", "WARLOCK" }, { "Eve Moss" }, { "Finn Oakley" } }

return {
	id = "crew_wizard",
	title = "Set up driving",
	side = "driver",
	class = "WARLOCK",
	files = { "UI/Driver/Wizard.lua" },
	parent = "window",
	views = { "folded" },
	words = { folded = 110 },
	data = function(g)
		local d = g.data or {}
		Made.set(g, d)
		g.W.Char().wizard = nil
		if d.guild then g.env.IsInGuild = function() return true end end
		g.W.Clickers.AvailList = function() return d.board or {} end
		if d.checks then g.W.Drive.Readiness = function() return d.checks end end
		if d.caster then g.W.Char().caster = d.caster end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("wizard", g.data and g.data.at)
	end,
	frame = function(g) return view(g).frame end,
	states = {
		{ id = "one", title = "step 1, nothing picked", shows = { HEAD, "Who summons with you?", "You and two who click the portal. You can change this later.", "Just me", "My friends help", "My other characters", "Next" } },
		{ id = "one_picked", title = "step 1, friends picked", after = walk(2), shows = { HEAD, "My friends help", "Next" } },
		{ id = "one_other", title = "step 1, another class: Just me is off", data = { nolock = true }, after = walk(3),
			shows = { HEAD, "Who casts?", "One Warlock casts. Two more click the portal.", "Just me", "A Warlock friend", "My other account", "Next" } },
		{ id = "find_empty", title = "step 2, Just me: nobody on the board; in a guild", data = { guild = true, here = 1 }, after = walk(1, 1),
			shows = { HEAD, "Find two clickers", "No clickers on the board right now.", "Invite my crew", "Find clickers", "Ask my guild", "Next" } },
		{ id = "find", title = "step 2, Just me: two on the board", data = { here = 1, board = { { name = "Dan Pike", key = "dan pike", place = "Orgrimmar", age = 60 }, { name = "Eve Moss", key = "eve moss", place = "Undercity", age = 90 } } },
			after = walk(1, 1), shows = { HEAD, "Find two clickers", "Dan Pike", "Eve Moss", "Add", "Next" } },
		{ id = "crew_empty", title = "step 2, friends: nobody in the group", after = walk(2, 1),
			shows = { HEAD, "Pick your crew", "Nobody in your group yet. Invite your friends, then they show here. Or add a name below.", "Send offers", "Skip for now" } },
		{ id = "crew", title = "step 2, friends: three people", data = { group = GROUP }, after = walk(2, 1),
			shows = { HEAD, "Pick your crew", "Dan Pike", "Eve Moss", "Finn Oakley", "Send offers", "Skip for now" } },
		{ id = "crew_multi", title = "step 2, my other characters", data = { group = { { "Bea Jones", "WARLOCK" } } }, after = walk(3, 1),
			shows = { HEAD, "Your other characters in this group. Each window shows a card: tap Yes there once.", "Bea Jones", "Send offers" } },
		{ id = "crew_sent", title = "step 2, after the offers: joined, waiting, no, no answer", data = { crew = { { "Bea Jones", "lock" } }, group = { { "Eve Moss" }, { "Finn Oakley" }, { "Wolfgangbert", "WARLOCK" } },
			offers = { ["Eve Moss"] = "sent", ["Finn Oakley"] = "no", Wolfgangbert = "noapp" } }, after = walk(2, 0, function(g)
				g.click(view(g).main)
				g.wait(1)
				g.W.Mod("UI.Driver.Wizard").page.sent = true
				g.W.Driver.RefreshNow()
			end, function(v) return v.people.order[4] end), shows = { HEAD, "Waiting for %s to tap Yes", "%s said no", "No answer: %s may not have Wuber", "Add anyway", "Next", "Send offers again" } },
		{ id = "cast", title = "step 3: the order, one without Wuber, one not ticked", data = { crew = { BEA, CAL, HAL }, chosen = { "me", "Bea Jones", "Cal Brown" }, at = 3,
			checks = CHECKS }, after = walk(nil, 0, nil, function(v) return v.any end, function(v) return v.summoners.order[4] end),
			shows = { HEAD, "Who summons?", "Bea Jones", "Cal Brown", "Hal Birch", { "main caster", part = true }, "Tick to summon", "Done" } },
		{ id = "cast_any", title = "step 3: whoever clicks first; the checks", data = { crew = { BEA }, chosen = { "me", "Bea Jones" }, at = 3, caster = "-", checks = { CHECKS[2] } },
			after = function(g) Made.reveal(g, view(g).column, view(g).bell, true) end, shows = { HEAD, "Whoever clicks first", "Ready to drive", "I have a second account to alert", "Done" } },
		{ id = "cast_nobody", title = "step 3, another class: no Warlock in the crew", data = { nolock = true, at = 3 }, after = walk(),
			shows = { HEAD, "Who summons?", "No Warlock in your crew yet. Go Back and add your Warlock friend (or your own Warlock), then tick them here.", "Done" } },
		{ id = "cast_untick", title = "step 3, another class: one Warlock, not ticked", data = { nolock = true, crew = { BEA }, chosen = {}, at = 3 }, after = walk(),
			shows = { HEAD, "Bea Jones", "Tick at least one Warlock: someone has to cast.", "Done" } },
	},
	allow = {
		{ kind = "clipped", state = "one", locale = "koKR", words = { "My other characters" }, reason = "the last of three choices, at the lower edge of the page, which scrolls" },
		{ kind = "clipped", state = "cast_any", locale = "koKR", words = { "Who summons?" }, reason = "the page is scrolled to its end here, and its heading lies across the upper edge" },
	},
}

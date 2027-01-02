-- Driver: "Can riders see you?" (UI/Driver/Reach.lua): its row on the Drive page, its mark in the header while riders wait, and
-- its check sheet. The page round them belongs to other files.
local NONE = {} -- "no value" in an override
local GOOD = {
	open = true, listed = true, bstate = "open", seats = 3, price = 10000, maxGroup = 5, groupSize = 2, canInvite = true,
	age = 600, live = "WuberRideH", speaking = "WuberRideH", joinedLive = true, joinedAny = true,
	echoLive = true, echoAge = 100, echoOn = "WuberRideH", othersLive = 60,
}
local AWAY = { joinedLive = false, echoLive = false }
-- what the game says over GOOD
local FULL = { seats = 0, bstate = "busy", groupSize = 5, joinedLive = false, echoLive = false, echoOn = "WuberNet", othersLive = NONE }
local function with(more, extra)
	local f = {}
	for _, from in ipairs({ GOOD, more, extra or {} }) do for k, v in pairs(from) do if v == NONE then f[k] = nil else f[k] = v end end end
	return f
end
local states = {}
local function add(id, title, how, facts, shows) states[#states + 1] = { id = id, title = title, data = { how = how, facts = facts }, shows = shows, views = how == "sheet" and { "folded" } or nil } end
local function row(id, title, facts, words) add("row_" .. id, title, "row", facts, { words }) end
row("ok", "all is well", with({}), "Riders can see you")
row("full", "Group full and not on the riders' channel", with(FULL), { "Options", anywhere = true })
row("away", "paused: away", with({ bstate = "paused", auto = "away" }))
row("flight", "paused: on a flight", with({ bstate = "paused", auto = "flight" }))
row("instance", "paused: in an instance", with({ bstate = "paused", auto = "instance" }))
row("crew", "not listed: crew not complete", with({ listed = false, crew = true, seats = NONE }))
row("invite", "paused: nobody can invite", with({ bstate = "paused", canInvite = false }))
row("busy", "busy: clickers needed", with({ bstate = "busy", parked = true }))
row("pause24", "the channel's 24 h pause", with({ paused24 = true, pauseHours = 9 }, AWAY))
row("rest", "the channel is resting", with({ resting = true, restLeft = 40 }, AWAY))
row("limit", "too many channels", with({ limit = true }, AWAY))
local REFUSED = { refused = true, echoOn = NONE, othersLive = NONE }
row("refused", "the game refuses the driver every channel name, and nobody was heard yet", with(REFUSED, AWAY))
row("refused_asked", "the same, and a rider asked a moment ago", with(REFUSED, { joinedLive = false, echoLive = false, rider = 40 }))
row("fight", "joins after the fight", with({ combat = true }, AWAY))
row("pending", "rejoining", with({ pending = true, age = 20 }, AWAY))
row("elsewhere", "more voices name another channel name: nothing is said of it (2.9.16)", with({ most = { name = "WuberRideA", place = 2 } }), "Riders can see you")
row("noproof", "nobody else heard yet", with({ othersLive = NONE }))
row("echo", "messages do not come back", with({ echoLive = false, doubt = true, echoOn = NONE, othersLive = NONE }))
row("type", "others here say another server type", with({ types = { "RP-PvP", "Hardcore" } }))
for _, s in ipairs(states) do s.shows = { { "Drive", anywhere = true } } end
states[1].shows = { "Riders can see you" }
local TAB = { { "Drive", anywhere = true } }
add("mark_ok", "riders wait: the mark, all is well", "mark", with({}), TAB)
add("mark_full", "riders wait: the mark, a warning", "mark", with(FULL), TAB)
add("mark_check", "riders wait: the mark, checking", "mark", with({ othersLive = NONE }), TAB)
add("mark_refused", "riders wait: the mark, refused by every channel name", "mark", with(REFUSED, { joinedLive = false, echoLive = false, rider = 40 }), TAB)
local SHEET = { "Can riders see you?", "Check again", "Close" }
add("sheet_ok", "the check sheet, all is well", "sheet", with({ rider = 120 }), SHEET)
add("sheet_full", "the check sheet, two things to fix", "sheet", with(FULL), SHEET)
add("sheet_away", "the check sheet, paused", "sheet", with({ bstate = "paused", auto = "away" }), SHEET)
add("sheet_type", "the check sheet, others here say another server type", "sheet", with({ types = { "RP-PvP", "Hardcore" } }), SHEET)
add("sheet_refused", "the check sheet, refused by every channel name, nobody heard yet", "sheet", with(REFUSED, AWAY), SHEET)
add("sheet_refused_asked", "the check sheet, refused by every channel name, and a rider asked a moment ago", "sheet", with(REFUSED, { joinedLive = false, echoLive = false, rider = 40 }), SHEET)
add("sheet_joining", "the check sheet, just opened", "sheet", with({ echoLive = false, echoOn = NONE, age = 20 }), SHEET)

return {
	id = "queue_reach",
	title = "Can riders see you?",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Reach.lua" },
	parent = "window",
	words = { folded = 150, unfolded = 230 }, -- (the whole Drive tab stands round them)
	data = function(g)
		local W, d = g.W, g.data
		W.db.holdTip = true
		W.SetAdvanced(true)
		W.Char().crew = { { name = "Mia Runner", role = "helper", app = false }, { name = "Nia Walker", role = "helper", app = false } }
		W.Driver.ReachFacts = function() return d.facts end
		local types = d.facts.types -- (what the others say, what the driver picked: worded as Reach.lua does)
		if types then d.facts.saidType, d.facts.myType = W.Lf("%s %s", W.L["US"], W.L[types[1]]), W.Lf("%s %s", W.L["US"], W.L[types[2]]) end
		W.Drive.IsOpen = function() return true end
		local list = {}
		if d.how == "mark" then
			for i, name in ipairs({ "Dan Rider", "Eve Night" }) do
				list[i] = { name = name, key = name:lower(), state = "joined", source = "whisper", at = g.env.GetTime() - 40, price = 5000, paid = 0, order = i }
				W.Drive.customers[name:lower()] = list[i]
			end
		end
		W.Drive.Sorted = function() return list end
		W.Drive.LeftEarlyList = function() return {} end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.UI.ShowDrive("console")
		g.wait(1)
		local v = g.W.Driver.ui.console
		local part = g.data.how == "mark" and v.openHeader or v.reach
		if part and part:IsShown() then g.c:scrollIntoView(part) end
		if g.data.how == "sheet" then
			g.click(v.reach)
			g.wait(1)
		end
	end,
	frame = function(g)
		local s = g.data.how == "sheet" and g.UI.drive.screens.reach
		return s and s.frame.card or g.W.Driver.ui.console
	end,
	states = states,
	allow = {
		{ kind = "clipped", state = "sheet_type", locale = "frFR,ptBR,ruRU", words = { "Other Wuber heard", "A rider asked you", "%s ago, on %s" }, reason =
			"the check's wider words make the list a few points too long: it scrolls, and the line over the buttons says so" },
		{ kind = "clipped", state = "sheet_full", locale = "deDE,esES,esMX,ptBR,koKR,zhCN,zhTW", words = { "Other Wuber heard", "not yet this shift", "Your messages come back" }, reason = "the list scrolls here, and the line over the buttons says so" },
		{ kind = "clipped", state = "sheet_away", locale = "ptBR,koKR", words = { "A rider asked you", "%s ago, on %s" }, reason = "as sheet_type: the list scrolls, and the line over the buttons says so" },
	},
}

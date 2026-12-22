-- The sheets of the slash commands and of Help (UI/Bug.lua): the bug report, the requests Wuber was unsure about, the network
-- report and Send feedback, each in every state.
local COPY, NOTE = "Select all", "What happened?"

local function unsure(g, lines)
	g.W.Drive.UnsureLog = function() return lines, true end
end
local function net(g, some)
	if some then
		for _ = 1, 3 do g.W.NetCount("s", "D") g.W.NetCount("r", "D") end
	else
		g.W.net = { since = g.env.GetTime(), minutes = {}, seen = {}, most = 0 }
	end
end

return {
	id = "commands_sheets",
	title = "Bug, reports and feedback",
	side = "rider",
	files = { "UI/Bug.lua" },
	parent = "window",
	open = function(g)
		local B = g.UI.Bug
		local open = { bug = B.Open, improve = B.OpenImprove, netreport = B.OpenNetReport, feedback = B.OpenFeedback }
		g.UI.SelectTab("Ride")
		if g.data.mode == "netreport" then net(g, g.data.some) end
		open[g.data.mode]()
		g.wait(1)
	end,
	frame = function(g) return g.data.mode == "feedback" and g.UI.Bug.feedbackFrame or g.UI.Bug.frame end,
	data = function(g)
		if g.data.oops then g.W.Drive.OopsLog = function() return { "wtb port to Orgrimmar" } end end
		if g.data.mode == "improve" then
			unsure(g, g.data.some and { "any lock in kargath? need a lift", "hey <name> got shards for booty bay?", "lf summon tanaris will tip well" } or {})
		end
	end,
	states = {
		{ id = "bug", title = "bug report", data = { mode = "bug" }, shows = { "Report a bug", NOTE, "Your report", COPY } },
		{ id = "bug_typed", title = "bug report, a note typed", data = { mode = "bug" }, shows = { NOTE, "Your report", COPY },
			after = function(g)
				local f = g.UI.Bug.frame
				g.c:type(f.note.edit, "The map was open and the button did nothing.", false)
			end },
		{ id = "bug_oops", title = "bug report with wrong invites in it", data = { mode = "bug", oops = true }, shows = { NOTE, "Your report", COPY,
			"Copy this (Select all, Ctrl+C) and paste it in the comments on Wuber's CurseForge page. Nothing is sent; players' names are left out. It includes the chat lines you marked as wrong invites, with names removed." } },
		{ id = "improve", title = "unsure requests", data = { mode = "improve", some = true },
			shows = { "Requests Wuber was unsure about", "Type /wuber improve clear to empty this list.", COPY } },
		{ id = "improve_empty", title = "unsure requests, none", data = { mode = "improve" },
			shows = { "Requests Wuber was unsure about", "Type /wuber improve clear to empty this list.", COPY } },
		{ id = "netreport", title = "network report", data = { mode = "netreport", some = true }, shows = { "Network report", "Press Ctrl+C to copy.", COPY } },
		{ id = "netreport_empty", title = "network report, nothing yet", data = { mode = "netreport" }, shows = { "Network report", "Press Ctrl+C to copy.", COPY } },
		{ id = "feedback", title = "feedback, nothing typed", data = { mode = "feedback" }, shows = { "Send feedback", "What would make Wuber better?", "Send" } },
		{ id = "feedback_typed", title = "feedback, typed", data = { mode = "feedback" }, shows = { "Send feedback", "Send" },
			after = function(g) g.c:type(g.UI.Bug.feedbackFrame.note.edit, "A sound when a driver is near.", false) end },
		{ id = "feedback_sent", title = "feedback, sent", data = { mode = "feedback" }, shows = { "Send feedback", "Send", "Sent next time the Wuber Helper runs." },
			after = function(g)
				local f = g.UI.Bug.feedbackFrame
				g.c:type(f.note.edit, "A sound when a driver is near.", false)
				g.click(f.send)
			end },
	},
}

-- The sheets of UI/Bug.lua: the bug report, the Pioneer Driver claim and Send feedback, each in every state.
local PAGE = "2. Paste it at %s"

-- the words of a report are fixed English and hold the clock: the picture gets the same few lines each time
local function some(g)
	local lines = { "Wuber bug report", "Wuber 3.0.0", "Verdict:", "- invites are paused: the game refused one 20 s ago (InviteUnit); tried again in 40 s", "" }
	for i = 1, 60 do lines[#lines + 1] = ("19:%02d:15 invite.held paused rider%d"):format(60 - i, i) end
	g.UI.Bug.Report = function() return table.concat(lines, "\n") end
end

return {
	id = "commands_sheets",
	title = "Bug report, Pioneer Driver claim and feedback",
	side = "rider",
	files = { "UI/Bug.lua" },
	parent = "window",
	open = function(g)
		local B = g.UI.Bug
		g.UI.SelectTab("Ride")
		if g.data.mode == "feedback" then B.OpenFeedback()
		elseif g.data.mode == "claim" then
			g.W.Drive.ClaimText = function()
				return "Wuber Pioneer claim 1\nName: Rowan Vale\nRealm type: EU-PvE\nServer: 4184\nConfirmed summons: 421\nFirst driving day: 2026-11-20\nDays driven: 31\nPaid rides: 380\nWuber: 3.0.0"
			end
			B.OpenClaim()
		else some(g) if g.data.mac then g.env.IsMacClient = function() return true end end B.Open() end
		g.wait(1)
	end,
	frame = function(g) return g.data.mode == "feedback" and g.UI.Bug.feedbackFrame or g.data.mode == "claim" and g.UI.Bug.claimFrame or g.UI.Bug.frame end,
	states = {
		{ id = "bug", title = "bug report", data = { mode = "bug" }, shows = { "Bug report", "1. Press Ctrl+C", PAGE } },
		{ id = "bug_copied", title = "bug report, copied", data = { mode = "bug" }, shows = { "1. Press Ctrl+C", PAGE },
			after = function(g)
				g.c.mods.ctrl = true
				local eb = g.UI.Bug.frame.copy.edit
				eb:GetScript("OnKeyDown")(eb, "C")
				g.c.mods.ctrl = nil
			end },
		{ id = "bug_mac", title = "bug report on a Mac", data = { mode = "bug", mac = true }, shows = { "1. Press Cmd+C", PAGE } },
		{ id = "claim", title = "the Pioneer Driver claim", data = { mode = "claim" }, shows = { "Pioneer Driver", "1. Press Ctrl+C", PAGE, "Done" } },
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

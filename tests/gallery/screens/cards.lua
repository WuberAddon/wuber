-- The guide (Help > Replay; UI/Coach.lua) and a tip (/wuber tips; UI/Tips.lua). They stand beside the window, so its own width
-- does not change them.

local function data(g)
	local W, d = g.W, g.data
	W.IsWarlock = function() return d.lock == true end
	W.Stats = function() return { saved = d.saved or 0 } end
	W.db.tipsSeen = {}
end

local function open(g)
	local W, UI, d = g.W, g.UI, g.data
	local Coach, Tips = W.Mod("UI.Coach"), W.Mod("UI.Tips")
	UI.SelectTab("Ride")
	UI.Show("home")
	g.wait(1)
	if d.card == "guide" then
		UI.ReplayCoach()
		Coach.maybeCoach()
		g.wait(2)
		UI.CoachStep(d.step)
	elseif d.card == "tip" then
		W.db.coach = true
		Tips.ShowNow(d.tip)
		g.wait(1)
		if d.say == "done" then
			for _, tip in ipairs(Tips.Eligible()) do W.db.tipsSeen[tip.id] = true end
			g.click(Tips.Card().next)
		end
		if d.say then Tips.state.closeAt = math.huge end -- (it goes by itself after some seconds)
	end
	g.wait(2)
end

return {
	id = "cards",
	title = "The guide and the tips",
	side = "rider",
	spot = "Undercity",
	files = { "UI/Coach.lua", "UI/Tips.lua", "UI/TipTexts.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 90 },
	data = data,
	open = open,
	frame = function(g)
		local card, UI = g.data.card, g.UI
		if card == "guide" then return UI.state.coach end
		return g.W.Mod("UI.Tips").Card()
	end,
	states = {
		{ id = "guide", title = "the guide's first step", data = { card = "guide", step = 1 }, shows = { "Where to?", "Next", "Skip tips" } },
		{ id = "guide_pick", title = "the step about the drivers", data = { card = "guide", step = 2 }, shows = { "Pick a driver", "Next", "Skip tips" } },
		{ id = "guide_pay", title = "its longest step", data = { card = "guide", step = 3 }, shows = { "Pay when you land", "Next", "Skip tips" } },
		{ id = "guide_last", title = "its last step", data = { card = "guide", step = 5 }, shows = { "Settings", "Got it" } },
		{ id = "tip", title = "a tip", data = { card = "tip", tip = "fly_or_summon" }, shows = { "Show me", "Next tip" } },
		{ id = "tip_one", title = "a tip of one sentence", data = { card = "tip", tip = "skip_the_bird" }, shows = { "Show me", "Next tip" } },
		{ id = "tip_done", title = "that was the last tip", data = { card = "tip", say = "done" } },
	},
}

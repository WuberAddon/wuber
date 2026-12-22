-- The cards that come by themselves (UI/Coach.lua, UI/Tips.lua, UI/WhatsNew.lua): the first-open guide, the front door, the size card,
-- the login tip and What's new. They stand beside the window, so its own width does not change them.

-- (proposed words, not in the addon yet: F:/jobs/3.0/NEW-WORDS.md)
local THREE = {
	title = "What's new in Wuber 3.0",
	short = "Every screen is new, and it is all still where you left it.",
	"Every screen is drawn anew: calmer pages, and one gold button for the next step.",
	"Four looks to pick from in Settings, each in every theme, light or dark.",
	"Exit the game completely and start it again once: this update adds new files.",
}

local function data(g)
	local W, d = g.W, g.data
	W.IsWarlock = function() return d.lock == true end
	W.Stats = function() return { saved = d.saved or 0 } end
	W.db.sizeAsked, W.db.tipsOn, W.db.tipsSeen = true, true, {}
	if d.three then W.Mod("UI.WhatsNew").NOTES["3.0.0"] = THREE end
end

local function open(g)
	local W, UI, d = g.W, g.UI, g.data
	local Coach, Tips, News = W.Mod("UI.Coach"), W.Mod("UI.Tips"), W.Mod("UI.WhatsNew")
	UI.SelectTab("Ride")
	UI.Show("home")
	g.wait(1)
	if d.card == "guide" then
		UI.ReplayCoach()
		Coach.maybeCoach()
		g.wait(2)
		UI.CoachStep(d.step)
	elseif d.card == "door" then
		W.db.coach = true
		local c = W.Char()
		c.frontDoor, c.driveTab, c.welcomed, c.wizard = nil, nil, nil, nil
		Coach.stopFrontDoorForNow()
		W.Drive.Role = function() return nil end
		Coach.maybeFrontDoor()
	elseif d.card == "size" then
		W.db.coach, W.db.sizeAsked = true, nil
		Coach.maybeSize()
	elseif d.card == "tip" then
		W.db.coach = true
		Tips.ShowNow(d.tip)
		g.wait(1)
		if d.say == "off" then g.click(Tips.Card().never) end
		if d.say == "done" then
			for _, tip in ipairs(Tips.Eligible()) do W.db.tipsSeen[tip.id] = true end
			g.click(Tips.Card().next)
		end
		if d.say then Tips.state.closeAt = math.huge end -- (it goes by itself after some seconds)
	elseif d.card == "news" then
		W.db.coach = true
		if d.shut then UI.Toggle(false) end
		News.Show(d.v or News.Version(), d.list)
	end
	g.wait(2)
end

return {
	id = "cards",
	title = "The guide, the front door, the size card, the tips and What's new",
	side = "rider",
	spot = "Undercity",
	files = { "UI/Coach.lua", "UI/Tips.lua", "UI/TipTexts.lua", "UI/WhatsNew.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 90 },
	data = data,
	open = open,
	frame = function(g)
		local card, UI = g.data.card, g.UI
		if card == "guide" then return UI.state.coach elseif card == "door" then return UI.state.frontDoor
		elseif card == "size" then return UI.SizeCard() elseif card == "tip" then return g.W.Mod("UI.Tips").Card() end
		return g.W.Mod("UI.WhatsNew").Card()
	end,
	states = {
		{ id = "guide", title = "the guide's first step", data = { card = "guide", step = 1 }, shows = { "Where to?", "Next", "Skip tips" } },
		{ id = "guide_pick", title = "the step about the drivers", data = { card = "guide", step = 2 }, shows = { "Pick a driver", "Next", "Skip tips" } },
		{ id = "guide_pay", title = "its longest step", data = { card = "guide", step = 3 }, shows = { "Pay when you land", "Next", "Skip tips" } },
		{ id = "guide_last", title = "its last step", data = { card = "guide", step = 5 }, shows = { "Your trips and settings", "Got it" } },
		{ id = "door", title = "a Warlock's front door", data = { card = "door", lock = true }, shows = { "See what it takes", "Later" } },
		{ id = "door_friend", title = "the front door of anyone else", data = { card = "door" }, shows = { "Show me", "No thanks" } },
		{ id = "size", title = "how big", data = { card = "size" }, shows = { "How big should Wuber be?", "Small", "Fit my screen", "Done" } },
		{ id = "size_drive", title = "how big, for a driver", data = { card = "size", lock = true },
			shows = { "How big should Wuber be?", "Driving window: the console under your big button.", "Done" } },
		{ id = "tip", title = "a login tip", data = { card = "tip", tip = "fly_or_summon" }, shows = { "Show me", "Next tip", "Don't show again" } },
		{ id = "tip_one", title = "a tip of one sentence", data = { card = "tip", tip = "skip_the_bird" }, shows = { "Show me", "Next tip", "Don't show again" } },
		{ id = "tip_off", title = "Don't show again was clicked", data = { card = "tip", say = "off" } },
		{ id = "tip_done", title = "that was the last tip", data = { card = "tip", say = "done" } },
		{ id = "news", title = "What's new, with the window shut", data = { card = "news", saved = 11000, shut = true }, shows = { "Read more" } },
		{ id = "news_none", title = "What's new, no rides yet", data = { card = "news" }, shows = { "Your rides will count the time you save.", "Read more" } },
		{ id = "news_list", title = "Read more was clicked", data = { card = "news", saved = 11000, list = true }, shows = { "Got it" } },
		{ id = "news_long", title = "the version with the most words", data = { card = "news", v = "2.4.7", list = true }, words = { folded = 140 }, shows = { "Got it" } },
		{ id = "three", title = "the proposed words of 3.0.0 (English only)", data = { card = "news", v = "3.0.0", saved = 400000, three = true, shut = true }, shows = { "Read more" } },
		{ id = "three_list", title = "the proposed words of 3.0.0, the list (English only)", data = { card = "news", v = "3.0.0", three = true, list = true }, words = { folded = 105 }, shows = { "Got it" } },
	},
}

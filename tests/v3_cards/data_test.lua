-- Version 3, the cards that come by themselves (UI.Coach, UI.Tips, UI.WhatsNew): what each shows (Mod.Data) and what its buttons do
-- (Mod.Acts), without looking at a frame.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function rider(saved, opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.saved = saved or { Wuber = { coach = true } }
	local c = T.rider(w, T.TESTCHAR, opts)
	w:advance(1)
	return w, c, c.W
end

test("v3 cards data: a text is divided after its first sentence, and nothing of it is lost", function()
	local w, _, W = rider()
	local divide = W.Mod("UI.Coach").Divide
	local function is(text, one, two)
		local a, b = divide(text)
		eq(a, one, "the large line of: " .. text)
		eq(b, two, "the quiet line of: " .. text)
	end
	is("Fly or summon? Wuber shows what flying costs.", "Fly or summon?", "Wuber shows what flying costs.")
	is("Press Open and riders come to you. The big button always says the next click.", "Press Open and riders come to you", "The big button always says the next click.")
	is("Trips keeps your ride history; Azeroth Wrapped sums up your month.", "Trips keeps your ride history; Azeroth Wrapped sums up your month.")
	is("Look for the card that says \"Summon ... Fly ...\".", "Look for the card that says \"Summon ... Fly ...\".")
	is("Version 2.9.5 is out", "Version 2.9.5 is out")
	is("\228\189\160\229\165\189\227\128\130\229\134\141\232\167\129", "\228\189\160\229\165\189", "\229\134\141\232\167\129")
	T.clean(w)
end)

test("v3 cards data: every tip and every step has a picture that is there, and no tip was renamed", function()
	local w, _, W = rider()
	local ids = {}
	for _, tip in ipairs(W.Mod("UI.TipTexts").list) do
		ids[#ids + 1] = tip.id
		ok(W.Theme.ATLAS[tip.icon], tip.id .. ": the picture " .. tostring(tip.icon))
	end
	eq(table.concat(ids, " "), "fly_or_summon world_view bounty passphrase skip_the_bird trips_wrapped check_game drive_open drive_setup earnings "
		.. "crews customers advert", "the names a player's save knows")
	for i, step in ipairs(W.UI.COACH) do ok(W.Theme.ATLAS[step.icon], "step " .. i .. ": the picture " .. tostring(step.icon)) end
	T.clean(w)
end)

test("v3 cards data: the guide says Next and Skip tips, and on its last step only Got it", function()
	local w, _, W = rider()
	local Mod = W.Mod("UI.Coach")
	local d = Mod.Data({ view = "guide", step = 2, place = 2, of = 4 })
	eq(d.step, "Tip 2 of 4")
	eq(d.title, "Pick a driver")
	eq(d.line, "Click a driver to see the price.")
	eq(d.main.label, "Next")
	eq(d.main.arg, 2, "the button belongs to the step it was shown under")
	eq(d.quiet.label, "Skip tips")
	Mod.Data({ view = "guide", step = 5, place = 4, of = 4 }, d)
	eq(d.main.label, "Got it")
	eq(d.quiet, nil, "nothing is left to skip")
	T.clean(w)
end)

test("v3 cards acts: a tip seen before the update stays seen, and only a click on the tip that is shown counts", function()
	local seen = { fly_or_summon = true, skip_the_bird = true }
	local w, c, W = rider({ Wuber = { coach = true, tipsOn = true, tipsSeen = seen } })
	local Mod = W.Mod("UI.Tips")
	local tip = Mod.Next()
	ok(tip and not seen[tip.id], "the next one is new: " .. tostring(tip and tip.id))
	for id in pairs(seen) do eq(W.db.tipsSeen[id], true, id .. " stays seen") end
	ok(Mod.ShowNow(), "a tip shows")
	w:advance(4)
	local now = Mod.Kept.tip.id
	Mod.Acts.next("fly_or_summon")
	eq(Mod.Kept.tip.id, now, "a click meant for another tip does nothing")
	Mod.Acts.next(now)
	local second = Mod.Kept.tip.id
	ok(second ~= now, "the next tip")
	Mod.Acts.next(second)
	eq(Mod.Kept.tip.id, second, "the second half of a double click does not use up the tip that has just come")
	w:advance(0.5)
	Mod.Acts.next(second)
	ok(Mod.Kept.tip == nil or Mod.Kept.tip.id ~= second, "a click of its own does")
	T.clean(w)
end)

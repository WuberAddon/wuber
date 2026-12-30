-- Version 3: the big button says two riders with one first name by their whole names, as the queue does. Words only: whom it summons
-- is the same as when each had a first name of their own.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_console/setup.lua")(T)
local TL = dofile((T.root or H.root or ((T.dir or "tests"):gsub("/+$", "") .. "/..")) .. "/tools/preview/textlayout.lua")
local P, R = X.P, X.R
local function title(s) return P.plain(s.env.WuberDriveButton.title:GetText() or "") end
local function ritual(s) local r = s.w.rituals and s.w.rituals[s.d.player.name] return r and r.target.name end

-- the first summon of two riders: what the button says, whom its plan names, whom the click summons
local function first(names)
	local s = X.console({ open = true })
	s:riders(names[1], names[2])
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	s.w:advance(1)
	R.wait(s.w, 40, "a summon is due", function() return title(s):find("^Summon ") and not title(s):find("sent") end)
	local said, plan = title(s), s.W.Drive.Plan().summon.name
	s.d:clickOn(s:slot())
	s.w:advance(0.2)
	local took = ritual(s)
	T.clean(s.w)
	return said, plan, took
end

test("v3 big button: two riders called Dan: it says which one, and summons that one", function()
	local said, plan, took = first({ "Dan Hill", "Dan Hale" })
	eq(said, "Summon " .. took, "the words name whom the click summoned")
	eq(plan, took)
	local alone, plan2, took2 = first({ "Dan Hill", "Eve Hale" })
	eq(alone, "Summon Dan", "nobody else is called Dan: the first name")
	eq(took, took2, "the same rider is taken with and without another Dan")
	eq(plan, plan2)
end)

test("v3 big button: a second Dan who asks while the button names the first changes the words, not the click", function()
	local s = X.console({ open = true })
	s:riders("Dan Hill")
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	R.wait(s.w, 40, "a summon is due", function() return title(s) == "Summon Dan" end)
	s:riders("Dan Hale")
	s.w:advance(0.3)
	eq(title(s), "Summon Dan Hill")
	s.d:clickOn(s:slot())
	s.w:advance(0.2)
	eq(ritual(s), "Dan Hill")
	T.clean(s.w)
end)

test("v3 big button: with names hidden for a stream two riders called Dan show no name at all", function()
	local s = X.console({ open = true })
	s.W.db.streamHide = true
	ok(s.W.StreamOn(), "control: names are hidden")
	s:riders("Dan Hill", "Dan Hale")
	T.openDrive(s.d)
	s.UI.ShowDrive("console")
	R.wait(s.w, 40, "a summon is due", function() return title(s):find("^Summon ") end)
	ok(title(s):find("^Summon Rider %d$"), title(s))
	T.clean(s.w)
end)

test("v3 big button: two long whole names stand whole on it, in English, German and Russian, folded and wide", function()
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH } -- (the letters as wide as the game draws them)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = TL, 1, "round", "round", 1
	local ran, err = pcall(function()
		for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
			local w = T.newWorld()
			local a = T.driver(w, T.ANITA, { spot = "Undercity", locale = locale, languageOn = true })
			w:advance(15)
			local W, DR = a.W, a.W.Drive
			W.db.coach, W.Char().wizard = true, true
			T.openDrive(a)
			w:advance(2)
			local b, real, short = a.env.WuberDriveButton, DR.Plan, W.Mod("Drive.Cast").short
			for i, name in ipairs({ "Averylongnam Winterbourn", "Averylongnam Featherhill" }) do
				DR.customers[name:lower()] = { name = name, key = name:lower(), state = "queued", source = "whisper", at = 955, price = 5000, paid = 0, order = i }
			end
			for _, narrow in ipairs({ true, false }) do
				W.db.fold = narrow and { v = 1, pages = {}, narrow = true } or nil
				W.UI.Fold.Apply()
				w:advance(1)
				for _, words in ipairs({ "Summon %s", "Summoning %s", "Summon sent to %s", "%s is in the group", "%s has a summon waiting" }) do
					DR.Plan = function()
						return { marks = {}, color = "go", title = W.Lf(words, short("Averylongnam Winterbourn")), sub = W.L["your crew clicks the portal"], doing = {}, says = {}, lines = 0 }
					end
					DR.Button.Refresh()
					w:advance(0.2)
					local where = locale .. (narrow and " folded: " or " wide: ") .. b.title:GetText()
					ok(b.title:GetText():find("Winterbourn", 1, true), "control: the whole name: " .. where)
					ok(not b.title:IsTruncated(), "cut: " .. where)
					ok(b.title:GetTop() <= b:GetTop() + 0.5 and b.sub:GetBottom() >= b:GetBottom() - 0.5, "out of the button: " .. where)
					ok(b.title:GetBottom() >= b.sub:GetTop() - 0.5, "on the words under it: " .. where)
				end
			end
			DR.Plan = real
			T.clean(w)
		end
	end)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP, TL.STRETCH = was[1], was[2], was[3], was[4], was[5]
	if not ran then error(err, 0) end
end)

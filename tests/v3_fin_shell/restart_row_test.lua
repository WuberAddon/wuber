-- An update that waits for the next start of the game: the note at login goes after a few seconds, so Ride home and Settings say it in a quiet
-- row for as long as it is so, and no longer.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local WORDS = "Restart the game to finish updating Wuber."

-- the file list the game kept from before the update: the newest picture list is not in it
local function before()
	local out = {}
	for _, f in ipairs((H.tocFiles("Wuber"))) do if not f:find("Theme[/\\]Pictures%.lua$") then out[#out + 1] = f end end
	return { Wuber = out }
end
-- how often the words stand on the screen under f
local function count(f, words)
	local n = 0
	if not f:IsVisible() then return 0 end
	for _, r in ipairs({ f:GetRegions() }) do
		if r.GetText and r:IsVisible() and r:GetText() == words then n = n + 1 end
	end
	for _, c in ipairs({ f:GetChildren() }) do n = n + count(c, words) end
	return n
end
local function login(w, o)
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", tocOrder = o.old and before() or nil, saved = o.saved
		or { Wuber = { coach = true, sizeAsked = true, advanced = o.advanced == true } } })
	w:advance(60) -- (the note at login has come and gone)
	if o.wide then
		c.wide = true
		c.W.db.fold = { v = 1, pages = {}, narrow = false }
	end
	return c
end

test("restart row: after an update without a new start of the game, Ride home and Settings say it, and nothing opens by itself", function()
	for _, o in ipairs({ { advanced = false }, { advanced = true }, { advanced = true, wide = true } }) do
		local what = (o.advanced and "Advanced" or "simple") .. (o.wide and ", wide" or "")
		local w = T.newWorld()
		o.old = true
		local c = login(w, o)
		local W, UI = c.W, c.W.UI
		ok(#W.MissingParts() > 0, what .. ": setup: a part is missing")
		eq(UI.IsShown(), false, what .. ": the window stays shut")
		UI.Toggle(true)
		w:advance(3)
		local win = UI.state.win
		eq(count(win, WORDS), 1, what .. ": Ride home says it, once")
		if o.advanced then
			W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Ratchet", price = 20000, state = "open", queue = 0, team = 3, heard = c.env.GetTime() }
			W.Fire("DRIVERS")
			UI.Refresh(true)
			w:advance(1)
			eq(count(win, WORDS), 1, what .. ": and with a driver in the list")
		end
		w:advance(300)
		eq(count(win, WORDS), 1, what .. ": it stays")
		UI.OpenSettings()
		w:advance(2)
		eq(count(UI.settings.panel, WORDS), 1, what .. ": Settings says it, once")
		if o.wide then
			UI.OpenSettings("sound")
			w:advance(2)
			eq(count(UI.settings.panel, WORDS), 1, what .. ": beside another section too")
		end
		-- the game starts anew: every file is there
		local saved = w:logout(c)
		local d = login(w, { saved = saved, wide = o.wide })
		eq(#d.W.MissingParts(), 0, what .. ": control: nothing is missing")
		d.W.UI.Toggle(true)
		w:advance(3)
		eq(count(d.W.UI.state.win, WORDS), 0, what .. ": gone from Ride home")
		d.W.UI.OpenSettings()
		w:advance(2)
		eq(count(d.W.UI.settings.panel, WORDS), 0, what .. ": and from Settings")
		eq(#w.errors, 0, table.concat(w.errors, "\n"))
		T.clean(w)
	end
end)

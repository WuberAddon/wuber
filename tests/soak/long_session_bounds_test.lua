-- tests/soak/long_session_bounds_test.lua: what a long session (a streamer's 6-10 hours) must not pile up, one thing
-- at a time, in minutes of fake time. Found by tests/soak/long_session_test.lua (the 10-hour soak).
--   * a held "asked for a summon" toast (a card of ours is up, so toasts wait): only the newest waits, and not forever;
--     before, every rider's toast kept its own one-second loop for the rest of the session (+7 loops an hour);
--   * the drive's memory of finished rides (DR.finished) and of riders who just paid (Drive.Log's recentPaid) lets go
--     of rows older than the time they are read for; before, one row per rider stayed all session.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"

local function upvalue(fn, name)
	local i = 1
	while true do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v end
		i = i + 1
	end
end

local function count(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

-- the timers a window has waiting whose innermost function was written in the named file
local function timersFrom(w, c, file)
	local n = 0
	for _, t in ipairs(w.timers) do
		if t.client == c and not t.cancelled then
			local fn = t.fn
			for _ = 1, 3 do
				local inner = upvalue(fn, "fn")
				if type(inner) ~= "function" then break end
				fn = inner
			end
			local info = debug.getinfo(fn, "S")
			if tostring(info and info.short_src):find(file, 1, true) then n = n + 1 end
		end
	end
	return n
end

local function driver()
	local w = T.newWorld()
	local c = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK" })
	T.settle(w)
	return w, c
end

test("long session: held ask toasts do not pile up: only the newest waits, and not past 10 minutes", function()
	local w, c = driver()
	local UI = c.W.UI
	-- a card of ours stays up (here the login tip card), so a background toast waits for it
	local card = c.env.CreateFrame("Frame", "WuberTipCard", c.env.UIParent)
	card:Show()
	eq(UI.MayOpen("toast"), false, "setup: a toast waits while the login tip card is up")
	local before = timersFrom(w, c, "Toasts.lua")
	for i = 1, 6 do
		UI.Toast(("Rider%s asked for a summon to Undercity"):format(string.char(64 + i)), "ask")
		w:advance(70)
	end
	local held = timersFrom(w, c, "Toasts.lua") - before
	ok(held <= 1, ("six riders asked while the card was up: %d toast loops wait (one at most)"):format(held))
	w:advance(700)
	eq(timersFrom(w, c, "Toasts.lua") - before, 0, "ten minutes on, no ask toast waits any more")
	T.clean(w)
end)

test("long session: the drive lets go of finished rides and recent payments once they are past their use", function()
	local w, c = driver()
	local DR = c.W.Drive
	-- 30 riders finish a ride, one a minute
	for i = 1, 30 do
		local cu = DR.Create(("Rider%sx%d"):format(string.char(64 + (i % 26) + 1), i), "queued", "whisper")
		DR.SetState(cu, "done")
		c.W.Fire("DRIVE_PAID", cu.name, 5000, 0, nil, true, "t", 5000)
		w:advance(60)
	end
	local recentPaid = upvalue(DR.HearThank, "recentPaid")
	ok(type(recentPaid) == "table", "setup: Drive.Log's recentPaid is found")
	ok(count(DR.finished) >= 1 and count(recentPaid) >= 1, "setup: the rides are remembered while they are read")
	-- past the longest time each is read for (DR.LEFT_EARLY_KEEP: 30 minutes; a thank-you: 2 minutes)
	w:advance(DR.LEFT_EARLY_KEEP + 60)
	local last = DR.Create("Late Rider", "queued", "whisper")
	DR.SetState(last, "done")
	c.W.Fire("DRIVE_PAID", last.name, 5000, 0, nil, true, "t", 5000)
	w:advance(5)
	eq(count(DR.finished), 1, "only the newest finished ride is kept (" .. count(DR.finished) .. ")")
	eq(count(recentPaid), 1, "only the newest payment is kept for a thank-you (" .. count(recentPaid) .. ")")
	ok(DR.finished[last.key] ~= nil, "the newest finished ride is still there")
	T.clean(w)
end)

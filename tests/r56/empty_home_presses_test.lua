-- What a rider can still do when no driver is open: tell a Warlock, ask the drivers to check in, watch for one.
-- Each posts or sends once, on the click and never by itself. How the page draws it is the business of tests/v3_home.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

-- a Mage at Orgrimmar with nobody driving, on the page a click on "Ride" gives
local function alone(guild)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, class = "MAGE", guild = guild or nil,
		saved = { Wuber = { coach = false, advanced = false } } })
	w:advance(15)
	r.W.SetAdvanced(false)
	if guild then w:player(T.TESTCHAR).guild = guild end
	r.W.AlreadyAt = function() return nil end
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.EndCoach()
	r.W.UI.state.homeList = true -- (the list of drivers: "See all drivers")
	r.W.UI.Show("home")
	w:advance(3)
	r.W.UI.Refresh(true)
	w:advance(2)
	return w, r
end

-- the button with this label, whether it stands on the page or behind "More"
local function find(w, r, label)
	if not P.button(r, label) and P.button(r, "More") then
		r:clickOn(P.button(r, "More"))
		w:advance(0.5)
	end
	return P.button(r, label) or error("no button \"" .. label .. "\": " .. P.words(r))
end

test("empty Home presses: Tell a Warlock posts one line to the guild on the click, through the secure button, and none by itself", function()
	local w, r = alone("Moon Guild")
	local b = find(w, r, "Tell a Warlock")
	eq(#(w.guildPosts or {}), 0, "nothing is posted by itself")
	r:scrollIntoView(b)
	w:advance(1)
	r.W.UI.SyncSecure()
	w:advance(0.2)
	eq(r:topAt(b), r.env.WuberShareButton, "the secure button lies over it")
	r:clickOn(b)
	w:advance(0.5)
	eq(#(w.guildPosts or {}), 1, "one line")
	T.clean(w)
end)

test("empty Home presses: without a group or a guild nobody is offered to tell, and nothing takes the click", function()
	local w, r = alone(nil)
	eq(P.button(r, "Tell a Warlock"), nil, "not offered")
	local b = r.env.WuberShareButton
	ok(not (b and H.visible(b)), "the secure button is away")
	T.clean(w)
end)

test("empty Home presses: Ping drivers asks once per click, and says so", function()
	local w, r = alone("Moon Guild")
	local function asked()
		local n = 0
		for _, e in ipairs(T.msgs(w, "Q", T.TESTCHAR)) do if e.chatType == "CHANNEL" then n = n + 1 end end
		return n
	end
	w:advance(200) -- (past the questions of the login)
	local real, calls = r.W.Ping, 0
	r.W.Ping = function(...) calls = calls + 1 return real(...) end
	local before = asked()
	r:clickOn(find(w, r, "Ping drivers"))
	eq(calls, 1, "one click, one question")
	w:advance(3)
	ok(asked() - before <= 1, "never more than one message for it: " .. asked() - before)
	T.clean(w)
end)

test("empty Home presses: the watch goes on with one click and off with the next", function()
	local w, r = alone("Moon Guild")
	local W, place, n = r.W, nil, 0
	local real = W.ToggleWatch
	W.ToggleWatch = function(p, ...) place, n = p, n + 1 return real(p, ...) end
	r:clickOn(find(w, r, "Tell me when a driver opens"))
	w:advance(1)
	eq(n, 1, "one click, one change")
	eq(W.IsWatched(place), true, "she will be told when a driver opens there")
	r:clickOn(P.button(r, "We'll tell you when one's online") or error("the button does not say that the watch is on: " .. P.words(r)))
	w:advance(1)
	eq(n, 2, "one more click")
	eq(W.IsWatched(place), false, "and the watch is off")
	T.clean(w)
end)

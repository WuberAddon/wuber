-- Mutation guard tests for Wuber/UI/Rider/Home.lua.
-- Each test guards one or more unprotected lines against player-visible promises.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

local function openHome(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local W = c.W
	local UI = W.UI
	W.db.coach = true
	if opts.withDriver then
		W.drivers["dan driver"] = {
			name = "Dan Driver",
			key = "dan driver",
			dest = "Gadgetzan",
			price = 5000,
			state = "open",
			team = 1,
			service = "Dan's Rides",
			heard = c.env.GetTime(),
		}
	end
	UI.Toggle(true)
	w:advance(2.5)
	return w, c, W, UI
end

local function hoverBody(c, region)
	local enter = region:GetScript("OnEnter")
	if enter then enter(region) end
	local fs = c.env.GameTooltipTextLeft2
	local text = fs and fs:GetText()
	local leave = region:GetScript("OnLeave")
	if leave then leave(region) end
	return text
end

-- guards Wuber/UI/Rider/Home.lua:209 (local value -> nil: raidAction loses W.Drive)
-- guards Wuber/UI/Rider/Home.lua:212 (if cond negated: queued state inverted on click)
-- guards Wuber/UI/Rider/Home.lua:213 (drop statement: RaidCancel not called when queued)
-- guards Wuber/UI/Rider/Home.lua:214 (drop statement: off summon list toast missing)
-- guards Wuber/UI/Rider/Home.lua:216 (swap or->and: RaidAsk error toast broken)
-- guards Wuber/UI/Rider/Home.lua:217 (drop statement: RaidAsk toast missing)
-- guards Wuber/UI/Rider/Home.lua:935 (drop statement: clicking main button in raid mode does nothing)
-- guards Wuber/UI/Rider/Home.lua:944 (return -> nil: main button raid tooltip body missing)
test("mutation b5 ui rider home: main button in raid mode asks, cancels, and shows tooltip", function()
	local w, c, W, UI = openHome()
	local DR = W.Drive
	local origHere = DR.RaidHere
	local origAsk = DR.RaidAsk
	local origCancel = DR.RaidCancel
	local queued = false
	local asked, cancelled = 0, 0
	local askOk, askWhy = true, nil
	local toasts = {}
	local origToast = UI.Toast
	UI.Toast = function(msg, kind)
		toasts[#toasts + 1] = { msg = msg, kind = kind }
		return origToast(msg, kind)
	end
	DR.RaidHere = function() return { runner = "Dan", queued = queued } end
	DR.RaidAsk = function() asked = asked + 1; return askOk, askWhy end
	DR.RaidCancel = function() cancelled = cancelled + 1; queued = false end

	UI.Refresh(true)
	w:advance(1)
	-- the button that puts you on the raid's list, and the one that takes you off it: whichever is drawn, pressed as a player would
	local function press()
		c:clickOn(P.button(c, "Summon me") or P.button(c, "Cancel request") or error("no button for the raid's list: " .. P.words(c)))
	end
	ok(P.button(c, "Summon me"), "Home offers the raid's summon")

	-- Tooltip in raid mode
	local body = hoverBody(c, P.button(c, "Summon me"))
	ok(type(body) == "string" and body:find("Same as typing 123", 1, true) ~= nil, "raid main button tooltip explains summon list")

	-- Click to ask (success)
	press()
	w:advance(1)
	eq(asked, 1, "clicking main button in raid mode calls RaidAsk")
	ok(toasts[#toasts] and toasts[#toasts].msg:find("Asked", 1, true) ~= nil, "success toast shown")

	-- Click to ask (failure)
	askOk, askWhy = false, "full"
	press()
	w:advance(1)
	eq(asked, 2, "RaidAsk called again")
	eq(toasts[#toasts].msg, "full", "failure reason toasted")

	-- Click when queued -> cancel
	queued = true
	W.Fire("DRIVE_RAID") -- (what the runner's answer does)
	w:advance(1.5) -- (3.0.0: a click within a second of "you're on the list" is the second half of a double-click and takes nobody off it)
	press()
	w:advance(1)
	eq(cancelled, 1, "clicking main button when queued calls RaidCancel")
	ok(toasts[#toasts] and toasts[#toasts].msg:find("off the summon list", 1, true) ~= nil, "cancel toast shown")

	UI.Toast = origToast
	DR.RaidHere = origHere
	DR.RaidAsk = origAsk
	DR.RaidCancel = origCancel
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Home.lua:643 (drop statement: SendChannel Q fallback not called)
-- guards Wuber/UI/Rider/Home.lua:644 (drop statement: SendChannel Q fallback not treated as ok)
-- guards Wuber/UI/Rider/Home.lua:652 (drop statement: offline ping toast missing)
-- guards Wuber/UI/Rider/Home.lua:654 (drop statement: cooldown pingAt adjustment missing)
-- guards Wuber/UI/Rider/Home.lua:655 (drop statement: cooldown toast missing)
-- guards Wuber/UI/Rider/Home.lua:657 (drop statement: generic ping failure toast missing)
test("mutation b5 ui rider home: Ping drivers button handles SendChannel fallback, offline, cooldown and error", function()
	local w, c, W, UI = openHome()
	local origPing = W.Ping
	local origSend = W.SendChannel
	local origToast = UI.Toast
	local toasts = {}
	UI.Toast = function(msg, kind)
		toasts[#toasts + 1] = { msg = msg, kind = kind }
		return origToast(msg, kind)
	end

	-- Fallback to SendChannel("Q") when W.Ping is absent
	local sent = {}
	W.Ping = nil
	W.SendChannel = function(msg) sent[#sent + 1] = msg end
	if not P.button(c, "Ping drivers") then c:clickText("More") end
	w:advance(0.5)
	local function ping()
		W.UI.state.pingAt = nil
		UI.Refresh(true)
		w:advance(0.2)
		c:clickOn(P.button(c, "Ping drivers") or error("no Ping drivers button: " .. P.words(c)))
	end
	ping()
	eq(sent[1], "Q", "SendChannel('Q') called when W.Ping is absent")
	ok(toasts[#toasts].msg:find("Asked every driver", 1, true) ~= nil, "fallback ping treated as ok")

	-- Offline (2.6.5: only a client that truly can't whisper, out of the channel and unable to send addon messages)
	local realOn, realCant = W.OnNetwork, W.net.cantSend
	W.OnNetwork, W.net.cantSend = function() return false end, true
	W.Ping = function() return false, "offline" end
	ping()
	ok(toasts[#toasts].msg:find("Can't send right now", 1, true) ~= nil, "offline toast shown")
	W.OnNetwork, W.net.cantSend = realOn, realCant

	-- Cooldown number
	UI.state.pingAt = nil
	W.Ping = function() return false, "5" end
	ping()
	ok(toasts[#toasts].msg:find("5 s", 1, true) ~= nil, "cooldown toast shown")
	ok(UI.state.pingAt ~= nil, "pingAt updated from cooldown")

	-- Generic failure
	W.Ping = function() return false, "busy" end
	ping()
	ok(toasts[#toasts].msg:find("Can't ping right now", 1, true) ~= nil, "generic ping failure toast shown")

	W.Ping = origPing
	W.SendChannel = origSend
	UI.Toast = origToast
	T.clean(w)
end)

-- Tests of UI.Rider.Ride (Wuber/UI/Rider/Ride.lua). Loaded by tests/run.lua with its helper table T.
-- Final home: tests/ui/rider/ride_test.lua; add it to the per-module list in tests/run.lua.
-- Pins: UI.RitualText (the live tracker's line per phase, clamps, nil for a missing or unknown phase);
-- Pins: UI.FlexText (the arrival share line: "about" for a worked-out time, no time under a minute, none when spammy);
-- Pins: Mod.verAtLeast (dotted version compare, numeric not textual);
-- Pins: UI.DoAction (combat lockdown, a refused game call says why, a good one stays quiet);
-- Pins: the Driver-found screen per ride state (titles, button label, pay card amount, tip keys, queue line, passphrase,
-- Pins:   live tracker only in Advanced, Leave group, back chevron keeps the ride).
-- Why it matters to a player: this is the screen a rider stares at from "driver accepted" to "paid". If it broke, the rider
-- would see the wrong next step (or none), type the wrong fare, press Accept summon in combat, or lose the ride by tapping Back.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local MIA = "Mia Runner"

-- a line of the ride's page says exactly this (a toast, the strip or the status bar with the same words does not count)
local function says(r, line, why)
	-- (long words stand on two lines, broken after a sentence or where a dot parts them)
	local function flat(t) return (t:gsub(" \194\183 ", " "):gsub("\n", " ")) end
	return P.says(r, line) or (" | " .. flat(P.words(r, P.page(r))) .. " | "):find(" | " .. flat(line) .. " | ", 1, true) or error((why or "on the page") .. ": \"" .. line .. "\" (" .. P.words(r, P.page(r)):sub(1, 500) .. ")", 2)
end
local function hides(r, words, why) ok(not P.sees(r, words), (why or "not on screen") .. ": \"" .. words .. "\"") end
local function cancelShown(r)
	local b = P.slot(r, "WuberCancelButton")
	return b ~= nil and T.H.visible(b)
end

-- a ride in W.ride, the phone open on its page; returns world and rider
local function found(f, opts)
	opts = opts or {}
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	if opts.advanced ~= nil then r.W.SetAdvanced(opts.advanced) end
	local ride = { id = "r6", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	for k, v in pairs(f or {}) do ride[k] = v end
	r.W.ride = ride
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	eq(r.W.UI.state.screen, "found", "setup: the ride's page")
	return w, r
end

-- what the ride is told to do while fn runs: the names of the engine's calls, which do nothing meanwhile
local ENGINE = { "AcceptInvite", "AcceptSummon", "LeaveGroup", "CancelRide", "EndRide", "PayFare", "RequestRide" }
local function acts(r, fn)
	local W, did, was = r.W, {}, {}
	for _, name in ipairs(ENGINE) do
		was[name] = W[name] or error("setup: no W." .. name)
		W[name] = function() did[#did + 1] = name return true end
	end
	fn()
	r.world:advance(0.5)
	for name, real in pairs(was) do W[name] = real end
	return table.concat(did, ", ")
end

-- the page's waiting line: a click on it does nothing at all, whatever takes the mouse there
local function waits(r, line)
	local at = says(r, line)
	eq(acts(r, function() if r:topAt(at) then r:clickOn(at) end end), "", "nothing to click yet: \"" .. line .. "\"")
end

-- every UI.Toast of the rider while fn runs: { text, kind }
local function toasts(r, fn)
	local UI, seen = r.W.UI, {}
	local orig = UI.Toast
	UI.Toast = function(msg, kind, ...) seen[#seen + 1] = { tostring(msg), kind } return orig(msg, kind, ...) end
	fn()
	UI.Toast = orig
	return seen
end

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: contract (registered, deps, header, public names)", function()
	local W, w, r, Mod = T.contract("UI.Rider.Ride", "tests/ui/rider/ride_test.lua", {
		["UI.DoAction"] = "function", ["UI.FlexText"] = "function", ["UI.RitualText"] = "function",
		["Mod.buildFound"] = "function", ["Mod.invitePending"] = "function", ["Mod.verAtLeast"] = "function", ["Mod.Data"] = "function", ["Mod.Ticking"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Rider.Ride\")")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: verAtLeast compares dotted versions by number, equal passes, junk fails", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	local v = r.W.Mod("UI.Rider.Ride").verAtLeast
	eq(v("2.3.0", "2.2.1"), true, "newer minor") -- Ride.lua:158-170
	eq(v("2.2.1", "2.2.1"), true, "equal")
	eq(v("2.2.0", "2.2.1"), false, "older patch")
	eq(v("2.10.0", "2.9.9"), true, "10 is more than 9 (numbers, not text)")
	eq(v("2.4", "2.4.0"), true, "a missing part counts as 0")
	eq(v(nil, "2.2.1"), false, "no version")
	eq(v("junk", "2.2.1"), false, "no digits")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: RitualText says each phase of the summon in plain words", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	local UI = r.W.UI
	local function rv(g, extra)
		local x = { short = "Mia", raw = { ritual = g } }
		for k, v in pairs(extra or {}) do x[k] = v end
		return x
	end
	local t, tapped, need = UI.RitualText(rv({ phase = "q" }, { position = 2 }))
	eq(t, "In the queue \194\183 2nd", "queue with place") -- Ride.lua:183
	eq(tapped, 0)
	eq(need, 2, "need defaults to 2")
	eq((UI.RitualText(rv({ phase = "q" }, { position = 0 }))), "In the queue", "no place under 1")
	eq((UI.RitualText(rv({ phase = "t" }))), "Mia is getting ready", "no caster named: the driver")
	eq((UI.RitualText(rv({ phase = "c" }))), "Opening rift...")
	t, tapped, need = UI.RitualText(rv({ phase = "h", tapped = 1, need = 2 }))
	eq(t, "Opening rift... 1/2 clickers clicked")
	eq(tapped, 1)
	eq(need, 2)
	t, tapped, need = UI.RitualText(rv({ phase = "s", tapped = 0, need = 3 }))
	eq(t, "Summon sent - accept it!")
	eq(tapped, 3, "all pips lit when sent")
	eq(need, 3)
	t, tapped = UI.RitualText(rv({ phase = "f", tapped = 2, need = 2 }))
	eq(t, "The portal closed - trying again")
	eq(tapped, 0, "pips go dark after a failed try")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: RitualText clamps counts to 0-9 and gives nothing for a missing, unknown or malformed ritual", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	local UI = r.W.UI
	local t, tapped, need = UI.RitualText({ short = "Mia", raw = { ritual = { phase = "h", tapped = 99, need = 99 } } })
	eq(tapped, 9, "tapped clamped") -- Ride.lua:179
	eq(need, 9, "need clamped")
	eq(t, "Opening rift... 9/9 clickers clicked")
	t, tapped, need = UI.RitualText({ short = "Mia", raw = { ritual = { phase = "h", tapped = -4, need = -1 } } })
	eq(tapped, 0, "negative tapped")
	eq(need, 0, "negative need")
	eq(UI.RitualText(nil), nil, "no ride")
	eq(UI.RitualText({ short = "Mia" }), nil, "no raw ride")
	eq(UI.RitualText({ short = "Mia", raw = {} }), nil, "no ritual")
	eq(UI.RitualText({ short = "Mia", raw = { ritual = "q" } }), nil, "ritual not a table")
	eq(UI.RitualText({ short = "Mia", raw = { ritual = { phase = "zzz" } } }), nil, "unknown phase")
	eq(UI.RitualText({ short = "Mia", raw = { ritual = { phase = 5 } } }), nil, "phase not text")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: FlexText is the share line, 'about' only for a worked-out time, no time under a minute", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	local UI = r.W.UI
	local function has(line, part) return line ~= nil and line:find(part, 1, true) ~= nil end
	local line = UI.FlexText({ dest = "Undercity", short = "Anita", saved = 540, raw = {} })
	ok(has(line, "Summoned to Undercity by Anita with Wuber"), "the start: " .. tostring(line)) -- Ride.lua:279-293
	ok(has(line, "about 9 min saved"), "a worked-out time says about: " .. tostring(line))
	line = UI.FlexText({ dest = "Undercity", short = "Anita", saved = 540, raw = { savedHow = "own" } })
	ok(has(line, "9 min saved") and not has(line, "about"), "a timed trip is exact: " .. tostring(line))
	line = UI.FlexText({ dest = "Undercity", short = "Anita", saved = 540, raw = { savedHow = "shared" } })
	ok(has(line, "9 min saved") and not has(line, "about"), "a shared time is exact: " .. tostring(line))
	line = UI.FlexText({ dest = "Undercity", short = "Anita", saved = 59, raw = {} })
	ok(line and not has(line, "saved"), "under a minute says no time: " .. tostring(line))
	line = UI.FlexText({ dest = "Undercity", short = "Anita", summoner = "Mia", saved = 540, raw = {} })
	ok(has(line, "by Mia with Wuber"), "the summoner, not the driver, is named: " .. tostring(line))
	ok(not has(line, "gold") and not has(line, "|H"), "no price, no link")
	eq(UI.FlexText({ short = "Anita", raw = {} }), nil, "no destination, no line")
	eq(UI.FlexText(nil), nil, "no ride, no line")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: FlexText offers nothing when the line would read as spam", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	local UI = r.W.UI
	local asked
	r.W.SentenceSpam = function(line) asked = line return "repeat" end
	eq(UI.FlexText({ dest = "Undercity", short = "Anita", saved = 540, raw = {} }), nil, "spammy: nothing to share") -- Ride.lua:290
	ok(asked and asked:find("Summoned to Undercity", 1, true), "the line was checked")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: DoAction refuses summon and pay in combat and says why", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local called = 0
	r.W.AcceptSummon = function() called = called + 1 return true end
	r.W.PayFare = function() called = called + 1 return true, "x" end
	w:enterCombat(r)
	local seen = toasts(r, function()
		r.W.UI.DoAction("summon")
		r.W.UI.DoAction("pay")
	end)
	w:leaveCombat(r)
	eq(called, 0, "no game call in combat") -- Ride.lua:1211, 1269
	eq(#seen, 2, "two toasts")
	eq(seen[1][1], "Leave combat first")
	eq(seen[1][2], "warn")
	eq(seen[2][1], "Leave combat first")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: DoAction toasts the game's refusal, stays quiet when the call worked, ignores an unknown action", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	local W = r.W
	local seen = toasts(r, function()
		W.AcceptSummon = function() return false, "No summon waiting" end
		W.UI.DoAction("summon")
		W.AcceptInvite = function() return false end
		W.UI.DoAction("invite")
		W.AcceptSummon = function() return true end
		W.AcceptInvite = function() return true end
		W.UI.DoAction("summon")
		W.UI.DoAction("invite")
		W.UI.DoAction("nonsense")
		W.UI.DoAction(nil)
	end)
	eq(#seen, 2, "only the two refusals toast: " .. #seen)
	eq(seen[1][1], "No summon waiting") -- Ride.lua:1246-1274
	eq(seen[1][2], "warn")
	eq(seen[2][1], "Click Accept on the invite window", "no reason given: the fallback") -- Ride.lua:1229
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, driver accepted: title, wait line, and the button waits for the invite", function()
	local w, r = found({ state = "accepted", eta = 45 })
	says(r, "Mia accepted")
	says(r, "A group invite is on its way in about 45 s.")
	waits(r, "Waiting for the invite")
	ok(cancelShown(r), "the rider can still cancel before the summon")
	hides(r, "End ride", "End ride is for after arriving")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, no ETA says 'shortly'; in the group and summoning say what comes next", function()
	local w, r = found({ state = "accepted" })
	says(r, "A group invite is on its way shortly.")
	T.clean(w)
	w, r = found({ state = "ingroup" })
	says(r, "You're in the group")
	says(r, "Stay put · Click Accept when the summon comes.")
	waits(r, "Waiting for the portal")
	T.clean(w)
	w, r = found({ state = "summoning" })
	says(r, "Your summon is under way")
	says(r, "Your portal to Undercity is coming.")
	waits(r, "Summon on its way")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, portal up: Accept summon is the button and clicking it accepts", function()
	local w, r = found({ state = "portal" })
	says(r, "The portal is up")
	says(r, "Ready to teleport to Undercity")
	local accept = P.button(r, "Accept summon")
	ok(accept, "the Accept summon button")
	local called = 0
	r.W.AcceptSummon = function() called = called + 1 return true end
	r:clickOn(accept)
	eq(called, 1, "one accept")
	T.clean(w)
	-- the game's summon window hid the name: the line says who is summoning
	w, r = found({ state = "portal", summonNoName = true, summoner = "Bea Jones" })
	says(r, "Bea is summoning you to Undercity")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, rider grouped with somebody else: the button says Leave group", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	local r = T.rider(w, T.TESTCHAR, {})
	w:advance(15)
	w:group({ T.TESTCHAR, T.ANITA })
	w:advance(1)
	r.W.ride = { id = "r6", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	local left = 0
	r.W.LeaveGroup = function() left = left + 1 return true end
	r:clickOn(P.button(r, "Leave group") or error("no button says Leave group: " .. P.words(r)))
	eq(left, 1, "the click leaves the group")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, arrived: the pay card shows the fare, a 20% tip raises what to type, End ride shows", function()
	local w, r = found({ state = "arrived", payee = MIA, payto = "Mia", summoner = MIA })
	local W = r.W
	W.UI.SetTipPct(0)
	w:advance(1)
	says(r, "You've arrived")
	eq(P.due(r), W.Money(5000), "no tip: the fare")
	waits(r, "Waiting for Mia to trade")
	says(r, "End ride")
	ok(not cancelShown(r), "no Cancel after arriving (summon done)")
	-- the 20% key
	r:clickOn(P.button(r, "20%") or error("no 20% key: " .. P.words(r)))
	w:advance(1)
	eq(W.db.tipPct, 20, "remembered")
	eq(P.due(r), W.Money(6000), "5000 + 20% rounded up to whole silver") -- Pay.lua:60
	r:clickOn(P.button(r, "No tip") or error("no No tip key: " .. P.words(r)))
	w:advance(1)
	eq(P.due(r), W.Money(5000), "No tip puts it back")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, a ride that costs nothing says Nothing to pay and offers no tip keys", function()
	local w, r = found({ state = "arrived", price = 0, payee = MIA, payto = "Mia", summoner = MIA })
	says(r, "Nothing to pay")
	for _, key in ipairs({ "No tip", "10%", "20%", "Custom" }) do eq(P.button(r, key), nil, "no tip key " .. key) end
	says(r, "End ride", "the rider can still end the ride")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, the back chevron shows Home and leaves the ride running", function()
	local w, r = found({ state = "ingroup" })
	local ui = r.W.Mod("UI.Kit").ui
	eq(ui.screen, "found", "control: on the Found screen")
	local back = P.tipped(r, "Back") or error("no Back button on the page: " .. P.words(r, P.page(r)))
	eq(acts(r, function() r:clickOn(back) end), "", "Back only turns the page")
	w:advance(1)
	eq(ui.screen, "home", "Back shows Home") -- Ride.lua:458, Window.lua:577 wantedScreen and 1084 UI.Show("home") set ui.peek
	eq(r.W.ride and r.W.ride.state, "ingroup", "the ride carries on")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, your place in line: 'You're next' and '2nd in line' with a countdown", function()
	local w, r = found({ state = "accepted", position = 1, eta = 120 })
	says(r, "You're next", "first")
	-- the countdown is on the page (the phone's own time stands in the status bar, outside it), and it runs
	local function left()
		for _, t in ipairs(r:findText("^%d+:%d%d$")) do
			local m, sec = t:GetText():match("^(%d+):(%d%d)$")
			if P.says(r, t:GetText()) then return m * 60 + sec end
		end
		error("no clock m:ss on the page: " .. P.words(r, P.page(r)), 2)
	end
	local before = left()
	ok(before > 110 and before <= 120, "about two minutes: " .. before)
	w:advance(10)
	local gone = before - left()
	ok(gone >= 9 and gone <= 11, "ten seconds later it says ten less: " .. gone)
	T.clean(w)
	w, r = found({ state = "accepted", position = 2, eta = 120 })
	says(r, "You're 2nd in line", "second")
	T.clean(w)
	w, r = found({ state = "accepted", position = 0 })
	hides(r, "in line", "no place, no queue line")
	hides(r, "You're next", "no place, no queue line")
	T.clean(w)
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, the passphrase shows only when the driver shows it and only before arriving", function()
	local function words(f)
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, {})
		w:advance(15)
		r.W.Passphrase = function() return "Violet Otter" end
		local ride = { id = "r6", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "ingroup", at = r.env.GetTime() }
		for k, v in pairs(f) do ride[k] = v end
		r.W.ride = ride
		r.W.Fire("RIDE")
		r.W.UI.Toggle(true)
		w:advance(3)
		local hit = r:findText("Violet Otter", nil, true)[1]
		local shown, text = hit ~= nil, hit and P.plain(hit:GetText())
		T.clean(w)
		return shown, text
	end
	local shown, text = words({ showPass = true })
	ok(shown, "shown when the driver turns it on")
	ok(text:find("Violet Otter", 1, true) and text:find("^Passphrase: "), "the words: " .. tostring(text)) -- Ride.lua:259
	shown = words({})
	ok(not shown, "off by default")
	shown = words({ showPass = true, state = "accepted" })
	ok(not shown, "not before the group is joined (rank < ingroup)")
	shown = words({ showPass = true, state = "arrived" })
	ok(not shown, "gone once arrived")
end)

-- guard: coverage, fable-2411 draft adopted in r52
test("ui.rider.ride: Found screen, the live summon tracker needs Advanced and follows the RITUAL event", function()
	local g = { phase = "h", tapped = 1, need = 2 }
	local w, r = found({ state = "ingroup", ritual = g }, { advanced = true })
	says(r, "Portal opening", "tracker shown in Advanced")
	says(r, "Clickers")
	says(r, "1 of 2 have clicked")
	g.phase, g.tapped = "s", 2
	r.W.Fire("RITUAL")
	w:advance(1)
	says(r, "Summon sent - accept it!", "the tracker moved on") -- W.Listen("RITUAL")
	says(r, "2 of 2 have clicked")
	T.clean(w)
	w, r = found({ state = "ingroup", ritual = { phase = "h", tapped = 1, need = 2 } }, { advanced = false })
	hides(r, "Clickers", "no tracker in the plain look")
	hides(r, "1 of 2 have clicked", "no tracker in the plain look")
	T.clean(w)
end)

-- NEEDS FAKE-GAME: a stranger's trade (TradeFrame open with a partner who is not the driver) so the amber "isn't your driver"
-- card and the dimmed pay card can be driven; the harness has no trade-window fake that sets UnitName("npc").
-- NEEDS FAKE-GAME: the PARTY_INVITE static popup (StaticPopup_FindVisible) to pin invitePending when Wuber did not auto-accept.

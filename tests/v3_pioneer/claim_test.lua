-- tests/v3_pioneer/claim_test.lua: from 420 confirmed summons a Claim button stays on the Drive page until the claim is made; it opens a
-- sheet with the text for the website (Drive/Rank.lua, UI/Driver/Build.lua, UI/Bug.lua). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function driver(n, opts)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, opts)
	T.settle(w)
	d.W.SetRuleset("EU-PvE")
	d.W.Char().rank = { n = n, seen = {} }
	d.W.Char().pioneerClaimSeen = true
	T.openDrive(d)
	w:advance(1)
	return w, d, d.W, d.W.UI
end
local function button(d)
	local card = d.W.Driver.ui.console and d.W.Driver.ui.console.pioneerRace
	local b = card and card.claim
	return b and b:IsVisible() and b or nil
end
local function redraw(w, d) d.W.Driver.RefreshNow() w:advance(1) end
local function press(w, d)
	d:scrollIntoView(button(d))
	d:clickOn(button(d))
	w:advance(1)
	return d.W.UI.Bug.claimFrame
end
local function sent(w) return #w.addonLog + #w.whispers + #(w.chatPosts or {}) + #(w.guildPosts or {}) end

test("v3 pioneer claim: no button at 419; at 420 it is there, open and closed, and stays after a look, a close and a new login", function()
	local w, d, W, UI = driver(419)
	eq(button(d), nil, "419: not yet")
	W.Char().rank = { n = 420, seen = {} }
	redraw(w, d)
	ok(button(d), "420")
	eq(button(d).label:GetText(), "Claim")
	W.Char().pioneerRaceHidden = true
	redraw(w, d)
	ok(button(d), "also for who had put the line of the way there away")
	T.goOnline(d)
	redraw(w, d)
	ok(button(d), "while open too")
	local f = press(w, d)
	ok(UI.Bug.ClaimShown(), "the sheet")
	f:Close(true)
	w:advance(1)
	ok(button(d), "closed without Done: still there")
	local again = w:reload(d) or d
	w:advance(5)
	T.openDrive(again)
	w:advance(1)
	ok(button(again), "and after a new login")
	T.clean(w)
end)

test("v3 pioneer claim: the sheet has two steps, the whole text and Done; nothing is sent", function()
	local w, d, W, UI = driver(431)
	W.db.drive.log = { rides = { "1763600000,5000,Dan,x,t,5000,1", "1763600900,5000,Bob,x,t,5000,1", "1763900000,5000,Cal,x,t,5000,1" }, team = { "1763400000,5000,Eve,x,Mia,Mia,1" } }
	W.db.drive.stats.rides = 3
	local before = sent(w)
	local f = press(w, d)
	eq(f.title:GetText(), "Pioneer Driver") eq(f.step1:GetText(), "1. Press Ctrl+C") eq(f.step2:GetText(), "2. Paste it at wuber.io/pioneer")
	ok(#d:findText("iscord", true, true) == 0, "no other way to read about")
	eq(f.main.label:GetText(), "Done")
	eq(f.copy:Text(), table.concat({ "Wuber Pioneer claim 1", "Name: " .. T.ANITA, "Realm type: EU-PvE", "Server: " .. tostring(W.ServerId() or "?"), "Confirmed summons: 431",
		"First driving day: 2025-11-17", "Days driven: 3", "Paid rides: 4", "Wuber: " .. W.VERSION }, "\n"), "what is copied is what is shown")
	ok(f.copy.edit:HasFocus(), "ready for Ctrl+C")
	eq(sent(w), before, "nothing sent")
	d:clickOn(f.main)
	w:advance(1)
	ok(not UI.Bug.ClaimShown(), "the sheet is gone")
	eq(button(d), nil, "and the button")
	eq(sent(w), before, "nothing sent")
	T.clean(w)
end)

test("v3 pioneer claim: Done holds for two weeks; a name on the list, no places or raid summons: no button", function()
	local w, d, W = driver(420)
	eq(W.Drive.ClaimMade(), true)
	eq(W.Drive.ClaimDue(), nil, "done")
	W.Char().pioneerClaimed = d.env.time() - 13 * 86400
	eq(W.Drive.ClaimDue(), nil, "13 days later")
	W.Char().pioneerClaimed = d.env.time() - 15 * 86400
	eq(W.Drive.ClaimDue(), 420, "two weeks later and on no list: due again")
	W.PIONEER_LIST = { ["EU-PvE"] = "8=" .. T.ANITA:lower() .. "," }
	eq(W.Drive.ClaimDue(), nil, "on the list")
	W.PIONEER_LIST = { ["US-PvE"] = "8=" .. T.ANITA:lower() .. "," }
	eq(W.Drive.ClaimDue(), 420, "somebody of another realm type")
	W.PIONEER_LEFT = 0
	eq(W.Drive.ClaimDue(), nil, "no place left")
	W.PIONEER_LEFT = 5
	redraw(w, d)
	ok(button(d), "control: the button")
	W.Drive.Mode = function() return "raid" end
	eq(W.Mod("UI.Driver.Build").Data({ view = "pioneer" }), nil, "raid summons")
	T.clean(w)
end)

test("v3 pioneer claim: what Wuber does not know it says as ?, and a fresh log gives zeros", function()
	local w, _, W = driver(420)
	W.RulesetSure, W.ServerId = function() return nil end, function() return nil end
	W.db.drive.log, W.db.drive.stats.rides = nil, 0
	local text = W.Drive.ClaimText()
	for _, line in ipairs({ "Realm type: ?", "Server: ?", "First driving day: ?", "Days driven: 0", "Paid rides: 0" }) do ok(text:find("\n" .. line .. "\n", 1, true), line .. " in " .. text) end
	T.clean(w)
end)

test("v3 pioneer claim: the three sheets never stand over each other, and on a Mac the key is Cmd", function()
	local w, d, _, UI = driver(420)
	d.env.IsMacClient = function() return true end
	press(w, d)
	eq(UI.Bug.claimFrame.step1:GetText(), "1. Press Cmd+C")
	UI.Bug.Open()
	w:advance(1)
	ok(UI.Bug.Shown() and not UI.Bug.ClaimShown(), "the bug report")
	eq(UI.Bug.frame.step2:GetText(), "2. Paste it at wuber.io/bug")
	UI.Bug.OpenClaim()
	w:advance(1)
	ok(UI.Bug.ClaimShown() and not UI.Bug.Shown(), "the claim")
	UI.Bug.OpenFeedback()
	w:advance(1)
	ok(UI.Bug.FeedbackShown() and not UI.Bug.ClaimShown(), "the feedback")
	T.clean(w)
end)

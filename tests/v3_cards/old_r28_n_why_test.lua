-- Cases taken out of tests/r28/r28_n_why_test.lua when version 3 was split up: they look at the screens of the part "cards" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local WHY = {
	{ "UI.Tips", "Why" }, { "UI.Bird", "Why" }, { "UI.Driver.Customers", "WhyInvite" }, { "UI.Rider.Home", "WhyUsual" },
	{ "UI.Rider.Home", "WhyBounty" }, { "UI.Coach", "Why" }, { "Net.Update", "Why" }, { "UI.Moments", "WhyMilestone" },
	{ "UI.WhatsNew", "Why" },
}

-- every surface says nil, except the ones in over (name .. "." .. fn = function)
local function stubAll(W, over)
	for _, e in ipairs(WHY) do
		local m = W.Mod(e[1])
		m[e[2]] = over[e[1] .. "." .. e[2]] or function() return nil end
	end
end

-- the chat lines printed since mark
local function printed(c, mark)
	local out = {}
	for i = mark + 1, #c.chatLines do out[#out + 1] = tostring(c.chatLines[i]) end
	return out
end
local function has(lines, text)
	for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
	return false
end

local function rider(w, saved, opts)
	opts = opts or {}
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } }, version = opts.version,
		screenW = opts.screenW, screenH = opts.screenH })
	w:advance(2)
	return c, c.W
end

test("r28 REC-01: a surface whose Why throws is skipped and the others still print", function()
	local w = T.newWorld()
	local c, W = rider(w)
	stubAll(W, {
		["UI.Tips.Why"] = function() error("boom") end,
		["UI.Coach.Why"] = function() return "First-open guide: not during a ride." end,
	})
	local mark = #c.chatLines
	W.SlashCommand("why")
	local lines = printed(c, mark)
	eq(#lines, 2, "top line and one: " .. table.concat(lines, " / "))
	ok(has(lines, "First-open guide: not during a ride."), "the coach line prints")
	ok(not has(lines, "boom"), "the error is not printed")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- UI.Tips.Why: the login tip card
---------------------------------------------------------------------------

local function tipUp(W)
	local card = W.Mod("UI.Tips").Card()
	return card and H.visible(card) and W.Mod("UI.Tips").state.current ~= nil
end
local function open(w, W) W.UI.Toggle(true) w:advance(5) end

test("r28 REC-01: the login tip shows and Why says nothing; closed, it says already shown this login", function()
	local w = T.newWorld()
	local c, W = rider(w)
	local Tips = W.Mod("UI.Tips")
	eq(Tips.Why(), "Login tip: it shows on the Ride tab's first screen.", "before the first open (the phone shut)")
	open(w, W)
	ok(tipUp(W), "control: the tip shows on the first open")
	eq(Tips.Why(), nil, "showing: nothing to say")
	Tips.Card().close:Click()
	w:advance(1)
	ok(not tipUp(W), "closed")
	eq(Tips.Why(), "Login tip: already shown this login. /wuber tips shows it again.", "the line")
	T.clean(w)
end)

test("r28 REC-01: login tips off: no card, Why names the Login tips switch", function()
	local w = T.newWorld()
	local c, W = rider(w, { Wuber = { coach = true, tipsOn = false } })
	open(w, W)
	ok(not tipUp(W), "no tip card")
	eq(W.Mod("UI.Tips").Why(), "Login tip: off in Settings (Riding, Tips).", "the line")
	T.clean(w)
end)

test("r28 REC-01: first-open guide not yet run: no tip card, Why says it waits for the guide", function()
	local w = T.newWorld()
	local c, W = rider(w, { Wuber = {} })
	open(w, W)
	ok(not tipUp(W), "no tip card")
	eq(W.Mod("UI.Tips").Why(), "Login tip: waits until the first-open guide has run.", "the line")
	T.clean(w)
end)

test("r28 REC-01: in combat the login tip waits and Why says not in combat", function()
	local w = T.newWorld()
	local c, W = rider(w)
	w:enterCombat(c)
	open(w, W)
	ok(not tipUp(W), "no tip card in combat")
	eq(W.Mod("UI.Tips").Why(), "Login tip: not in combat.", "the line")
	T.clean(w)
end)

test("r28 REC-01: during a ride the login tip waits and Why says not during a ride", function()
	local w = T.newWorld()
	local c, W = rider(w)
	W.ride = { id = "b1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "accepted", at = c.env.GetTime() }
	open(w, W)
	ok(not tipUp(W), "no tip card during a ride")
	eq(W.Mod("UI.Tips").Why(), "Login tip: not during a ride.", "the line")
	T.clean(w)
end)

test("r28 REC-01: every tip seen: no card, Why says you have seen every tip", function()
	local w = T.newWorld()
	local c, W = rider(w)
	local Tips = W.Mod("UI.Tips")
	W.db.tipsSeen = {}
	for _, tip in ipairs(Tips.Eligible()) do W.db.tipsSeen[tip.id] = true end
	ok(#Tips.Eligible() > 0, "control: there are tips")
	open(w, W)
	ok(not tipUp(W), "no tip card")
	eq(Tips.Why(), "Login tip: you have seen every tip.", "the line")
	T.clean(w)
end)

test("r28 REC-01: the tip's Why writes no saved data (tipsSeen stays missing)", function()
	local w = T.newWorld()
	local c, W = rider(w)
	W.db.tipsSeen = nil
	W.Mod("UI.Tips").Why()
	eq(W.db.tipsSeen, nil, "nothing written")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- UI.Coach.Why: the first-open guide
---------------------------------------------------------------------------

test("r28 REC-01: the first-open guide: shut phone, showing, Settings on top, done", function()
	local w = T.newWorld()
	local c, W = rider(w, { Wuber = {} })
	local Coach = W.Mod("UI.Coach")
	local ui = W.UI.state
	eq(Coach.Why(), "First-open guide: it shows when you open Wuber.", "the phone shut")
	open(w, W)
	ok(ui.coaching and ui.coach and H.visible(ui.coach), "control: the guide shows")
	eq(Coach.Why(), nil, "showing: nothing to say")
	W.UI.Show("settings")
	w:advance(1)
	ok(not (ui.coach and H.visible(ui.coach)), "Settings on top: the guide is not shown")
	eq(Coach.Why(), "First-open guide: it shows on the Ride tab's first screen.", "the line")
	W.UI.EndCoach()
	eq(Coach.Why(), nil, "done: nothing to say")
	T.clean(w)
end)

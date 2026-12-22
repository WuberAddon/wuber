-- Cases taken out of tests/r28/r28_n_why_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- the chat lines printed since mark
local function printed(c, mark)
	local out = {}
	for i = mark + 1, #c.chatLines do out[#out + 1] = tostring(c.chatLines[i]) end
	return out
end

local function rider(w, saved, opts)
	opts = opts or {}
	local c = T.rider(w, T.TESTCHAR, { saved = saved or { Wuber = { coach = true } }, version = opts.version,
		screenW = opts.screenW, screenH = opts.screenH })
	w:advance(2)
	return c, c.W
end

---------------------------------------------------------------------------
-- UI.Tips.Why: the login tip card
---------------------------------------------------------------------------

local function tipUp(W)
	local card = W.Mod("UI.Tips").Card()
	return card and H.visible(card) and W.Mod("UI.Tips").state.current ~= nil
end

-- What it does today (reported, not changed): ShowNow only refuses while the guide is on screen, so
-- with the phone shut it opens the phone, shows a tip, and the guide starts over it as well.
test("r28 REC-01: Help's Show a tip before the first-open guide has run shows a tip; the guide waits (r32 REV-r28-2)", function()
	local w = T.newWorld()
	local c, W = rider(w, { Wuber = {} })
	local mark = #c.chatLines
	local shown, why = W.Mod("UI.Settings.Panel").showTip()
	w:advance(2)
	eq(shown, true, "Show a tip says it showed")
	eq(why, nil, "no reason given")
	ok(tipUp(W), "the tip card shows")
	ok(W.UI.state.coaching ~= true, "the first-open guide waits while the tip card shows")
	eq(#printed(c, mark), 0, "nothing in chat")
	T.clean(w)
end)

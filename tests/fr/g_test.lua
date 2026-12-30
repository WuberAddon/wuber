-- Fix round 2.4, group g: Settings labels are never cut (slider values, the key pill) and the
-- newer-version note opens Help at the address, with the way to turn the note off.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function open(warlock)
	local w = T.newWorld()
	local c = warlock and T.driver(w, T.BOB) or T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.db.coach = true
	c.W.db.advanced = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings(warlock and "drive" or nil)
	w:advance(1)
	return w, c, c.W.UI.settings
end

test("fr g (HUNT-137, ING-08): slider values at their longest are drawn whole", function()
	local w, c, st = open(true)
	local ad = st.controls["drive.adEvery"]
	ad:Set(60)
	ok(not ad.label:IsTruncated() and H.truncation(ad.label, true) == nil, "every 60 min not cut")
	ad:Set(15)
	ok(not ad.label:IsTruncated() and H.truncation(ad.label, true) == nil, "every 15 min not cut")
	T.clean(w)
end)

test("fr g (HUNT-142): the key pill reads Press... whole after Set", function()
	local w, c, st = open(true)
	local set = st.controls["drive.key"]
	set:GetScript("OnClick")(set)
	eq(set.label:GetText(), "Press...", "the words")
	ok(not set.label:IsTruncated() and H.truncation(set.label, true) == nil, "Press... not cut")
	T.clean(w)
end)

test("fr g (HUNT-135): the newer version is told in one chat line, no pop-up; Help at the address says where to get it and how to turn the line off", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM }) -- a D from another realm is dropped; the world names one (the game names none since build 71037)
	local r = T.rider(w, T.TESTCHAR, { version = "2.3.0" })
	T.settle(w)
	local told = r:toldOfNewer()
	local UI = r.W.UI
	w:inject(T.ANITA, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~2.3.1", "CHANNEL")
	w:advance(6)
	eq(#told, 1, "told once")
	eq(told[1].kind, "chat", "in the chat, never a pop-up")
	UI.OpenHelp("settings", "address")
	w:advance(1)
	ok(UI.HelpShown(), "Help opens")
	local st = UI.settings
	ok(st.help.urlBox and st.help.urlBox:IsShown(), "the address box is on screen")
	ok(#r:findText("/wuber updates off", false, true) > 0, "it says how to turn the line off")
	ok(st.help.scroll > 0, "scrolled down to the address")
	T.clean(w)
end)

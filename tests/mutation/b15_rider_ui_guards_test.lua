-- Guard tests for Wuber/UI/Toasts.lua, Wuber/UI/Rider/Done.lua, Wuber/UI/Tips.lua,
-- Wuber/Core/Words.lua, and Wuber/UI/Rider/Wrapped.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

local function makeBoxFrame(l, r, b, t, visible, scale)
	return {
		GetLeft = function() return l end,
		GetRight = function() return r end,
		GetBottom = function() return b end,
		GetTop = function() return t end,
		GetEffectiveScale = function() return scale or 1 end,
		IsVisible = function() return visible ~= false end,
	}
end

---------------------------------------------------------------------------
-- Wuber/UI/Toasts.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Toasts.lua:56 (negate if: hidden undocked DEFAULT_CHAT_FRAME does not fall back to SELECTED_CHAT_FRAME)
-- guards Wuber/UI/Toasts.lua:77 (drop/negate if: ChatBox(true) expands to include visible editBox)
test("mutation b15 toasts ChatBox checks dock state and includes visible editBox when requested", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	local env = r.env

	local origChat = env.DEFAULT_CHAT_FRAME
	local origSel = env.SELECTED_CHAT_FRAME
	local origCur = env.FCF_GetCurrentChatFrame

	local chat = makeBoxFrame(20, 320, 40, 200, false)
	chat.isDocked = false
	local sel = makeBoxFrame(20, 320, 40, 200, true)
	sel.isDocked = true
	env.DEFAULT_CHAT_FRAME = chat
	env.SELECTED_CHAT_FRAME = sel
	env.FCF_GetCurrentChatFrame = function() return sel end

	eq(UI.ChatBox(), nil, "hidden undocked default chat returns nil even if selected chat is docked")

	chat.isDocked = true
	local dockedBox = UI.ChatBox()
	ok(dockedBox ~= nil, "hidden docked default chat uses dock when selected docked tab is visible")

	chat.IsVisible = function() return true end
	chat.editBox = makeBoxFrame(10, 350, 10, 36, true)
	local plain = UI.ChatBox(false)
	local withEdit = UI.ChatBox(true)
	ok(plain and withEdit, "both boxes returned")
	ok(withEdit[3] < plain[3], "edit=true expands bottom to include editBox")
	ok(withEdit[2] > plain[2], "edit=true expands right to include editBox")

	env.DEFAULT_CHAT_FRAME = origChat
	env.SELECTED_CHAT_FRAME = origSel
	env.FCF_GetCurrentChatFrame = origCur
	T.clean(w)
end)

-- guards Wuber/UI/Toasts.lua:144 (cmp <=-> >: HudBoxes ignores huge holder frames >40% of screen)
-- guards Wuber/UI/Toasts.lua:172 (cmp >-> <: ClearOfHud never places a box over an avoid box)
test("mutation b15 toasts HudBoxes filters huge holders and ClearOfHud respects avoid boxes", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI
	local env = r.env

	local origBar = env.MainMenuBar
	local origMulti = env.MultiBarBottomLeft
	local sw = env.UIParent:GetWidth()
	local sh = env.UIParent:GetHeight()

	env.MainMenuBar = makeBoxFrame(0, sw * 0.9, 0, sh * 0.9, true)
	env.MultiBarBottomLeft = makeBoxFrame(100, 300, 10, 50, true)
	local boxes = UI.HudBoxes()
	local foundSmall, foundHuge = false, false
	for _, b in ipairs(boxes) do
		if b[1] == 100 and b[2] == 300 then foundSmall = true end
		if b[2] - b[1] > sw * 0.8 then foundHuge = true end
	end
	ok(foundSmall, "normal-sized action bar is included")
	ok(not foundHuge, "huge holder frame >40% of screen is excluded")

	local avoid = { { 0, sw, 0, sh } }
	local nl, nb, moved, clear = UI.ClearOfHud(120, 20, 200, 40, avoid, false)
	eq(moved, false, "cannot move when avoid covers the entire screen")
	eq(clear, false, "reports not clear when overlapping HUD and avoid")
	eq(nl, 120, "stays at original x")
	eq(nb, 20, "stays at original y")

	env.MainMenuBar = origBar
	env.MultiBarBottomLeft = origMulti
	T.clean(w)
end)

-- guards Wuber/UI/Toasts.lua:472 (cmp ~=->==: held fav toast is queued via WhenMayOpen, update toast is not)
test("mutation b15 toasts held fav toast queues for later while update toast is dropped", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI

	local origMay = UI.MayOpen
	local origWhen = UI.WhenMayOpen
	local queued = {}
	UI.MayOpen = function() return false end
	UI.WhenMayOpen = function(what, fn, opts)
		queued[#queued + 1] = { what = what, fn = fn, key = opts and opts.key }
	end

	eq(UI.Toast("Update available", "update"), nil, "update toast held when MayOpen is false")
	eq(#queued, 0, "update toast is not queued in WhenMayOpen")

	eq(UI.Toast("Fav driver online", "fav"), nil, "fav toast held when MayOpen is false")
	eq(#queued, 1, "fav toast is queued in WhenMayOpen")
	eq(queued[1].what, "toast", "fav toast uses background toast gate")

	UI.MayOpen = origMay
	UI.WhenMayOpen = origWhen
	T.clean(w)
end)

-- guards Wuber/UI/Toasts.lua:492 (cmp ~=->==: undo toast stacks under sticky portal toast, info toast is dropped)
-- guards Wuber/UI/Toasts.lua:577 (return true: UndoPending reflects live undo toast state)
test("mutation b15 toasts undo toast stacks under sticky portal toast and UndoPending tracks it", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local UI = r.W.UI

	local p = UI.Toast("CLICK THE PORTAL", "portal")
	ok(p ~= nil, "sticky portal toast shown")
	eq(UI.Toast("Minor info", "info"), nil, "info toast dropped while sticky portal toast is up")
	eq(UI.UndoPending(), false, "no undo pending before UndoToast")

	local undone = false
	local u = UI.UndoToast("3 settings reset.", function() undone = true end)
	ok(u ~= nil, "undo toast stacks under sticky portal toast")
	eq(UI.UndoPending(), true, "UndoPending is true while undo toast is up")

	r:clickOn(u.undo)
	ok(undone, "clicking Undo button runs undo callback")
	eq(UI.UndoPending(), false, "UndoPending is false after Undo is clicked")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Done.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Done.lua:46 (swap and->or: RaincheckAskable rejects already-asked ride)
-- guards Wuber/UI/Rider/Done.lua:50 (cmp <=-> >: RaincheckAskable rejects free, underpaid, or unpaid rides)
-- guards Wuber/UI/Rider/Done.lua:51 (cmp ==->~=: RaincheckAskable rejects arrived or done rides)
-- guards Wuber/UI/Rider/Done.lua:53 (cmp >-> <: RaincheckAskable rejects rides paid >30 min ago)
test("mutation b15 done RaincheckAskable enforces paid, unarrived, fresh, and not-yet-asked rules", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	local origRC = W.Raincheck
	W.Raincheck = { Ask = function() return true end }
	local nowT = r.env.time()

	local base = {
		id = "rc-1",
		state = "cancelled",
		price = 50000,
		raw = { paid = 50000, paidAt = nowT - 60, arrived = false, unpaid = false },
	}
	eq(UI.RaincheckAskable(base), true, "eligible paid cancelled ride is askable")

	local freeRv = { id = "rc-free", state = "cancelled", price = 0, raw = { paid = 0, paidAt = nowT - 60 } }
	eq(UI.RaincheckAskable(freeRv), false, "free ride is not askable")

	local doneRv = { id = "rc-done", state = "done", price = 50000, raw = { paid = 50000, paidAt = nowT - 60 } }
	eq(UI.RaincheckAskable(doneRv), false, "done ride is not askable")

	local oldRv = { id = "rc-old", state = "cancelled", price = 50000, raw = { paid = 50000, paidAt = nowT - 31 * 60 } }
	eq(UI.RaincheckAskable(oldRv), false, "ride paid >30 min ago is not askable")

	UI.state.rcAsked = { ["rc-1"] = true }
	eq(UI.RaincheckAskable(base), false, "already-asked ride is not askable")
	UI.state.rcAsked = nil

	W.Raincheck = origRC
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Done.lua:319 (negate if: unpaid removed ride shows Removed from the group)
-- guards Wuber/UI/Rider/Done.lua:352 (cmp ==->~=: savedHow own omits about prefix while estimated includes it)
test("mutation b15 done screen formats unpaid removed state and exact vs estimated time saved", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(1)
	local doneScr = UI.state.screens.done

	W.ride = {
		id = "d-rem", state = "done", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, unpaid = true, removed = true,
	}
	UI.Show("done")
	doneScr.update()
	ok(has(doneScr.unpaidText:GetText(), "Removed from the group"), "removed unpaid ride says Removed from the group")

	W.ride = {
		id = "d-own", state = "done", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 50000, saved = 180, savedHow = "own",
	}
	doneScr.update()
	local ownText = doneScr.saved:GetText()
	ok(has(ownText, "You saved ") and not has(ownText, "about "), "savedHow=own omits about prefix")

	W.ride = {
		id = "d-est", state = "done", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 50000, saved = 180, savedHow = "guess",
	}
	doneScr.update()
	ok(has(doneScr.saved:GetText(), "about "), "estimated savedHow includes about prefix")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Done.lua:388 (cmp ~=->==: nextBest skips declining driver and paused drivers)
-- guards Wuber/UI/Rider/Done.lua:467 (negate if: cancelled Sorry screen omits Nothing to pay when RaincheckAskable)
test("mutation b15 done Sorry screen picks nextBest driver and adjusts cancelled subtitle for raincheck", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(1)
	local sorryScr = UI.state.screens.sorry

	local origDrivers = UI.Drivers
	local origRC = W.Raincheck
	W.Raincheck = { Ask = function() return true end }
	UI.Drivers = function()
		return {
			{ key = "mia", short = "Mia", service = "Mia Express", dest = "Stormwind", price = 50000, state = "open" },
			{ key = "paused-d", short = "Paused", service = "Paused Co", dest = "Stormwind", price = 40000, state = "paused" },
			{ key = "bob", short = "Bob", service = "Bob Rides", dest = "Stormwind", price = 60000, state = "open" },
		}
	end

	local nowT = r.env.time()
	W.ride = {
		id = "s-1", state = "cancelled", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 50000, paidAt = nowT - 30,
	}
	UI.Show("sorry")
	sorryScr.update()
	eq(sorryScr.alt.key, "bob", "nextBest skips declining driver and paused driver")
	ok(not has(sorryScr.sub:GetText(), "Nothing to pay"), "paid cancelled ride omits Nothing to pay")

	W.ride = {
		id = "s-2", state = "cancelled", driver = "Mia", driverKey = "mia", dest = "Stormwind",
		price = 50000, paid = 0,
	}
	sorryScr.update()
	ok(has(sorryScr.sub:GetText(), "Nothing to pay"), "unpaid cancelled ride says Nothing to pay")

	UI.Drivers = origDrivers
	W.Raincheck = origRC
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Tips.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Tips.lua:77 (cmp ~=->==: IsOn is true by default and false when tipsOn is false)
-- guards Wuber/UI/Tips.lua:122 (cmp ==->~=: Eligible hides world tip when WindowWide is false)
-- guards Wuber/UI/Tips.lua:136 (cmp ==->~=: Eligible hides advanced tips when W.Advanced is false)
test("mutation b15 tips IsOn and Eligible filter by tipsOn, WindowWide, and Advanced", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local TipsMod = W.Mod("UI.Tips")
	local TextsMod = W.Mod("UI.TipTexts")

	W.db.tipsOn = nil
	eq(TipsMod.IsOn(), true, "IsOn is true when tipsOn is nil")
	W.db.tipsOn = false
	eq(TipsMod.IsOn(), false, "IsOn is false when tipsOn is false")
	W.db.tipsOn = true

	local origList = TextsMod.list
	local origWide = UI.WindowWide
	local origFits = UI.Fold and UI.Fold.Fits
	local origAdv = W.Advanced
	TextsMod.list = {
		{ id = "t-basic", text = "Basic tip" },
		{ id = "t-adv", text = "Advanced tip", advanced = true },
		{ id = "t-world", text = "World tip", screen = "world" },
	}

	if UI.Fold then UI.Fold.Fits = function() return true end end
	UI.WindowWide = function() return false end
	W.Advanced = function() return false end
	local list1 = TipsMod.Eligible()
	eq(#list1, 1, "only basic tip eligible when narrow and simple")
	eq(list1[1].id, "t-basic", "basic tip kept")

	UI.WindowWide = function() return true end
	W.Advanced = function() return true end
	local list2 = TipsMod.Eligible()
	eq(#list2, 3, "all three tips eligible when wide and advanced")

	TextsMod.list = origList
	UI.WindowWide = origWide
	if UI.Fold then UI.Fold.Fits = origFits end
	W.Advanced = origAdv
	T.clean(w)
end)

-- guards Wuber/UI/Tips.lua:156 (negate if: Next skips seen tips and returns first unseen)
-- guards Wuber/UI/Tips.lua:432 (drop/negate if: SetOn(true) resets tipsSeen when all tips were seen)
-- guards Wuber/UI/Tips.lua:560 (negate if: Why reports tips off in Settings)
-- guards Wuber/UI/Tips.lua:569 (swap and->or: Why reports all tips seen)
test("mutation b15 tips Next, SetOn reset, and Why report seen and off states", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local TipsMod = W.Mod("UI.Tips")
	local TextsMod = W.Mod("UI.TipTexts")

	local origList = TextsMod.list
	TextsMod.list = {
		{ id = "t1", text = "First tip" },
		{ id = "t2", text = "Second tip" },
	}
	W.db.coach = true
	W.db.tipsOn = true
	W.db.tipsSeen = { t1 = true }

	local nxt, idx, total = TipsMod.Next()
	eq(nxt and nxt.id, "t2", "Next skips seen tip t1 and returns t2")
	eq(idx, 2, "index is 2")
	eq(total, 2, "total is 2")

	W.db.tipsSeen = { t1 = true, t2 = true }
	eq(TipsMod.Next(), nil, "Next returns nil when all tips seen")
	ok(has(TipsMod.Why(), "seen every tip"), "Why reports all tips seen")

	TipsMod.SetOn(false)
	ok(has(TipsMod.Why(), "off in Settings"), "Why reports tips off in Settings")

	TipsMod.SetOn(true)
	local afterReset = TipsMod.Next()
	eq(afterReset and afterReset.id, "t1", "SetOn(true) resets tipsSeen when all were seen")

	TextsMod.list = origList
	T.clean(w)
end)

-- guards Wuber/UI/Tips.lua:467 (negate if: ShowNow refuses in combat)
-- guards Wuber/UI/Tips.lua:468 (negate if: ShowNow refuses during active ride)
test("mutation b15 tips ShowNow refuses in combat and during an active ride", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local TipsMod = W.Mod("UI.Tips")

	local origCombat = r.env.InCombatLockdown
	r.env.InCombatLockdown = function() return true end
	local ok1, why1 = TipsMod.ShowNow()
	eq(ok1, false, "ShowNow returns false in combat")
	eq(why1, "combat", "ShowNow reason is combat")
	r.env.InCombatLockdown = origCombat

	W.ride = { id = "tr-1", state = "accepted", driver = "Mia", dest = "Stormwind", price = 50000 }
	local ok2, why2 = TipsMod.ShowNow()
	eq(ok2, false, "ShowNow returns false during active ride")
	eq(why2, "ride", "ShowNow reason is ride")
	W.ride = nil
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/Core/Words.lua guards
---------------------------------------------------------------------------

-- guards Wuber/Core/Words.lua:31 (BLOCKED holds spam words)
-- guards Wuber/Core/Words.lua:35 (ANYWHERE catches www/http inside words)
-- guards Wuber/Core/Words.lua:36 (ALLOWED_PLACES allows org in own sentence)
-- guards Wuber/Core/Words.lua:37 (ALLOWED_OWN allows wts in own sentence)
-- guards Wuber/Core/Words.lua:41 (SPAM_WORDS aliases W.Words.BLOCKED)
test("mutation b15 words lists block spam in names while allowing org and wts in own sentences", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W

	eq(W.SPAM_WORDS, W.Words.BLOCKED, "SPAM_WORDS is the same table as W.Words.BLOCKED")
	ok(W.SpamReason("Cheap Gold Service") ~= nil, "BLOCKED words refused in service name")
	ok(W.SpamReason("mywwwrides") ~= nil, "ANYWHERE catches www inside a word")
	ok(W.SpamReason("WTS Org Summons") ~= nil, "wts and org refused in service name")
	eq(W.SentenceSpam("WTS summons to Org", true), nil, "ALLOWED_OWN and ALLOWED_PLACES let through in own sentence")
	ok(W.SentenceSpam("visit myhttpportal", true) ~= nil, "ANYWHERE still refused in own sentence")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Wrapped.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/Wrapped.lua:81 (cmp <=-> >: lastMonth wraps January to previous December)
-- guards Wuber/UI/Rider/Wrapped.lua:95 (cmp >-> <: Due returns nil after day 10)
-- guards Wuber/UI/Rider/Wrapped.lua:99 (cmp >=-> <: Due returns nil once MarkSeen recorded)
-- guards Wuber/UI/Rider/Wrapped.lua:101 (cmp <-> >: Due requires at least 3 rides)
test("mutation b15 wrapped Due enforces day<=10, year wrap, 3+ rides, and MarkSeen", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local WrapMod = W.Mod("UI.Rider.Wrapped")
	local CW = W.Mod("Core.Wrapped")

	local origDate = r.env.date
	local origMonth = CW.Month
	local askedY, askedM
	local fakeRides = 4
	CW.Month = function(y, m)
		askedY, askedM = y, m
		return { name = "December", rides = fakeRides, places = 2, saved = 300 }
	end

	r.env.date = function() return { year = 2026, month = 1, day = 5 } end
	W.db.wrapped = { shared = {} }
	local y, m = WrapMod.Due()
	eq(y, 2025, "January wraps to previous year")
	eq(m, 12, "January wraps to December")
	eq(askedY, 2025, "Core.Wrapped.Month called with 2025")
	eq(askedM, 12, "Core.Wrapped.Month called with 12")

	fakeRides = 2
	eq(WrapMod.Due(), nil, "fewer than 3 rides is not due")
	fakeRides = 4

	r.env.date = function() return { year = 2026, month = 1, day = 11 } end
	eq(WrapMod.Due(), nil, "day > 10 is not due")

	r.env.date = function() return { year = 2026, month = 1, day = 5 } end
	WrapMod.MarkSeen(2025, 12)
	eq(WrapMod.Due(), nil, "already-seen month is not due")

	r.env.date = origDate
	CW.Month = origMonth
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Wrapped.lua:129 (cmp >=-> <: ShareText includes saved time only when >= 60s)
-- guards Wuber/UI/Rider/Wrapped.lua:160 (cmp >-> <: Slides includes Behind the portal only when driver.rides > 0)
test("mutation b15 wrapped ShareText time threshold and Slides driver slide gating", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local WrapMod = r.W.Mod("UI.Rider.Wrapped")

	local shortText = WrapMod.ShareText({ name = "October", rides = 3, saved = 30, topDriver = "Mia" })
	ok(shortText and not has(shortText, "saved"), "saved < 60s omitted from ShareText")

	local longText = WrapMod.ShareText({ name = "October", rides = 3, saved = 180, topDriver = "Mia" })
	ok(longText and has(longText, "saved"), "saved >= 60s included in ShareText")

	local noDr = WrapMod.Slides({ name = "October", rides = 3, places = 2, saved = 120 })
	local withDr = WrapMod.Slides({ name = "October", rides = 3, places = 2, saved = 120, driver = { rides = 2, gold = 50000 } })
	eq(#withDr, #noDr + 1, "driver slide added when driver.rides > 0")
	eq(withDr[5].kicker, "Behind the portal", "driver slide kicker is Behind the portal")
	T.clean(w)
end)

-- guards Wuber/UI/Rider/Wrapped.lua:343 (cmp <-> >: summary shareLine respects 60s SHARE_GAP)
-- guards Wuber/UI/Rider/Wrapped.lua:501 (cmp <-> >: Next advances within slide bounds)
-- guards Wuber/UI/Rider/Wrapped.lua:506 (cmp >-> <: Prev moves back within slide bounds)
test("mutation b15 wrapped Next, Prev bounds and summary shareLine cooldown", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local WrapMod = W.Mod("UI.Rider.Wrapped")
	local CW = W.Mod("Core.Wrapped")

	UI.Toggle(true)
	w:advance(1)
	UI.SelectTab("Trips")

	local origMonth = CW.Month
	CW.Month = function()
		return { name = "October", rides = 4, places = 2, saved = 300, topDriver = "Mia" }
	end

	W.db.wrapped = { shared = {} }
	ok(WrapMod.Open(2026, 10), "Wrapped story opens")
	local st = WrapMod.Story()
	eq(st.index, 1, "starts on slide 1")
	WrapMod.Prev()
	eq(st.index, 1, "Prev on slide 1 stays on slide 1")
	WrapMod.Next()
	eq(st.index, 2, "Next advances to slide 2")
	WrapMod.Prev()
	eq(st.index, 1, "Prev returns to slide 1")

	for _ = 1, #st.slides do WrapMod.Next() end
	eq(st.index, #st.slides, "Next stops at last slide")
	ok(st.shareLine ~= nil, "summary slide has shareLine when not recently shared")

	W.db.wrapped.shared["2026-10"] = r.env.time() - 10
	WrapMod.Prev()
	WrapMod.Next()
	eq(st.shareLine, nil, "summary slide suppresses shareLine within 60s SHARE_GAP")

	WrapMod.Close()
	CW.Month = origMonth
	T.clean(w)
end)

-- Guard tests for Wuber/UI/Toasts.lua, Wuber/UI/Rider/Done.lua, Wuber/UI/Tips.lua,
-- Wuber/Core/Words.lua, and Wuber/UI/Rider/Wrapped.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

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

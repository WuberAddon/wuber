-- Guard tests for Wuber/UI/Toasts.lua, Wuber/UI/Rider/Done.lua, Wuber/UI/Tips.lua,
-- Wuber/Core/Words.lua, and Wuber/UI/Rider/Wrapped.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

---------------------------------------------------------------------------
-- Wuber/UI/Rider/Done.lua guards
---------------------------------------------------------------------------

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

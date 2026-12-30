-- Wuber 2.4, oops bug report and tool: proves UI.Bug lists wrong invites anonymised and pull-oops collects and escapes them. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

local function sent(w)
	return #w.addonLog + #w.whispers + #(w.chatPosts or {})
end

test("v24 oopsbug: with no wrong invites marked, the bug report has no word of them", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	local W = d.W
	local first = W.UI.Bug.Report()
	ok(not has(first, "Kept on this PC"), "no line about it:\n" .. first)
	-- an empty oops table changes nothing
	W.db.drive.oops = { players = {}, lines = {}, log = {} }
	eq(W.UI.Bug.Report(), first, "empty oops log leaves the report byte for byte identical")
	T.clean(w)
end)

test("v24 oopsbug: wrong invites that were marked are counted in the bug report, and none of their words is in it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	T.settle(w)
	T.goOnline(d)
	w:advance(2)
	local W = d.W
	local beforeSent = sent(w)

	w:addBot(T.BOB, {})
	w:botWhisper(T.BOB, d, "summon me pls")
	w:advance(2)
	local bob = W.Drive.customers["bob stone"]
	ok(bob and W.Drive.Oops(bob), "first wrong invite learned")

	W.Drive.customers["cal brown"] = { key = "cal brown", name = T.CAL, state = "invited", auto = "whisper", autoMsg = "summon Cal please", order = 2 }
	ok(W.Drive.Oops(W.Drive.customers["cal brown"]), "second wrong invite learned")

	beforeSent = sent(w) -- (lead) counted from here: the invite above sent its own messages
	W.SlashCommand("bug")
	local report = W.UI.Bug.frame.copy:Text()
	ok(has(report, "Kept on this PC, not in here (words of the chat): 2 wrong invites"), "how many:\n" .. report)
	ok(not has(report, "summon me pls") and not has(report, "please"), "(3.0.0) no words of the chat:\n" .. report)
	ok(not has(report, "Cal") and not has(report, "Bob"), "known players' names appear nowhere in report:\n" .. report) -- (lead) "UI scale" holds "cal": look for the name as written
	eq(sent(w), beforeSent, "nothing is sent when opening the report")
	W.UI.Bug.Close()
	T.clean(w)
end)

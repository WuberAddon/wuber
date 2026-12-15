-- (2.7.1) "Streaming: hide names": the one helper (W.ShowName). Off it is the old W.Short / W.Full; on it gives "Rider 1" and
-- "Driver 2", one number per player for the session, counted per role, the role fixed at first sight, my own name left alone.
-- Run: lua5.1 tests/run.lua --files=hidenames/alias_test
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function load()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return w, r, r.W
end

test("hide names: off by default, and off it is exactly the old short and full names", function()
	local w, r, W = load()
	eq(W.db.streamHide, false, "the default is off")
	eq(W.StreamOn(), false, "StreamOn says off")
	eq(W.ShowName("Zed Quill"), "Zed", "first name")
	eq(W.ShowName("Zed Quill", "driver"), "Zed", "role changes nothing while off")
	eq(W.ShowName("Zed Quill", "driver", "full"), W.Full("Zed Quill"), "full form")
	eq(W.ShowName("Zed Quill", nil, "as"), "Zed Quill", "as given")
	eq(W.ShowName(nil), "?", "no name is a question mark")
	T.clean(w)
end)

test("hide names: on, a player is Rider 1, Driver 1 ... the same all session, counted per role", function()
	local w, r, W = load()
	W.db.streamHide = true
	eq(W.ShowName("Zed Quill", "rider"), "Rider 1", "the first rider")
	eq(W.ShowName("Mo Hart", "rider"), "Rider 2", "the second rider")
	eq(W.ShowName("Zed Quill", "rider"), "Rider 1", "the same rider again")
	eq(W.ShowName("Zed Quill", "rider", "as"), "Rider 1", "any form gives the same alias")
	eq(W.ShowName("Zed Quill", "rider", "full"), "Rider 1", "full form too")
	eq(W.ShowName("zed quill", "rider"), "Rider 1", "the key is the lower-case name")
	eq(W.ShowName("Ann Pike", "driver"), "Driver 1", "drivers are counted on their own")
	eq(W.ShowName("Bo Vane", "driver"), "Driver 2", "the second driver")
	eq(W.ShowName("Ann Pike", "rider"), "Driver 1", "the role a player is first drawn in stays theirs")
	eq(W.ShowName("Sam Cole", "seller"), "Seller 1", "a seller heard in chat")
	eq(W.ShowName("Cy Dunn", "clicker"), "Clicker 1", "a clicker")
	eq(W.ShowName("Mage Row", "mage"), "Mage 1", "a Mage")
	eq(W.ShowName("Rider 1"), "Rider 1", "an alias handed back in is not numbered again")
	eq(W.ShowName("Rider 2", "driver"), "Rider 2", "even with another role")
	T.clean(w)
end)

test("hide names: my own name, a question mark, an empty name and a placeholder are left as they are", function()
	local w, r, W = load()
	W.db.streamHide = true
	eq(W.ShowName(T.TESTCHAR, "rider"), W.Short(T.TESTCHAR), "my own name stays")
	eq(W.ShowName(T.TESTCHAR, "rider", "as"), T.TESTCHAR, "my own name stays as given")
	eq(W.ShowName("?", "rider"), "?", "a question mark")
	eq(W.ShowName("", "rider"), "", "empty")
	eq(W.ShowName(7, "rider"), "?", "not text")
	eq(W.streamAlias.count.rider, 0, "none of those took a number")
	T.clean(w)
end)

test("hide names: no role, a driver Wuber has heard is a driver, anyone else a rider", function()
	local w, r, W = load()
	W.db.streamHide = true
	W.drivers = W.drivers or {}
	W.drivers[W.Key("Ann Pike")] = { name = "Ann Pike", key = W.Key("Ann Pike") }
	eq(W.ShowName("Ann Pike"), "Driver 1", "a heard driver")
	eq(W.ShowName("Mo Hart"), "Rider 1", "anyone else")
	T.clean(w)
end)

test("hide names: a service that is only the character's name shows as the alias, a real service name stays", function()
	local w, r, W = load()
	W.db.streamHide = true
	eq(W.ShowService("Zed Quill", "Zed Quill"), "Driver 1", "the beacon's fallback is the character name")
	eq(W.ShowService("Fast Summons", "Zed Quill"), "Fast Summons", "a service name that has no name in it stays")
	eq(W.ShowService("Zed's Rides", "Zed Quill"), "Driver 1's Rides", "their own name in it is swapped")
	eq(W.ShowService("Zedd Rides", "Zed Quill"), "Zedd Rides", "only a whole word is swapped")
	eq(W.ShowService("Zed Quill Express", "Zed Quill"), "Driver 1 Express", "the whole name too")
	W.db.streamHide = false
	eq(W.ShowService("Zed Quill", "Zed Quill"), "Zed Quill", "off: unchanged")
	eq(W.ShowService("Zed's Rides", "Zed Quill"), "Zed's Rides", "off: unchanged")
	T.clean(w)
end)

test("hide names: the setting is a Settings row; turning it on redraws and nothing is sent or saved about names", function()
	local w, r, W = load()
	local sent = #w.addonLog
	W.db.streamHide = true
	W.UI.Refresh(true)
	w:advance(1)
	eq(#w.addonLog, sent, "nothing was sent by turning it on")
	eq(W.Key("Zed Quill"), W.Key("zed quill"), "keys are real")
	W.ShowName("Zed Quill", "rider")
	local s = ""
	for k, v in pairs(W.db) do if type(v) == "string" then s = s .. v end end
	ok(not s:find("Rider 1", 1, true), "no alias was saved")
	T.clean(w)
end)

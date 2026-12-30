-- tests/lib/reload_broken.lua: the proof of the /reload proof (tests/reload/broken_*_test.lua): copies of this tree that break after an update and a /reload, and the tests that must notice.
--
-- Every copy has a new file, Core/ReloadNew.lua, that a game started with an older release does not load, and one old file that uses
-- it. Three ways: while the old file loads; only when a button of the ride is clicked; only when a button on another screen is
-- clicked. Beside each the same copy written as it should be (it asks first whether the new part is there): that one passes, so it is
-- the missing file that turns the proof red and nothing else about the copy.
return function(T)
local ok = T.ok
local Ride = dofile(T.dir .. "/lib/reload_ride.lua")(T)
local Clicks = dofile(T.dir .. "/lib/reload_clicks.lua")(T)
local Old = Ride.Old

local NEW = "Core/ReloadNew.lua"
local NEW_TEXT = "local _, W = ...\nW.ReloadNew = { Words = function() return \"words\" end }\n"
local USE, ASK = "W.ReloadNew.Words()", "if W.ReloadNew then W.ReloadNew.Words() end"
local FROM = "2.9.5"
-- (the parts today's list already lacks are given to the game: only the copy's own new file is missing)
local EXTRA = Old.missing(FROM)

local function copy(path, from, to, use)
	return Old.copy({ [NEW] = NEW_TEXT, [path] = Old.changed(path, from, (to:gsub("USE", function() return use end))) }, { [NEW] = "Core/Base.lua" })
end

-- one ride: true, or false and what it said
local function ride(o)
	return pcall(Ride.play, { from = FROM, who = o.who, at = o.at, dir = o.dir, extra = o.extra or EXTRA, quietUpdate = true })
end
local function red(o, words)
	local good, err = ride(o)
	ok(not good, "the broken copy went through the whole ride unseen")
	ok(tostring(err):find(words, 1, true), "red for the reason it was broken for (" .. words .. "): " .. tostring(err))
end
local function green(o)
	local good, err = ride(o)
	ok(good, "the copy that asks first goes through: " .. tostring(err))
end

local LOAD = { "Drive/Queue.lua", "local _, W = ...\n", "local _, W = ...\nUSE\n" }
local LATE = { "UI/Rider/Done.lua", "\tdone = away,\n", "\tdone = function(...) USE return away(...) end,\n" } -- (the last click of the ride)
local BACK = { "UI/Settings/Panel.lua", "safeScript(back, \"OnClick\", function() UI.Act(Mod, act) end)", "safeScript(back, \"OnClick\", function() USE UI.Act(Mod, act) end)" }

return { copy = copy, red = red, green = green, Clicks = Clicks, FROM = FROM, EXTRA = EXTRA, NEW = NEW, USE = USE, ASK = ASK, LOAD = LOAD, LATE = LATE, BACK = BACK }
end

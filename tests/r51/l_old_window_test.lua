-- r51 group L: a player whose game was started with Wuber 2.3.2 updates and types /reload (tests/r51/l_release_test.lua REL-1). The
-- files every page of 3.0 stands on (Theme/Flow.lua, Theme/Stack.lua) are not loaded then: every way to a page says to restart the
-- game, nothing throws, and the driver's big button and the rides go on. A game started with 2.9.0 or 2.9.5 has both files:
-- tests/reload/ clicks through its pages.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local H = T.H
local RESTART = "Restart the game to finish updating Wuber."

-- the options of a game that knows only 2.3.2's files (tests/r51/l_toc232.txt): every other one is an empty chunk
local function old(opts)
	local set = {}
	for line in assert(io.open(T.dir .. "/r51/l_toc232.txt", "rb")):read("*a"):gmatch("[^\r\n]+") do
		set[line:gsub("\\", "/"):gsub("^%s+", ""):gsub("%s+$", "")] = true
	end
	opts = opts or {}
	opts.prepare = function(_, c)
		c.rewrite = function(addon, file, text) return addon == "Wuber" and file:match("%.lua$") and not set[file] and "" or text end
	end
	return opts
end

-- what the loader says of the missing files is expected; any other error is not
local function quiet(c, what)
	for _, e in ipairs(c.W.errorLog) do
		if not (e.where == "modules" and (tostring(e.text):find("is not loaded", 1, true) or tostring(e.text):find("no module named", 1, true))) then
			error(what .. ": " .. tostring(e.where) .. ": " .. tostring(e.text), 0)
		end
	end
	c.W.lastError = nil
end

local function said(c) return #c:findText(RESTART, nil, true) > 0 end
local function gone(w, c) for _ = 1, 40 do if not said(c) then return end w:advance(1) end error("the message never went away", 0) end

-- does what a player does, and wants the message on their screen, no window and no error
local function asks(w, c, what, fn)
	gone(w, c)
	fn()
	w:advance(1)
	ok(said(c), what .. ": the message is on the screen")
	ok(not c.W.UI.IsShown(), what .. ": no window")
	quiet(c, what)
end

test("r51 L REL-4: updated from 2.3.2 with /reload, a rider reads that the game needs a restart, whatever they open", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { netOnly = true })
	local r = T.rider(w, T.TESTCHAR, old())
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ok(r.W.UI.NeedsRestart(), "control: the two files are not there")
	quiet(r, "the login")
	local UI = r.W.UI
	asks(w, r, "the minimap button", function() r:clickOn(UI.state.minimap) end)
	asks(w, r, "its right click", function() r:clickOn(UI.state.minimap, "RightButton") end)
	eq(#r:findText("Driving isn't available here", nil, true), 0, "and not that they cannot drive here")
	for _, line in ipairs({ "/wuber", "/wuber drive", "/wuber trips", "/wuber settings", "/wuber help", "/wuber Orgrimmar", "/wuber bug" }) do
		asks(w, r, line, function() r:slash(line) end)
	end
	asks(w, r, "a driver's page", function() eq(UI.Show("confirm", "anita lift"), false, "it says no") end)
	asks(w, r, "Settings", function() eq(UI.OpenSettings(), false, "it says no") end)
	asks(w, r, "the big button's page", function() eq(UI.ShowDrive("console"), false, "it says no") end)
	-- nothing comes by itself either, and the world map can be opened
	r.env.WorldMapFrame:Show()
	w:advance(5)
	r.env.WorldMapFrame:Hide()
	w:advance(120)
	quiet(r, "two minutes and the world map")
	T.clean(w)
end)

test("r51 L REL-4: updated from 2.3.2 with /reload, a driver's big button and its console go on", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, old())
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	local mini = d.env.WuberDriveMini
	ok(H.visible(d.env.WuberDriveButton) and H.visible(mini), "both are on the screen")
	r.W.RequestRide("anita lift")
	w:advance(5)
	ok(#d.W.Drive.Sorted() == 1, "the rider is in the queue")
	w:advance(30)
	quiet(d, "a rider asked")
	asks(w, d, "Main window", function() d:clickOn(mini.main) end)
	eq(#d:findText("Not in combat.", nil, true) + #d:findText("Driving isn't available here", nil, true), 0, "and nothing else is said")
	T.clean(w)
end)

-- a ride from the request to the gold, with the old file list on one side or on both
for _, who in ipairs({ "the rider", "the driver", "both" }) do
	test("r51 L REL-4: updated from 2.3.2 with /reload: " .. who .. ", and a ride goes on to the gold", function()
		local w = T.newWorld()
		local d = T.driver(w, T.ANITA, who ~= "the rider" and old() or nil)
		local r = T.rider(w, T.TESTCHAR, who ~= "the driver" and old() or nil)
		T.settle(w)
		T.goOnline(d)
		w:advance(20)
		r.W.RequestRide("anita lift")
		w:advance(2)
		T.take(d)
		w:advance(5)
		ok(r.env.IsInGroup(), "the rider is in the driver's group")
		w:summon(d, T.TESTCHAR)
		w:advance(1)
		if T.rideState(r) ~= "arrived" then r.env.C_SummonInfo.ConfirmSummon() end
		w:advance(8)
		local state = T.rideState(r)
		ok(state == "arrived" or state == "paying", "the rider has arrived: " .. tostring(state))
		if state == "arrived" then w:openTrade(d, r) end -- (the driver's Wuber opens it by itself when it can)
		w:tradeMoney(r, r.W.ride.price)
		w:tradeAccept(d)
		w:tradeAccept(r)
		w:advance(10)
		eq(T.rideState(r), "done", "the ride is paid")
		quiet(d, "the driver")
		quiet(r, "the rider")
		T.clean(w)
	end)
end

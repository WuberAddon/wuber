-- Version 3, UI.Driver.Decide: Mod.Acts, what each click does, once, and when it does nothing because the page moved on.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)

local function data(p) return p.Mod.Data(p.Mod.Kept.setup) end
local function go(p, offer)
	p.w:advance(0.5)
	return C.press(p, offer)
end
local function shown(p, page)
	p.Mod.tourShow(page == "start" and 0 or page)
	return data(p)
end

test("v3 decide acts: Start, the answers and Got it go through all ten pages, and the end is saved", function()
	local p = C.driver()
	eq(p.D.ShowSetup(), true)
	eq(go(p, data(p).start), true)
	local seen = {}
	for _ = 1, 12 do
		local d = data(p)
		if not p.Mod.Kept.setup.on then break end
		seen[#seen + 1] = d.page
		go(p, d.answers[1] or d.go)
	end
	eq(table.concat(seen, " "), table.concat(C.PAGES, " ", 2))
	eq(p.W.Char().youDecide, p.D.SETUP_VERSION) eq(p.D.SetupShown(), false)
	eq(p.DR.IsOpen(), false, "nobody pressed Open")
	T.clean(p.w)
end)

test("v3 decide acts: each answer writes its setting and tells Settings", function()
	local p = C.driver()
	local told = {}
	p.W.Listen("SETTINGS", function(key) told[#told + 1] = key end)
	for page, key in pairs({ reply = "autoReply", portals = "answerPortals", invite = "autoInvite", price = "skipLowOffers", ["clickers-none"] = "clickersOffline" }) do
		for i = 2, 1, -1 do
			p.DR.SetOpt("autoReply", true)
			local a = shown(p, page).answers[i]
			told = {}
			eq(go(p, a), true, page)
			eq(p.DR.Opt(key), a.arg.value, page) ok(#told > 0, page .. ": Settings hears of it")
			for _, k in ipairs(told) do eq(k, "drive." .. key, page) end
		end
	end
	for v, want in pairs({ tell = { true, true }, quiet = { true, false } }) do
		for _, a in ipairs(shown(p, "leavers").answers) do
			if a.arg.value == v then go(p, a) end
		end
		eq(p.DR.Opt("autoBlock"), want[1], v) eq(p.DR.Opt("tellBlocked"), want[2], v)
	end
	go(p, shown(p, "leavers").answers[3])
	eq(p.DR.Opt("autoBlock"), false, "do nothing")
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide acts: a click for another page than the one shown changes nothing", function()
	local p = C.driver()
	local old = shown(p, "reply").answers[2]
	local back = data(p).back
	shown(p, "invite")
	p.w:advance(1)
	for _, o in ipairs({ old, back }) do
		local done, why = C.press(p, o)
		eq(done, false) eq(why, "changed")
	end
	eq(data(p).page, "invite", "still there") eq(p.DR.opts().autoReply ~= false, true, "nothing set")
	p.Mod.tourHide()
	local done, why = C.press(p, old)
	eq(done, false) eq(why, "gone")
	eq(p.DR.opts().autoReply ~= false, true, "nothing set") eq(p.W.Char().youDecide, nil, "nothing saved")
	T.clean(p.w)
end)

test("v3 decide acts: the second click of a double click never answers the next question", function()
	local p = C.driver()
	shown(p, "start")
	eq(go(p, data(p).start), true)
	local done, why = C.press(p, data(p).answers[2]) -- (the same moment)
	eq(done, false) eq(why, "early")
	p.w:advance(0.2)
	eq(C.press(p, data(p).answers[2]), false)
	eq(data(p).page, "reply") eq(p.DR.opts().autoReply ~= false, true, "nothing set")
	p.w:advance(0.2)
	eq(C.press(p, data(p).answers[2]), true, "a click after that counts")
	eq(p.DR.opts().autoReply, false) eq(data(p).page, "invite", "and the portal page is passed over")
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide acts: Back keeps the answer, and goes back to the first page", function()
	local p = C.driver()
	shown(p, "reply")
	go(p, data(p).answers[2])
	go(p, data(p).back)
	eq(data(p).page, "reply") eq(data(p).answers[2].style, "violet")
	go(p, data(p).back)
	eq(data(p).page, "start") eq(p.D.SetupPage(), 0)
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide acts: Skip is there at once, ends it once, and the Open that waited goes ahead once", function()
	local p = C.driver()
	local opened = 0
	local real = p.DR.SetOpen
	p.DR.SetOpen = function(on, ...)
		if on then opened = opened + 1 end
		return real(on, ...)
	end
	eq(p.D.SetOnline(true, "crew"), false, "the first Open waits") eq(p.D.SetupShown(), true)
	eq(p.Mod.Kept.setup.wait, "crew")
	eq(C.press(p, data(p).skip), true)
	eq(p.D.SetupShown(), false) eq(opened, 1) eq(p.DR.IsOpen(), true)
	local done, why = p.Mod.Acts.skip()
	eq(done, false) eq(why, "gone") eq(opened, 1)
	T.clean(p.w)
end)

test("v3 decide acts: Open pressed while the setup is up keeps the page, and the driving starts at its end", function()
	local p = C.driver()
	p.D.ShowSetup()
	go(p, data(p).start)
	go(p, data(p).answers[1])
	eq(data(p).page, "portals")
	eq(p.D.SetOnline(true), false)
	eq(data(p).page, "portals", "not back at the first page")
	C.press(p, { act = "skip" })
	eq(p.DR.IsOpen(), true)
	T.clean(p.w)
end)

test("v3 decide acts: a driver who is open is paused while it is up, and drives on whichever way it ends", function()
	for _, how in ipairs({ "skip", "x", "end" }) do
		local p = C.driver({ char = { youDecide = 1 } })
		p.DR.SetOpen(true)
		p.D.ShowSetup("again")
		eq(p.DR.IsPaused(), true) eq(p.W.Char().youDecideHeld, true)
		p.w:advance(1)
		if how == "skip" then C.press(p, data(p).skip)
		elseif how == "x" then p.a:clickOn(p.Mod.card().x)
		else
			shown(p, "ready")
			go(p, data(p).go)
		end
		eq(p.D.SetupShown(), false, how) eq(p.DR.IsPaused(), false, how) eq(p.DR.IsOpen(), true, how)
		eq(p.W.Char().youDecideHeld, nil, how)
		T.clean(p.w)
	end
end)

---------------------------------------------------------------------------
-- WUBER HOUR
---------------------------------------------------------------------------

local function hour(o)
	local p = C.driver({ char = { youDecide = 1 } })
	p.W.UI.Toggle(false)
	C.clock(p, 16, 10)
	p.w:advance(6)
	C.clock(p, 16, 15)
	p.calls = {}
	for _, name in ipairs({ "WuberHourJoinToday", "WuberHourSkipToday", "WuberHourSetAuto" }) do
		local real = p.DR[name]
		p.DR[name] = function(...)
			p.calls[#p.calls + 1] = name .. (select("#", ...) > 0 and " " .. tostring((...)) or "")
			return real(...)
		end
	end
	return p
end
local function pop(p) return p.Mod.Data(p.Mod.Kept.hour) end

test("v3 decide acts: Join today, Not today, Every day and the x each answer once", function()
	for id, want in pairs({ join = "WuberHourJoinToday", skip = "WuberHourSkipToday", every = "WuberHourSetAuto true" }) do
		local p = hour()
		eq(p.D.CheckWuberHourPop(), true, id)
		local offer = pop(p)[id]
		eq(C.press(p, offer), true, id)
		local done, why = C.press(p, offer)
		eq(done, false, id) eq(why, "gone", id)
		eq(table.concat(p.calls, "|"), want, id) eq(p.D.WuberHourPopShown(), false, id)
		p.w:advance(10)
		eq(p.D.WuberHourPopShown(), false, id .. ": answered for today")
		T.clean(p.w)
	end
	local p = hour()
	p.D.CheckWuberHourPop()
	p.w:advance(1)
	p.a:clickOn(p.D.WuberHourPopCard().x)
	eq(table.concat(p.calls, "|"), "WuberHourSkipToday", "the x is Not today")
	T.clean(p.w)
end)

test("v3 decide acts: a pop-up of yesterday joins nothing today", function()
	local p = hour()
	p.D.CheckWuberHourPop()
	local offer = pop(p).join
	C.clock(p, 16, 15, 1)
	local done, why = C.press(p, offer)
	eq(done, false) eq(why, "changed") eq(#p.calls, 0) eq(p.D.WuberHourPopShown(), false)
	p.w:advance(6)
	eq(p.D.WuberHourPopShown(), true, "today's own comes instead")
	T.clean(p.w)
end)

test("v3 decide acts: the engine may ask by its event as well as by the old call", function()
	local p = hour()
	p.D.CheckWuberHourPop, p.real = function() p.asked = (p.asked or 0) + 1 return p.real() end, p.D.CheckWuberHourPop
	p.W.Fire("WUBER_HOUR_DUE", true)
	eq(p.asked, 1) eq(p.D.WuberHourPopShown(), true)
	C.clock(p, 17, 20)
	p.W.Fire("WUBER_HOUR_DUE", false)
	eq(p.D.WuberHourPopShown(), false, "over: gone, and nothing was answered") eq(#p.calls, 0)
	T.clean(p.w)
end)

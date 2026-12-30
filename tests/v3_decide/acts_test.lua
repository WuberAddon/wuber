-- Version 3, UI.Driver.Decide: Mod.Acts, what each click does, once, and when it does nothing because the page is gone.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)

local function data(p) return p.Mod.Data(p.Mod.Kept.setup) end
local function shown(p)
	p.Mod.tourShow(0)
	p.w:advance(0.5)
	return data(p)
end

test("v3 decide acts: each answer writes its setting at once, tells Settings, and the page stays", function()
	local p = C.driver()
	local told = {}
	p.W.Listen("SETTINGS", function(key) told[#told + 1] = key end)
	shown(p)
	for _, row in ipairs(C.ROWS) do
		for i = #row.values, 1, -1 do
			local r = C.row(data(p).rows, row.id)
			told = {}
			eq(r.answers[i].value, row.values[i], row.id)
			eq(C.answer(p, r, r.answers[i]), true, row.id)
			local n = 0
			for key, v in pairs(row.set(row.values[i])) do
				n = n + 1
				eq(p.DR.Opt(key), v, row.id .. ": " .. key)
				ok(table.concat(told, " "):find("drive." .. key, 1, true), row.id .. ": Settings hears of " .. key)
			end
			eq(#told, n, row.id .. ": and of nothing else: " .. table.concat(told, " "))
			eq(C.row(data(p).rows, row.id).value, row.values[i], row.id .. ": the row says so")
			eq(p.D.SetupShown(), true, row.id .. ": still up")
		end
	end
	eq(p.W.Char().youDecide, nil, "not over yet")
	p.Mod.tourHide()
	T.clean(p.w)
end)

test("v3 decide acts: a click for a row or an answer that is not there, or after the page is gone, changes nothing", function()
	local p = C.driver()
	local r = shown(p).rows[1]
	local before = C.dump(p.DR.opts())
	for _, arg in ipairs({ { row = "portals", value = false }, { row = "reply", value = "tell" }, { row = "leavers", value = false }, { row = "leavers" } }) do
		local done, why = p.Mod.Acts.answer(arg)
		eq(done, false) eq(why, "changed")
	end
	eq(C.dump(p.DR.opts()), before, "nothing set")
	p.Mod.tourHide()
	for _, a in ipairs(r.answers) do
		local done, why = C.answer(p, r, a)
		eq(done, false) eq(why, "gone")
	end
	local done, why = p.Mod.Acts.done()
	eq(done, false) eq(why, "gone")
	eq(C.dump(p.DR.opts()), before, "nothing set") eq(p.W.Char().youDecide, nil, "nothing saved")
	T.clean(p.w)
end)

test("v3 decide acts: the second click of a double click on what opened it answers nothing", function()
	local p = C.driver()
	p.D.ShowSetup("again")
	local r = data(p).rows[1]
	local done, why = C.answer(p, r, r.answers[2]) -- (the same moment)
	eq(done, false) eq(why, "early")
	p.w:advance(0.2)
	eq(C.answer(p, r, r.answers[2]), false)
	eq(p.DR.opts().autoReply ~= false, true, "nothing set")
	p.w:advance(0.2)
	eq(C.answer(p, r, r.answers[2]), true, "a click after that counts")
	eq(p.DR.opts().autoReply, false)
	p.D.SetupDone()
	T.clean(p.w)
end)

test("v3 decide acts: Done is there at once, ends it once, is saved, and the Open that waited goes ahead once", function()
	local p = C.driver()
	local opened = 0
	local real = p.DR.SetOpen
	p.DR.SetOpen = function(on, ...)
		if on then opened = opened + 1 end
		return real(on, ...)
	end
	eq(p.D.ShowSetup("open", "crew"), true) eq(p.DR.IsOpen(), false, "the Open waits") eq(p.D.SetupShown(), true)
	eq(p.Mod.Kept.setup.wait, "crew")
	eq(C.press(p, data(p).done), true)
	eq(p.D.SetupShown(), false) eq(opened, 1) eq(p.DR.IsOpen(), true)
	eq(p.W.Char().youDecide, p.D.SETUP_VERSION)
	local done, why = p.Mod.Acts.done()
	eq(done, false) eq(why, "gone") eq(opened, 1)
	T.clean(p.w)
end)

test("v3 decide acts: with no Open waiting the end opens nobody", function()
	local p = C.driver()
	eq(p.D.ShowSetup(), true)
	eq(C.press(p, data(p).done), true)
	eq(p.W.Char().youDecide, p.D.SETUP_VERSION) eq(p.D.SetupShown(), false)
	eq(p.DR.IsOpen(), false, "nobody pressed Open")
	T.clean(p.w)
end)

test("v3 decide acts: Open pressed while the setup is up keeps the answers, and the driving starts at its end", function()
	local p = C.driver()
	p.D.ShowSetup()
	p.w:advance(0.5)
	local r = data(p).rows[2]
	eq(C.answer(p, r, r.answers[2]), true)
	eq(p.D.ShowSetup("open"), true)
	eq(p.DR.IsOpen(), false, "the Open waits")
	eq(data(p).rows[2].value, false, "the answer is kept")
	C.press(p, data(p).done)
	eq(p.DR.IsOpen(), true)
	T.clean(p.w)
end)

test("v3 decide acts: a driver who is open drives on while it is up, and whichever way it ends", function()
	for _, how in ipairs({ "done", "x" }) do
		local p = C.driver({ char = { youDecide = 1 } })
		p.DR.SetOpen(true)
		p.D.ShowSetup("again")
		eq(p.DR.IsPaused(), false, "not paused") eq(p.W.Char().youDecideHeld, nil)
		p.w:advance(1)
		p.a:clickOn(how == "x" and p.Mod.card().x or p.Mod.card().done)
		eq(p.D.SetupShown(), false, how) eq(p.DR.IsPaused(), false, how) eq(p.DR.IsOpen(), true, how)
		T.clean(p.w)
	end
end)

test("v3 decide acts: a driver who paused by hand stays paused through it", function()
	local p = C.driver({ char = { youDecide = 1 } })
	p.DR.SetOpen(true)
	p.DR.SetPaused(true)
	p.D.ShowSetup("again")
	p.w:advance(1)
	p.a:clickOn(p.Mod.card().done)
	eq(p.D.SetupShown(), false) eq(p.DR.IsPaused(), true, "their own pause")
	T.clean(p.w)
end)

-- Version 3, UI.Driver.Decide: Mod.Data, what "You Drive, You Decide" and the WUBER HOUR pop-up say, as plain data.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)

local function setup(p, page, open) return p.Mod.Data({ view = "setup", page = page, open = open }) end

test("v3 decide data: the first page has Start and Skip, and nothing else to press", function()
	local p = C.driver()
	local d = setup(p, "start")
	eq(d.page, "start") eq(d.step, nil, "no count yet") eq(d.at, nil)
	eq(d.line, "Welcome! A few little stories show what Wuber does for you while you drive. Your answers are settings you can change later.")
	eq(d.start.label, "Start") eq(d.start.act, "next") eq(d.start.arg.page, "start")
	eq(d.skip.label, "Skip: I'm happy with the defaults") eq(d.skip.act, "skip")
	eq(d.back, nil) eq(d.go, nil) eq(#d.answers, 0) eq(#d.sums, 0) eq(d.grip, false)
	ok(d.art:find("start$"), "its picture")
	T.clean(p.w)
end)

test("v3 decide data: every page says where it is, has its story, its picture and a way on", function()
	local p = C.driver()
	local want = { ["clickers-what"] = "Got it", ["clickers-where"] = "Got it", window = "Next", ready = "Done" }
	local answers = { reply = 2, portals = 2, invite = 2, price = 2, leavers = 3, ["clickers-none"] = 2 }
	for i = 2, #C.PAGES do
		local id = C.PAGES[i]
		local d = setup(p, id)
		eq(d.page, id) eq(d.step, ("%d of 10"):format(i - 1), id)
		ok(math.abs(d.at - (i - 1) / 10) < 1e-9, id .. ": how far")
		ok(#d.line > 10 and d.art:sub(-#id) == id, id .. ": story and picture")
		eq(d.start, nil, id) eq(d.skip, nil, id)
		eq(d.back.act, "back", id) eq(d.back.arg.page, id, id)
		eq(#d.answers, answers[id] or 0, id .. ": its answers")
		eq(d.go and d.go.label, want[id], id .. ": its main button")
		eq(d.where ~= nil, id ~= "ready", id .. ": where to change it")
		eq(d.grip, id == "window", id)
		for _, o in ipairs({ d.back, d.go or d.back, unpack(d.answers) }) do ok(#o.tip > 5, id .. ": a tooltip on " .. o.label) end
	end
	T.clean(p.w)
end)

test("v3 decide data: the current choice is violet, today's default says so, for each value of each setting", function()
	local p = C.driver()
	local DR = p.DR
	local function mine(page)
		local at, usual = {}, {}
		for _, a in ipairs(setup(p, page).answers) do
			if a.style == "violet" then at[#at + 1] = tostring(a.arg.value) end
			if a.label:find("(recommended)", 1, true) then usual[#usual + 1] = tostring(a.arg.value) end
			eq(a.arg.page, page) eq(a.act, "answer")
		end
		eq(#usual, 1, page .. ": one default")
		return table.concat(at, ","), usual[1]
	end
	for page, key in pairs({ reply = "autoReply", portals = "answerPortals", invite = "autoInvite", price = "skipLowOffers", ["clickers-none"] = "clickersOffline" }) do
		for _, v in ipairs({ true, false }) do
			DR.SetOpt(key, v)
			eq(mine(page), tostring(v), page .. " = " .. tostring(v))
			DR.SetOpt("autoReply", true)
		end
	end
	for v, set in pairs({ off = { false, false }, quiet = { true, false }, tell = { true, true } }) do
		DR.SetOpt("autoBlock", set[1])
		DR.SetOpt("tellBlocked", set[2])
		eq(mine("leavers"), v)
	end
	T.clean(p.w)
end)

test("v3 decide data: the last page lists what was chosen; it starts the driving only when an Open waits", function()
	local p = C.driver()
	local d = setup(p, "ready")
	eq(#d.sums, 6) eq(d.sums[1], "Whisper back: Yes") eq(d.sums[2], "Portal requests: Yes")
	eq(d.go.label, "Done") eq(setup(p, "ready", true).go.label, "Start driving")
	p.DR.SetOpt("autoReply", false)
	p.DR.SetOpt("skipLowOffers", false)
	p.DR.SetOpt("autoBlock", false)
	p.DR.SetOpt("clickersOffline", true)
	eq(table.concat(setup(p, "ready").sums, "|"),
		"Whisper back: No|Invite riders: Yes|Offers below my price: Answered at my price|Riders who leave: Do nothing|Clickers offline: Keep driving")
	eq(setup(p, "ready").step, "9 of 9", "without whispers the portal page is not asked")
	T.clean(p.w)
end)

test("v3 decide data: whispers switched off elsewhere while the portal page is up: the page after it", function()
	local p = C.driver()
	p.DR.SetOpt("autoReply", false)
	local d = setup(p, "portals")
	eq(d.page, "invite") eq(d.step, "2 of 9") eq(d.answers[1].arg.page, "invite", "and its clicks belong to it")
	T.clean(p.w)
end)

test("v3 decide data: the pop-up's three answers carry the day they are about", function()
	local p = C.driver()
	local d = p.Mod.Data({ view = "hour", day = 77 })
	eq(d.title, "WUBER HOUR at 4:20") eq(d.text, "67s summons for an hour, and riders see you first.")
	for id, w in pairs({ join = { "Join today", "join" }, skip = { "Not today", "pass" }, every = { "Every day", "every" } }) do
		eq(d[id].label, w[1]) eq(d[id].act, w[2]) eq(d[id].arg.day, 77)
		ok(#d[id].tip > 5, "a tooltip")
	end
	T.clean(p.w)
end)

test("v3 decide data: it only reads, a table filled again says the same, and it makes no frame", function()
	local p = C.driver()
	local a, W = p.a, p.W
	local args = { { view = "hour", day = 5 } }
	for _, id in ipairs(C.PAGES) do args[#args + 1] = { view = "setup", page = id } end
	local fired = 0
	local realFire = W.Fire
	W.Fire = function(...) fired = fired + 1 return realFire(...) end
	local before, frames = C.dump({ W.db, p.Mod.Kept }), #a.frames
	local spare = {}
	for _, arg in ipairs(args) do
		local out = arg.view == "setup" and spare or {}
		eq(C.dump(p.Mod.Data(arg, out)), C.dump(p.Mod.Data(arg)), tostring(arg.page) .. ": last time's table")
	end
	W.Fire = realFire
	eq(C.dump({ W.db, p.Mod.Kept }), before, "nothing was written")
	eq(#a.frames, frames, "no frame") eq(fired, 0, "no event")
	ok(not pcall(p.Mod.Data, { view = "nowhere" }), "an unknown view is an error")
	T.clean(p.w)
end)

test("v3 decide data: the halves of the file keep to themselves", function()
	local f = assert(io.open(T.H.root .. "/Wuber/UI/Driver/Decide.lua", "rb"))
	local src = f:read("*a"):gsub("\r\n", "\n")
	f:close()
	local data = src:match("\n%-%- %[data%]\n(.-)\n%-%- %[acts%]\n")
	local acts = src:match("\n%-%- %[acts%]\n(.-)\n%-%- %[draw%]\n")
	local draw = src:match("\n%-%- %[draw%]\n(.-)\n%-%- %[end%]\n")
	ok(data and acts and draw, "all four marks are there")
	local function without(what, s, words)
		for line in s:gmatch("[^\n]+") do
			local code = line:gsub("%-%-.*", "")
			for _, w in ipairs(words) do ok(not code:find(w), what .. ": " .. line) end
		end
	end
	without("data", data, { "%f[%w]T%.", "CreateFrame", "%f[%w]UI%.", "SetOpt", "W%.Fire", "Kept" })
	without("acts", acts, { "%f[%w]T%.", "CreateFrame", "[^%.]setup[%.:]", "buildSetup", "buildHour", "%f[%w]pop%f[%W]" })
	without("draw", draw, { "%f[%w]DR%f[%W]", "%f[%w]dr%(", "%f[%w]D%.", "W%.db", "Char%(", "W%.Fire", "%f[%w]opts%(" })
end)

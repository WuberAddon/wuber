-- Version 3, UI.Driver.Decide: Mod.Data, what "You Drive, You Decide" says, as plain data.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local C = assert(loadfile(T.dir .. "/v3_decide/setup.lua"))(T)

local function setup(p, open) return p.Mod.Data({ view = "setup", open = open }) end

test("v3 decide data: one page: five rows with their answers and pictures, and one button", function()
	local p = C.driver()
	local d = setup(p)
	eq(d.intro, "Click what you want Wuber to do.")
	local said = {}
	for i, r in ipairs(d.rows) do
		eq(r.id, C.ROWS[i].id) eq(r.act, "answer", r.id)
		ok(r.art:sub(-#r.id) == r.id, r.id .. ": its picture")
		local words = {}
		for k, a in ipairs(r.answers) do
			eq(a.value, C.ROWS[i].values[k], r.id)
			ok(#a.tip > 5, r.id .. ": a tooltip on " .. a.label)
			words[k] = a.label
		end
		eq(#r.answers, #C.ROWS[i].values, r.id)
		said[i] = r.line .. " " .. table.concat(words, " / ")
	end
	eq(table.concat(said, "\n"), table.concat({
		"Someone in chat yells for a summon. Whisper them / Let them yell",
		"Someone whispers you for a ride. Invite them / I'll do it",
		"They offer less than your price, plus a smile. Skip them / Tell them my price",
		"They land and run. No gold, no goodbye. Block / Block and tell them / Let it go",
		"Your clickers log off for dinner. Wait for them / Stay open" }, "\n"))
	eq(d.done.label, "Done") eq(d.done.act, "done") ok(#d.done.tip > 5)
	eq(setup(p, true).done.label, "Start driving", "an Open waits for it")
	T.clean(p.w)
end)

test("v3 decide data: a new driver sees today's defaults lit", function()
	local p = C.driver()
	for i, r in ipairs(setup(p).rows) do
		eq(r.value, C.ROWS[i].values[1], r.id)
		for key, v in pairs(C.ROWS[i].set(r.value)) do
			local usual = p.DR.OPT_DEFAULTS[key]
			if usual == nil then usual = p.DR.OPT_LATE[key] end
			eq(v, usual, r.id .. ": " .. key .. " is the engine's own default")
		end
	end
	T.clean(p.w)
end)

test("v3 decide data: the lit answer is the setting, for each value of each setting", function()
	local p = C.driver()
	for i, row in ipairs(C.ROWS) do
		for _, v in ipairs(row.values) do
			for key, to in pairs(row.set(v)) do p.DR.SetOpt(key, to) end
			eq(setup(p).rows[i].value, v, row.id .. " = " .. tostring(v))
		end
	end
	eq(#setup(p).rows, 5, "no answer takes a row away")
	T.clean(p.w)
end)

test("v3 decide data: it only reads, a table filled again says the same, and it makes no frame", function()
	local p = C.driver()
	local a, W = p.a, p.W
	local args = { { view = "setup" }, { view = "setup", open = true } }
	local fired = 0
	local realFire = W.Fire
	W.Fire = function(...) fired = fired + 1 return realFire(...) end
	local before, frames = C.dump({ W.db, p.Mod.Kept }), #a.frames
	local spare = {}
	for _, arg in ipairs(args) do
		eq(C.dump(p.Mod.Data(arg, spare)), C.dump(p.Mod.Data(arg)), tostring(arg.open) .. ": last time's table")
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
	without("acts", acts, { "%f[%w]T%.", "CreateFrame", "[^%.]setup[%.:]", "buildSetup" })
	without("draw", draw, { "%f[%w]DR%f[%W]", "%f[%w]dr%(", "%f[%w]D%.", "W%.db", "Char%(", "W%.Fire", "%f[%w]opts%(" })
end)

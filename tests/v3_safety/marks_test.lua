-- tools/marks.lua: the three marked parts of a screen file and what each may do. Every rule with a line that breaks it and one that
-- does not, then every marked file of the addon.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local M = dofile(H.root .. "/tools/marks.lua")

local HEAD = [[
local ADDON, W = ...
local Mod = W.Module("UI.Sample")
local T, FX, UI, DR, D = W.Theme, W.FX, W.UI, W.Drive, W.Driver
local S, N = W.Str, W.Num
local Cast = W.Mod("Drive.Cast")
local kept = {}
]]
-- a sample file with these lines in its parts, and what is said about it
local function said(parts)
	local src = HEAD .. "-- [data]\nlocal scratch = {}\nfunction Mod.Data(arg, out)\n\tout = out or {}\n" .. (parts.data or "") .. "\n\treturn out\nend\n"
		.. "-- [acts]\nMod.Acts = { go = function(arg)\n" .. (parts.acts or "") .. "\nend }\n"
		.. "-- [draw]\nlocal function paint(s, d)\n" .. (parts.draw or "") .. "\nend\n-- [end]\nfunction Mod.Old(s) s:SetText(W.db.x) kept.x = 1 end\n"
	assert(loadstring(src), "the sample itself is good Lua: " .. (parts.data or parts.acts or parts.draw or ""))
	local out = {}
	for _, b in ipairs(M.check(src)) do out[#out + 1] = "[" .. b.part .. "] " .. b.what end
	return table.concat(out, " | ")
end
local function fails(part, line, words)
	local got = said({ [part] = line })
	ok(got:find("[" .. part .. "] ", 1, true) and got:find(words, 1, true), ("%s: %s\n\twanted %q, got %q"):format(part, line, words, got))
end
local function passes(part, line) eq(said({ [part] = line }), "", part .. ": " .. line) end

test("marks: [data] may read the engine and use the words", function()
	passes("data", 'out.count = #W.db.rides out.title = W.Lf("%d trips", out.count) out.name = W.ShowName(arg)')
	passes("data", 'for i, r in ipairs(DR.Customers()) do out[i] = { id = r.key, label = W.L["Back"], act = "back" } end')
	passes("data", "out.hold = DR.ServeHold(arg) out.mine = W.Raincheck.Mine() out.n = N(Cast.progress)")
	passes("data", "scratch.a = 1 scratch[2] = arg local d = W.drivers[arg] out.price = d and d.price")
	passes("data", 'out.s = S(arg):gsub("%s", "") out.t = ("%02d"):format(3) table.sort(out)')
	passes("data", 'out.x = "T.Button and W.db.x = 1" -- T.Button(s) W.db.x = 1')
end)

test("marks: [data] may not touch a frame, T or FX", function()
	fails("data", "out.c = T.C.gold", "uses T.C.gold")
	fails("data", "FX.Burst(arg)", "uses FX.Burst")
	fails("data", 'local f = CreateFrame("Frame")', "makes a frame")
	fails("data", "arg:SetText(1)", "touches a frame: SetText")
	fails("data", "out.on = arg:IsShown()", "touches a frame: IsShown")
	fails("data", "arg:Wobble()", "calls the method Wobble")
end)

test("marks: [data] may not write or send anything", function()
	fails("data", "W.db.seen = true", "writes W.db.seen")
	fails("data", "DR.hold = nil", "writes DR.hold")
	fails("data", "UI.state = nil", "writes UI.state")
	fails("data", "local db = W.db db.seen = true", "writes db.seen")
	fails("data", "local d = W.drivers[arg] d.price = 1", "writes d.price")
	fails("data", "W.drivers[arg].price = 1", "writes W.drivers")
	fails("data", "kept.last = arg", "writes kept.last")
	fails("data", "table.sort(W.db.rides)", "changes W.db.rides")
	fails("data", "wipe(DR.queue)", "changes DR.queue")
	fails("data", "W.SetOpt('a', 1)", "calls W.SetOpt")
	fails("data", "DR.SendOffer(arg)", "calls DR.SendOffer")
	fails("data", "UI.Toast('hello')", "calls UI.Toast")
	fails("data", "D.ShowSheet('sheet')", "calls D.ShowSheet")
	fails("data", "W.Mod('Net.Comm') Cast.Summon(arg)", "calls Cast.Summon")
	fails("data", 'SendChatMessage("hi", "SAY")', "calls SendChatMessage")
end)

test("marks: [acts] may call and write, but not touch a frame", function()
	passes("acts", "W.db.seen = true DR.SetOpt('a', 1) UI.Show('home') return W.Booking.Cancel()")
	fails("acts", "arg:Hide()", "touches a frame: Hide")
	fails("acts", "UI.state.screens.home.title:SetText('x')", "touches a frame: SetText")
	fails("acts", "CreateFrame('Frame')", "makes a frame")
end)

test("marks: [draw] may use T, FX, UI and its data, not the engine", function()
	passes("draw", 'local L = W.L if T.Changed(s, d, {}) then s.title:SetText(d.title) FX.Pulse(s) end s.main:Offer(d.main, Mod) s.x = N(d.n)')
	passes("draw", "s:SetScript('OnClick', function() UI.Act(Mod, 'go', s.wuberShown) end) CreateFrame('Frame', nil, s) W.After(1, function() end)")
	passes("draw", "if not W.InCombat() then s:SetParent(D.ui.console) end")
	fails("draw", "s.title:SetText(W.db.name)", "reads W.db.name")
	fails("draw", "W.db.seen = true", "writes W.db.seen")
	fails("draw", "s.n:SetText(#DR.Customers())", "calls DR.Customers")
	fails("draw", "s.on = Cast.busy", "reads Cast.busy")
	fails("draw", "s.on = D.HeatGrid(7)", "calls D.HeatGrid")
	fails("draw", "local b = W.Booking s.on = b.State()", "calls b.State")
	fails("draw", "local c = W.Mod('Net.Comm')", "asks for the engine's Net.Comm")
	fails("draw", "s.on = WuberDB.x", "uses WuberDB")
	fails("draw", 'SendChatMessage("hi", "SAY")', "calls SendChatMessage")
end)

test("marks: the marks stand in their order, each once, and the last part is ended", function()
	local function of(src) local out = {} for _, b in ipairs(M.check(src) or {}) do out[#out + 1] = b.what end return table.concat(out, " | ") end
	eq(M.check("local a = 1\n-- [other]\n"), nil, "a file without marks is not looked at")
	eq(of("-- [data]\n-- [acts]\n-- [end]\n"), "", "a part may be missing")
	ok(of("-- [acts]\n-- [data]\n-- [end]\n"):find("order", 1, true), "the wrong order")
	ok(of("-- [data]\n-- [end]\n-- [data]\n-- [end]\n"):find("order", 1, true), "a part twice")
	ok(of("-- [data]\nlocal a = 1\n"):find("no -- [end]", 1, true), "never ended")
	eq(M.check(HEAD .. "\n-- [data]\n\n\nW.db.x = 1\n-- [end]\n")[1].line, 11, "the line is the file's")
end)

test("marks: every marked screen file keeps to its parts", function()
	local lines, marked = M.run(H.root)
	eq(table.concat(lines, "\n"), "", "lua5.1 tools/marks.lua")
	ok(marked >= 6, "marked files: " .. marked)
end)

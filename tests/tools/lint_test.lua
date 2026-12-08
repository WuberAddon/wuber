-- tools/check.lua checks 14 and 15 (and/or traps; calls of functions nobody defines) and the fake game's rule that a
-- click never gets through a shown secure button. Each rule has a bad and a good sample. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, CHECK = T.test, T.eq, T.ok, T.CHECK

-- the failures of check.lua over these files ({ path, source }), that hold `word`
local function failsWith(files, word)
	local list, src = {}, {}
	for _, f in ipairs(files) do
		list[#list + 1] = f[1]
		src[f[1]] = f[2]
	end
	local res = CHECK.check({ files = list, read = function(p) return src[p] end, legacy = src, testFiles = false })
	local out = {}
	for _, l in ipairs(res.fails) do
		if l:find(word, 1, true) then out[#out + 1] = l end
	end
	return out
end

test("tools/check.lua 14: 'x and false or y' fails; the same words in a comment or a string do not", function()
	local bad = failsWith({ { "A.lua", "local x, y = ...\nlocal v = x and false or y\nlocal u = x and false\n\tor y\nreturn v, u\n" } }, "always gives y")
	eq(#bad, 2, table.concat(bad, "\n"))
	ok(bad[1]:find("A.lua:2 ", 1, true), bad[1])
	local good = failsWith({ { "A.lua", "local x, y = ...\n-- x and false or y\nlocal s = 'x and false or y'\nlocal v = not x and y\n"
		.. "local u = x and falsey or y\nreturn s, v, u\n" } }, "always gives y")
	eq(#good, 0, table.concat(good, "\n"))
end)

test("tools/check.lua 14: 'local a, b = c and f()' fails; a list, a bracketed 'and' or one name does not", function()
	local bad = failsWith({ { "A.lua", "local c, f = ...\nlocal a, b = c and f()\nlocal d, e, g = 1, c and c.on\n\tand f()\nreturn a, b, d, e, g\n" } },
		"gives b nothing")
	eq(#bad, 2, table.concat(bad, "\n"))
	local good = failsWith({ { "A.lua", "local c, f = ...\nlocal a, b = f()\nlocal d, e = f(c and 1), 2\nlocal g, h = c and 1, 2\n"
		.. "local one = c and f()\nlocal i, j\nif c and f then i = c and f end\nlocal k, l = f() j = c and f()\n"
		.. "local m, n = c and 1, f()\nreturn a, b, d, e, g, h, one, i, j, k, l, m, n\n" } }, "gives b nothing")
	eq(#good, 0, table.concat(good, "\n"))
end)

test("tools/check.lua 15: a call of a DR./W./UI./D. function no file defines fails", function()
	local drive = { "A.lua", "local _, W = ...\nW.Drive = W.Drive or {}\nlocal DR = W.Drive\nfunction DR.Real() end\nW.UI = W.UI or {}\n"
		.. "local UI = W.UI\nUI.Toast = function() end\nlocal D = {}\nW.Driver = D\nfunction D.Draw() end\nfunction W.Say() end\n" }
	local bad = failsWith({ drive, { "B.lua", "local _, W = ...\nlocal DR, UI, D = W.Drive, 1, 2\nlocal DR = W.Drive\nlocal UI = W.UI\nlocal D = W.Driver\n"
		.. "return function() DR.UnitFor('x') UI.Draw() D.Toast() W.Shout() end\n" } }, "which no file defines")
	eq(#bad, 4, table.concat(bad, "\n"))
	ok(table.concat(bad):find("calls DR.UnitFor, which no file defines (W.Drive.UnitFor)", 1, true), table.concat(bad, "\n"))
	local good = failsWith({ drive, { "B.lua", "local _, W = ...\nlocal DR = W.Drive\nlocal UI = W.UI\n"
		.. "return function(D) local f = function() local D = W.Driver D.Draw() end DR.Real() UI.Toast() W.Say() f() end\n" },
		-- a D that is no namespace (a ride's own table) is not judged
		{ "C.lua", "local D = ...\nreturn D.anything()\n" } }, "which no file defines")
	eq(#good, 0, table.concat(good, "\n"))
end)

-- a plain button with a click script, and a secure button over it (shown or not)
local function covered()
	local w = T.newWorld()
	local c = T.rider(w, "Anna")
	local env = c.env
	local hits = { pill = 0 }
	local pill = env.CreateFrame("Button", "WuberTestPill", env.UIParent)
	pill:SetSize(100, 30)
	pill:SetPoint("CENTER")
	pill:SetFrameStrata("TOOLTIP")
	pill:SetScript("OnClick", function() hits.pill = hits.pill + 1 end)
	local sec = env.CreateFrame("Button", "WuberTestSecureButton", env.UIParent, "SecureActionButtonTemplate")
	sec:SetAllPoints(pill)
	sec:SetFrameStrata("TOOLTIP")
	sec:SetFrameLevel(pill:GetFrameLevel() + 20)
	sec:RegisterForClicks("LeftButtonUp")
	return c, pill, sec, hits
end

test("fake game: every way of clicking a frame under a shown secure button fails, naming the button", function()
	local c, pill, _, hits = covered()
	for how, click in pairs({
		click = function() c:click(pill) end, -- direct-click: the rule under test
		Click = function() pill:Click() end, -- direct-click: the rule under test
		script = function() pill:GetScript("OnClick")(pill) end, -- direct-click: the rule under test
	}) do
		local done, err = pcall(click)
		ok(not done and tostring(err):find("covered by WuberTestSecureButton", 1, true), how .. ": " .. tostring(err))
	end
	eq(hits.pill, 0, "the script never ran")
end)

test("fake game: clickOn reaches the secure button, and with it hidden the frame is clicked as ever", function()
	local c, pill, sec, hits = covered()
	eq(c:clickOn(pill), sec, "the player's mouse lands on the secure button")
	eq(hits.pill, 0)
	sec:Hide()
	c:click(pill) -- direct-click: the rule under test
	pill:Click() -- direct-click: the rule under test
	pill:GetScript("OnClick")(pill) -- direct-click: the rule under test
	eq(hits.pill, 3)
end)

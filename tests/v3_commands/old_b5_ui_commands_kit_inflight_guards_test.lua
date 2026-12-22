-- Cases taken out of tests/mutation/b5_ui_commands_kit_inflight_guards_test.lua when version 3 was split up: they look at the screens of the part "commands" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function captureSay(c)
	local lines = {}
	local origAdd = c.env.DEFAULT_CHAT_FRAME and c.env.DEFAULT_CHAT_FRAME.AddMessage
	if c.env.DEFAULT_CHAT_FRAME then
		c.env.DEFAULT_CHAT_FRAME.AddMessage = function(self, msg)
			lines[#lines + 1] = tostring(msg)
			if origAdd then return origAdd(self, msg) end
		end
	end
	return lines, function()
		if c.env.DEFAULT_CHAT_FRAME and origAdd then
			c.env.DEFAULT_CHAT_FRAME.AddMessage = origAdd
		end
	end
end

local function hasLine(lines, pat)
	for _, l in ipairs(lines) do
		if l:find(pat, 1, true) then return true end
	end
	return false
end

-- guards Wuber/UI/Commands.lua:197 (if cond negated: /wuber tips runs ShowAgain when ShowNow is missing)
test("mutation b5 ui commands: /wuber tips on calls ShowNow and skips when ShowNow is not a function", function()
	local w = T.newWorld({ clubs = true })
	local c = T.rider(w, T.DAN, { spot = "Durotar" })
	T.settle(w)
	local lines, restore = captureSay(c)
	local tipsMod = c.W.Mod("UI.Tips")
	local origShowNow = tipsMod.ShowNow
	local origShowAgain = tipsMod.ShowAgain
	local called = 0
	tipsMod.ShowNow = function()
		called = called + 1
		return false
	end
	c:slash("/wuber tips on")
	eq(called, 1, "ShowNow called on /wuber tips on")
	ok(hasLine(lines, "The next one shows when you open Wuber."), "deferred tips message shown when ShowNow returns false")

	-- Negative case: when ShowNow is nil, /wuber tips again must NOT run ShowAgain
	for i = 1, #lines do lines[i] = nil end
	local againCalled = 0
	tipsMod.ShowNow = nil
	tipsMod.ShowAgain = function()
		againCalled = againCalled + 1
		return false
	end
	c:slash("/wuber tips again")
	eq(againCalled, 0, "ShowAgain not called when ShowNow is nil")
	ok(hasLine(lines, "Tips are on."), "plain 'Tips are on.' shown when ShowNow is nil")

	restore()
	tipsMod.ShowNow = origShowNow
	tipsMod.ShowAgain = origShowAgain
	T.clean(w)
end)

-- guards Wuber/UI/Commands.lua:232 (cmp ==->~=: /wuber why skips module Why functions)
test("mutation b5 ui commands: /wuber why queries module Why functions and prints reasons", function()
	local w = T.newWorld({ clubs = true })
	local c = T.rider(w, T.DAN, { spot = "Durotar" })
	T.settle(w)
	local lines, restore = captureSay(c)
	local tipsMod = c.W.Mod("UI.Tips")
	local origWhy = tipsMod.Why
	tipsMod.Why = function() return "Tips: off for test." end
	c:slash("/wuber why")
	ok(hasLine(lines, "Hidden right now, and why:"), "header printed when a reason exists")
	ok(hasLine(lines, "Tips: off for test."), "module Why reason printed")

	restore()
	tipsMod.Why = origWhy
	T.clean(w)
end)

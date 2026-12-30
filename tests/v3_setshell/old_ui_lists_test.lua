-- Cases taken out of tests/ui/lists_test.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local check = dofile(T.dir .. "/lib/listfade.lua")(H)

-- scrolls every visible list a few notches down (mouse wheel), then lets it settle
local function wheel(c, w, notches)
	local S = H.state
	for _, f in ipairs(c.frames) do
		local s = S[f]
		if s and s.clips and H.visible(f) and s.scripts.OnMouseWheel then
			for _ = 1, notches do pcall(s.scripts.OnMouseWheel, f, -1) end
		end
	end
	w:advance(1.5)
end

local function scene()
	local w = T.newWorld()
	local c = w:addClient("Wuber TestCharacter", { spot = "Orgrimmar", class = "WARLOCK", screenW = 1920, screenH = 1080, money = 1000000 })
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	T.settle(w)
	c.wide = true
	local W = c.W
	W.db.coach = true
	W.db.openMapHint = true
	local t0 = c.env.GetTime()
	local names = { "Anita Lift", "Mia Runner", "Bob Stone", "Cal Brown", "Dee Moon", "Eve Star", "Fay Wind", "Gus Hill" }
	for i, n in ipairs(names) do
		local k = n:lower()
		W.drivers[k] = { name = n, key = k, dest = i % 2 == 0 and "Ratchet" or "Undercity", price = 5000 + i * 100,
			state = "open", team = (i % 3) + 1, service = n:match("^(%a+)") .. "'s Rides", heard = t0 }
	end
	return w, c, W
end

local function fold(W, wide)
	W.db.fold = (not wide) and { v = 1, pages = {}, narrow = true } or nil
	W.UI.Fold.Apply()
end

test("r9 S6: no list row is cut by a hard edge on any page, folded or unfolded, at the top or scrolled", function()
	local w, c, W = scene()
	local UI = W.UI
	local bad, looked = {}, 0
	local function look(name)
		w:advance(1)
		for _, b in ipairs(check(c, name)) do bad[#bad + 1] = b end
		looked = looked + 1
		wheel(c, w, 3)
		for _, b in ipairs(check(c, name .. " scrolled")) do bad[#bad + 1] = b end
		wheel(c, w, 40)
		for _, b in ipairs(check(c, name .. " at the end")) do bad[#bad + 1] = b end
	end
	local function both(name, go)
		for _, wide in ipairs({ false, true }) do
			fold(W, wide)
			w:advance(1)
			go()
			w:advance(1)
			look(name .. (wide and " unfolded" or " folded"))
		end
	end
	UI.Toggle(true)
	w:advance(3)
	both("ride", function() UI.Show("home") end)
	both("confirm", function() UI.Show("confirm", "anita lift") end)
	-- (round 13, I18) the pay screen ('Waiting for Mia to open tra...' in a reviewer's shot 13)
	both("pay", function()
		W.ride = { id = "r13", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
			at = c.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides" }
		W.Fire("RIDE")
		w:advance(1)
		UI.Show("found")
	end)
	W.ride = nil
	W.Fire("RIDE")
	w:advance(1)
	both("trips", function() UI.Show("home") w:advance(1) UI.SelectTab("Trips") end)
	both("settings", function() UI.OpenSettings() end)
	both("help", function() UI.OpenHelp("settings") end)
	both("drive", function()
		if UI.HelpShown() then UI.CloseHelp() end
		UI.CloseSettings(true)
		w:advance(1)
		W.Char().wizard = true
		UI.SelectTab("Drive")
	end)
	both("raid", function() W.Drive.SetMode("raid") end)
	both("earnings", function() W.Drive.SetMode("sell") w:advance(1) W.Driver.ShowScreen("earnings") end)
	both("messages", function() W.Driver.ShowScreen("messages") end)
	for _, scr in ipairs({ "crew", "blocked", "raidpick" }) do
		both(scr, function() pcall(W.Driver.ShowScreen, scr) end)
	end
	ok(looked >= 24, "every page was looked at, folded and unfolded (" .. looked .. ")")
	eq(#bad, 0, "list rows cut by a hard edge (no soft fade there):\n  " .. table.concat(bad, "\n  "))
	eq(#w.errors, 0, "Lua errors (" .. table.concat(w.errors, "; ") .. ")")
end)

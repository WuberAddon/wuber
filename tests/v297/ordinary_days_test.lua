-- (2.9.9) What an ordinary player has on the screen is the same on every day of the year. In 2.9.0 to 2.9.6 a Christmas hat stood
-- in the middle of everybody's screen on 24 and 25 December, and it could not be moved.
-- An ordinary player: no mark, no ride, not driving, settings as they come. They log in around Christmas and on the other days
-- people play jokes on, once by the server's date (the PC's is an ordinary day) and once by the PC's alone (no server time).
-- What Wuber shows on the screen by itself after login, after a loading screen, in and after a fight and a minute later must be
-- what it shows on an ordinary day, and nothing of it may stand in the middle.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "ordinary days"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ORDINARY = { 2027, 3, 9 }
local DAYS = { { 2026, 10, 31 }, { 2027, 2, 14 }, { 2027, 4, 1 } }
for d = 20, 31 do DAYS[#DAYS + 1] = { 2026, 12, d } end
for d = 1, 6 do DAYS[#DAYS + 1] = { 2027, 1, d } end
local MIDDLE = 200 -- px round the middle of the screen where nothing may stand

local function label(day) return ("%d-%02d-%02d"):format(day[1], day[2], day[3]) end
local function shift(day) return os.time({ year = day[1], month = day[2], day = day[3], hour = 12 }) - H.EPOCH end

-- logs in on that day; by: "server" (the PC's clock says the ordinary day) or "pc" (the game gives no server time)
local function login(day, by)
	local w = T.newWorld({ seed = 298 })
	w.realShift = shift(day)
	if by == "server" then w.pcShift = shift(ORDINARY) - shift(day) end
	local theGames = {}
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "PRIEST", prepare = function(env)
		if by == "pc" then env.GetServerTime = nil end
		for _, f in ipairs({ env.UIParent:GetChildren() }) do theGames[f] = true end
	end })
	return w, c, theGames
end

-- the shown frames that hang on the screen itself and are not the game's own: each as a line of text, sorted
local function shown(c, theGames, tag)
	local UIParent, out = c.env.UIParent, {}
	local mx, my = UIParent:GetCenter()
	for _, f in ipairs({ UIParent:GetChildren() }) do
		if not theGames[f] and f:IsShown() then
			local at = { f:GetPoint(1) }
			local line = ("%s %s %.0f x %.0f, %s to %s %.0f %.0f"):format(f:GetObjectType(), f:GetName() or "(no name)", f:GetWidth(), f:GetHeight(),
				tostring(at[1]), tostring(at[3]), at[4] or 0, at[5] or 0)
			out[#out + 1] = line
			local x, y = f:GetCenter()
			if x and f:GetWidth() > 0 and f:GetHeight() > 0 and f:GetEffectiveAlpha() > 0 then
				local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
				ok(math.abs(x * k - mx) > MIDDLE or math.abs(y * k - my) > MIDDLE, tag .. ": in the middle of the screen: " .. line)
			end
		end
	end
	table.sort(out)
	return table.concat(out, "; ")
end

-- the five moments of one login: { name, what is shown }
local function moments(day, by)
	local w, c, theGames = login(day, by)
	local tag = label(day) .. " by the " .. (by == "pc" and "PC's date alone" or "server's date")
	eq(c.env.date("%Y-%m-%d"), label(by == "server" and ORDINARY or day), tag .. ": setup, the PC's date")
	if by == "server" then eq(os.date("%Y-%m-%d", c.env.GetServerTime()), label(day), tag .. ": setup, the server's date") end
	local out = {}
	local function look(name) out[#out + 1] = { name, shown(c, theGames, tag .. ", " .. name) } end
	w:advance(20) look("after login")
	c:fire("LOADING_SCREEN_ENABLED") c:fire("PLAYER_LEAVING_WORLD")
	w:advance(3)
	c:fire("LOADING_SCREEN_DISABLED") c:fire("PLAYER_ENTERING_WORLD", false, false)
	w:advance(5) look("after a loading screen")
	w:enterCombat(c) w:advance(5) look("in a fight")
	w:leaveCombat(c) w:advance(5) look("after a fight")
	w:advance(60) look("a minute later")
	T.clean(w)
	return out, tag
end

for _, by in ipairs({ "server", "pc" }) do
	test("ordinary days: nothing new on an ordinary player's screen on any day, by the " .. (by == "pc" and "PC's date alone" or "server's date"), function()
		local usual = moments(ORDINARY, by)
		for _, day in ipairs(DAYS) do
			local now, tag = moments(day, by)
			for i, m in ipairs(now) do eq(m[2], usual[i][2], tag .. ", " .. m[1] .. ": what Wuber shows") end
		end
	end)
end

test("ordinary days: the look itself sees a frame that hangs in the middle", function()
	local w, c, theGames = login(ORDINARY, "server")
	w:advance(20)
	eq(shown(c, theGames, "as it is"), "", "an ordinary player has nothing of Wuber's open by itself")
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(46, 46) f:SetScale(0.8) f:SetPoint("BOTTOM", c.env.UIParent, "CENTER", 0, 34)
	eq((pcall(shown, c, theGames, "with one more")), false, "found")
	T.clean(w)
end)

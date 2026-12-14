-- Stowaways sends nothing: a whole day of play leaves what goes out exactly as without it. With the code switch off nothing
-- registers, nothing is saved and no OnUpdate runs. No Stow file holds a secure template, a forbidden call, a frame script
-- that keeps running, or one of the words the design forbids.
-- lua tests/run.lua "stow silent"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local FILES = { "Stow\\Core.lua", "Stow\\Data.lua", "Stow\\Timetable.lua", "Stow\\Here.lua", "Stow\\List.lua",
	"Stow\\Games.lua", "UI\\Stow\\Card.lua", "UI\\Stow\\Stage.lua", "UI\\Stow\\List.lua" }

local function client(off)
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { spot = "Ratchet", prepare = function(_, cl)
		if off then
			cl.rewrite = function(addon, file, text)
				if addon == "Wuber" and file:gsub("/", "\\") == FILES[1] then
					local out, n = text:gsub("\nStow%.ENABLED = true", "\nStow.ENABLED = false", 1)
					assert(n == 1, "the switch line")
					return out
				end
				return text
			end
		end
	end })
	T.settle(w)
	return w, c
end

local function sent(w)
	local out = {}
	for _, m in ipairs(w.addonLog) do out[#out + 1] = tostring(m.prefix) .. " " .. tostring(m.text or m.msg) end
	return table.concat(out, "\n")
end

-- every spot of one day: look, watch, play, pick up
local function playDay(w, c)
	local S = c.W.Stow
	local day = S.Day(S.Now())
	local t = S.Spots(day, S.Side())
	local stop = S.Watch(function() for _, s in ipairs(t.slots) do S.Here(s) end end)
	for _, s in ipairs(t.slots) do
		local g = S.NewGame(S.BY_ID[s.creature].game, s.rarity, 5)
		g:press()
		g:tick(0.2)
		g:release()
		for i = 1, 4 do g:click(i) end -- direct-click: the game state machine's own click(rune), no frame
		S.PickUp(s, day, { seconds = 5, clean = true })
		S.Visible(t, s.from)
		w:advance(3)
	end
	stop()
	return S
end

test("stow silent: a whole day of play sends nothing", function()
	local w, c = client()
	local before = #w.addonLog
	local S = c.W.Stow
	local day = S.Day(S.Now())
	for _, s in ipairs(S.Spots(day, S.Side()).slots) do
		S.Here(s)
		S.PickUp(s, day, { seconds = 5, clean = true })
	end
	eq((S.Count()), 8, "the day's eight")
	eq(#w.addonLog, before, "picking up sends nothing")
	-- the same minutes with and without the play: what Wuber sends by itself is the same
	local w1, c1 = client()
	local w2 = client()
	playDay(w1, c1)
	w2:advance(19 * 3)
	eq(sent(w1), sent(w2), "nothing more went out")
	eq(#w1.errors, 0, "no Lua errors: " .. table.concat(w1.errors, "; "))
	T.clean(w)
	T.clean(w1)
	T.clean(w2)
end)

test("stow silent: with the switch off nothing registers, nothing is saved, no OnUpdate runs", function()
	local w, c = client(true)
	local W = c.W
	eq(W.Stow, nil, "no W.Stow")
	local S = W.Mod("Stow.Core")
	for _, name in ipairs({ "Day", "Spots", "Here", "Watch", "PickUp", "NewGame", "CREATURES", "POOL" }) do eq(S[name], nil, "nothing built: " .. name) end
	local missing = table.concat(W.MissingParts(), ",")
	eq(missing, "", "the switch is not a missing file")
	eq(W.db.stow, nil, "no saved key")
	eq(W.db.stowOff, nil)
	eq(W.db.stowEasy, nil)
	eq(W.Char().stow, nil)
	c:fire("ZONE_CHANGED")
	w:advance(10)
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("stow silent: the Settings switch and the error budget", function()
	local w, c = client()
	local S = c.W.Stow
	eq(S.IsOn(), true, "on by default")
	S.SetOn(false)
	eq(S.IsOn(), false)
	eq(c.W.db.stowOff, true, "saved")
	local n = 0
	S.Watch(function() n = n + 1 end)
	eq(n, 0, "off: nobody watches")
	S.SetOn(true)
	eq(c.W.db.stowOff, nil)
	S.SetEasy(true)
	eq(S.Easy(), true)
	S.SetEasy(false)
	eq(c.W.db.stowEasy, nil)
	local reported = c.W.Error
	c.W.Error = function() end
	for _ = 1, 3 do S.Safe("test", function() error("boom") end) end
	c.W.Error = reported
	eq(S.State(), "broken", "three errors: off for the session")
	eq(S.IsOn(), false)
	eq(S.Safe("test", function() end), false, "nothing runs")
	eq(c.W.db.stowOff, nil, "never saved")
	c.W.lastError = nil
	w.errors = {}
	T.clean(w)
end)

local function code(src) -- without the comments
	return (src:gsub("%-%-[^\n]*", ""))
end

test("stow silent: the Stow files hold no secure template, no forbidden call, no send and no running frame script", function()
	local list = dofile(T.dir .. "/../tools/forbidden.lua")
	for _, file in ipairs(FILES) do
		local src = T.readFile(T.dir .. "/../Wuber/" .. file:gsub("\\", "/"))
		ok(src, file)
		local body = code(src or "")
		-- (the game page's one frame script runs only while a game or the payoff is on screen; tests/ui/stow/stage_test.lua
		-- holds it to that)
		if file:gsub("/", "\\") == "UI\\Stow\\Stage.lua" then body = body:gsub("OnUpdate", "") end
		for _, word in ipairs({ "Secure", "OnUpdate", "SendChatMessage", "SendAddonMessage", "NetKind", "W%.Net[%.:]", "RunMacro", "InteractUnit", "TargetUnit", "math%.random" }) do
			ok(not body:find(word), file .. ": " .. word)
		end
		for _, f in ipairs(list.list or list) do
			ok(not body:find("%f[%w_]" .. f.name:gsub("%.", "%%.") .. "%f[^%w_]"), file .. ": forbidden " .. f.name)
		end
	end
end)

test("stow silent: the English lines never say catch, trainer, evolve, shiny or a dex", function()
	for _, file in ipairs(FILES) do
		local body = code(T.readFile(T.dir .. "/../Wuber/" .. file:gsub("\\", "/")) or "")
		for line in body:gmatch("\"([^\n]-)\"") do
			for word in line:lower():gmatch("%a+") do
				ok(not (word:find("^catch") or word:find("^caught") or word:find("^trainer") or word:find("^evolv") or word == "shiny"
					or (word:find("dex$") and word ~= "index")), file .. ": " .. line)
			end
		end
	end
end)

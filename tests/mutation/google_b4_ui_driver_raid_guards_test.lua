-- Mutation guard tests for Wuber/UI/Driver/Raid.lua (Batch 4).
-- Each test guards one or more unprotected lines against player-visible promises.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses

local SPOT = "Undercity"
local NAMES = {
	"Dan Rider", "Gus Hill", "Ivy Moss", "Jo King", "Kim Lane",
	"Lou Park", "Max Reed", "Ned Cole", "Ora Shaw", "Pat Bell",
}

local function setupRaidUI(opts)
	opts = opts or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = SPOT })
	w:advance(15)
	local W, DR = a.W, a.W.Drive
	DR.Shards = function() return 10 end
	local sidePane
	local origSidePane = W.Driver.SidePane
	W.Driver.SidePane = function(holder)
		local p = origSidePane(holder)
		sidePane = p
		return p
	end
	if opts.wide then
		a.wide = true
		W.db.coach = true
		if W.UI.WindowWide then W.UI.WindowWide(true) end
	elseif W.UI.WindowWide then
		W.UI.WindowWide(false)
	end
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	DR.SetMode("raid")
	w:advance(2)
	DR.Role = function() return "driver" end
	DR.IsOpen = function() return opts.open ~= false end
	DR.RaidOn = function() return opts.raidOn ~= false end
	DR.CanRunRaid = function() return true end
	if opts.queue then
		DR.RaidQueue = function()
			local q = {}
			for i = 1, opts.queue do
				q[i] = { name = NAMES[i] or ("Raider " .. i), asked = a.env.GetTime() - 10 * i, state = "queued", tries = 0 }
			end
			return q
		end
	end
	if opts.notHere then
		DR.NotHere = function() return opts.notHere end
	end
	W.Driver.RefreshNow()
	w:advance(1)
	return w, a, W, DR, function() return sidePane end
end

-- guards Wuber/UI/Driver/Raid.lua:105 (local name = nil: + button loses target name and fails to queue)
-- guards Wuber/UI/Driver/Raid.lua:112 (drop statement: + button queues without confirming toast)
test("mutation b4 ui driver raid: clicking + on a Not here row queues that raider and toasts confirmation", function()
	local w, a, W, DR = setupRaidUI({
		queue = 0,
		notHere = { { name = "Fay Storm", class = "PRIEST", zone = "Orgrimmar" } },
	})
	local added
	DR.RaidAdd = function(name)
		added = name
		return true
	end
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(text, kind, ...)
		toasts[#toasts + 1] = { text = tostring(text), kind = kind }
		return origToast(text, kind, ...)
	end
	a:clickText("^Not here", { pattern = true })
	w:advance(1)
	ok(P.beside(a, "Fay", "+"), "+ button is visible")
	a:clickOn((P.beside(a, "Fay", "+")))
	w:advance(1)
	eq(added, "Fay Storm", "RaidAdd was called with the row's raider name")
	local sawInfo = false
	for _, t in ipairs(toasts) do
		if t.text:find("is in the queue", 1, true) and t.kind == "info" then sawInfo = true end
	end
	ok(sawInfo, "info toast confirms raider is in the queue")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Raid.lua:109 (cmp ==->~=: failed RaidAdd shows success toast instead of warning)
test("mutation b4 ui driver raid: clicking + when RaidAdd rejects shows the warning reason", function()
	local w, a, W, DR = setupRaidUI({
		queue = 0,
		notHere = { { name = "Fay Storm", class = "PRIEST", zone = "Orgrimmar" } },
	})
	DR.RaidAdd = function() return false, "Already in queue" end
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(text, kind, ...)
		toasts[#toasts + 1] = { text = tostring(text), kind = kind }
		return origToast(text, kind, ...)
	end
	a:clickText("^Not here", { pattern = true })
	w:advance(1)
	a:clickOn((P.beside(a, "Fay", "+")))
	w:advance(1)
	local sawWarn, sawInfo = false, false
	for _, t in ipairs(toasts) do
		if t.text:find("Already in queue", 1, true) and t.kind == "warn" then sawWarn = true end
		if t.text:find("is in the queue", 1, true) then sawInfo = true end
	end
	ok(sawWarn, "warning toast shows RaidAdd rejection reason")
	ok(not sawInfo, "does not claim raider was queued")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Raid.lua:110 (swap or->and: failed RaidAdd without reason drops fallback text)
test("mutation b4 ui driver raid: clicking + when RaidAdd rejects without reason falls back to Couldn't add", function()
	local w, a, W, DR = setupRaidUI({
		queue = 0,
		notHere = { { name = "Fay Storm", class = "PRIEST", zone = "Orgrimmar" } },
	})
	DR.RaidAdd = function() return false end
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(text, kind, ...)
		toasts[#toasts + 1] = { text = tostring(text), kind = kind }
		return origToast(text, kind, ...)
	end
	a:clickText("^Not here", { pattern = true })
	w:advance(1)
	a:clickOn((P.beside(a, "Fay", "+")))
	w:advance(1)
	local sawFallback = false
	for _, t in ipairs(toasts) do
		if t.text:find("Couldn't add ", 1, true) and t.kind == "warn" then sawFallback = true end
	end
	ok(sawFallback, "fallback warning toast is shown")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Raid.lua:45 (swap and->or: malformed RaidWarlocks entry crashes RaidSummoners)
test("mutation b4 ui driver raid: RaidSummoners ignores malformed RaidWarlocks entries", function()
	local w, a, W, DR = setupRaidUI({ queue = 0 })
	DR.RaidWarlocks = function()
		return {
			"not-a-table",
			{ name = "Missing Key" },
			{ key = "cal lock", name = "Cal Lock", shards = 6 },
		}
	end
	DR.Summoners = function() return { "cal lock" } end
	local sums = W.Driver.RaidSummoners()
	eq(#sums, 1, "one valid summoner returned")
	eq(sums[1].shards, 6, "valid warlock metadata preserved")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Raid.lua:53 (if cond negated: Summoners list skips valid keys or crashes on nil)
test("mutation b4 ui driver raid: RaidSummoners skips blank entries and returns chosen summoners", function()
	local w, a, W, DR = setupRaidUI({ queue = 0 })
	DR.RaidWarlocks = function() return { { key = "cal lock", name = "Cal Lock", shards = 4 } } end
	DR.Summoners = function() return { "", "cal lock" } end
	local sums = W.Driver.RaidSummoners()
	eq(#sums, 1, "blank entry skipped and valid summoner kept")
	eq(sums[1].key, "cal lock", "chosen summoner key matches")
	T.clean(w)
end)

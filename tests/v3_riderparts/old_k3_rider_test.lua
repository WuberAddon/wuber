-- Cases taken out of tests/locale/k3_rider_test.lua when version 3 was split up: they look at the screens of the part "riderparts" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local KEYS = {
	-- Booking: one sentence for the boat and one for the zeppelin
	"The zeppelin costs nothing, about %s slower", "The zeppelin costs nothing, %s slower", "The boat costs nothing, about %s slower",
	"The boat costs nothing, %s slower", "The zeppelin costs nothing", "The boat costs nothing", "The zeppelin wins", "The boat wins",
	"Fly + zeppelin", "Fly + boat", "Flying is %s cheaper", "Summon wins by %s",
	"%s to %s. Flying there takes a zeppelin on the way.", "%s to %s. Flying there takes a boat on the way.",
	-- Wrapped: a month that has no name is a whole sentence, a taken sum has its own meaning
	"Your %s in Azeroth", "Your month in Azeroth", "%s in short", "Month in short", "gold the driver took: %s taken", "%s summon", "%s summons",
	-- Confirm and Cards: the state "Open" of a driver is not the word "Open" of an opening hour
	"driver state: Open",
	-- the load-time words
	"Open now", "Heard in chat", "Kalimdor", "Eastern Kingdoms", "A bounty is a wish, not a payment. You still pay the driver's fare.",
	"Sort: Price", "Whisper", "Their group is full right now.",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

-- opts: german = true (on from the first file), saved = true (German taken off the gate: English at load, the saved
-- test switch turns German on)
local function client(w, opts)
	opts = opts or {}
	local o = { spot = "Orgrimmar", class = "MAGE", money = 100000, allowMissing = not T.HAVE_UI }
	if opts.german or opts.saved then
		local extra = packSource()
		o.locale = "deDE"
		o.languageOn = opts.german or nil
		o.languageOff = (not opts.german) and "deDE" or nil
		o.saved = opts.saved and { Wuber = { languageTest = true } } or nil
		o.prepare = function(env) env.GetLocale = function() return "deDE" end end
		o.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end
	end
	local r = w:addClient(T.TESTCHAR, o)
	T.settle(w)
	return r
end

-- the same call on an English client and on a German one
local function bothWays(fn, german)
	local w = T.newWorld()
	local r = client(w, { german = german })
	local out = fn(r.W)
	T.clean(w)
	return out
end

test("locale k3 rider: Booking's verdicts are one sentence for the boat and one for the zeppelin", function()
	local cases = {
		{ { timeSaved = 420, flyAbout = true, crossing = "zeppelin", flightCost = 0, fare = 5000 }, -5000, "The zeppelin costs nothing, about 7 min slower" },
		{ { timeSaved = 420, crossing = "zeppelin", flightCost = 0, fare = 5000 }, -5000, "The zeppelin costs nothing, 7 min slower" },
		{ { timeSaved = 420, flyAbout = true, crossing = "boat", flightCost = 0, fare = 5000 }, -5000, "The boat costs nothing, about 7 min slower" },
		{ { timeSaved = 420, crossing = "boat", flightCost = 0, fare = 5000 }, -5000, "The boat costs nothing, 7 min slower" },
		{ { timeSaved = 0, crossing = "zeppelin", flightCost = 0, fare = 5000 }, -5000, "The zeppelin costs nothing" },
		{ { timeSaved = 0, crossing = "boat", flightCost = 0, fare = 5000 }, -5000, "The boat costs nothing" },
		{ { timeSaved = 0, crossing = "zeppelin", flightCost = 0, fare = 0 }, -5000, "The zeppelin wins" },
		{ { timeSaved = 0, crossing = "boat", flightCost = 0, fare = 0 }, -5000, "The boat wins" },
	}
	for _, c in ipairs(cases) do
		local run = function(W) return W.Mod("UI.Rider.Booking").Verdict(c[1], c[2]) end
		eq(bothWays(run, false), c[3], "English: " .. c[3])
		eq(bothWays(run, true), "[de] " .. c[3], "German: " .. c[3])
	end
end)

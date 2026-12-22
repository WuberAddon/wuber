-- Cases taken out of tests/locale/k3_rider_test.lua when version 3 was split up: they look at the screens of the part "recap" and nothing else,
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

local RECAP = { rides = 4, places = 1, saved = 120, about = true, flightSaved = 100, driver = { rides = 2, gold = 1234 } }

test("locale k3 rider: Wrapped's month with no name, and what a driver took, are their own sentences", function()
	local function slides(W, name)
		local rc = {}
		for k, v in pairs(RECAP) do rc[k] = v end
		rc.name = name
		local out = {}
		for _, s in ipairs(W.Mod("UI.Rider.Wrapped").Slides(rc)) do
			out[#out + 1] = s.kicker
			out[#out + 1] = s.big
			for _, l in ipairs(s.lines or {}) do out[#out + 1] = l end
		end
		return "|" .. table.concat(out, "|") .. "|"
	end
	local en = bothWays(function(W) return slides(W, nil) end, false)
	local de = bothWays(function(W) return slides(W, nil) end, true)
	ok(en:find("|Your month in Azeroth|4 summons|", 1, true), "English: the month without a name (" .. en .. ")")
	ok(de:find("|[de] Your month in Azeroth|[de] 4 summons|", 1, true), "German: the month without a name (" .. de .. ")")
	ok(en:find("|Month in short|", 1, true), "English: the summary head without a name")
	ok(de:find("|[de] Month in short|", 1, true), "German: the summary head without a name")
	local money = bothWays(function(W) return W.Money(1234) end, false)
	ok(en:find("|" .. money .. " taken|", 1, true), "English: the sum the driver took (" .. en .. ")")
	ok(de:find("|[de] gold the driver took: " .. money .. " taken|", 1, true), "German: the sum the driver took (" .. de .. ")")
	local en2 = bothWays(function(W) return slides(W, "May") end, false)
	local de2 = bothWays(function(W) return slides(W, "May") end, true)
	ok(en2:find("|Your May in Azeroth|", 1, true) and en2:find("|May in short|", 1, true), "English: a named month (" .. en2 .. ")")
	ok(de2:find("|[de] Your May in Azeroth|", 1, true) and de2:find("|[de] May in short|", 1, true), "German: a named month (" .. de2 .. ")")
end)

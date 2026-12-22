-- Version 3: a redraw of the Drive tab that has nothing new asks the game next to nothing about UI.Driver.Build's parts, and after any
-- change (words, width, theme, size of the words, the mark in the header) every part is as tall as its words. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local CC = dofile(T.dir .. "/lib/callcount.lua")

local PARTS = { "openHeader", "goalBar", "tenMore", "firstShift", "pioneerRace" }
local function console()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	local say = { asking = 3, copper = 20000, done = 2, count = 317 }
	DR.IsOpen = function() return true end
	DR.IsPaused = function() return false end
	DR.AutoPauseReason = function() return say.crew and "crew" or nil end
	DR.CrewOnCall = function() return false end
	DR.BusySoon = function() return say.busy or 12 end
	DR.ShiftSummary = function() return { copper = say.copper } end
	DR.FirstShiftTicks = function()
		local out = {}
		for i, l in ipairs({ "Crew", "Price and place", "Open", "First rider", "First fare" }) do out[i] = { id = l, label = say.label and i == 5 and say.label or l, done = i <= say.done } end
		return out
	end
	DR.Stats = function() return { rides = 40, copper = 0, tips = 0 }, { rides = 0, copper = 0, tips = 0 } end
	DR.RankInfo = function() return { n = say.count } end
	W.PIONEER_LEFT, W.PIONEER_PLACES, W.IsPioneer = 82, 100, function() return false end
	W.BusyZones.Summary = function() return { riders = say.asking, asking = say.asking, checking = 0, zones = {} } end
	W.CommunityInvite = function() return 1 end -- (something waits for the driver: the first shift is a card of its own)
	W.Char().goal, W.Char().pioneerRaceHidden = 50000, false
	W.UI.WindowWide(false)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	for _ = 1, 3 do
		D.RefreshNow()
		w:advance(1)
	end
	return w, a, W, D, say
end

-- the calls a redraw makes for these parts: those that come from this file's drawing (the mark in the header is UI.Driver.Reach's)
local ASKED = { "IsShown", "IsVisible", "GetWidth", "GetHeight", "GetStringHeight", "GetNumLines", "GetNumPoints", "GetPoint", "GetParent", "GetText" }
local WRITTEN = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetAlpha", "SetText", "SetTextColor",
	"SetVertexColor", "SetTexture", "SetTexCoord", "SetFont", "SetWordWrap", "SetMaxLines" }
local function fromBuild()
	for level = 3, 14 do
		local at = debug.getinfo(level, "S")
		if not at then return false end
		local file = at.short_src:match("Driver[/\\](%w+)%.lua")
		if file then return file == "Build" end
	end
	return false
end
test("v3 drive parts redraw: nothing new: no part is written, and only asked whether it shows", function()
	local w, _, _, D = console()
	local v, on, asked, written = D.ui.console, false, {}, {}
	for _, name in ipairs(PARTS) do ok(v[name] and v[name]:IsVisible(), name .. " shows") end
	for _, x in ipairs(CC.collect(v)) do
		for into, names in pairs({ [asked] = ASKED, [written] = WRITTEN }) do
			for _, m in ipairs(names) do
				local real = x[m]
				if type(real) == "function" then
					x[m] = function(...)
						if on and fromBuild() then into[#into + 1] = m end
						return real(...)
					end
				end
			end
		end
	end
	on = true
	D.RefreshNow()
	on = false
	eq(table.concat(written, " "), "", "written")
	-- (one for each part, and four for the waiting room, its line about closing and the old empty card)
	ok(#asked > 0 and #asked <= #PARTS + 4, #asked .. " questions: " .. table.concat(asked, " "))
	T.clean(w)
end)

test("v3 drive parts redraw: after each change every part is as tall as its words, and the next one stands under it", function()
	local w, _, W, D, say = console()
	local Th, v = W.Theme, D.ui.console
	local function right(what)
		D.RefreshNow()
		w:advance(0.5)
		D.RefreshNow()
		for _, name in ipairs(PARTS) do
			local part = v[name]
			ok(part:IsVisible(), what .. ": " .. name .. " shows")
			local tall = part:GetHeight()
			Th.textEpoch = Th.textEpoch + 1 -- (everything measured is asked again)
			ok(math.abs(Th.FitPart(part, part:GetWidth()) - tall) < 0.6, ("%s: %s is %.1f tall, its words need %.1f"):format(what, name, tall, Th.FitPart(part, part:GetWidth())))
		end
		ok(v.openHeader:GetBottom() >= v.tenMore:GetTop(), what .. ": ten more stands under the header")
	end
	right("as it opens")
	say.asking = 0
	right("the header's second line goes")
	say.asking = 27
	right("and comes back")
	say.crew = true
	right("the crew is short: two buttons")
	say.crew = nil
	W.Char().price = 1254567
	right("a long price")
	say.copper, say.count = 60000, 318
	right("the goal is reached")
	say.done, say.label = 4, "First fare, a much longer line than the others of this list, so that it needs two lines of the card"
	right("a tick with a longer line")
	say.label = nil
	right("and a short one")
	D.StartTenMore()
	right("the ten minutes run")
	v.openHeader.markShift = 10
	right("a mark before the header")
	v.openHeader.markShift = nil
	for _, id in ipairs({ "daylight", "classic" }) do
		Th.SetTheme(id)
		right("theme " .. id)
	end
	W.UI.WindowWide(true)
	w:advance(1)
	right("the wide window")
	T.clean(w)
end)

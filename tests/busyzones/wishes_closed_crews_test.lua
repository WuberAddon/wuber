-- Riders' wishes and a closed crew (2.6.5 step 05a). (3.0.0) A driver who is not open gets no notice of them, with a full crew in the group
-- or not: the Drive tab says "2 riders want Gadgetzan" and its mark and the minimap's gold dot show it (tests/busyzones/riders_looking_test.lua,
-- where_to_drive_test.lua).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LOCK = "Mia Warlock"
local C1, C2 = "Bea Helper", "Cal Helper"
local R1, R2, R3, R4 = "Dan Rider", "Eva Rider", "Fay Rider", "Gus Rider"
local R5, R6, R7, R8 = "Hal Rider", "Ivy Rider", "Jay Rider", "Kay Rider"
local SPOT = "Undercity"

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

-- every notice that comes up while the wishes are heard
local function noticesOf(client)
	local seen = {}
	local origToast = client.W.UI.Toast
	client.W.UI.Toast = function(text, kind, ...)
		local t = origToast(text, kind, ...)
		if t then seen[#seen + 1] = tostring(kind) .. ": " .. tostring(text) end
		return t
	end
	return seen
end

local function makeWorld(opts)
	opts = opts or {}
	local w = T.newWorld()
	local class = opts.class or "WARLOCK"
	local captain = opts.captain or ""
	local crew = opts.crew or {
		{ name = C1, role = "helper", app = false },
		{ name = C2, role = "helper", app = false },
	}
	local chars = {
		[key(LOCK)] = { captain = captain, wizard = true, crew = crew, mode = opts.mode or "sell" },
	}
	local d = w:addClient(LOCK, {
		spot = SPOT,
		class = class,
		crewRule = true,
		saved = { Wuber = { chars = chars } },
	})
	d.crewRule = true
	w:addBot(C1, { spot = SPOT, class = "MAGE" })
	w:addBot(C2, { spot = SPOT, class = "PRIEST" })
	for _, r in ipairs({ R1, R2, R3, R4, R5, R6, R7, R8 }) do
		w:addBot(r, { spot = "Orgrimmar", class = "WARRIOR" })
	end
	T.settle(w)
	if opts.grouped ~= false then
		if opts.shortGroup then
			w:group({ LOCK, C1 })
		else
			w:group({ LOCK, C1, C2 })
		end
	end
	w:advance(2)
	return w, d, noticesOf(d)
end

local function pinWish(w, riderName, place, copper)
	w:inject(riderName, string.format("W~1~%s~%d~H~30", place, copper or 6000), "CHANNEL")
end

test("wishes closed crews: no notice comes up, however many riders and places, with a full crew in the group or not; the Drive tab says it", function()
	for _, grouped in ipairs({ true, false }) do
		local w, d, notices = makeWorld({ grouped = grouped })
		eq(d.W.Drive.IsOpen(), false, "the Warlock is closed")
		eq(d.W.Drive.CrewShort(), not grouped, "the crew")
		for _, wish in ipairs({ { R1, "Gadgetzan" }, { R2, "Gadgetzan" }, { R3, "Booty Bay" }, { R4, "Booty Bay" }, { R5, "Everlook" }, { R6, "Everlook" } }) do
			pinWish(w, wish[1], wish[2])
			w:advance(20)
		end
		eq(#d.W.Bounty.Demand(), 3, "three places are heard")
		w:advance(3700)
		pinWish(w, R7, "Ratchet")
		pinWish(w, R8, "Ratchet")
		w:advance(20)
		eq(#notices, 0, "no notice: " .. tostring(notices[1]))
		ok(d.env.WuberMinimapButton.wantedDot:IsShown(), "the minimap's gold dot shows")
		d.W.db.coach = true
		T.openDrive(d)
		d.W.UI.ShowDrive("console")
		w:advance(2)
		d.W.Driver.RefreshNow()
		ok(table.concat(d:visibleTexts(), "\n"):find("2 riders want Ratchet", 1, true), "the Drive tab names the place")
		eq(d.W.Drive.IsOpen(), false, "and the shift is as it was")
		T.clean(w)
	end
end)

test("wishes closed crews: a notice's frame used again has the tooltip of the new notice", function()
	local w, d = makeWorld()
	local S, UI = T.H.state, d.W.UI
	local t1 = UI.Toast("The shift goes on", "news")
	t1.tip = "Click to open your driver console."
	S[t1].scripts.OnEnter(t1)
	local card = d.env.WuberTip
	ok(card and card:IsShown(), "the tip shows")
	eq(card.lines[1].words, "Click to open your driver console.", "its own words")
	S[t1].scripts.OnLeave(t1)
	w:advance(10)
	local t2 = UI.Toast("Mia is online", "favonline", function() end)
	eq(t2, t1, "the frame is used again")
	S[t2].scripts.OnEnter(t2)
	ok(card:IsShown(), "the tip shows on it")
	eq(card.lines[1].words, "Click to see this driver and book a ride.", "with the new notice's words")
	S[t2].scripts.OnLeave(t2)
	T.clean(w)
end)

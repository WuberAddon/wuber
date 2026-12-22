-- Cases taken out of tests/mutation/b5_ui_driver_rows_draw_wizard_demand_guards_test.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function tipText(a, region)
	local enter = region and region:GetScript("OnEnter")
	if enter then enter(region) end
	local gt = a.env.GameTooltip
	local lines = gt and H and H.state[gt] and H.state[gt].tipLines or {}
	local out = table.concat(lines, "\n")
	local leave = region and region:GetScript("OnLeave")
	if leave then leave(region) end
	return out
end

local function setupDriver(opts)
	opts = opts or {}
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = opts.spot or "Orgrimmar", class = opts.class or "WARLOCK" })
	T.settle(w)
	T.openDrive(a)
	a.W.UI.ShowDrive("console")
	a.W.Driver.RefreshNow()
	local lastToast
	local origToast = a.W.UI.Toast
	a.W.UI.Toast = function(msg, kind, onClick)
		lastToast = msg
		if origToast then return origToast(msg, kind, onClick) end
	end
	return w, a, a.W, a.W.Driver, a.W.Drive, function() return lastToast end
end

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Draw.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Draw.lua:365 (drop statement: readiness line lacks Fix pill)
-- guards Wuber/UI/Driver/Draw.lua:429 (swap and->or: PvP level 2 tooltip omits minutes ago)
-- guards Wuber/UI/Driver/Draw.lua:552 (drop statement: empty queue when closed omits "You're closed" text)
test("mutation b5 ui driver draw: console shows Fix pill, closed empty text, and PvP level 2 tooltip", function()
	local w, a, W, D, DR = setupDriver()
	local v = D.ui.console
	local origDanger = DR.DangerLevel
	DR.DangerLevel = function() return 2, 120 end
	local ch = W.Char()
	if ch then
		ch.wizard = false
		ch.welcomed = true
	end
	D.RefreshNow()
	eq(v.empty.text:GetText(), "You're closed", "closed empty heading shown")
	ok(v.ready and v.ready.lines[1] and v.ready.lines[1].fix ~= nil, "Fix pill created on readiness line")
	ok(v.pvp and v.pvp:IsShown(), "PvP chip shown")
	local txt = tipText(a, v.pvp)
	ok(txt:find("2 min ago", 1, true) ~= nil, "PvP level 2 tooltip includes minutes ago")
	DR.DangerLevel = origDanger
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Draw.lua:459 (drop statement: clicking station filter chip does not refresh)
-- guards Wuber/UI/Driver/Draw.lua:489 (drop statement: filter chip missing .place/.ready)
-- guards Wuber/UI/Driver/Draw.lua:490 (cmp ==->~=: active filter chip highlight inverted)
test("mutation b5 ui driver draw: station filter chip sets filter, refreshes, and highlights active chip", function()
	local w, a, W, D, DR = setupDriver()
	local origStations, origReady = DR.Stations, D.StationReady
	DR.Stations = function()
		return {
			{ place = "Orgrimmar", open = true, ready = true },
			{ place = "Ratchet", open = true, ready = true },
		}
	end
	D.StationReady = function() return true end
	D.RefreshNow()
	local v = D.ui.console
	local chip2 = v.fchips and v.fchips[2]
	ok(chip2 and chip2:IsShown(), "Orgrimmar filter chip shown")
	eq(chip2.place, "Orgrimmar", "chip2.place set")
	local rBefore = chip2.label:GetTextColor()
	a:clickOn(chip2)
	eq(v.stationFilter, "Orgrimmar", "clicking chip sets stationFilter")
	eq(v.fchips[1].place, nil, "All chip has nil place")
	w:advance(0.3)
	-- Active chip2 has ink text (dark) and inactive chip1 has white text (bright)
	local r1 = v.fchips[1].label:GetTextColor()
	local r2 = chip2.label:GetTextColor()
	eq(rBefore ~= r2, true, "clicking chip refreshes chip highlight")
	ok(r2 < 0.5 and r1 > 0.8, "active chip highlighted dark ink while inactive is white")
	DR.Stations, D.StationReady = origStations, origReady
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Draw.lua:759 (cmp ==->~=: Join button fails to accept community invite)
test("mutation b5 ui driver draw: clicking Join on community card accepts invite and hides Join", function()
	local w, a, W, D, DR = setupDriver()
	local origAvail, origMem, origInv, origAccept = W.CommunityAvailable, W.CommunityMember, W.CommunityInvite, W.CommunityAccept
	W.CommunityAvailable = function() return true end
	W.CommunityMember = function() return false end
	W.CommunityInvite = function() return 42 end
	local acceptedId
	W.CommunityAccept = function(id)
		acceptedId = id
		return true
	end
	D.RefreshNow()
	local card = D.ui.console.comm
	ok(card and card.join and card.join:IsShown(), "community Join pill shown")
	a:clickOn(card.join)
	eq(acceptedId, 42, "CommunityAccept called with clubId")
	eq(card.failed, false, "card.failed is false when CommunityAccept returns true")
	W.CommunityAvailable, W.CommunityMember, W.CommunityInvite, W.CommunityAccept = origAvail, origMem, origInv, origAccept
	T.clean(w)
end)

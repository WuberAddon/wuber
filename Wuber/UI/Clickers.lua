-- Module: UI.Clickers
-- Purpose: what the people who click the portal get beside the crew page: their suggested share so far, in a band under the game's
--   trade window; and the count of their clicks.
--   (Until 2.9 there was a board of strangers looking for clickers here too. Version 3 has none.)
-- API: UI.ClickerNotes (ShareLine, ShareBand)
-- Internals: shareLine, showShare, wireShare, countClick
-- Uses: UI.Kit
-- Later: (none)
-- Events: On TRADE_SHOW, Listen DRIVE_CUT, On TRADE_CLOSED (the share), Listen DRIVE_RITUAL (the count);
--   fires (none)
-- Standalone: no
-- Test: tests/clickers/i_stay_and_click_test.lua, tests/taxi260/b_share_test.lua, tests/clickers/i_click_count_test.lua
-- From: new in Wuber 2.5.0
--
local _, W = ...
local Mod = W.Module("UI.Clickers", { "UI.Kit" })
local T = W.Theme
local UI = W.UI
local L = W.L

local Notes = {}
UI.ClickerNotes = Notes

---------------------------------------------------------------------------
-- (2.6.0) A trade with a crew member during a shift: in the captain's window, a band under the game's trade window with
-- that member's suggested share so far (Drive.Cut, read only; redrawn when the tallies change). Only the captain: the
-- split rule is the captain's setting (a member's own window may hold another one). Only words: Wuber never puts gold in
-- a trade. Nothing shows for anyone outside the crew, with no share, in a raid, or while this player has a ride to pay
-- (the rider's pay strip hangs in the same place).
---------------------------------------------------------------------------

local PAY_STATES = { arrived = true, paying = true }

local function shareLine()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.Cut) ~= "function" or type(DR.IsCrewKey) ~= "function" then return nil end
	if type(DR.IsCaptain) ~= "function" or DR.IsCaptain() ~= true then return nil end
	if type(DR.Mode) == "function" and DR.Mode() == "raid" then return nil end
	local ride = W.ride
	if type(ride) == "table" and PAY_STATES[ride.state] and not ride.paid then return nil end
	local name = W.Str(W.UnitName and W.UnitName("NPC"))
	local partner = name and W.Key(name)
	if not partner or partner == W.myKey or not DR.IsCrewKey(partner) then return nil end
	local rows = DR.Cut()
	if type(rows) ~= "table" then return nil end
	for _, r in ipairs(rows) do
		if r.key == partner and (tonumber(r.share) or 0) > 0 then
			return W.Lf("Wuber: suggested share for %s so far: %s", W.ShowName(name, "driver", "full"), W.Money(r.share))
		end
	end
	return nil
end

-- The band's words for the open trade, or nil (any error inside: nil).
function Notes.ShareLine()
	local okLine, line = pcall(shareLine)
	if okLine and type(line) == "string" then return line end
	return nil
end

-- The band under the game's trade window (see above): Notes.ShareLine() are its words.
local BAND = { w = 330, x = 12, y = 7, gap = 8 }
local shareBand
local function showShare()
	local tf = TradeFrame
	if type(tf) ~= "table" or type(tf.IsShown) ~= "function" or W.Plain(tf:IsShown()) ~= true then return end
	local line = Notes.ShareLine()
	if not line then
		if shareBand then shareBand:Hide() end
		return
	end
	if not shareBand then
		local b = CreateFrame("Frame", nil, tf)
		b:SetPoint("TOP", tf, "BOTTOM", 0, -BAND.gap)
		b:SetFrameStrata("DIALOG")
		T.Surface(b, "float")
		b.text = T.Text(b, "sub", "fare", "CENTER", "medium")
		b.text:SetPoint("TOP", b, "TOP", 0, -BAND.y)
		shareBand = b
	end
	shareBand.text:SetText(line)
	shareBand:SetSize(BAND.w, T.FitPart(shareBand.text, BAND.w - 2 * BAND.x) + 2 * BAND.y)
	shareBand:Show()
end
Notes.ShareBand = function() return shareBand end

local function wireShare()
	W.On("TRADE_SHOW", function()
		W.After(0.15, function() W.Safe("crew share", showShare) end)
	end)
	-- the tallies changed (a payment came in) while the trade is open: the "so far" follows
	W.Listen("DRIVE_CUT", function()
		if shareBand and shareBand:IsShown() then W.Safe("crew share", showShare) end
	end)
	W.On("TRADE_CLOSED", function()
		if shareBand then shareBand:Hide() end
	end)
end

---------------------------------------------------------------------------
-- How many portals this character has clicked (W.AddClick: the total and its medals)
---------------------------------------------------------------------------

-- DRIVE_RITUAL "h": a click on the portal during a rider's summon, as every window of the crew hears it. Mine (never my own cast)
-- counts, once per summon; the last 200 summons are remembered. Nothing is sent for it.
local seen, order = {}, {}
local function countClick(phase, data)
	if phase ~= "h" or type(data) ~= "table" or not W.myKey then return end
	if data.helper ~= W.myKey or data.caster == W.myKey then return end
	local ride = data.ride and tostring(data.ride)
	if ride then
		if seen[ride] then return end
		seen[ride] = true
		order[#order + 1] = ride
		if #order > 200 then seen[table.remove(order, 1)] = nil end
	end
	W.AddClick()
end

W.OnLogin(function()
	wireShare()
	W.Listen("DRIVE_RITUAL", function(_, phase, data) W.Safe("portal click", countClick, phase, data) end)
end)

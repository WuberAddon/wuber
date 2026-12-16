-- Module: UI.StreamMark
-- Purpose: (2.7.2) "Streaming: login cover marker". While the player is in the world, a tiny block of two exact colours
--   sits in the top-left corner of the game picture, above everything. The Wuber Streamer Kit's helper on the same PC
--   looks for it in OBS's game picture: seen, the game is shown on stream; not seen (the login screen, character select, a
--   loading screen, a disconnect, a crash, the game closed), the kit's "Back in a moment" cover stays on. Addons do not
--   run at the login screen, so the block can never be there. The kit's overlay covers the corner, so viewers never see it.
--   A drawn texture only: no input, no message, nothing sent; off by default.
-- API: (none: the setting is WuberDB.streamMark, switched in Settings > This window)
-- Internals: Mod.SIZE, Mod.COLOURS, Mod.Show, Mod.Hide, Mod.IsShown, Mod.frame, Mod.layout
-- Uses: (none: Core via W)
-- Later: (none)
-- Events: listens On PLAYER_ENTERING_WORLD, On PLAYER_LEAVING_WORLD, On PLAYER_LOGOUT, On DISPLAY_SIZE_CHANGED,
--   On UI_SCALE_CHANGED, Listen SETTINGS; fires (none)
-- Standalone: yes
-- Test: tests/ui/stream_mark_test.lua
-- From: new (2.7.2)
--
local _, W = ...
local Mod = W.Module("UI.StreamMark", {})

-- each colour block is SIZE x SIZE screen pixels; the kit reads the middle of each block (keep in step with the kit)
Mod.SIZE = 16
Mod.COLOURS = { { 1, 0, 1 }, { 0, 1, 0 } } -- magenta, then green: channels at 0 or 255 only, so the game's gamma cannot move them

local inWorld = false

local function on() return type(W.db) == "table" and W.db.streamMark == true end

-- one screen pixel in the frame's own units, so the block is the same number of pixels at any UI scale
local function pixel(f)
	local h = 0
	if type(GetPhysicalScreenSize) == "function" then
		local ok, _, ph = pcall(GetPhysicalScreenSize)
		h = ok and tonumber(ph) or 0
	end
	local s = tonumber(f:GetEffectiveScale()) or 1
	if not h or h <= 0 or s <= 0 then return 1 end
	return 768 / h / s
end

function Mod.layout()
	local f = Mod.frame
	if not f then return end
	local px = pixel(f)
	local side = Mod.SIZE * px
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", f:GetParent(), "TOPLEFT", 0, 0)
	f:SetSize(side * 2, side)
	f.a:SetSize(side, side)
	f.b:SetSize(side, side)
end

local function make()
	if Mod.frame then return Mod.frame end
	-- the world frame stays when the player hides the interface (Alt+Z); the UI parent is the fallback
	local parent = WorldFrame or UIParent
	local f = CreateFrame("Frame", "WuberStreamMark", parent)
	f:SetFrameStrata("TOOLTIP")
	f:SetFrameLevel(10000)
	f:EnableMouse(false)
	local a = f:CreateTexture(nil, "OVERLAY")
	a:SetColorTexture(Mod.COLOURS[1][1], Mod.COLOURS[1][2], Mod.COLOURS[1][3], 1)
	a:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	local b = f:CreateTexture(nil, "OVERLAY")
	b:SetColorTexture(Mod.COLOURS[2][1], Mod.COLOURS[2][2], Mod.COLOURS[2][3], 1)
	b:SetPoint("TOPLEFT", a, "TOPRIGHT", 0, 0)
	f.a, f.b = a, b
	f:Hide()
	Mod.frame = f
	return f
end

function Mod.Show()
	if not (inWorld and on()) then return Mod.Hide() end
	local f = make()
	Mod.layout()
	f:Show()
end

function Mod.Hide()
	if Mod.frame then Mod.frame:Hide() end
end

function Mod.IsShown() return Mod.frame ~= nil and Mod.frame:IsShown() == true end

W.On("PLAYER_ENTERING_WORLD", function()
	inWorld = true
	Mod.Show()
end)
-- leaving the world (a loading screen, logout, a disconnect on the way out): hidden at once
for _, ev in ipairs({ "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT" }) do
	W.On(ev, function()
		inWorld = false
		Mod.Hide()
	end)
end
for _, ev in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
	W.On(ev, function() if Mod.IsShown() then Mod.layout() end end)
end
W.Listen("SETTINGS", function(key)
	if key == "streamMark" then Mod.Show() end
end)

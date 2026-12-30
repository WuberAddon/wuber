-- Module: Features.BagMarks.Marks
-- Purpose: Wuber's small mark on the bag items it works with, in Baganator's bags: the conjured food and water of Wuber Eats
--   and Soul Shards. Only through Baganator's public Baganator.API.RegisterCornerWidget; without Baganator nothing is made.
-- API: (none)
-- Internals: Marked (an item id -> true when it gets the mark), Start (at login)
-- Uses: (none)
-- Later: Eats.Items (Eats.IsConjured), Drive.Core (DR.SHARD_ITEM)
-- Events: (none: W.Feature starts it at login)
-- Standalone: no
-- Test: Wuber/Features/BagMarks/tests/bagmarks_test.lua
-- From: UI.BagMarks (new in Wuber 2.9.5)
--
-- The player moves the mark to another corner or takes it off in Baganator's own icon settings, where it is listed as
-- "Wuber"; Baganator remembers that, so Wuber has no switch of its own for it.
local _, W = ...
local Mod = W.Module("Features.BagMarks.Marks", {})

local SIZE = 14 -- px: the mark on a bag icon
local done = false

function Mod.Marked(id)
	id = W.Num(id)
	if not id then return false end
	local DR = W.Drive
	if type(DR) == "table" and id == DR.SHARD_ITEM then return true end
	local Eats = W.Eats
	if type(Eats) == "table" and type(Eats.IsConjured) == "function" then return Eats.IsConjured(id) ~= nil end
	return false
end

-- Baganator asks for the mark once per bag button, then for every item it draws there whether to show it
local function newMark(button)
	local ok, t = pcall(button.CreateTexture, button, nil, "OVERLAY")
	if not ok or not t then return nil end
	t:SetTexture("Interface\\AddOns\\Wuber\\Media\\icon")
	t:SetWidth(SIZE)
	t:SetHeight(SIZE)
	return t
end

local function wants(_, details)
	return type(details) == "table" and Mod.Marked(details.itemID) or false
end

function Mod.Start()
	if done then return true end
	local bags = W.Plain(Baganator)
	local api = type(bags) == "table" and bags.API or nil
	if type(api) ~= "table" or type(api.RegisterCornerWidget) ~= "function" then return false end
	done = true
	-- the top right corner (Baganator puts nothing there itself), after whatever the player has in it; true: the answer is
	-- quick, so it is never put off to a later frame
	return (pcall(api.RegisterCornerWidget, "Wuber", "wuber_mark", wants, newMark, { corner = "top_right", priority = 99 }, true))
end

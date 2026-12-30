-- Wuber Lab (developer only, never ship): AutoLooks.lua, version 3's four looks in the Auto check: Ride home, Confirm, the driver's
-- console and Settings, each in the narrow and in the wide window, in every look that is built in (T.LOOK_ORDER's first four).
-- The rows are the photo tour's own pages with made-up people; nothing is sent. The player's own look is put back before the next
-- page, at the end of the check and at a /reload in its middle (KIT.undo, run by L.PhotoReset).
-- Ids: look_<look>_<page>, and L.AUTO_LOOKS holds them all (the Steps page of a test asks for them by it).
-- Needs a full game restart (a new file).

local _, L = ...

local KIT = L.AutoLayoutKit
if not KIT then return end -- (AutoLayout.lua comes first in the TOC)

local screen, runOf, haveTour, gate, undo = KIT.screen, KIT.runOf, KIT.haveTour, KIT.gate, KIT.undo

local LOOKS = { "mix", "phone", "glass", "slab" }
local PAGES = {
	{ "home", "rider", "Ride home" },
	{ "confirm", "rider", "Confirm" },
	{ "console_open", "driver", "the driver's console" },
	{ "settings", "settings", "Settings" },
}
L.AUTO_LOOKS = {}

local own -- the player's look while another one is on
local function lookBack(W)
	local id = own
	own = nil
	if id and type(W) == "table" and type(W.Theme) == "table" and type(W.Theme.SetLook) == "function" then pcall(W.Theme.SetLook, id) end
end

for _, look in ipairs(LOOKS) do
	for _, page in ipairs(PAGES) do
		local id = "look_" .. look .. "_" .. page[1]
		L.AUTO_LOOKS[#L.AUTO_LOOKS + 1] = id
		screen({ id = id, side = page[2], unfold = true, title = "The look \"" .. look .. "\": " .. page[3],
			need = gate("version 3's looks (Theme.SetLook) and the tour's " .. page[1], function(W)
				local T = W.Theme
				return type(T) == "table" and type(T.SetLook) == "function" and type(T.LookId) == "function" and type(T.LOOKS) == "table"
					and T.LOOKS[look] ~= nil and haveTour(page[1])
			end),
			run = function(W, view)
				local T = W.Theme
				own = own or T.LookId()
				undo(lookBack)
				if T.SetLook(look) ~= look then return "the look did not come on" end
				return runOf(page[1])(W, view)
			end,
			verify = function(W)
				local on = W.Theme.LookId()
				if on ~= look then return "look", "the look on this page is " .. tostring(on) end
				return "pass", "drawn in " .. look
			end })
	end
end

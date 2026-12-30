-- The extra shots of the part "sheets" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 120, install = function(L, W, X, added)
	-- (round 47, AUD-157/158) the Price and place card with three long place matches ("ea"): pills at their normal size, none past the card's edge
	local base = X.shot(L, "console_open")
	if base and type(base.run) == "function" then
		L.PHOTO_SCREENS[#L.PHOTO_SCREENS + 1] = { id = "sheet_places", side = "driver", unfold = true,
			title = "Price and place card: three long place matches typed (ea)",
			run = function(w)
				local r = base.run(w)
				if r ~= true then return r end
				if not (w.Driver and w.Driver.ShowSheet) then return "no ShowSheet" end
				w.Driver.ShowSheet("sheet")
				local s = w.UI.drive and w.UI.drive.screens and w.UI.drive.screens.sheet
				if not (s and s.layout and s.results) then return "no price and place card" end
				-- (a fresh card: no text cursor left in a box by an earlier click on this screen)
				for _, box in ipairs({ s.price, s.search, s.also, s.service }) do box.edit:ClearFocus() end
				s.mode = "choose" s.layout()
				s.results("ea")
				return true
			end }
		added[#added + 1] = "sheet_places"
	end
end }

-- (Group Finder, B1) the driver console's Group Finder card and its sheet: scenes in their own file
TOUR[#TOUR + 1] = { at = 280, file = "gf_b1_screens.lua" }

-- (2.6.4 step 06b) Riders helped singular on Shift complete card
TOUR[#TOUR + 1] = { at = 680, file = "riders_helped_screens.lua" }

-- (2.6.4 step 05c) Helper's end-of-shift card
TOUR[#TOUR + 1] = { at = 720, file = "helper_card_screens.lua" }

TOUR[#TOUR + 1] = { at = 840, file = "falselead_screens.lua" }

return TOUR

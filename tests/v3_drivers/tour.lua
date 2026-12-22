-- The extra shots of the part "drivers" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (Group Finder, group B2) the rider's search row, card lines and count line: the scenes' own file
TOUR[#TOUR + 1] = { at = 450, file = "gf_b2_screens.lua" }

-- (driver list, Build B) the list bar, the notes, the quiet driver and the recent places
TOUR[#TOUR + 1] = { at = 460, file = "driverlist_b_screens.lua", only = "WUBER_LAYOUT_DRIVERLIST" }

return TOUR

-- The extra shots of the part "eats" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.6.0) the Wuber Eats card's scenes live in their own file
TOUR[#TOUR + 1] = { at = 310, file = "eats_screens.lua" }

return TOUR

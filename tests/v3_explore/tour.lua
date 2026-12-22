-- The extra shots of the part "explore" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 820, file = "flightmap_screens.lua" }

-- (2.7.0) Stowaways
TOUR[#TOUR + 1] = { at = 860, file = "stow_screens.lua" }

return TOUR

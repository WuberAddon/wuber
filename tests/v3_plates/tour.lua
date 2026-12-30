-- The extra shots of the part "plates" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.9.2) new top driver ranks
TOUR[#TOUR + 1] = { at = 960, file = "top_ranks_screens.lua" }

return TOUR

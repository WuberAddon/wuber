-- The extra shots of the part "decide" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.8.0) "You Drive, You Decide": every page of the drivers' first-time setup ()
TOUR[#TOUR + 1] = { at = 890, file = "you_decide_screens.lua" }

return TOUR

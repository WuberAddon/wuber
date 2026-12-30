-- The extra shots of the part "recap" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.6.0) the weekly recap card's scenes live in their own file
TOUR[#TOUR + 1] = { at = 300, file = "weekly_screens.lua" }

return TOUR

-- The extra shots of the part "commands" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (job 2525, E) the Report a bug sheet over the hunt's states ()
TOUR[#TOUR + 1] = { at = 270, file = "sheet_states.lua" }

TOUR[#TOUR + 1] = { at = 390, file = "feedback_screens.lua" }

-- (2.6.5 step 09b) /wuber improve copy sheet
TOUR[#TOUR + 1] = { at = 790, file = "improve_screens.lua" }

return TOUR

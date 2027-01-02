-- The extra shots of the part "moments" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- The gold row of a driver in WUBER HOUR on Home, in four themes, and that driver's Confirm card
TOUR[#TOUR + 1] = { at = 600, file = "hour_screens.lua" }

-- (2.6.4 step 04b; 3.0.0) the Pioneer Driver claim at 420 confirmed summons: its button and its sheet
TOUR[#TOUR + 1] = { at = 760, file = "pioneer_claim_screens.lua" }

return TOUR

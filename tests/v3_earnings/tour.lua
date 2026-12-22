-- The extra shots of the part "earnings" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.6.4 step 06c) Earnings with recent rider thank-yous
TOUR[#TOUR + 1] = { at = 700, file = "thank_yous_screens.lua" }

-- (2.6.5 step 02) Tonight's goal on Earnings, Driver console, and Shift complete card
TOUR[#TOUR + 1] = { at = 780, file = "tonights_goal_screens.lua" }

TOUR[#TOUR + 1] = { at = 940, file = "reset_earnings_screens.lua" }

return TOUR

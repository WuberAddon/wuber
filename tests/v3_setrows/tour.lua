-- The extra shots of the part "setrows" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

TOUR[#TOUR + 1] = { at = 360, file = "dec_n_screens.lua" }

-- (the decisions round, group R) the switches of the messages that can go by themselves: their scenes' own file
TOUR[#TOUR + 1] = { at = 420, file = "dec_r_screens.lua" }

-- (2.6.4 step 07h) Settings > Driving with outdated Wuber Helper note
TOUR[#TOUR + 1] = { at = 650, file = "helper_outdated_screens.lua" }

return TOUR

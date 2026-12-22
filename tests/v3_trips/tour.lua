-- The extra shots of the part "trips" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.8.2) BALLER MODE shades: crown, emblem and shades stacked over your head; the Silver Badge's time-left tip
--
TOUR[#TOUR + 1] = { at = 610, file = "baller_screens.lua" }

-- (2.6.4 step 06a) Trophy shelf Driving medals row
TOUR[#TOUR + 1] = { at = 670, file = "driver_medals_screens.lua" }

return TOUR

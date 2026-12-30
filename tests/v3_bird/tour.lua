-- The extra shots of the part "bird" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.6.3 step 06a) Can't fly there? Bird card and no-flight tag
TOUR[#TOUR + 1] = { at = 530, file = "cant_fly_screens.lua" }

return TOUR

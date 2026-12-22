-- The extra shots of the part "places" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.6.0) the busy-zone hint on the lab's "demand" and "pvp" shots:  (wraps them, adds none)
TOUR[#TOUR + 1] = { at = 480, file = "busy_zones_screens.lua" }

-- (2.9.2) Places right now (Idea 1, Phase 1)
TOUR[#TOUR + 1] = { at = 950, file = "places_screens.lua" }

return TOUR

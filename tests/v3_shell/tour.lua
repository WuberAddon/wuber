-- The extra shots of the part "shell" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.8) the line while Wuber cannot get on its own channel
TOUR[#TOUR + 1] = { at = 880, file = "channel_note_screens.lua" }

-- (2.8.2) the phone's signal tip while the Wuber Helper's list is for another realm type or side
--
TOUR[#TOUR + 1] = { at = 910, file = "helper_elsewhere_screens.lua" }

return TOUR

-- The extra shots of the part "mini" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.6.3 step 14d) Whisper back chip on Drive tab and small window
TOUR[#TOUR + 1] = { at = 580, file = "reply_chip_screens.lua" }

-- (3.0.0) the names behind Skip and Gift ride, when there are several riders
TOUR[#TOUR + 1] = { at = 585, file = "float_names_screens.lua" }

return TOUR

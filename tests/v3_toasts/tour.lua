-- The extra shots of the part "toasts" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (the toast fit fix) a long toast, a long word, a stack of toasts: the scenes' own file
TOUR[#TOUR + 1] = { at = 410, file = "toast_fit_screens.lua" }

-- (2.6.4 step 05d) Clicker toast "Mia needs a clicker. [Click to help]"
TOUR[#TOUR + 1] = { at = 710, file = "clicker_toast_screens.lua" }

-- (2.6.5 step 05a) Closed-crew wish toast "2 riders want Gadgetzan [Open my shift]"
TOUR[#TOUR + 1] = { at = 770, file = "wishes_closed_toast_screens.lua" }

-- (2.6.5 step 05b) Riders are looking minimap hover and toasts
TOUR[#TOUR + 1] = { at = 800, file = "riders_looking_screens.lua" }

-- (2.7.1) Streaming: hide names, on
TOUR[#TOUR + 1] = { at = 870, file = "hide_names_screens.lua" }

return TOUR

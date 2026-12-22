-- The extra shots of the part "clickers" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (2.5.3) the Clickers tab cards (I need clickers, Clickers available, I can click): scenes in their own file
TOUR[#TOUR + 1] = { at = 340, file = "clickers_tab_screens.lua" }

-- (2.6.0 taxi ideas) the Best chip, the Clickers row's suggested split and the price sheet's market line: their own file,
-- only with WUBER_LAYOUT_TAXI260=1 (like the driver list scenes above, out of the standing sweep)
TOUR[#TOUR + 1] = { at = 550, file = "taxi260_screens.lua", only = "WUBER_LAYOUT_TAXI260" }

return TOUR

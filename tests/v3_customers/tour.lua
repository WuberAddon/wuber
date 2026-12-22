-- The extra shots of the part "customers" in the photo tour and the layout check. tests/layout/extra_screens.lua finds this file by
-- itself and says what an entry looks like. `at` is the place in the tour: a shot finds the game as the shot before left it.
local TOUR = {}

-- (design 4, group H) "Don't serve again until":  (note_serve, customers_serve)
TOUR[#TOUR + 1] = { at = 220, file = "d4_h_screens.lua" }

-- (2.6.5 step 09h-a) Ride coupons on Console, Customers, and Note sheet
TOUR[#TOUR + 1] = { at = 810, file = "coupon_screens.lua" }

return TOUR

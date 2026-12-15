For: everyone
Changelog: Tall window height now works on 720p and 800p game windows. A helper's or owed-only row no longer says "Coupon available" when you hover it. Wuber's lists do less work while they sit still.
# Wuber/UI/Window.lua:144 (Tall is measured at the size a small screen really draws)
# Wuber/UI/Driver/Customers.lua:464 (the tooltip follows the row's coupon chip)
# Wuber/Theme/Forms.lua:721 (a list refits when resized or shown, not on every frame)
Player text: none
Restart: no

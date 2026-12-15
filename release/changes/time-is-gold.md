For: riders
Changelog: Time is gold: Fly or summon now counts only flight paths your character has. Where one is missing it shows the flight to your nearest one plus the ride, and says whether the fare is worth it at your own rate (Settings, "My time is worth", shown in Advanced mode).
Player text: **Time is gold:** fly-or-summon now counts only the flight paths you have, and says if the fare is worth your time.
# Proof: Wuber/Core/Places.lua (W.OwnWay), Wuber/UI/Rider/Booking.lua, Confirm.lua, Wuber/UI/Settings/Panel.lua; tests/ui/rider/timegold_test.lua
Restart: no
# Setting is Advanced: Wuber/UI/Settings/Panel.lua:215, :224

For: everyone
Changelog: The weekly card no longer lists older medals as earned this week after an update, and closing "Show my week" no longer brings the weekly pop-up back at the next login.
# Wuber/Core/Stats.lua:338-342 (silent catch-up stamps 0); Wuber/Core/Base.lua:459-485,529-537 (one-time repair sets non-ride stamps to 0); Wuber/Core/Wrapped.lua:290-292 (week ignores stamp <= 0); Wuber/UI/Rider/Shelf.lua:52-54,148-150 (shelf shows "Earned." when stamp <= 0); Wuber/UI/Weekly.lua:252-257 (close marks pending pop-up week seen whichever view is open)
Player text: **Your week on Wuber** no longer lists older medals as earned this week after an update, and closing "Show my week" no longer brings the weekly pop-up back at your next login.
# Wuber/Core/Stats.lua:338-342; Wuber/Core/Base.lua:459-485,529-537; Wuber/Core/Wrapped.lua:290-292; Wuber/UI/Weekly.lua:252-257
Restart: no

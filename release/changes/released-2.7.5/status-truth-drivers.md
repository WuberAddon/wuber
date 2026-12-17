For: drivers
Changelog: The green header while you are open now reads "YOU ARE OPEN in <place> for <price>". It no longer says riders see you, because Wuber can't tell that from your side. The line below it now says how many riders asked for a ride in the last 10 minutes. It no longer says "Heard by riders", because those riders may have asked anyone.
# Wuber/UI/Driver/Draw.lua:1736 (D.OpenHeaderState title)
# Wuber/UI/Driver/Draw.lua:1730 (the asking count: W.BusyZones, riders this client heard asking)
# tests/front/you_are_open_test.lua
Player text: The "YOU ARE OPEN" header no longer claims that riders can see you. It now shows how many riders asked for a ride.
Restart: no

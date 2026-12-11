For: drivers
Changelog: Added the Pioneer Driver progress line and places-left count on the Drive tab.
Player text: The first 100 drivers to reach 420 confirmed summons become Pioneer Drivers for good. Wuber now shows your count and the places left when this version came out.
# Wuber/Core/Base.lua:298-299 (W.PIONEER_PLACES = 100, W.PIONEER_LEFT = 100)
# Wuber/UI/Driver/Build.lua:1349-1371 (PIONEER_TARGET = 420, pioneerRaceText: hidden at >= 420, 0 left, listed driver, before first paid fare, or closed)
Restart: no

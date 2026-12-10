For: riders
Changelog: When no driver is open, Ride shows where drivers were seen earlier today, each with a bell, and the minimap hover names a place seen earlier.
# Wuber/UI/Rider/Home.lua:1553-1620 (Seen earlier today block with bell on each row, Watch again when watch ended, 24-hour strip)
# Wuber/Net/DriverList.lua:277-309 (DL.SeenToday reader, 24h window, 1+ driver per place, up to 3 places)
# Wuber/UI/Minimap.lua:251-263 (minimap hover at zero drivers names a place seen earlier)
Player text: When no driver is open, Ride shows where drivers were earlier, each with a bell.
Restart: no

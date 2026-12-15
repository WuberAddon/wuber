For: riders
Changelog: The driver list's "Free only" filter is now called "Open now", so it cannot be read as rides that cost nothing. It hides the same drivers as before.
# Wuber/UI/Rider/ListBar.lua:44 (the chip), :49 (its tooltip title), :54 ("Turn Open now off." on the hidden-count line)
# Wuber/Net/DriverList.lua:101 (the filter itself, unchanged: open, nobody waiting, room in the group)
Player text: The "Free only" filter on the driver list is now called "Open now".
Restart: no

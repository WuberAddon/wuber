For: drivers
Changelog: Warlocks who are not open now see where they are wanted on the Drive page. When two or more riders asked for the same place and Wuber hears no driver there, one line names the place, how many riders want it and how long ago the newest one asked. It only tells you what your own Wuber heard: riders may have left since.
# Wuber/UI/Driver/Demand.lua (whereToDrive, drawWhere: at least WHERE_MIN = 2 riders for one place, each counted once; left out with a driver heard open or busy there; in the place of the busy-zone hint)
# Wuber/Net/BusyZones.lua (Summary's ageByKey: how long ago each rider named the place)
# tests/busyzones/where_to_drive_test.lua
Player text: Not open yet? The Drive page names a place riders want where no driver is heard, with how many asked and how recently.
Restart: no

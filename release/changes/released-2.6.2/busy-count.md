For: drivers
Changelog: Drive page and minimap tooltip: the busy count now shows the real number (it used to stop at 200) and tells apart riders who asked for a summon from players who only checked for drivers.
# Wuber/Net/BusyZones.lua:30 (MAX = 2000), Wuber/Net/BusyZones.lua:152-160 (asking vs checking), Wuber/UI/Driver/Demand.lua:332-360, Wuber/UI/Minimap.lua:261-285
Player text: Drivers: the 'riders looking for a ride' line now shows the real number (it used to stop at 200) and tells apart riders who asked for a summon from players who only checked for drivers.
# Proved by Wuber/Net/BusyZones.lua:30,152-160; Wuber/UI/Driver/Demand.lua:332-360; Wuber/UI/Minimap.lua:261-285
Restart: no

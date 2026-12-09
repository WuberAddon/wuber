For: riders and drivers
Changelog: Riders find open drivers much faster when the Wuber channel is quiet for them, and guildmates learn of an open shift within seconds.
Player text: Riders find open drivers much faster when the Wuber network is quiet for them, for example right after logging in.
# Wuber/Net/Beacons.lua:39-57,292 (DRIVER_TTL_WHISPER = 360 s for whisper-only drivers; fb.pingAt on channel Q)
# Wuber/Net/Discovery.lua:45-47,345,379,688-711,763-771 (SILENT_AFTER = 75 s, REJOIN_GAP = 300 s, seen drivers in closed-window core rounds, silent-channel whisper round and rejoin)
# Wuber/Net/GroupRoute.lua:123,139-151 (opening a driver shift while in a guild brings the next guild slot forward to GROUP_SOON = 10 s, capped by GROUP_SOON_GAP = 120 s)
Restart: no

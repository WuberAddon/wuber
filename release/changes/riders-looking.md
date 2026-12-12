For: drivers
Changelog: Warlocks who are online and not driving see when two or more riders are waiting at places where no driver is open: a gold dot and destination counts on the minimap button, a mark on the Drive tab, and an occasional quiet note with Open up (or See how for Warlocks who have not set up driving yet) and Not now. The note shows at most once in two hours and twice a day, stays quiet for seven days after two Not now clicks in a row, and can be turned off in Settings under Driving.
# Wuber/UI/Driver/Demand.lua:539-618 (ridersLooking: Warlock online, not open, outside combat and instances, W.db.ridersWaiting ~= false; merges BusyZones 10-minute asks and pinned Bounty wishes when opts().watchBounty ~= false per place, excludes places with an open driver, requires remaining total >= 2)
# Wuber/UI/Minimap.lua:203-205,273-275,382-384 (9px gold wantedDot and hover line naming up to 5 busiest places with counts)
# Wuber/UI/Window.lua:1049-1067 (gold mark on the Drive tab)
# Wuber/UI/Driver/Demand.lua:677-724 (quiet toast naming up to 3 busiest places with [Open up] / [See how] and [Not now]; LOOKING_GAP = 7200, LOOKING_MAX_DAY = 2, LOOKING_SILENCE = 7 * 86400 after two Not now clicks in a row, WISH_QUIET_GAP = 600 after 05a crew note)
# Wuber/UI/Settings/Rows.lua:931-936 ("Tell me when riders are waiting" switch in Simple Settings > Driving, on by default)
Player text: Warlocks who are online and not driving see when riders are waiting and nobody is open there: a gold dot and place list on the minimap button, a mark on the Drive tab, and a quiet note with Open up or See how.
# Wuber/UI/Driver/Demand.lua:539-724 (ridersLooking, ridersLookingTipLine, ridersLookingToastText, maybeRidersLookingToast)
Restart: no

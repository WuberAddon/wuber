For: riders
Version: 2.8.0
Changelog: Fixed: a rider whose driver had already invited them (or had them in the group) could see "can't take this one. They've just closed for now." while the summon still came. The driver's Wuber no longer answers "closed" to a rider it has already invited or has in its group, and the rider's Wuber no longer ends a ride that far on when a late "closed" or "paused" arrives; a real decline (dropped from the list) still ends it as before.
# Wuber/Net/Rides.lua heardDecline (a "closed" or "paused" N once invited or in the driver's group is ignored)
# Wuber/Drive/Net.lua onRequest (a closed or paused driver says nothing to a rider its row already invited, has in the group or is summoning)
# Wuber/Net/Requests.lua heardRequest, servedHere (no beacon, closed driver: the same rule before the plain "closed" reply)
# tests/r27/rider_closed_after_accept_test.lua
Player text: Fixed a rider seeing "They've just closed for now" after their driver had already invited them and was summoning them.
Restart: no (a /reload is enough)

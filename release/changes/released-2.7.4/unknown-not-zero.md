For: riders
Changelog: A driver whose advert does not say how many seats are left no longer shows "Group full" and is no longer left out of "Open now". Drivers a rider hears about through another driver's list no longer say "Bring 2 helpers" before their own advert says how big their crew is.
# Wuber/Net/Beacons.lua (heardBeacon: an empty or garbled seats field is unknown; a driver addon's beacon with no seats sends field 9 empty)
# Wuber/Net/RingRider.lua (buildRow: team nil, not 1)
# Wuber/UI/Kit.lua, Wuber/UI/Rider/Cards.lua, Wuber/UI/Rider/Confirm.lua, Wuber/UI/Map/Pins.lua (no crew words while the crew is unknown)
# tests/net/unknown_not_zero_test.lua, tests/net/rings_list_rider_test.lua
Player text: Drivers no longer show "Group full" or "Bring 2 helpers" when Wuber does not know yet.
Restart: no

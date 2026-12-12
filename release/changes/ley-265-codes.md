For: everyone
Changelog: Busy realms: a driver no longer repeats the names of drivers a rider already has on her list. A change (a new price, busy, closed) travels as a few characters, and several changes share one whisper, so drivers keep more of their whispers for riders. A driver who has just opened is still passed on at once. Works beside older versions, which get the list as before.
# Wuber/Net/RingList.lua:685-700 (Mod.packCode: a driver the rider holds goes as her two-character code plus what changed, 3 to 11 bytes) and 734-789 (Mod.buildI: new drivers by name once, held ones by code, as many as fit in 250 bytes)
# Wuber/Net/RingList.lua:1215-1236 (C.due: for a rider subscribed K.HOLD_AFTER = 90 s, changes and closings wait up to K.PUSH_HOLD = 20 s or until K.PUSH_FULL = 8 are owed and go in one whisper; a driver she does not hold yet waits K.NEW_HOLD = 0 s)
# Wuber/Net/RingList.lua:1169-1201 (C.sync, C.kind: only a rider whose list question carries field 8 after version 2.6.5 gets the code list; everyone else gets M or Z as before) and Wuber/Net/RingRider.lua:763-795 (Mod.syncField, Mod.syncTab: the rider's side)
Player text: On busy realms the driver list costs drivers fewer whispers: names are sent once, and changes travel together.
# Wuber/Net/RingList.lua:734-789, 1215-1236
Restart: no

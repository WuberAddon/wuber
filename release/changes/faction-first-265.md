For: everyone
Changelog: Wuber's hidden channel is now your own faction's first: riders and drivers on this version meet on a Horde or Alliance channel of their own, even where WuberNet does not work. Drivers keep WuberNet as a backup only while riders on the previous version are around, so those riders still find them.
# Wuber/Net/Channels.lua: the walk's place 1 is the faction's first name (Name(1) = WuberRide + H/A); WuberNet has no place; the bridge's WuberNet is skipped by the ladder (skipBridge, stepOver), never a sign, death or strike; joinName frees the bridge's slot for the control, the last look and the look down; WuberNet sends count in the one budget, not as tests
# Wuber/Net/ChannelSlots.lua: the 2.6.4 bridge (noteVersion, bridgeOn, bridgeTick, bridgeX, bridgeAnswer): a driver who heard a 2.6.4 client in 30 minutes holds WuberNet in NEXT's slot and speaks there as B4 says; riders never join it
# Wuber/Net/ChannelScale.lua, Beacons.lua, Inbox.lua, Base.lua: the governor and the 11-minute row life on every faction name; heardPing answers a Q heard on WuberNet there; X on WuberNet at close; versions heard by any route
Player text: none
Restart: no

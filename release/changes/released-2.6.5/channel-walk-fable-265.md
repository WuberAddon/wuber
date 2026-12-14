For: everyone
Changelog: Steadier hidden channel: a driver whose driving comes from another addon now moves on from a channel that stops working, just like everyone else. A driver keeps speaking where riders listen when only her spare channel fails. A driver who is muted on her channel moves to a working one within about a minute. A rider whose remembered channel is old, or has gone quiet, goes back to her faction's own channel, where her realm's drivers may have moved back to.
# Wuber/Net/Channels.lua: Mod.tester = a public beacon (W.BeaconFor), the same predicate as Net.ChannelSlots (M1); Mod.sign: a sign about a name she does not speak on is no doubt (a refused or failed join steps over it) (M4); a sign on the name an older doubt's control echoed on gives the older doubt up at once, so the new control has its slot (no wait for three tests)
# Wuber/Net/ChannelSlots.lua: riderPlaces ignores a saved name older than K.SAVED_LIFE = 1 day; savedQuiet: a saved name with no driver's D for K.SAVED_QUIET = 60 s since she was in it is set aside (stepAside "quiet") (M11)
Player text: none
Restart: no

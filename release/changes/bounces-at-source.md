For: everyone
Changelog: Fewer wasted whispers: Wuber no longer asks after drivers that other players last saw a while ago, and it stops passing on the names of drivers who have closed or logged off. Finding the drivers who are online works as before.
# Wuber/Net/Discovery.lua heardGossip (a name passed on as "seen N minutes ago" with N of NETK.GOSSIP_AGED_ASK = 10 or more is not asked on that word; nor any such name whose whisper from here bounced, until she is heard herself)
# Wuber/Net/Discovery.lua W.DirectoryNames, Mod.directoryGone (a founder's client passes on only drivers heard in the last NETK.DIRECTORY_FRESH = 600 s who have not said X or bounced since; the directory itself keeps its 30 days)
# Wuber/Net/Rides.lua (the "No player named" handler: her name leaves fb.direct, so no K of ours carries it) and Wuber/Net/Inbox.lua (a driver's X takes her out of fb.direct and of a founder's K)
# Wuber/Net/Base.lua longGone (a saved driver last heard over NETK.SEEN_STALE = 86400 s ago, not a favourite, not last seen at a watched place and not usually on at this hour): Wuber/Net/Rides.lua starts her back-off one step up (1800 s, then 3600 s) and Wuber/Net/Discovery.lua W.WhisperRound leaves her out of the rounds of a closed window
# Wuber/Net/Discovery.lua gossipNames (our own "seen N minutes ago" names only under 10), maybeGossip (founders: the ordinary name-list limit) and Wuber/Net/Rides.lua (founders: no longer back-off)
# Wuber/Net/Discovery.lua maybeGossip (a name list goes to a player only when it holds a name she has not had from us, nor told us, in NETK.GOSSIP_TOLD_KEEP = 1800 s)
# Wuber/Net/RingRider.lua usable (the search for a list driver reads Net.Base Mod.away: the whole back-off of a bounced name, not only its first 5 minutes)
Player text: Wuber sends far fewer hidden whispers to players who have logged off.
# Wuber/Net/Discovery.lua heardGossip, W.DirectoryNames
Restart: no

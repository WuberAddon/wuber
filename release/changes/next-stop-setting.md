For: riders
Changelog: New setting "Next stop rides" (Settings, Riding; on by default): the "Next stop" card now has its own switch and no longer goes away with "Suggestions" or "Flight offers". The "For you" rows on Ride home still follow "Suggestions".
Player text: The "Next stop" card has its own switch now: "Next stop rides" in Settings, Riding. It is on for everybody, also if you had "Suggestions" or "Flight offers" off.
# Verified: Wuber/Core/Base.lua (nextStop = true; an old save without it is filled with true)
# Verified: Wuber/UI/Bird.lua (switchedOff reads nextStop only), Wuber/UI/Rider/Cards.lua (forYouVisible reads suggestions only)
# Verified: Wuber/Net/Heading.lua (the readers: Polestar, Shortest Path Forever, RestedXP, TomTom, the map pin; isWorthIt)
# tests/ui/next_stop_card_test.lua
Restart: no

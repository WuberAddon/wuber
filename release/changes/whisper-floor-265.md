For: everyone
Changelog: A rider whose saved drivers are online but not driving now still finds the drivers the Wuber Helper knows about, and asks the starter drivers straight away instead of a minute later. The first driver who answers a rider who lists nobody is asked for her list of other drivers at once. Riders whose lists are switched off get the names of other open drivers again. A driver who has just opened answers a rider's list question with her full list, and one rider who logged off no longer holds up a driver's answers to everyone else. One player can no longer fill a rider's list with made-up drivers.
# Wuber/Net/RingRider.lua, Wuber/Net/RingTurn.lua (turns wait on nobody while nothing is listed; first driver's table at once; a cap per teller); Wuber/Net/Discovery.lua (starter names not held back by a turn's own question; names for plain questions); Wuber/Net/Beacons.lua (a bounced asker dropped; open-notices do not count as busy)
Player text: none
Restart: no

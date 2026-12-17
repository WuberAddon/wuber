For: riders
Changelog: A busy driver Wuber heard about only from another driver's list now says just "Busy" instead of promising "about 2 min": Wuber does not know how many riders wait for them. While you wait in a driver's line, "any moment now" and the 0:00 clock go away a minute after the countdown runs out (the driver is still busy); your place in the line stays on screen.
# Wuber/UI/Rider/Cards.lua:616 (chipFor: no queue heard = "Busy")
# Wuber/UI/Rider/Ride.lua:1459 (queueTick: over a minute past the countdown, the place alone)
# tests/ui/status_truth_test.lua
Player text: A busy driver no longer promises "about 2 min" when Wuber can't know the wait, and the line no longer says "any moment now" long after the countdown ran out.
Restart: no

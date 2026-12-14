For: riders
Changelog: When you open Wuber on an empty list, the first driver now appears the moment the answer arrives, up to a third of a second sooner than before.
# Wuber/Net/Beacons.lua:85 (W.DriversChanged: the first driver of an open window's empty list is told at the next frame) and Wuber/UI/Window.lua:1346 (the window draws her at once)
# Proof: tests/speed/first_driver_drawn_test.lua
Player text: none
Restart: no

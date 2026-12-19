Version: 2.8.2
For: everyone
Changelog: BALLER MODE: the +5g tip can now come in a second trade with your driver or their crew within 3 minutes of paying the fare (also after you close the ride screen), and it counts just as if it had been paid with the fare. If no tip comes in that time, BALLER MODE turns off as before. The driver window's crew list now shows a crew member who has gone quiet, and new Soul Shard counts, within a second or two while you are not selling, instead of up to 30 seconds later. Also: the shades over BALLER players' heads no longer check every nameplate while nobody is in BALLER MODE, a BALLER message is only taken for the ride it names, and a list of drivers kept while driving no longer grows over a long session.
# Wuber/Net/Rides.lua:1298 (W.BALLER_TIP_WINDOW = 180), :1303 (openTipWindow), :1322 (payRide), :1388 (countPaid): the tip's second trade, driver or crew only (W.RideTrader); :459 (tipRide, kept by W.ClearRide :463): the tip still counts after Done or another screen, the forgotten ride is never saved or shown again
# Wuber/Drive/Ready.lua:501 (crewMoved: silent after 45 s, as Wuber/Drive/Core.lua DR.Crew), :559; Wuber/Drive/Service.lua:1001 (own shard count)
# Wuber/FX/Nameplates.lua:1065 (P.BallerSweep), Wuber/Net/Rides.lua:417 and Wuber/Drive/Queue.lua:1237 (kind U ride match), Wuber/Net/RingList.lua:1909 (heldPool)
# tests/review281/ (one file per note), tests/buttons/effects.lua and tests/buttons/lib.lua (the long toast probe)
Player text: BALLER MODE's +5g tip can now be paid in a second trade with your driver shortly after the fare, and the driver window shows quiet crew members and Soul Shard counts on time.
Restart: no

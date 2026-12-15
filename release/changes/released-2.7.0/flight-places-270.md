For: everyone
Changelog: Every flight master's town is now a place you can pick and search for, for both factions: Astranaar, Darkshire, Aerie Peak, Camp Taurajo, Bloodvenom Post and 22 more. Place lists show only your own faction's towns and the neutral ones, and Alliance characters now get their own capitals on the "Where to?" tiles. Riders on older versions still see these drivers, at the zone they stand in.
# Wuber/Core/Places.lua: 27 towns after the 79 places 2.6.5 knows (W.PLACES_WIRE_MAX), faction tags (p.side), W.PlaceUsable, W.SearchPlaces filtered by faction, W.DestHere finds a town by its flight master's position, W.PlaceWire / W.PlaceFromWire / W.PlaceFromBeacon / W.FlightMasterPlace
# Wuber/Net/Beacons.lua: a new town goes on the wire as its zone; a heard zone at a town of my side is that town again
# Wuber/Net/RingList.lua: list rows and check codes use the wire form; no place code past the 79; a list question names and matches places in the wire form (W.PlaceMatch)
# Wuber/Net/Flights.lua: a shared price naming a new town goes unasked only to a peer known to be 2.7.0+
# Wuber/Net/Requests.lua: an R naming my town's zone is my town; Wuber/Net/DriverList.lua: W.DriverList.AtFlightMaster (the flight map's lookup)
# Wuber/UI/Rider/Home.lua: the capitals tiles read W.Faction's "A" (were the Horde's for Alliance), tiles and place chips skip another faction's own towns
Player text: none
Restart: no

For: drivers and riders
Changelog: In Advanced mode, drivers can gift a ride: once a ride is under way the Skip beside the big button reads Gift ride, on the window and the small console, and the rider's row menu has it at any point until the rider pays. A rider on the new Wuber is told, pays nothing and keeps it as a Gift in their trips.
# Wuber/UI/Driver/Build.lua D.PillKind (the pill's word) and D.PillClick; Wuber/UI/Driver/Mini.lua (the console's pill)
# Wuber/Drive/Book.lua DR.GiftRide; Wuber/Net/Rides.lua heardGift (price 0, trade closed, trip kept as a gift)
Player text: Drivers can gift a ride from the button beside the big button or the rider's row menu (Advanced mode). The rider is told and pays nothing.
Restart: no
# Advanced only: Wuber/UI/Driver/Build.lua:442 (D.PillKind), Wuber/UI/Driver/Customers.lua:346 (D.CustomerMenu)

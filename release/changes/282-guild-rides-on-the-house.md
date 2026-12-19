Version: 2.8.2
For: drivers and riders
Changelog: New driver setting "Guild rides on the house" (Settings, Driving; off by default). With it on, a Wuber ride request from a rider in the driver's own guild is taken as a ride on the house: the driver's Wuber checks its live guild roster as it takes the ride; the rider sees "On the house (guild)" in place of the price on the driver list and the request card, the pay card says there is nothing to pay and asks for no trade, and BALLER MODE still adds a +5g tip that counts as a tip. The driver's queue says "Guildie: on the house", the earnings log keeps the ride at 0g (a tip raises that same line). Riders of other guilds or none pay the normal price.
# Wuber/UI/Settings/Panel.lua:248 (the setting and its words), Wuber/Drive/Core.lua:99 (off by default)
# Wuber/Drive/Book.lua:630 (DR.GuildHouseRide: live roster check as the ride is taken), Wuber/Drive/Net.lua:702 (called when a Wuber request is taken)
# Wuber/UI/Rider/Cards.lua:703 (driver list), Wuber/UI/Rider/Confirm.lua:765 (request card), Wuber/UI/Rider/Pay.lua:121 (only the BALLER tip to type)
# Wuber/Net/Rides.lua:412 (BALLER MODE allowed on a guild ride); beacon D field 31 "1" (Wuber/Net/Beacons.lua)
# tests/carbon270/guild_house_test.lua; tests/layout/guild_house_screens.lua (confirm_guild, pay_guild, pay_guild_baller)
Player text: Drivers can turn on "Guild rides on the house" in Settings, Driving. Riders from the driver's own guild then see "On the house (guild)" instead of a price and have nothing to pay, and can still tip with BALLER MODE. Everyone else pays the driver's normal price. It is off unless the driver turns it on.
Restart: no

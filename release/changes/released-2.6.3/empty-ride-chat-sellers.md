For: riders
Changelog: When no driver is open, Ride also lists players offering summons in chat, marked as not Wuber drivers.
# Wuber/Core/Base.lua:422,562-565 (heardSellers defaults true and turns on once for 2.6.3)
# Wuber/UI/Rider/HeardRows.lua:127-140 (HB.Layout shows Heard in chat only while no Wuber driver is open)
# Wuber/UI/Settings/Rows.lua:1607 (Settings switch "Show sellers heard in chat")
Player text: When no driver is open, Ride now lists players offering summons in chat by default, marked as not Wuber drivers.
# Wuber/UI/Rider/HeardRows.lua:39,136-138 (note "Not Wuber drivers..." and hidden when a driver is open)
Restart: no

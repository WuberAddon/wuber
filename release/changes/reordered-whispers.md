For: everyone
Changelog: The game can deliver Wuber's hidden messages out of order. A driver who has closed now stays closed, an older price or state no longer replaces a newer one, and lists that arrive shuffled are put back in order.
# Wuber/Net/Inbox.lua:46 and Wuber/Net/Transport.lua:208 (a driver's D or X that follows another within seconds is numbered; an overtaken one is dropped)
# Wuber/Net/RingRider.lua:521 (an older listed row changes nothing) and Wuber/Net/RingRider.lua:830 (a code list that came early waits)
Player text: A driver who has closed no longer shows as open again, and an old price or busy state no longer replaces a newer one.
Restart: no

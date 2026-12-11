For: riders and drivers
Changelog: Finding drivers (Leylines) sends fewer whispers and drops drivers who give false lists sooner.
Player text: **Finding drivers, quieter and safer:** drivers' clients pass the driver list around less often, so busy drivers send fewer whispers, and a driver whose list turns out to be false is dropped within about half a minute.
# Wuber/Net/RingRider.lua (renew 200 s, home answer wait 20 s, burst wait 30 s, sole rows 20 s, rehome drops the home's sole rows, self-check of a home once a session); Wuber/Net/RingList.lua (subscriptions kept 260 s; pulled rows not given to riders); Wuber/Net/Rings.lua (ring checks every 60 s, 30 s above 30 members); Wuber/Net/RingTrust.lua
Restart: no

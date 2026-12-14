For: everyone
Changelog: Fixes for payments: a ride covered by a coupon now shows as free to the rider instead of the full fare; after a driver reloads, a raincheck already taken stays taken when the rider asks again, and a rider who was already invited keeps the agreed fare and the ride; crew windows no longer count the same part-payment twice; a late message about an earlier step no longer changes whom the rider is shown to pay; when two riders arrive together, both get the automatic payment reminder.
# Wuber/Drive/Net.lua onRequest (a covered fare is quoted 0), Wuber/Net/Requests.lua acceptArgs and AcceptRequest (every A for it names 0), Wuber/Net/Rides.lua heardAccept (0 shown as free)
# Wuber/Net/Requests.lua W.RestoreIncoming (raincheck id and whole fare kept), Wuber/Drive/Core.lua snapshot and restore (invited rows saved)
# Wuber/Drive/Team.lua queue (a crew state goes behind a queued payment), Wuber/Net/Rides.lua heardStage (an earlier stage after a later one changes nothing)
# Wuber/Drive/AutoLines.lua once (a reminder refused only by the 2-second gap is looked at again)
Player text: none
Restart: no

For: everyone
Changelog: Wuber Eats: a Mage the game marks Away is paused (not offered to buyers; an order is answered busy at once), and a Mage who lets 2 orders in a row run out has Delivering switched off with a line saying so. A Mage who logs out mid-order: the buyer is told within about a minute and can order from another Mage (no 30-minute wait). A Mage with no Conjure Water or Conjure Food spell (and nothing conjured) sees Start delivering off, with the reason. The first-session tips and the "Have a Warlock friend?" card wait while an Eats offer or order is live.
# Wuber/Eats/Mage.lua Eats.PauseReason (Away), the "on 0" beacon while Away and "on 1" when back, Eats.CanDeliver, Eats.ForgetCourier
# Wuber/Eats/Order.lua heardO answers busy while Away; mageMissed (Eats.TUNE.missedOff = 2); bounced: "No player named" for the Mage of a live order ends it as "gone"
# Wuber/UI/Eats/Card.lua, Wuber/UI/Eats/Console.lua: Start delivering off with the reason; the console's Away line
# Wuber/UI/Kit.lua UI.EatsLive; UI.MayOpen holds "coach" and "frontDoor" while it is true; Wuber/UI/Coach.lua steps both away when an order goes live
# Wuber/Locales/*.lua four new lines
# tests/eats/fixes_282_test.lua
Player text: Wuber Eats is more dependable: a Mage who is Away is no longer offered to buyers, and a Mage who misses two orders in a row stops delivering until they turn it back on. If your Mage logs out mid-order, you hear about it within a minute and can order from another Mage. Mages who have not learned a Conjure spell yet are told why they cannot start delivering, and the first-time tips no longer cover an order.
Restart: no

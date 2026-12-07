For: everyone
Changelog: Wuber Eats carries rank and stock readiness on the wire and keeps the buyer's and Mage's delivery fee in sync.
Player text: When a Mage changes the delivery fee, Wuber sends an update and keeps the fee from the last sent beacon on each offer so both sides see the same fee.
# Wuber/Eats/Mage.lua:71-89 (BeaconFee and SetFee), Wuber/Eats/Mage.lua:125 (lastBeaconFee), Wuber/Eats/Order.lua:416 (heardO uses BeaconFee)
Restart: no

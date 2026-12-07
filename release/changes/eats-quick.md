For: everyone
Changelog: Wuber Eats now shows toasts (and plays the chime when Sound is on) when an order arrives or is answered, confirms "/wuber eats on", explains the Eats setting, opens Settings when you tap the off card, and adds a "Deliver as a Mage" button in Settings (Riding) for Mages.
# Wuber/Eats/Order.lua:436-437 (Mage toast + chime respecting W.db.sound), :275,:457,:467 (buyer toasts)
# Wuber/Eats/Switch.lua:46-47 (/wuber eats on prints "Wuber Eats is on.")
# Wuber/UI/Settings/Rows.lua:1508-1514 (Eats description + Mage-only Deliver as a Mage row)
# Wuber/UI/Eats/Card.lua:212-227 (off card tap opens Settings at the Eats row)
Player text: **Wuber Eats** now alerts Mages with a toast and chime when an order arrives, notifies buyers with a toast when a Mage accepts, declines or does not answer, confirms `/wuber eats on`, explains the Eats setting, opens Settings when you tap the off card, and lets Mages find **Deliver as a Mage** under Settings > Riding.
Restart: no

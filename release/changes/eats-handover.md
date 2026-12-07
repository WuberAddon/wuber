For: everyone
Changelog: Wuber Eats checks the conjured water and food in the trade window, warns the buyer if an item does not match or needs a higher level, ticks rows only for full stacks of the ordered item, and follows the active trade or target when a Mage has multiple orders.
Player text: **Wuber Eats trade check:** warns you before trading if the Mage puts in water or food you did not order or cannot use at your level, ticks rows only for full stacks of the ordered item, and follows the buyer you are trading with or targeting when delivering multiple orders.
# Proof: Wuber/Eats/Handover.lua:270-360 (TradeTicks checks exact item id for ranked rows and stacks of 20; TradeWarning checks target trade slots against buyer level and ordered rows; ActiveOrder follows open trade, then target, then oldest)
# Proof: Wuber/UI/Eats/Handover.lua:160-196, 280-310 (DrawHandover follows ActiveOrder and shows other accepted orders' lines; DrawStrip shows TradeWarning under Type %s without blocking trade)
# Proof: Wuber/UI/Eats/Tracker.lua:183-190 (DrawTrack follows ActiveOrder)
# Proof: Wuber/Eats/Handover.lua:170-185, 220-240 (bag-change delivery proof requires an Accept via TRADE_ACCEPT_UPDATE and no cancel via TRADE_REQUEST_CANCEL / ERR_TRADE_CANCELLED)
Restart: no

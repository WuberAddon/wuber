For: everyone
Changelog: Wuber Eats: the Mage console shows what you can conjure and each water or food in your bags with its own count, and offers show the buyer's level and how many stacks are ready or left to conjure.
Player text: **Wuber Eats Mage console and offers:** Mages now see the best water and food they can conjure, one line for each water and food in their bags with its own count, and on each order the buyer's level and how many stacks are ready or still to conjure.
# Proofs:
# - "best water and food they can conjure": Wuber/UI/Eats/Console.lua:232-244 (Eats.CanMake -> "Water: up to %s", "Food: up to %s")
# - "one line for each water and food in their bags with its own count": Wuber/UI/Eats/Console.lua:167-176, 246-260 (bagRows -> one line per item id)
# - "buyer's level and how many stacks are ready or still to conjure": Wuber/Eats/Order.lua:559-601 (Eats.OfferText, offerRowsText)
# - E2 waiting offers shown first: Wuber/UI/Eats/Shop.lua:531-540
# - E4 stock >= 20 minus reserved: Wuber/UI/Eats/Shop.lua:145-148, Wuber/UI/Eats/Card.lua:151-155, Wuber/Eats/Mage.lua:116-140
Restart: no

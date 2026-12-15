For: drivers
Changelog: A chat line asking for a portal together with food or water is no longer invited by itself: it waits as a lead, unless you or a Mage in your crew can supply it through Wuber Eats.
# Wuber/Drive/Queue.lua:710 (a portal request that needs supplies goes to DR.Lead and returns before any invite)
# Wuber/Drive/AutoReply.lua:923 (NeedsMageSupplies: the food and water words, your own Eats delivery, an online crew Mage courier)
# Wuber/Drive/LineTest.lua:93 ("What would this line do?" answers "lead" for the same line)
Player text: A chat line asking for a portal with food or water now waits for you as a lead, unless you or a Mage in your crew can supply it through Wuber Eats.
Restart: no

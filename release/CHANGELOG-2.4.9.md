# Wuber 2.4.9

This is everything since Wuber 2.4.8 (the v2.4.8 tag), newest first. Nothing here is in 2.4.8. 2.4.9 only fixes things that went wrong in 2.4.8; it adds no new settings and no new effects. These changes have passed the automatic tests in the test game; they have not been tried in the real game yet.

**Upgrading from 2.4.8:** just replace the folder. This update adds no new addon files, so a `/reload` is enough; a full game restart is not needed. (Coming from 2.4.7 or older: exit the game completely and start it again once, for 2.4.8's new files.)

## For drivers
- **The crew screens say a disconnected crew member is offline:** the Ready checklist counted a disconnected member and ticked "Crew: all 2 in your group." beside the red Open line, and the Crew page showed nothing for them. The checklist now counts only the members who can click, and the Crew page says "offline" in red. (#365)
- **A disconnected crew member no longer counts:** the game keeps a disconnected player in the group, and 2.4.8 counted them as one of the helpers who click the portal, so a driver could stay open and take riders with nobody there to click. Now a crew member counts only while they are online. If one disconnects while you are open, the Drive screen says "Paused: crew not complete" and you are open again by yourself once they are back. (#363)
- **The Drive welcome page no longer promises driving alone:** a Warlock who has not set up driving read "Drive alone, with friends, or multibox", and the "Just open the console" tip said "drive on your own", although Open needs two others in your group since 2.4.8. The page now reads "Drive with friends or multibox", and the tip says Open needs two others in your group. (#361)
- **The trade line no longer says "waiting for free":** in a trade with someone who owes nothing, the big button read "waiting for free", or "free is due" when they put money in. It now names an amount only when one is due. (#360)
- **The small console's Open is greyed out while the crew is not in the group,** as the Drive screen's Open already was, and its tip gives the same line: "Open needs 2 others in your group to click the portal: invite them from Crew." Before, it looked clickable and every click was refused. (#359)
- **The soul-shard crystal stops turning during an automatic pause** (crew not complete, away, in an instance, on a flight), as it already did for a pause you set yourself, and comes back when the pause ends. (#355)
- **Crew page lines are no longer cut short:** a crew member's "not heard lately · not in your group" line and the "Just you" line ("You need two others in your group to click the portal before you can open.") now wrap instead of ending in "...". (#358)

## For everyone
- **Reduce motion stops the arcane effects at once:** switching on Settings, Sound, "Reduce motion" with a Wuber screen open left the effects turning until the page was closed; switching it off after a `/reload` left them still. They now follow the switch straight away. (#357)
- **How you hear about 2.4.9:** the update notice ("Wuber 2.4.9 is out. Get it on CurseForge.") learns the new version from other Wuber users you meet, once enough of them run it. It shows once.

## For developers
Nothing here is visible in the game.
- The rank card emblem test now draws the rank card, and new guard tests cover the 2.4.9 upgrade: version checks, the update notice and rides between copies on different versions (#354, #356).
- An opt-in long soak test runs a driver's day and a rider's long wait; a quick check of its budget model runs in the normal suite (#364).

## Things to try if you want to double-check
- As a driver with a full crew, open, then have a crew member log out: the Drive screen says "Paused: crew not complete"; when they log back in, you are open again.
- With the floating button kept on screen while closed and no crew in the group: the small console's Open is greyed out and its tip says what is missing.
- With a Wuber screen open, switch "Reduce motion" on and off: the effects stop and start at once.

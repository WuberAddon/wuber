# Wuber 2.4.8

This is everything since Wuber 2.4.7 (the v2.4.7 tag), newest first. Nothing here is in 2.4.7. These changes have passed the automatic tests; the arcane effects were looked at in the real game while they were built, the rest only in the test game.

This update adds new addon files (`Wuber/Media/fx/arcane_tether.tga`, `Wuber/Media/fx/constellation.tga`, `Wuber/Media/fx/dimensional_rift.tga`, `Wuber/Media/fx/hourglass.tga`, `Wuber/Media/fx/portal_key.tga`, `Wuber/Media/fx/soulshard.tga`, `Wuber/Media/fx/summon.tga`, `Wuber/Media/fx/title_emblems.tga` and `Wuber/Media/fx/wisp_swarm.tga`), so the game needs a full restart, not just a `/reload`.

**Full game restart needed for 2.4.8:** exit the game completely and start it again. A `/reload` is not enough.

## What changes, and what is on by default
- **Changes what you see without any setting:** new arcane effects on the rider and driver screens (on when Settings, Sound, "Effects" is Full, the default; Light holds them still, Off hides them).
- **Changes what drivers can do:** when selling, a driver now needs 2 helpers in their group before they can open. Until then "Open" is greyed out and says what is missing.
- **Settings:** nothing new. The existing "Effects" row (Full, Light or Off) turns the new effects down or off.

## For drivers
- **Drivers can only list when their crew is ready (selling only; Raid summons is unchanged):** a summon needs two more players to click the portal, and a rider has nobody at your place to help, so you now need 2 helpers in your own group (your crew; riders in the group do not count) before you can open and appear in riders' lists. Until then "Open" is greyed out, and its tip, a click on it, the Drive screen and the Ready checklist say "Open needs 2 others in your group to click the portal: invite them from Crew." If your crew drops below 2 helpers while you are open, the Drive screen says "Paused: crew not complete": no new invites or automatic whispers, and you leave the list, but a ride already going on finishes normally. When the crew is back, you are open again by itself. Saved settings are kept. The setup wizard's "Just me" card now says "You need two others in your group to click." (#349, #351)
- **Arcane effects on the driver screens:** the summoning circle turns on the queue row of the rider you are summoning; when that rider takes the summon and lands, a rift opens once over their row and a portal key turns beside it. Wisps drift around the status dot while you are open, and an hourglass of stars sits beside "Riders · N in progress" while riders wait. Your driver title shows as an emblem with a ring of stars on the rank card, on the Earnings page title and, once you have a confirmed summon, on the Trips page and the Azeroth Wrapped card.
- **Soul-shard crystal beside the shard count:** a small soul-shard crystal now sits right beside "N shards" in the Drive screen's status strip and in the small floating console, inside the count's own space. It follows the number when the strip's words change or the window is resized, and it no longer hangs over the edge of the hero card or the small console. It shows for a Warlock who is open, not paused and not in combat. The small console and its pills keep the same size as before.
- The row menu on the Drive tab no longer grows over the "Sell summons" / "Raid summons" switch: a long menu scrolls inside its sheet instead. (#343)

## For riders
- **Arcane effects on the rider screens:** while you wait for a driver, wisps swirl behind the portal disc. Once a driver is found, an hourglass of stars shows while they are on the way, a summoning circle draws itself behind the portal picture while the summon is cast, a rift tears open once when the portal opens, and a portal key shows when the portal is ready to take. A glowing tether runs along the step bar to the step you have reached. On the Confirm screen a soul-shard crystal sits on the driver card's disc.

## Effects setting
- All the new effects follow Settings, Sound, "Effects": **Full** shows them all and lets them move; **Light** holds them still and hides the wisps and the ring of stars; **Off** turns them off. "Reduce motion" also holds them still. The one-time rift never plays in combat or below Full. None of the effects can be clicked or covers a button.

## For developers
Nothing here is visible in the game.
- The bug hunt's own tooling: a quiet start, promises that read the loaded version, and a click helper that closes cards in the way.
- More guard tests for the public chat rule, Regulars, the truncated totals fix, the line test, Trust and Notes (#334, #335, #336).

## Things to try if you want to double-check
- Effects on Full, Light and Off: on Full the effects move; on Light they hold still; on Off they are gone.
- As a driver without a full crew: "Open" is greyed out and says "Open needs 2 others in your group to click the portal: invite them from Crew." With 2 helpers in the group it can be pressed; if one leaves while you are open, the Drive screen says "Paused: crew not complete".
- The shard count at both window widths and in the small console: the crystal sits beside the number and inside its strip.

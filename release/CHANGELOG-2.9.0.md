# Wuber 2.9.0

**Important: after updating, close the game completely and start it again once.** Typing `/reload` is not enough this time, because this update adds new addon files and artwork.

## Living Themes
- **Nine painted themes for the Wuber window:** Open **Settings, This window** (**Living skins**) to pick from Arcane Plasma, Fel Fire, Liquid Gold, Molten, Frost, Shadow, Daylight Deluxe, Midnight Neon, and Colourblind-Safe. Each theme shows a live animated mini preview, and nothing changes until you pick one. Your chosen theme stays across logins and `/reload`.
- **Keeps the phone shape and readability:** Every theme keeps the same rounded phone shape, buttons, and layout with a crisp outer edge. Inside the screen, a thin 2 px glowing edge rises slowly, painted art fills the empty spaces (the map, the Drive header, and the space below your last card), and the tab bar stays one clean solid strip with the active tab in bold. Text always sits on solid panels so every word stays easy to read in every theme, including Daylight Deluxe, and visual effects never draw over text.
- **Particles, colourblind switch, and previews:** Pick your particle level (**Off**, **Low**, **Medium**, or **High**), turn on the colourblind-safe palette switch, play a 20-second preview of every effect with `/wuber theme test`, or open the one-screen chooser with `/wuber theme setup`. With **Reduce motion** on or particles **Off**, everything stays still.

## GLOW UP
- **Riders' tips light up their driver:** A ride with a tip of at least 10% of the fare adds 1 bar to the driver's GLOW UP (a BALLER MODE tip adds 3 bars and always at least one whole tier). Bars build across four tiers: **LIT** (1), **GLOWING** (3), **BLAZING** (6), and **SUPERNOVA** (10).
- **Five gold stars and escalating effects:** From the first tipped ride, every lit driver gets five gold stars over their head, with each tier adding more: a soft halo (LIT), a warm gold beam rising from the feet and pulsing stars (GLOWING), an amber beam, amber floor aura, drifting embers, and circling stars (BLAZING), and a chest starburst with sweeping searchlights, swirling floor vortex, and front flares shifting from gold to white-hot to violet with fast-orbiting white-gold stars (SUPERNOVA). Never more than three effects run at once over one driver, and a tier-up plays a floor shockwave and chest burst that everyone nearby with Wuber 2.9.0 can see.
- **No fade below SUPERNOVA:** LIT, GLOWING, and BLAZING never fade on the road or while parked. SUPERNOVA lasts 60 minutes on the road, each tipped ride adds 10 minutes (up to 2 hours at most), and when it burns out it drops back to BLAZING so you can build it again.
- **Console chip, quiet lines, and settings:** Drivers see their tier (and SUPERNOVA minutes left) on a chip on their console, with all ten bars in its tooltip. Quiet chat lines note when a ride keeps a tier or when SUPERNOVA burns out, without toasts or sounds; rides without a tip change nothing and are never mentioned. Two new switches in **Settings, Riding** let you control it: **Show my GLOW UP** and **Show GLOW UP on other players** (both on by default). With **Reduce motion** on, the five stars and tier effects stay still.

## Window size and text fit
- **Pick your size on first open:** The first time you open Wuber, a small card beside the window lets you choose **Small**, **Medium**, **Large**, or **Fit my screen** (and drivers can pick their driving window size there too). Clicking changes the window right away; **Done** or the **x** closes the card for good. Existing players see the card once; it waits its turn behind the first-open guide and other cards and never appears during a ride or a fight.
- **Size controls in Settings:** Change the window size any time from the new **Size** row in **Settings, This window** (above the Window size slider), and change the driving window size (**Small**, **Medium**, or **Large**, with **Reset**) in **Settings, Driving**. New players start at 100% (Medium); any size you already saved is never changed.
- **Text fits at every size, in every language:** Wuber now measures text at the size the window is actually drawn at and refits it the moment you change the size or your game's UI scale, so nothing gets cut off, overlaps, or bunches up at the smallest or largest sizes across all nine languages. The driver setup title stays clear of its step dots in Spanish and French, the Drive console status line keeps its gold and "Last ride" words whole at the smallest size, long crew lines wrap cleanly in Portuguese, French, and Russian, and in Korean and Chinese the lines below today's takings and below a ride's fare stand clear.

## Christmas Santa hat
- **Festive hats on 24–25 December:** On Christmas Eve and Christmas Day, everyone with Wuber wears a Santa hat over their head (hidden in combat and instances, stacking neatly above BALLER shades). You can turn it off under **Settings, Sound and effects** (**Christmas hat**, on by default) or preview it locally any time with `/wuber xmas` (`on` or `off`).

## Realm type learned by itself
- **No setup needed:** Wuber now works out your server's realm type automatically from the Wuber Helper's list of servers, from 3 or more other Wuber players on your server, or from the realm type picked in the Helper. Only when nothing knows it yet does a small one-tap card ask once for that server. Your own pick always wins, and a learned type is never passed on to other players.

## Wuber Eats
- **Finds Mages faster:** When you are low on food or water (sitting down to eat or drink, or health or mana under half with none in your bags), Wuber now listens quietly for delivering Mages even with its window shut—sending nothing while listening, never starting during combat, never in dungeons or raids, and stopping about 30 seconds after you are no longer low—so the food and water cards and the minimap mark can show them right away. Opening Wuber Eats also asks once (at most once a minute, with no whispers) so delivering Mages appear within seconds instead of up to a minute; Mages on older versions continue to work as before.

## Wuber Helper
- **Clear message when no character is ticked:** When the Wuber Helper is installed but has no driver list yet (no character ticked in it), the signal bars now turn amber instead of red and tell you how to fix it: open the Helper from its icon by the clock, tick this character, then type `/reload`. Tapping the bars opens the help page instead of the download link.

## Fixes
- Request summon works on the first click for players with a UI pack, ultrawide or multi-monitor setup, and /wuber status says whether the Request button is ready.

More guides and details are on [wuber.io](https://wuber.io/) · [Get Wuber on CurseForge](https://www.curseforge.com/wow/addons/wuber)

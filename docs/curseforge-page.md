# CurseForge page text

The text of Wuber's CurseForge description, as a plain file so it can be reviewed in a pull request. The one-line HTML to paste into the CurseForge editor (Source view) is `release/curseforge-page.html`; keep the two in step. The text for the changelog box is in `docs/release-notes-2.5.1.md`.

Rules for this page: never describe Wuber's price and never call Wuber free (only the separate OpenMap addon is free); every claim must match the current release and the code; features listed under "Not yet tried in the real game" in the release notes are not promoted here; the pictures are uploaded on the project's Images tab and are retaken for each release.

## Title (the CurseForge project name)

Wuber - Warlock Summons

## Short description (the CurseForge summary box, under 60 words)

<!-- SHORT-DESCRIPTION-START -->
Wuber connects players who want a Warlock summon with players who sell them on WoW Forever, with rider and driver tools in one download, even when public chat channels miss each other. Riders see open drivers, prices and flight times in one window and on the maps; drivers get one big button that walks through each step.
<!-- SHORT-DESCRIPTION-END -->

## Description (paste from here down)

<!-- DESCRIPTION-START -->
Wuber connects players who want a Warlock summon with players who sell them on WoW Forever, even when public chat channels miss each other.

Riders see who is summoning, where to and for how much, and book from a window or the maps. Drivers get one big button that walks through each step.

Type `/wuber` (or `/ride`) or click the minimap button to open it; a short first-open guide shows the main screens.

## For riders

- **See open drivers:** who is summoning, where to, their listed price, their driver title (Learner, Cabbie, Black Cab, Chauffeur or Has The Knowledge) and, once enough summons have been timed, how long they usually take ("Usually about 45 sec").
- **Compare with flying:** Wuber shows how long flying there would take and cost, with "continues by boat" or "continues by zeppelin" where the route crosses the sea. Open drivers also show on the world map (a "Wuber only" switch dims the rest) and as price tags on the flight master's map.
- **Book and follow your ride:** press the main button. Wuber accepts your driver's group invite for you and shows where the ride is ("Finding a driver", "Accepted", "Summoning", "Portal open", "Arrived") on a bar at the top. While you wait it says "Stay put" and "Accept the portal when it pops up."
- **You stay in charge of your gold:** Wuber never trades for you. It shows what you owe while you type the amount into the trade window yourself, dims the pay card and warns you if a stranger opens a trade, and keeps track of part payments, change and trips.
- **The driver list (new, not yet tried in the real game):** under the list, "Sort: Price" or "Sort: Ready now" and a "Free only" chip; a driver can add a short note that shows after their place and on the Confirm card; "Seen in the last 48 hours" names places where two or more drivers were open, never a driver. Drivers set their own price and note, and Wuber can't check them. Settings, Riding, "Show drivers' notes" turns the notes off.

## For drivers

- **One big button:** each click does the next step (invite, greet, summon, thank, remove from the group) and holds back when a rider already has a summon waiting. Wuber never casts or trades for you: every cast and trade is your own click. Summoning still needs a Warlock and people at the destination to click the portal.
- **Find buyers:** take bookings from riders, or pick up buyers from whispers and chat. Auto mode invites by itself only when a whisper clearly asks for a ride; anything it is not sure about waits in your list as a lead you can click, and "Oops, wrong invite" on a rider's row sorts out a mistake.
- **Run it your way:** with Warlock friends, or with several game windows of your own as a crew. "Raid summons" lets you run summons for your own raid at no charge, with the Warlocks you pick.
- **Bring 2 helpers:** a summon needs two more players to click the portal, so a driver needs 2 helpers in their group before they can open. Until then "Open" is greyed out and says what is missing.
- **See how you are doing:** the Drive tab shows your gold per open hour, a "Best hours" grid and, once enough summons are counted, your own average summon time ("Your summons"). Your driver title comes from summons that riders confirm.
- **Note for riders (new, not yet tried in the real game):** Settings, Driving, "Note for riders" is empty, so nothing is added, until you type one. Every Wuber user on your realm and faction sees it while you are open. "What riders see about you", right above "List me in Wuber's starter list", says plainly everything riders can see while you are open.

## Simple mode and Advanced mode

Wuber now starts in Simple mode. Riders see the map, the drivers and one main button; drivers see the big button and their queue. Everything else is one switch away: Settings, "Advanced mode" (or type `/wuber advanced`). Switching changes none of your settings, ends no ride and closes no driver. On the Drive tab the hero card and the big button sit in the same place in both modes, so switching during a fight moves nothing. The Settings search box ("Ask or search") also understands plain questions such as "how do I turn off sounds?".

## Install and update

1. Install Wuber for the WoW Forever client (Interface 16001) from CurseForge, or put the `Wuber` folder in your game's `Interface/AddOns` folder.
2. In game, type `/wuber`, or bind a key under "Wuber" in the game's Key Bindings list. Options, AddOns also has an "Open Wuber settings" button.
3. **After updating, exit the game completely and start it again.** A `/reload` is not enough for new addon files; if you only reload, Wuber says "Restart the game to finish updating Wuber."

## What is new in 2.5.0

- **Wuber 2.5.0 adds new addon files: exit the game completely and start it again. A `/reload` is not enough.**
- Wuber now follows your game's language: German, French, Spanish (Spain and Latin America), Portuguese (Brazil), Russian, Korean, Simplified and Traditional Chinese. An English client sees no change. Every translation is machine-made, and corrections are welcome (see CONTRIBUTING.md, "Translations"). Russian, Korean and Chinese use the game's own font. Prefer English? Settings has "Show Wuber in English".
- A new Clickers tab lists Warlocks whose crew is short, and you can offer to click for them. Settings, Riding, "Show the Clickers board" turns it off.
- Fixes for paused drivers, payments, small screens and chat reading. The changelog has them all.

## What is new in 2.4.3

- **Wuber 2.4.8 adds new addon files: exit the game completely and start it again. A `/reload` is not enough.**
- 2.4.8: new arcane effects on the rider and driver screens, and a soul-shard crystal beside the shard count. Settings, Sound, "Effects" turns them down (Light) or off.
- Simple mode by default, with "Advanced mode" one switch away.
- A calmer look: Ride, Trips and Drive tabs at the bottom, flat cards, "Reduce motion", a "Theme" switcher in Settings ("Classic", "Daylight", "Night", "Fel" — applies live without `/reload`), and a bar at the top that follows your ride.
- Price tags on the flight master's map, and a "Wuber only" view of the world map.
- Real summon times from drivers, and driver titles confirmed by riders.
- Key bindings, a more careful Auto mode, and rides that survive a `/reload`.

The full list is in the changelog.

## Not yet tried in the real game

Some 2.4.3 changes are built and pass their automatic tests but may not have been seen in the real game yet, so please do not count on them: the crew and raid fixes, the rain check after a failed ride, the offer of a faster summon during a flight, the whisper back to a public request, the mail note for riders who left owing, Group Finder (a preview, off by default) and Wuber with the game's Gamepad UI turned on. The changelog has the details.

## Good to know

- The game does not let an addon cast, trade or chat for you. Wuber lines up the next step and you click. The one chat line Wuber sends by itself is a whisper back to someone who clearly asks in public chat for a summon to your place (not yet tried in the real game; Settings, Driving, on by default; never in combat, in a raid, in an instance or during a ride; you can turn it off). With Also answer portal requests on in Settings, Driving (on by default), Wuber treats a mage portal request for your place like any summon request: the same one whisper (and the same group invite when Invite public chat riders is on). With Skip requests that offer less than my price on in Settings, Driving (on by default), a request in public chat or in a whisper that names a price below yours, like 70s when you ask 1g, gets no invite and no whisper. With that switch off and a Lowest price I accept set (Settings, Driving), someone who offers less than your price but at least that lowest price gets the ride for what they offered, and is never told your own price.
- Settings, Driving, "Pause driving when I am away, in an instance or on a flight" (on by default; you can turn it off): while you are away (AFK), inside a dungeon, raid, battleground or arena, or on a flight path, Wuber does not invite or whisper riders for you, and a helper in your crew does not pass public requests on. The Drive screen says "Paused: away", "Paused: in an instance" or "Paused: on a flight". A public request that comes in during the pause is not kept as a lead. When you are back, out of the instance or landed, Wuber carries on by itself as it was before. Whether you are online as a driver is not changed.
- Settings, Riding, "Show sellers heard in chat (preview)" (off until you turn it on): Home shows a block called "Heard in chat" under the drivers with players who offered a summon in public chat. They are not Wuber drivers: never in the driver list, on a map, in a count or in a ride, and Wuber cannot check them. A row lasts 5 minutes; nothing about them is saved or sent. The "Whisper" button sends one whisper from you, only when you click it. Not yet proven in the real game; needs a full restart.
- Settings, Driving, advanced, "What would this line do?": a box where you type or paste a chat line, choose "Public chat" or "Whisper", and see what Auto mode would do with it: "Would invite", "Would hold as a lead", "Would skip" or "Would ignore", with a short reason. It uses the same reading Wuber uses for real lines, your price, "Lowest price I accept" and the pause. It sends nothing, invites nobody and changes no queue, lead or saved setting, and the line you type is not saved.
- On WoW Forever, custom chat channels do not always reach players on other realms, so Wuber also uses hidden addon messages and Wuber chat adverts. Hidden addon messages are held back during raids and boss fights and sent afterwards, so a driver may sometimes appear a little late.
- Wuber works on its own and is best with the separate OpenMap addon, which adds driver pins to the world map: [OpenMap](https://www.curseforge.com/wow/addons/openmap).
- To report a bug, use "Report a bug" in Wuber's Settings.

<!-- SOURCE-LINK-PLACEHOLDER-START -->
**PLACEHOLDER, FILL IN BEFORE PUBLISHING (docs/RELEASING.md, "Placeholders"):** the link to Wuber's public source code and issue tracker goes here once the maintainer has made the new public repository. Do not publish the page with this line still in it.
<!-- SOURCE-LINK-PLACEHOLDER-END -->
<!-- DESCRIPTION-END -->

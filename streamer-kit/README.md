# Wuber Streamer Kit

Everything a player needs to stream World of Warcraft: Forever with Wuber, without showing other players' names, chat or whispers by accident.

[Wuber](https://wuber.io/) is a World of Warcraft: Forever addon that books a Warlock summon like a ride. Get it on CurseForge: https://www.curseforge.com/wow/addons/wuber

## What is in the kit

| Part | Where | What it does |
|---|---|---|
| OBS scenes | `obs\` | An importable scene collection: Live (game capture only), Starting soon, Be right back (the AFK scene), Auto away (for auto-protect), Privacy screen, and the masks. No profile, no stream keys, no accounts. |
| Wuber panel | `overlay\panel.html` | A small on-screen card with the Wuber logo and the CurseForge link. |
| Bottom bar | `overlay\bottom-bar.html` | A purple strip along the bottom that hides where the Windows taskbar can pop up, with short lines about Wuber. |
| Privacy masks | `overlay\masks.html` | Solid boxes over the places other players' names can show. You drag them onto a screenshot of your own game. |
| Checks | `tools\check_collection.py` | Proves a scene collection has no Display Capture and no web browser in it. |
| Guides | `guides\` | OBS setup, auto-protect, privacy settings in the game, a private chat pop-up, titles and descriptions, chat commands, Stream Deck, Shorts. |
| Stream Deck icons | `deck\icons\` | 17 key icons in the Wuber look. |

## Set up in 5 minutes

1. Install [OBS Studio](https://obsproject.com/) if you do not have it, and unzip this kit somewhere that will stay put (moving it later means redoing step 2).
2. Open PowerShell in the kit folder and run `powershell -ExecutionPolicy Bypass -File obs\set-kit-folder.ps1`. It writes two `-READY.json` files that point at your folder.
3. In OBS: Scene Collection, Import, and pick the file for your canvas (Settings, Video, Base resolution): `Wuber-stream-4k-READY.json` for 3840x2160, `Wuber-stream-1080p-READY.json` otherwise. Import, **then choose it in the Scene Collection menu** ("Wuber stream 4K" or "Wuber stream"). Until you do, OBS stays on your old collection. The purple bar at the bottom hides the Windows taskbar if it pops up; change its lines in `overlay\bottom-bar-lines.txt`.
4. In the scene Wuber - Live, double-click Wow game capture, choose Capture specific window and pick the World of Warcraft window. Do the same for Game audio. Then open Mic/Aux and pick your microphone: it starts on the Windows default, which may not be the one you want.
5. Set the in-game options in `guides\PRIVACY-IN-GAME.md` (a few minutes, once).
6. In WoW press Print Screen (saved in the game's `Screenshots` folder). Open `overlay\masks.html?edit=1` in your normal browser, press **Use a screenshot**, drag boxes over the chat and anything with other players' names, and press **Save masks**. Save the downloaded `masks-config.js` into the `overlay` folder, then set the size and refresh the masks in OBS (`guides\SETUP-OBS.md`, section 5). Other players' names show in General, Trade, LookingForGroup and whispers, so the chat window needs a mask or must be moved off the streamed window.

The logo file is in the download zip. If you use the files straight from the Wuber repository, copy `brand/Wuberlogo-square-512.png` to `overlay\wuber-logo.png` first.

## Test with a recording first

Do not test live. Record a minute with your chat, whispers, trade window and friends list open, then play the file back and pause at each moment. If any other player's name or words are readable, move a box and record again. The full steps are in `guides\SETUP-OBS.md`.

## Do not go live with the starting boxes

They are good guesses, not measurements of your screen.

## Safety

The kit is files and guides that run on your own PC. It adds nothing to Wuber and connects no players to each other: no bot, no shared Discord server, no private messages between players, and no viewer-to-player feature. Bookings stay inside the game. The chat commands in `guides\CHAT-COMMANDS.md` only answer your own viewers with a link. Please do not ask viewers for character names, Battle.net tags or personal details, and do not move them into private messages.

## Chat stays off the stream

Viewers' chat is for your own screen only. The kit's scenes capture the game and the kit's own cards, never a chat window or chat box.

**On Twitch, never show chat or alerts from other platforms, or links to other streaming sites, on your stream** (Twitch's simulcasting rules). A merged YouTube and Twitch chat is for you only, off stream. Platform rules change: check each platform's current rules before you go live.

## Where to get help

The Wuber website: https://wuber.io/. The Wuber Discord: https://discord.gg/FH6d3977nS

## Licence

The code in this kit (the overlay pages, scripts and tests) is under the GNU General Public License version 3, like Wuber. The Wuber logo and art are not under the GPL.

**Use the Wuber logo however you like** on your stream: overlays, panels, thumbnails, videos and posts. All we ask: please don't sell it, and don't suggest that Wuber endorses you. Thank you for spreading the word. The same words are in `NOTICE.md`.

World of Warcraft and Blizzard Entertainment are trademarks of Blizzard Entertainment, Inc. Wuber is a fan-made addon and is not made or endorsed by Blizzard.

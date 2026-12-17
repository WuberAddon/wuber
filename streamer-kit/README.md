# Wuber Streamer Kit

Everything a player needs to stream World of Warcraft: Forever with Wuber, without showing other players' names, chat or whispers by accident.

[Wuber](https://wuber.io/) is a World of Warcraft: Forever addon that books a Warlock summon like a ride. Get it on CurseForge: https://www.curseforge.com/wow/addons/wuber

## What this kit has been tested with

- **Tested:** Windows 11 and OBS 33.
- **Picture sizes:** the setup is checked for 1080p, 1440p and 4K. The full new-user walk-through in OBS was done at 4K, where the masks followed the game picture even with dark bars beside it. That walk-through used a still picture in place of the game.
- **Not tried yet:** capturing WoW Forever itself, the login cover with the real game, choosing a real microphone on the page, and the auto-protect macros. Windows 10 should work but has not been tried.
- **Other screen shapes:** ultrawide and other unusual shapes (21:9, 32:9) are not tried. The masks should still fit, but the Wuber panel and bottom bar may sit oddly.
- **OBS versions:** the login cover needs OBS 30.2 or newer; with an older OBS your game stays covered. Versions before 33 have not been tried.
- **Not supported:** Mac and Linux.

**Always:** Do a short test recording before your first stream and watch it back. Found a problem? Tell us on the Wuber Discord: https://discord.gg/FH6d3977nS

## Start here

1. Install [OBS Studio](https://obsproject.com/) if you do not have it. Open it once, then close it.
2. Unzip this kit to a place where it can stay: right-click the zip and choose **Extract All**.
3. Open the new folder and double-click **START HERE**.

That is the whole setup. START HERE puts the Wuber scenes into OBS for your own picture size and opens a page with four steps and a live checklist:

1. choose your microphone from a list;
2. open OBS, start the game and switch on Wuber's login cover marker;
3. drag boxes over the chat and other players' names on a picture of your own game;
4. record one minute and watch it back.

A fifth, optional step adds music.

There is nothing to import, no file to move and no number to type. Each step turns green when it is done, and anything still missing is listed in red.

### Your login screen never reaches the stream

Wuber - Live has a **login cover**: a "Back in a moment" picture that stays up unless your character is in the world.

- While you play, Wuber draws a tiny mark in the top-left corner of the game. Switch it on once in Wuber: **Settings**, **This window**, **Streaming: login cover marker**. A mask on the stream hides the mark, so viewers never see it.
- The black START HERE window looks for the mark in OBS several times a second. At the login screen, at character select, on a loading screen, after a disconnect or a crash there is no mark, so the cover stays up and your account name never shows.
- The game reaches your stream half a second late, so the cover is always up before the login screen could show.
- **Every time you stream, double-click START HERE first** (OBS may already be open) and **keep its black window open while you stream.** If it is not running, the game stays covered: you never show too much, only too little.

If Windows asks whether to run START HERE, choose **Run** (or **More info**, then **Run anyway**). It is a plain script that you can read: `setup\wuber-kit.ps1`.

## Music (optional)

Put audio files (mp3, ogg, m4a, wav or flac) in the kit's `music` folder, or press **Open music folder** on the START HERE page. They play shuffled, with a short fade between tracks, from an OBS source of their own called **Music**: under the game in Wuber - Live, louder on Starting soon and Be right back. Its slider in OBS's Audio Mixer sets how loud. An empty folder is fine. The kit never downloads music and never captures your desktop sound.

**Only play music you're allowed to stream.** Good free sources: StreamBeats (made for streamers), CC0 tracks on the Free Music Archive (no credit needed). Most Spotify or chart songs will get your stream or videos muted.

**Get free stream-safe music (optional):**

1. Go to https://streambeats.com, open any album, press "Download for Your Stream", then "Free Google Drive download". No sign-up, no payment.
2. Open the **Lofi** folder (calm music, 19 albums), right-click it and choose **Download**.
3. Google sends several zip files (Lofi-...-001.zip, -002 and so on): unzip all of them into the `music` folder.
4. From the same place, also save "StreamBeats Sync_Use License.pdf" into the `music` folder: your proof if a video gets a claim.

The other official route is Bandcamp: name your price, $0 is allowed, and it asks for an email.

The privacy screen, the masks and the login cover do not stop the music: it carries nothing private, and silence would only sound like a broken stream. To hear it yourself while you play: in OBS's Audio Mixer open **Advanced Audio Properties** and set Music to **Monitor and Output**.

## Away videos (optional)

Put video files (mp4, m4v or webm) in the kit's `videos` folder. While Be right back or Auto away is on, they play shuffled, one after the other, large on the screen, with a small "Back soon" label in the top left corner and the bottom bar on top. Your music waits while a video with sound plays. Switch to another scene and picture and sound stop at once. An empty folder is fine: you get the plain Back soon card.

- They play from an OBS source of their own called **Away videos**. OBS closes it in every other scene, so it costs nothing while you play.
- Viewers see everything in these files: watch each one first, and only play videos you're allowed to stream.
- 1080p is enough. Bigger files only make your PC work harder.
- A file that will not play is skipped.
- Keep START HERE open: it tells OBS about new files.

Set OBS up with an older kit? `guides\SETUP-OBS.md` says how to add the source.

### What START HERE does on your PC

- It adds **one** scene collection, "Wuber stream", to OBS. It never overwrites a file. Your other scene collections, your profile, your settings and your stream key are not touched.
- It makes OBS open on "Wuber stream". Your old scenes are still in OBS's **Scene Collection** menu.
- It keeps a copy of every file it changes in the kit's `backups` folder.
- It waits while OBS is open, and carries on when you close OBS.
- The page it opens comes from your own PC and talks only to your own PC. Nothing is sent to the internet, and the picture of your game never leaves the browser tab.
- Your microphone is off until you choose one by name. The kit never uses "Windows default", which is often a headset that sounds like a phone call.
- It switches on OBS's own remote control (Tools, WebSocket Server Settings) with a long random password, for the login cover. Only this PC uses it. If you already use it, for example for a Stream Deck, your port and password are kept. If Windows asks whether OBS may use networks, you can say no: the kit does not need that.

Moved the kit folder? Double-click START HERE again and it puts OBS right.

## What is in the kit

| Part | Where | What it does |
|---|---|---|
| START HERE | the kit folder | Sets OBS up and opens the page with the four steps and the checklist. |
| OBS scenes | made by START HERE | Live (game capture only, under the login cover), Starting soon, Be right back (the AFK scene), Auto away (for auto-protect), Privacy screen, and the masks. No profile, no stream keys, no accounts. |
| Wuber panel | `overlay\panel.html` | A small on-screen card with the Wuber logo and the CurseForge link. |
| Bottom bar | `overlay\bottom-bar.html` | A purple strip along the bottom that hides where the Windows taskbar can pop up, with short lines about Wuber. Change the lines in `overlay\bottom-bar-lines.txt`. |
| Music | `music\` and `overlay\music.html` | Your own audio files, played from the OBS source "Music". |
| Away videos | `videos\` and `overlay\videos.html` | Your own video files, played on Be right back and Auto away from the OBS source "Away videos". |
| Privacy masks | `overlay\masks.html` | Solid boxes over the places other players' names can show. You drag them onto a screenshot of your own game in step 3. |
| Guides | `guides\` | More about OBS, auto-protect, privacy settings in the game, a private chat pop-up, titles and descriptions, chat commands, Stream Deck, Shorts. |
| Stream Deck icons | `deck\icons\` | 17 key icons in the Wuber look. |
| Advanced | `advanced\` | For people who like to do it by hand: scene collection files to import yourself, the script that builds them, the command-line check and the kit's tests. You do not need this folder. |

## Test with a recording first

Do not test live. Step 4 of the page is a one-minute recording with your chat, whispers, trade window and friends list open. Play the file back and pause at each moment. If any other player's name or words are readable, draw the boxes again and record again.

## Do not go live with the starting boxes

Until you draw your own boxes in step 3, the masks are guesses, not measurements of your screen. A gold line across the picture says so.

## Safety

The kit is files and guides that run on your own PC. It adds nothing to Wuber and connects no players to each other: no bot, no shared Discord server, no private messages between players, and no viewer-to-player feature. Bookings stay inside the game. The chat commands in `guides\CHAT-COMMANDS.md` only answer your own viewers with a link. Please do not ask viewers for character names, Battle.net tags or personal details, and do not move them into private messages.

The scenes capture the game window and nothing else: no Display Capture, no Window Capture, no web browser and no desktop sound. The checklist on the START HERE page tells you if one of those is ever added.

## Chat stays off the stream

Viewers' chat is for your own screen only. The kit's scenes capture the game and the kit's own cards, never a chat window or chat box.

**On Twitch, never show chat or alerts from other platforms, or links to other streaming sites, on your stream** (Twitch's simulcasting rules). A merged YouTube and Twitch chat is for you only, off stream. Platform rules change: check each platform's current rules before you go live.

## Where to get help

The Wuber website: https://wuber.io/. The Wuber Discord: https://discord.gg/FH6d3977nS

## Licence

The code in this kit (the overlay pages, scripts and tests) is under the GNU General Public License version 3, like Wuber. The Wuber logo and art are not under the GPL.

**Use the Wuber logo however you like** on your stream: overlays, panels, thumbnails, videos and posts. All we ask: please don't sell it, and don't suggest that Wuber endorses you. Thank you for spreading the word. The same words are in `NOTICE.md`.

World of Warcraft and Blizzard Entertainment are trademarks of Blizzard Entertainment, Inc. Wuber is a fan-made addon and is not made or endorsed by Blizzard.

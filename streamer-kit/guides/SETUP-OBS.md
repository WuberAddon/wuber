# OBS setup: the long version

Most people only need the START HERE page: double-click **START HERE** in the kit folder and follow its four steps. This guide explains what happens behind those steps, what to do when something looks wrong, and the checklist to use before every stream.

## What the kit has and has not been tested with

The scenes are built by script and checked by script (every link between scenes and sources resolves, no Display Capture and no browser anywhere, the masks follow the canvas). START HERE was run against OBS 33.0.3: the scenes load with every scene and source, the masks land on the game picture, and a test recording shows them. Capturing the game itself has **not** been tried by the authors, so treat your first recording as a test. If something looks wrong, tell us on the Wuber Discord (see the README).

## 1. Get OBS

Install OBS Studio from https://obsproject.com/ and keep it up to date. Open it once and close it, so that it has made its settings. The login cover needs OBS 30.2 or newer: START HERE names your version and tells you if it is too old. The auto-protect plugin in `AUTO-PROTECT.md` needs a recent OBS (31.1.1 or newer at the time of writing).

The picture size you stream at is yours to choose (OBS: Settings, Video, Base (Canvas) Resolution). START HERE reads it and builds the scenes for exactly that size. Your stream keys and output settings are yours too: the kit never reads or holds them.

## 2. START HERE

Unzip the kit (right-click the zip, Extract All), open the folder and double-click **START HERE**. A small window shows what it does:

1. It finds OBS. If OBS is open it asks you to close it, and carries on by itself when you have.
2. It adds one scene collection, "Wuber stream", for your picture size. It never overwrites anything. If you already have a collection with that name, the new one is called "Wuber stream 2".
3. It makes OBS open on that collection. Your old scenes stay in OBS's Scene Collection menu.
4. It opens the START HERE page in your browser. Leave the small window open while you use the page.

You get these scenes:

- **Wuber - Live**: the game, the privacy masks and the Wuber panel. **The game sound and your mic are inside this scene only.**
- **Wuber - Starting soon**: night background and text, no game, no mic.
- **Wuber - Be right back**: the AFK scene. A gold "Back soon" card and the panel. **No game, no mic and no game sound.**
- **Wuber - Auto away**: a copy of Be right back. Only the auto-protect macros use it (`AUTO-PROTECT.md`), so they never undo your own AFK key.
- **Wuber - Privacy screen**: a full cover that says "Back in a moment".
- **Wuber - Masks**: sits inside Live. Do not use it alone.
- **Wuber - Game feed**: the game capture, half a second late (a Render Delay filter). It sits inside Live. Do not use it alone.
- **Wuber - Login cover**: the "Back in a moment" cover in Live. It is on unless the login cover sees your character in the world (below).

**Sound.** Because the game audio and the mic are inside the Live scene, OBS mixes them only while Live is on air. In every other scene they are silent by construction. Never add the whole-PC Desktop Audio: it would put every Windows sound on the stream. In OBS's Settings, Audio, leave Desktop Audio and Mic/Auxiliary Audio on Disabled: a microphone set there is on air in every scene.

**Music** (optional). The source **Music** plays the audio files in the kit's `music` folder, shuffled, with a short fade between tracks. It is in Live, Starting soon, Be right back, Auto away and the Privacy screen. It is quieter in Live, and the game sound is set a little below full so the two sit well together; check by ear on a recording. The Privacy screen and the login cover do not mute it: it carries nothing private. It is not Desktop Audio: only the files in that folder play.

To get free stream-safe music (optional): at https://streambeats.com open any album, press "Download for Your Stream", then "Free Google Drive download" (no sign-up, no payment). Right-click the **Lofi** folder and choose **Download**, unzip every part into the `music` folder, and save "StreamBeats Sync_Use License.pdf" there too. Only play music you're allowed to stream.

If the START HERE page says there is no Music source, add one to each of those scenes: Add, Browser, name it **Music**, tick **Local file** and choose `overlay\music.html`, tick **Control audio via OBS**, and in the other scenes use **Add Existing**.

**Away videos** (optional). The source **Away videos** plays the video files in the kit's `videos` folder, shuffled, in Be right back and Auto away only. It sits under the Back soon banner and the bottom bar, and it has "Shutdown source when not visible" ticked, so nothing is loaded in any other scene. The music waits while a video with sound plays.

If the START HERE page says there is no Away videos source, add it by hand: in Wuber - Be right back choose Add, Browser, name it **Away videos**, tick **Local file** and choose `overlay\videos.html`, size 1920 x 1080, tick **Control audio via OBS** and **Shutdown source when not visible**, stretch it to the whole picture, and drag it under **Back soon banner**. In Wuber - Auto away use **Add Existing**. Set its slider in the Audio Mixer like Music. Or close OBS and let the script do it (it keeps a backup, and `--dry` only says what it would do): `python advanced\obs\add_away_videos.py "your scene collection file"`

**Your microphone** (step 1 of the page). The scenes start with no microphone at all. Choose yours from the list on the page while OBS is closed. A Bluetooth headset microphone is marked, because it sounds like a phone call. You can also choose inside OBS: in Wuber - Live, double-click **Mic/Aux** and pick your microphone by name, never "Default".

## 3. The game picture

Start the game with OBS open on Wuber - Live. The scene looks for the World of Warcraft window by itself. If the picture stays black:

- click on the game once, then look at OBS again;
- close OBS and start it with **Run as administrator**, then look again;
- click the scene **Wuber - Game feed**, double-click **Wow game capture**, set Mode to **Capture specific window** and pick the World of Warcraft window; do the same for **Game audio**;
- check **Use anti-cheat compatibility hook** is ticked.

If Game Capture still cannot show the game, do not go live: never switch to Window Capture or Display Capture instead.

Run the game as a borderless or windowed-fullscreen window, not exclusive fullscreen: exclusive fullscreen hides every pop-up window you may use later (`CHAT-POPUP.md`).

**Dark bars beside the game.** If the game window is a different shape from your stream (for example a narrow window on a 16:9 stream), OBS fits the whole game inside the picture and leaves dark bars. Nothing is wrong, and the masks still land on the game. To fill the picture, give the game window the same shape as your stream in the game's graphics options, then draw the masks again.

## The login cover

The login screen shows your account name, and the game can drop to it at any time: a disconnect, a crash, a logout. The login cover keeps it off your stream by itself. You never press anything.

- **The mark.** In Wuber, **Settings**, **This window**, switch on **Streaming: login cover marker**. While a character is in the world, Wuber draws a tiny magenta and green block in the top-left corner of the game. Addons do not run at the login screen, at character select or after a crash, so the block cannot be there. A mask always covers that corner on the stream.
- **The watcher.** The black START HERE window talks to OBS on this PC only and looks at the game picture several times a second. It takes the cover off only while it sees the block. No block, a black picture, OBS not answering: the cover stays up.
- **The delay.** The game picture and the game sound reach the stream half a second after OBS gets them. The watcher puts the cover up well inside that time, so the cover is up before a frame of the login screen could reach viewers.
- **The backup.** Under the cover sits a second one (the page "Login cover backup"). It covers the game by itself a quarter of a second after the watcher goes quiet, for example if the black window is closed or stops.
- **On the START HERE page** the line "Login cover" is green while it works and red with the reason when it does not. Red means your stream shows "Back in a moment" instead of the game, never the other way round.

The delay costs some video memory on the graphics card: about half a second of pictures at your canvas size (more at 4K and 60 frames per second).

Optional: you can also stop the game remembering your account name on its login screen. The login cover does not need it.

The **Be right back** scene (and its Stream Deck key) is still yours for stepping away: the login cover does not replace it.

## 4. The "no browser, no Display Capture" check

The one rule of this kit is that **nothing but the game window is ever captured.** A Display Capture records everything on your screen, including toasts, e-mail and your browser. A Window Capture of a browser shows whatever page you open next. So the scenes have none of them.

The checklist on the START HERE page runs this check on your scenes every few seconds, as OBS has them now. The line **Only the game is captured** turns red and names the source if a Display Capture, Window Capture, Desktop Audio, a microphone set in OBS's Settings, a Browser Source with a web address, or a chat box is ever added.

The panel, the masks, the banner and the bottom bar **are** Browser Sources in OBS, but they are local files of this kit shown by OBS's own built-in page engine. They are not your web browser, they show no web page and they need no sign-in. The check accepts only those.

Also: do not leave a browser, Battle.net, a password manager, Discord or your e-mail open on the monitor that shows the game. The scene does not capture them, but a popping notification or a mistaken click is easier to avoid when they are closed.

Prefer a command line? `advanced\tools\check_collection.py` runs the same rules on any scene collection you export from OBS.

## 5. Draw the mask boxes on a screenshot

Step 3 of the page. No numbers to type and no file to move. You need one picture of your game and about two minutes.

1. In WoW, set the screen out the way you stream, with the chat window open, and press **Print Screen**. The game saves the picture in its `Screenshots` folder.
2. On the START HERE page press **Draw my masks**. The page shows your newest game screenshot by itself. (No picture? Press **Choose another picture** and pick it from the game's `Screenshots` folder, or drop it onto the page.) The picture stays on your PC.
3. Press **Add the usual boxes**, then drag the Chat and Whispers boxes and their corners until they fit. Drag on the picture to draw more over anything with other players' names (Wuber lists, party and raid names, friends list, mail, trade window). Pick a name from the list; **Delete box** removes the selected one.
4. Press **Save masks**. OBS shows the new boxes by itself within a few seconds.

**Other players' names show in General, Trade, LookingForGroup and whispers, so the chat window needs a mask, or must be moved off the streamed window.**

To change the boxes later, press Draw my masks again: your saved boxes come back. Only the boxes you see on the picture are saved. A copy of the old boxes is kept in the kit's `backups` folder.

- The boxes are **solid, not blurred**: a web page inside OBS cannot blur the game under it.
- The boxes follow the game picture: they fit whatever your stream size is, and also when the game window is not the same shape as the stream.
- Your saved boxes are on all the time. The extra "panic" boxes built into the page (party frames, target frame, guild window, a big chat corner) still appear with the HIDE CHAT key (`STREAM-DECK.md`).
- Before you save your own, the page shows starting boxes that are only guesses, with a gold line that says the masks are not drawn yet. Do not go live with them.
- If the saved boxes file is damaged, the whole picture is hidden instead of nothing.
- Keep the game window the size it was in the screenshot, and keep chat, whispers and the Wuber windows where they were.

## 6. Test with a RECORDING first (never test while live)

1. Scene Wuber - Live. Open everything you want covered: chat with a few lines (ask a friend, or use a second character, to whisper you and start a trade), the Wuber rider and driver lists, the friends list, mail, a trade window, a party.
2. Start Recording (not Start Streaming). Do a normal summon and a minute of talking. Show the HIDE CHAT key and open the party frame.
3. Switch to the AFK scene, wait ten seconds, switch back. Stop the recording.
4. Open the file and pause at each moment. Look for any readable name or line. Anything readable means a box is wrong: fix the boxes and record again.
5. Check the AFK and Privacy scenes show no game, and that the AFK scene has no game or mic sound.
6. Then do the auto-protect tests in `AUTO-PROTECT.md` (section 6).

## 7. Before going live: the checklist

- [ ] START HERE is running (double-click it each time you stream; OBS may already be open) and the page shows nothing in red.
- [ ] OBS is up to date; your profile and the Wuber collection are chosen; the plugin and its two macros are set up (`AUTO-PROTECT.md`).
- [ ] No browser window open on the game's monitor. Better: no browser open at all.
- [ ] You saved your own boxes (section 5).
- [ ] The last test recording passed with the current boxes, and the game window size has not changed since.
- [ ] The in-game settings in `PRIVACY-IN-GAME.md` are set (toasts off, whispers in line, bubbles and names off).
- [ ] Chat, whispers and Wuber windows are where the boxes are. Friends list, mail, guild and community windows are closed.
- [ ] Mixer: only Mic/Aux, Game audio and (if you added music) Music, and they move.
- [ ] Title, description and pinned comment from `TITLES-AND-TEXTS.md`. Chat commands work (`CHAT-COMMANDS.md`).
- [ ] No viewer chat in any scene: it stays on your own screen (`CHAT-POPUP.md`). On Twitch, never show chat or alerts from other platforms, or links to other streaming sites (Twitch's simulcasting rules; check the current rules).
- [ ] An unlisted test stream first, with HIDE CHAT, AFK and BACK each pressed once.
- [ ] Switch from Starting soon to Live when your stream shows on the site.
- [ ] If anything private shows: switch to AFK or Privacy screen, fix it, then go back.

## Doing it by hand

The `advanced\obs` folder has two scene collection files to import yourself (Scene Collection, Import, then choose it in the Scene Collection menu) and `set-kit-folder.ps1`, which fills in your kit folder first. `setup\wuber-kit.ps1 -Do build -Canvas 2560x1440 -Out my.json` writes one for any picture size. Opened as a plain file, `setup\draw-masks.html` downloads the boxes file instead of saving it: move it into the `overlay` folder yourself.

# OBS setup: import, test, go live

This is the longer version of the five-minute setup in the README. Do it once, then use the checklist at the end before every stream.

## What the kit has and has not been tested with

The scene collections were built by script and checked by script (every link between scenes and sources resolves, no Display Capture and no browser anywhere, the masks scale with the canvas). Both load in OBS 33.0.3 with every scene and source. Capturing the game itself has **not** been tried by the authors, so treat your first recording as a test. If OBS refuses a file, or a source looks wrong, tell us on the Wuber Discord (see the README).

## 1. Get OBS and make a profile

1. Install OBS Studio from https://obsproject.com/ and keep it up to date. The auto-protect plugin in `AUTO-PROTECT.md` needs a recent OBS (31.1.1 or newer at the time of writing).
2. Make your own profile for streaming (Profile, New). Set Video, Base (Canvas) to the size you stream at: 1920x1080 for the 1080p collection, 3840x2160 for the 4K one. Your stream keys and output settings are yours: the kit never contains them.

## 2. Import the scene collection

1. Run `obs\set-kit-folder.ps1` from the kit folder (see the README, step 2). OBS needs the full path of the overlay pages, so the shipped files hold the placeholder `WUBER_KIT_FOLDER` and the script fills in your folder. Prefer Python? `python obs\build_collection.py --overlay "<full path of the overlay folder, forward slashes>"` writes ready files too.
2. In OBS: Scene Collection, Import, pick the `-READY.json` file for your canvas (if your canvas is 3840x2160 take the 4K file, `Wuber-stream-4k-READY.json`). Then choose it in the Scene Collection menu ("Wuber stream 4K" or "Wuber stream"): importing does not switch to it.
3. You get these scenes:
   - **Wuber - Live**: the game, the privacy masks and the Wuber panel. **The game sound and your mic are inside this scene only.**
   - **Wuber - Starting soon**: night background and text, no game, no mic.
   - **Wuber - Be right back**: the AFK scene. A gold "Back soon" card and the panel. **No game, no mic and no game sound.**
   - **Wuber - Auto away**: a copy of Be right back. Only the auto-protect macros use it (`AUTO-PROTECT.md`), so they never undo your own AFK key.
   - **Wuber - Privacy screen**: a full cover that says "Back in a moment".
   - **Wuber - Masks**: sits inside Live. Do not use it alone.
4. **Sound.** Because the game audio and the mic are inside the Live scene, OBS mixes them only while Live is on air. In every other scene they are silent by construction. If the mixer is missing Mic/Aux or Game audio, add the source again inside Wuber - Live: Mic/Aux is an Audio Input Capture (your microphone), Game audio is an Application Audio Capture of the World of Warcraft window. Never add the whole-PC Desktop Audio: it would put every Windows sound on the stream. In Settings, Audio, set Desktop Audio to Disabled.
5. **Your microphone.** In Wuber - Live, open **Mic/Aux** (double-click it) and pick your microphone. It starts on the Windows default, which may be a headset you did not mean to use.

## 3. Point the game capture at the game

Start the game. In Wuber - Live, double-click **Wow game capture**, set Mode to **Capture specific window** and pick the World of Warcraft window. Do the same for **Game audio**. If the picture stays black:

- close OBS and start it with **Run as administrator**, then try again;
- check Mode is **Capture specific window** and the World of Warcraft window is picked;
- check **Use anti-cheat compatibility hook** is ticked.

If Game Capture still cannot show the game, do not go live: never switch to Window Capture or Display Capture instead.

Run the game as a borderless or windowed-fullscreen window, not exclusive fullscreen: exclusive fullscreen hides every pop-up window you may use later (`CHAT-POPUP.md`).

## 4. The "no browser, no Display Capture" check

The one rule of this kit is that **nothing but the game window is ever captured.** A Display Capture records everything on your screen, including toasts, e-mail and your browser. A Window Capture of a browser shows whatever page you open next. So the collection has none of them.

Check it at any time, on this kit's files or on your own collection (Scene Collection, Export, save the file):

~~~
python tools\check_collection.py obs\Wuber-stream-1080p-READY.json
~~~

It prints OK, or each problem it found (Display Capture, Window Capture, Desktop Audio, a Browser Source with a web address, Game Capture of something other than WoW, a setting that names Chrome, Edge, Firefox, Opera or Brave). It only reads the file. Run it again after you add any source of your own.

The panel, the masks, the banner and the bottom bar **are** Browser Sources in OBS, but they are local files of this kit shown by OBS's own built-in page engine. They are not your web browser, they show no web page and they need no sign-in. The check accepts only those.

Also: do not leave a browser, Battle.net, a password manager, Discord or your e-mail open on the monitor that shows the game. The scene does not capture them, but a popping notification or a mistaken click is easier to avoid when they are closed.

## 5. Draw the mask boxes on a screenshot

No numbers to type. You need one picture of your game and about two minutes.

1. In WoW, set the screen out the way you stream, with the chat window open, and press **Print Screen**. The picture is saved in the game's `Screenshots` folder (inside the World of Warcraft folder).
2. Open the masks page in your normal browser with `?edit=1` on the end. In PowerShell, in the kit folder: `Start-Process chrome ('file:///' + ("$PWD\overlay\masks.html" -replace '\\','/') + '?edit=1')`, or open `overlay\masks.html` and add `?edit=1` in the address bar.
3. Press **Use a screenshot** and pick the picture (or drop it onto the page). The picture stays on your PC: the page sends nothing anywhere.
4. Press **Add the usual boxes**, then drag the Chat and Whispers boxes and their corners until they fit. Drag on the picture to draw more over anything with other players' names (Wuber lists, party and raid names, friends list, mail, trade window). Pick a name from the list; **Delete box** removes the selected one.
5. Press **Save masks**. Your browser downloads `masks-config.js`. Save it into the kit's `overlay` folder, replacing the old one. It must have exactly that name (a browser may call a second download `masks-config (1).js`).
6. In OBS, open the Properties of **Privacy masks**, set Width and Height to the size the page told you (your picture's size), and press **Refresh cache of current page**. Do the same for **Privacy masks - PANIC**.

**Other players' names show in General, Trade, LookingForGroup and whispers, so the chat window needs a mask, or must be moved off the streamed window.**

To change the boxes later, load a screenshot again: your saved boxes come back. Only the boxes you see on the picture are saved.

- The boxes are **solid, not blurred**: a web page inside OBS cannot blur the game under it.
- Your saved boxes are on all the time. The extra "panic" boxes built into the page (party frames, target frame, guild window, a big chat corner) still appear with the HIDE CHAT key (`STREAM-DECK.md`).
- Before you save your own, the page shows starting boxes that are only guesses. Do not go live with them.
- If `masks-config.js` is damaged, the whole screen is painted solid instead of nothing.
- Keep the game window the size it was in the screenshot, and keep chat, whispers and the Wuber windows where they were.

## 6. Test with a RECORDING first (never test while live)

1. Scene Wuber - Live. Open everything you want covered: chat with a few lines (ask a friend, or use a second character, to whisper you and start a trade), the Wuber rider and driver lists, the friends list, mail, a trade window, a party.
2. Start Recording (not Start Streaming). Do a normal summon and a minute of talking. Show the HIDE CHAT key and open the party frame.
3. Switch to the AFK scene, wait ten seconds, switch back. Stop the recording.
4. Open the file and pause at each moment. Look for any readable name or line. Anything readable means a box is wrong: fix the boxes and record again.
5. Check the AFK and Privacy scenes show no game, and that the AFK scene has no game or mic sound.
6. Then do the auto-protect tests in `AUTO-PROTECT.md` (section 6).

## 7. Before going live: the checklist

- [ ] OBS is up to date; your profile and the Wuber collection are chosen; the plugin and its two macros are set up (`AUTO-PROTECT.md`).
- [ ] The check in section 4 says OK for the collection you use.
- [ ] No browser window open on the game's monitor. Better: no browser open at all.
- [ ] You saved your own boxes (section 5).
- [ ] The last test recording passed with the current list of boxes, and the game window size has not changed since.
- [ ] The in-game settings in `PRIVACY-IN-GAME.md` are set (toasts off, whispers in line, bubbles and names off).
- [ ] Chat, whispers and Wuber windows are where the boxes are. Friends list, mail, guild and community windows are closed.
- [ ] Mixer: only Mic/Aux and Game audio, and they move.
- [ ] Title, description and pinned comment from `TITLES-AND-TEXTS.md`. Chat commands work (`CHAT-COMMANDS.md`).
- [ ] No viewer chat in any scene: it stays on your own screen (`CHAT-POPUP.md`). On Twitch, never show chat or alerts from other platforms, or links to other streaming sites (Twitch's simulcasting rules; check the current rules).
- [ ] An unlisted test stream first, with HIDE CHAT, AFK and BACK each pressed once.
- [ ] Switch from Starting soon to Live when your stream shows on the site.
- [ ] If anything private shows: switch to AFK or Privacy screen, fix it, then go back.

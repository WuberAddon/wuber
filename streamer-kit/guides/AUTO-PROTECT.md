# Auto-protect: cut to the AFK screen when something private could show

Goal: if a login screen, a disconnect box, a web browser or any other private window comes up, OBS leaves the Live scene by itself, for a "Back soon" scene of its own, **Wuber - Auto away**. The rule behind it: **web browsers are never shown while you stream.**

Nothing here reads the game's memory, sends a key or a click into the game, or touches the game's files. It runs inside OBS and one plugin. The kit does not install the plugin for you.

## 1. The layers (one line each)

| # | Layer | What it does |
|---|---|---|
| 1 | **Game Capture of the WoW window only** | OBS hooks that one window. The Battle.net launcher, browsers, password managers, Discord, e-mail and the desktop cannot appear in the picture, because nothing captures them. |
| 2 | **Display Capture is never used** | No Display, Window or Monitor Capture in any scene. The checklist on the START HERE page turns red if one appears. |
| 3 | **No web browser, ever** | The same check fails on a Window Capture of Chrome, Edge, Firefox, Opera or Brave, on a Game Capture of anything but the WoW window, and on any Browser Source that is not a local file of this kit. |
| 4 | **The panel, the masks and the banner are not your browser** | They are local .html files from the kit's `overlay\` folder, shown by OBS's own built-in Browser Source. They show only those files: no web address, nothing from Chrome or Edge, no sign-in. |
| 5 | **Auto-protect: another window in front means AFK** | A browser, Battle.net, a password manager, Discord, e-mail or any window that is not the WoW window switches from Live to Auto away within a moment. |
| 6 | **The Auto away scene has no game in it** | The game audio and the mic live inside the Live scene only, so in Auto away they are not mixed at all. A wrong switch can never show or say the game. |
| 7 | **The masks and the HIDE CHAT key** | Cover chat, whispers and the Wuber lists inside the game window itself (section 7). |

## 2. Install the Advanced Scene Switcher (you do this)

- Source: https://github.com/WarmUpTill/SceneSwitcher (open source, GPL-2.0; also listed on the OBS forum as "Advanced Scene Switcher"). Check its releases page for the version that matches your OBS: at the time of writing its notes asked for OBS 31.1.1 or newer.
- At the time of writing the current release is **1.37.2**. OBS 33 keeps plugins in `%ProgramData%\obs-studio\plugins\`.
- On Windows run its installer (it detects your OBS version), then start OBS and look for **Tools, Advanced Scene Switcher**.
- In the plugin's General tab, tick **start the plugin when OBS starts** and set the **check interval** to about 100 to 200 ms (shorter means less time before it reacts).

## 3. The rules

The lists of programs and titles are in `autoprotect\autoprotect-lists.json`. Add the programs you use. The plugin does not read that file: you type or paste the entries into the macros below.

**While Wuber - Live is on air, go to "Wuber - Auto away" as soon as ANY of these is true** (from any other scene nothing happens, so Starting soon, Privacy screen and your own AFK key stay as you left them):

1. the WoW window is **not the focused window**;
2. the WoW window's **title changed** (it must be exactly "World of Warcraft");
3. a **web browser** is in front (chrome, msedge, firefox, opera, brave, vivaldi and others: by program name or by title);
4. a **blocked app** is in front: Battle.net, a password manager (Bitwarden, 1Password, KeePass and others), Discord, e-mail (Outlook, Thunderbird and others), chat apps, Windows sign-in or security prompts;
5. the **video match** on "Wow game capture" sees one of your template pictures: the **WoW login screen**, the **disconnect box**, the **Logging in** box, and any screen you name (character select, realm list).

**Back to the game scene ("Wuber - Live") only when ALL of these have been true for 3 seconds in a row:** the WoW window is focused with its normal title, no rule above is true, and no template matches. It returns only from Auto away, never from Be right back (your own AFK). The macros never mute or unmute your mic: it is off air in every scene but Live, and if you muted it yourself it stays muted.

### Build the two macros (Tools, Advanced Scene Switcher, Macros tab, "+")

The plugin's windows are worded a little differently between versions: the idea matters, so if a word differs, pick the nearest. Each condition has a page on https://github.com/WarmUpTill/SceneSwitcher/wiki.

**Macro 1: "GO AFK"** (put it first in the list). Conditions, joined with **OR**:

| Row | Condition type | Setting |
|---|---|---|
| a | **Window** | the focused window's title matches the regular expression `^(?!World of Warcraft$).` (any title that is not exactly the game's). Tick "window is focused" and "use regular expressions". This one row covers rules 1 to 4. |
| b | **Process** (tick "in focus" if your version has it) | `chrome.exe`, `msedge.exe`, `firefox.exe`, `opera.exe`, `brave.exe`, `vivaldi.exe` (one row each, or one row with a list): a second way to catch browsers even if a title is empty |
| c | **Process** in focus | Battle.net.exe, Discord.exe, your password manager and mail programs, and the others in the lists file (these named rows also make the plugin's log say why it switched) |
| d | **Video** on source "Wow game capture" | **Matches pattern**, image `autoprotect\templates\login-account-box.png`; tune the threshold slider (section 6) |
| e | Video, same source | Matches pattern, `disconnect-box.png` |
| f | Video, same source | Matches pattern, `logging-in-box.png` |
| g | Video, same source | any optional picture (`character-select.png`, `realm-list.png`, `custom-1.png`) |
| last | **Scene**, joined with **AND** | current scene is "Wuber - Live". Keep this row at the bottom: the plugin reads the rows from top to bottom, so it applies to all of them |

Action: **Switch scene** to "Wuber - Auto away". Nothing else. Leave "perform actions only on condition change" on. Tip for the video rows: tick "check only an area" and select the box's area; it is faster and steadier.

**Macro 2: "BACK TO GAME"** (below GO AFK). Conditions, joined with **AND**:

| Row | Condition | Setting |
|---|---|---|
| a | **Scene** | current scene is "Wuber - Auto away" |
| b | **Window** | focused window title matches `^World of Warcraft$`, with the clock-icon duration modifier **"For at least" 3 seconds** |
| c | **NOT** Video matches pattern `login-account-box.png` | with the duration modifier **"Within the last" 3 seconds** (so the row stays true for 3 seconds after the picture goes away) |
| d, e, f | the same for the disconnect, Logging in and optional pictures | |

Action: **Switch scene** to "Wuber - Live". Nothing else (no unmute).

How "NOT" is written differs by version: in most it is the logic drop-down in front of the row ("and not"); if yours has a tick box, use that. The duration modifiers are documented at https://github.com/WarmUpTill/SceneSwitcher/wiki/Macro-duration-modifiers ("For at least X", "Within the last X").

Also add the AFK and BACK keys to your Stream Deck (`STREAM-DECK.md`): they do the same by hand.

**This is a recipe, not an importable file.** The plugin's macro screens were not available to the kit's authors when this was written, so check each row against what your version shows, and prove it with the tests in section 6.

## 4. How to make each template picture

The video match compares pixels, so the template must be taken from the **same source at the same size** you stream. **Never keep a picture that shows your account name, a character name or an e-mail address.** The match uses the box's shape, so the text inside is made transparent (the plugin ignores transparent pixels).

For each picture (login box, disconnect box, Logging in box, and any screen you name):

1. **Show the screen** in the game window, at the size you will stream. For the login screen, **clear the account name field first**, so the raw shot has no name at all.
2. **Take the shot from OBS**: right-click "Wow game capture", **Screenshot (Source)**. The Logging in box and a disconnect box only stay a few seconds, so record 20 seconds instead and pull a frame out with ffmpeg: `ffmpeg -ss 00:00:07 -i test.mkv -frames:v 1 frame.png`.
3. **Open the shot** in any picture viewer and write down the rectangle of the box (x, y, width, height in pixels) and the rectangle of the text area inside it.
4. **Make the template.** This only reads and writes pictures, and it refuses to overwrite a file:

~~~
powershell -File autoprotect\make-template.ps1 -In shot.png -Out autoprotect\templates\login-account-box.png -Crop 700,420,520,90 -Blank 720,445,480,40
~~~

   `-Crop` keeps the box and a little of the frame around it. `-Blank` makes the text area transparent (several areas: `-Blank "x,y,w,h;x,y,w,h"`). Pick a crop that includes parts that never change (the box frame, the "Account Name" label, the button) so the match has something solid to hold on to. Any editor with transparency (Paint.NET, GIMP) does the same job by hand: erase the text area to transparent and save as PNG. The numbers in the example are only an example: they depend on your window size.
5. **Open the template and look.** If you can read any name, blank more and make it again under another name.
6. **Delete the raw shot** (and the frame) yourself.

If you change the game window size, **make the templates again**: the comparison is at the source's own size.

## 5. Check the plugin is running before you go live

The plugin must be loaded and running for any of this to work. Before every stream, open Tools, Advanced Scene Switcher and check that it says it is running. If the plugin is missing or stopped, nothing switches by itself: use your AFK and PRIVACY keys by hand.

## 6. Test plan (local recording only, no stream)

1. Start OBS on the Wuber collection and start the **recording** (not the stream; the plugin works the same without a stream).
2. In order, with the game running:
   - click Notepad: the recording must show the Back soon screen (Auto away) within a moment, and the game again about 3 seconds after you click back;
   - open a browser with a harmless blank page: AFK;
   - Battle.net: AFK;
   - Discord, your password manager, your e-mail: AFK;
   - log out to the login screen: AFK although the game is in front;
   - cause or fake a disconnect and a "Logging in": AFK;
   - stop the plugin from its window while recording and note that nothing switches any more (that is why section 5 matters);
   - close the game: AFK;
   - switch to Starting soon or Privacy screen and click on OBS: the scene must **not** change;
   - press your own AFK key with the game in front: you must **stay** on Be right back.

   "AFK" in this list means the Auto away scene, and each of those tests starts on Wuber - Live.
3. Play the recording back **frame by frame around each switch** and note how long the private thing was visible. The check interval makes it a fraction of a second at best: that is the number to judge.
4. Tune the video threshold: if the match fires on the normal game screen, raise it; if it misses the login box, lower it. Record again.

## 7. What it can NOT catch (plainly)

- **A whisper, chat line, trade or mail inside the game window.** It is part of the game's own picture and nothing changes the window or the video. That stays the job of the **privacy masks** and the in-game settings in `PRIVACY-IN-GAME.md`. Keep a HIDE CHAT key as the manual backup, and the PRIVACY and AFK keys.
- **Names on game screens you made no template for** (character select, the realm list, in-game windows with other players' names).
- **The first fraction of a second** before the plugin reacts (its check interval plus the frames OBS already encoded). Nothing can remove those frames.
- **A crash of OBS itself.**
- **A login screen in another language or a different skin** may need its own template: the match recognises a screen by its look.
- It does not look at your microphone or the game's sound.

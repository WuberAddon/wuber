# Stream Deck plans

Key plans for an Elgato Stream Deck, and key pictures in the Wuber look. Two plans: a **small deck** (8 keys, two pages) and a **large deck** (written for a 36-key deck with six dials and a touch strip, such as the Stream Deck + XL). The kit's authors have not set up either plan on a real device yet, and Elgato's app words its actions a little differently between versions, so the "Action" columns say what each key does. Test every key with a recording before you rely on it.

## The hard rule: no key sends keystrokes

**No key, dial, dial press or touch-strip tap sends keystrokes, hotkeys, text or macros, and none touches the game.** A hotkey from the Stream Deck lands in whatever window has focus, and that is the game.

- **Never use** the actions called Hotkey, Hotkey Switch, Text, Website, any "System" action that presses keys, a Multi Action that contains any of those, or any store plugin that types or presses keys. Never put Social Stream Ninja's click-through hotkey on a key.
- **Use only** the built-in **OBS Studio** actions (they talk to OBS over its WebSocket and nothing else), and Multi Actions made only of OBS Studio actions. The one other action allowed is **Open** on `chat\toggle-popups.vbs` (optional; it only starts a program and never types).
- **Turn off the app's automatic profile switching.** Use one profile. A profile that swaps itself when the game takes focus would rearrange the keys under your fingers.
- **Last check, 30 seconds:** open the profile's key list and look for any key whose action says Hotkey, Text or Website. There must be none.

## Connect it to OBS (once)

OBS has a WebSocket server built in. In OBS, open Tools, WebSocket Server Settings, tick "Enable WebSocket server", then Show Connect Info to see the port and the password. In the Stream Deck app, drag any **OBS Studio** action onto a key: it asks for the connection (address 127.0.0.1 if OBS runs on the same PC, the port, and the password). **Type or paste the password into the app yourself.** Never write it into a file or share it. If a key says "not connected", OBS is not running or the password was mistyped.

## Plan A: the small deck (8 keys, two pages)

### Page 1 (live)

| Key | Label | Action | Notes |
|---|---|---|---|
| 1 | GO LIVE / STOP | Streaming: start/stop (toggle) | Do the checklist in `SETUP-OBS.md` first. |
| 2 | LIVE | Scene: Wuber - Live | The game, with masks and the Wuber panel. |
| 3 | **AFK** | **Multi Action**: (1) Scene: Wuber - Be right back, (2) Audio mute: Mic/Aux, mute | No game, no mic and no game sound in that scene. |
| 4 | **BACK** | **Multi Action**: (1) Audio mute: Mic/Aux, unmute, (2) Scene: Wuber - Live | The only key that unmutes the mic after an AFK. It also brings you back from Auto away. |
| 5 | PRIVACY | Scene: Wuber - Privacy screen | Full cover, "Back in a moment". No game in it at all. |
| 6 | MIC | Audio mute toggle: Mic/Aux | Shows muted or live. |
| 7 | HIDE CHAT | Source visibility: scene "Wuber - Masks", source "Privacy masks - PANIC", show | Turns the extra masks on in every scene. **Keep this as the backup for whispers**, which auto-protect cannot see. |
| 8 | CLIP | Replay buffer: save | Saves the last minutes as a file for Shorts (`SHORTS-ROUTINE.md`). |

### Page 2 (extras)

| Key | Label | Action | Notes |
|---|---|---|---|
| 1 | SOON | Scene: Wuber - Starting soon | Night background, no game, safe while you set up. |
| 2 | CHAT OFF | Source visibility: "Privacy masks - PANIC", hide | Deliberately on page 2, so a stray press cannot drop the masks mid-stream. The normal masks stay on. |
| 3 | REC | Recording: start/stop (toggle) | For the test recordings. |
| 4 | GAME SND | Audio mute toggle: Game audio | |
| 5 | BUFFER | Replay buffer: start/stop (toggle) | The buffer must run, or CLIP saves nothing. |
| 6 | MARK | Add chapter marker | Only works when recording as Hybrid MP4. Leave blank for MKV. Swap it for CHAT POP if you use the pop-up pause key. |
| 7 to 8 | (blank) | | |

Keep the two touch buttons as page buttons (left to page 1, right to page 2).

## Plan B: the large deck (36 keys, one page, no folders)

Everything is on one page, so nothing hides behind a page swap. The risky keys sit apart from the keys you press all the time, and blanks are left on purpose: a blank key cannot be pressed by accident.

| | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|---|
| **Row 1: on air** | GO LIVE / STOP | (blank) | LIVE | AFK | BACK | PRIVACY | SOON | (blank) | CLIP |
| **Row 2: voice and chat** | MIC | GAME SND | MUSIC | (blank) | HIDE CHAT | (blank) | CHAT POP | (blank) | (blank) |
| **Row 3: capture** | REC | BUFFER | MARK | (blank) | (blank) | (blank) | (blank) | (blank) | CHAT OFF |
| **Row 4** | (blank) | (blank) | (blank) | (blank) | (blank) | (blank) | (blank) | (blank) | (blank) |

GO LIVE sits alone in the top-left corner with a blank beside it, so a stray press does not end a live stream. AFK and BACK sit side by side in the middle. CHAT OFF is in the opposite corner from HIDE CHAT. The actions are the same as in Plan A. Two differences:

- **MUSIC** is the mute toggle on the source called "Music", which START HERE puts in the Wuber scenes. It plays the files in the kit's `music` folder (see "Add music" on the START HERE page); with an empty folder it is silent. Never use the whole-PC Desktop Audio. Only play music you are allowed to stream.
- **SKIP** (optional): a **System, Open** key on the file `deck\actions\skip-track.vbs` goes to the next track. While an away video plays it goes to the next video instead.
- **CHAT POP** is the **Open** action on `chat\toggle-popups.vbs` (`CHAT-POPUP.md`, part E). Leave it blank if you do not use the pop-up.

### The six dials

Each dial uses the OBS Studio **audio volume** action: turn for volume, press to mute that source. Dials never send a key.

| Dial | Label | OBS source | Notes |
|---|---|---|---|
| 1 | MUSIC | "Music" | In the collection. |
| 2 | GAME | "Game audio" | In the collection. |
| 3 | MIC | "Mic/Aux" | In the collection. Pressing it does the same as the MIC key. |
| 4 | ALERTS | "Alerts" | Only if you add an alerts source: a local sound file or a local page, never a web address. |
| 5 and 6 | spare | | Leave empty until something earns a dial. |

There is no separate YouTube volume and Twitch volume dial: both sites get one shared mix from OBS, so it cannot make one louder than the other. Starting points, already set by START HERE (check by ear on a **recording**, never live): game about 70 percent, music about 25 percent below the game in Live, mic so that your voice peaks near the top of the green in OBS's meter.

### The touch strip

Use the app's built-in layouts (icon, label, value bar) for each dial's slot, so each slot shows its label and volume. Leave tapping and swiping unassigned, or make a tap the same as pressing that dial (mute). Do not assign a key or hotkey. The kit's authors could not confirm that the strip can show the scene name, a clock or viewer numbers without a plugin, so none is planned.

## The key pictures

`deck\icons\72\` and `deck\icons\144\` hold 17 key icons in the Wuber look: Night background, a thin Iron outline, a gold picture and one short word. Red is used only on STOP, and violet never. Use them in the app with "Set from file" on a key's image.

| File | Key | File | Key |
|---|---|---|---|
| `golive.png` | GO LIVE (off) | `stoplive.png` | GO LIVE (live), red |
| `live.png` | LIVE | `afk.png` | AFK |
| `back.png` | BACK | `privacy.png` | PRIVACY |
| `soon.png` | SOON | `clip.png` | CLIP |
| `mic.png` | MIC | `gamesnd.png` | GAME SND |
| `music.png` | MUSIC | `hidechat.png` | HIDE CHAT |
| `chatpop.png` | CHAT POP | `chatoff.png` | CHAT OFF |
| `rec.png` | REC | `buffer.png` | BUFFER |
| `mark.png` | MARK | | |

`deck\icons\contact-sheet.png` shows them all on one page. To change a word or a drawing, edit the table in `deck\make_icons.py` and run `python deck\make_icons.py` (it needs Pillow: `python -m pip install pillow`). The words use Windows' own Segoe UI Bold.

Where the OBS action shows its own state picture (live or muted), keep that state: a red or struck-through icon must be unmistakable for the mic, the game sound and the stream.

## Build it in about 20 minutes

1. Plug the deck straight into the PC (a data cable, no hub; swap the cable first if keys flicker). Install the Stream Deck app from Elgato's site. Turn automatic profile switching off and make one new profile called "Wuber". Connect OBS (above).
2. **Row 1 or page 1.** GO LIVE: OBS Studio, Streaming (toggle), with the images golive and stoplive. Then the scene keys, the two Multi Actions for AFK and BACK (two OBS actions each, in the order shown), and CLIP.
3. **The rest**, by the table: MIC, GAME SND, HIDE CHAT, REC, BUFFER, CHAT OFF, SOON.
4. **Dials** (large deck): 2 and 3 first, since those sources are in the collection.
5. **Test with a recording, not a stream.** Press REC, then LIVE, AFK, BACK, HIDE CHAT, CHAT OFF and MIC, and turn the dials. Stop and play the file. AFK must show the AFK scene with no game sound and no mic. BACK must bring them back.
6. Do the 30-second last check from the hard rule. Then use the app's Export to keep a backup of the profile.

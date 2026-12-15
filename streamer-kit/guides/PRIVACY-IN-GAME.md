# Privacy in the game itself

Advice only: nothing here changes the game for you. The setting names below were checked against the game's interface files for version 1.60.1 (71037). A client update can rename or reset them, so look again before each stream. The boxes that cover the screen are in `overlay\masks.html`. This page is about making them need to cover less.

## 1. Is there a "streamer mode"? No.

The 1.60.1 interface has no streamer mode, stream mode or content-creator option (the one "StreamingFrame" is about the client loading game data, nothing to do with broadcasting). So the screen has to be protected in three ways: turn off what the client lets you turn off, keep private things in one corner, and cover that corner with the masks.

## 2. Settings that exist in the client

| Setting (where) | Set it to | Why |
|---|---|---|
| Online Friends, Offline Friends, Real ID and BattleTag friend requests (Options, Social) = `showToastOnline`, `showToastOffline`, `showToastFriendRequest` | all off | The Battle.net toast shows a friend's real or BattleTag name. |
| Show Toast Window = `showToastWindow` | off | Master switch: when off, the toast window is hidden and every toast event is ignored. |
| Broadcast toasts = `showToastBroadcast` | off | The setting exists, but 1.60.1 draws no checkbox for it. `/console showToastBroadcast 0` may work (untested). The master switch above covers it anyway. |
| New Whispers = `whisperMode` (Social) | In line | "Pop out" opens a whisper window anywhere on screen, possibly outside the boxes. In line keeps whispers in the chat window the box covers. |
| Chat Style = `chatStyle` (Social) | Classic | The instant-message style adds extra whisper tabs and boxes. |
| Guild member notifications = `guildMemberNotify` | off | Stops "X has come online" lines. |
| Chat Bubbles, Party and Raid bubbles = `chatBubbles`, `chatBubblesParty`, `chatBubblesRaid` (Interface) | off | Bubbles put other players' words over their heads, where no box can cover them. |
| Friendly player names = `UnitNameFriendlyPlayerName`, `nameplateShowFriendlyPlayers` (Nameplates) | off | Names float over players standing next to you at the summoning stone. |
| Profanity filter = `profanityFilter` (Social) | on | Keeps swearing out of anything that slips through. |

Do these once, then check them again before each stream.

## 3. "Move chat to its own window that OBS does not capture": it cannot be done inside the game

The game's "New chat window" and "Undock window" only float a chat frame inside the same game window. OBS Game Capture records the whole game window, so a floating chat is still recorded. The real choices, safest first:

1. **Crop it out.** Put chat and whispers in one corner and set a Crop on the game capture in OBS so that corner never reaches the video. The pixels are gone, not covered. It costs a slice of the picture.
2. **Cover it** with the masks (this kit's default). Keep chat, whispers and the Wuber lists in the same corners every session so the boxes stay right.
3. **Talk outside the game.** Use Discord or Battle.net for private talk. They are separate windows, and Game Capture (which the scenes use) never records them. Never switch the scene to Display Capture: that would show everything, including toasts from other programs.

## 4. Things no box can cover

Names over heads (section 2 fixes most), the target frame and party frames while a customer is targeted or grouped (they are the "panic" boxes in the list), and the tooltip that follows the mouse (keep the mouse off other players' names while live). The recording test in `SETUP-OBS.md` finds the rest.

## 5. In-game checklist before going live

- Toasts off, whispers in line, bubbles off, friendly names off (section 2).
- Chat, whispers and the Wuber windows sit where the boxes are.
- Friends list, mail, guild and community windows closed.
- No private whisper left open in a tab.

# Reading chat on one screen: a private pop-up

You have one monitor and it is full of WoW. Chat has to come to you, in a way the stream cannot see. **Viewer chat never goes on the stream in this kit: it is for your own screen only.** This guide is about reading **your own channel's public YouTube and Twitch chat**. It is separate from Wuber and from the game: nothing here goes inside WoW, and nothing here connects players to each other.

## The short answer

1. **Main answer: a pop-up on your monitor.** A small see-through chat window that sits on top of the borderless game, lets your mouse clicks fall through to the game, shows each new YouTube or Twitch message for a few seconds and fades.
2. **OBS does not record it.** Your scenes use **Game Capture** on the WoW window, which records what the game draws and nothing else. A pop-up is a different window, so it is not in the stream or in recordings. That is the documented behaviour and what OBS users report, but it depends on your set-up, so section 5 is a five-minute recording test that proves it on your PC. Do it once before going live.
3. **A filter so nothing nasty pops up**: four layers, the first two before the message even reaches chat (part B). Because the pop-up is private, a miss costs you a bad moment on your own screen, not on stream.
4. **A phone or tablet on a stand as the backup**, showing the same merged chat (part C).
5. **Nothing goes inside WoW.** No YouTube or Twitch chat is ever drawn in the game, and no addon reads it.
6. **Never on the stream.** No scene shows viewer chat, and the checklist on the START HERE page turns red if a chat source is added. **On Twitch, never show chat or alerts from other platforms, or links to other streaming sites, on your stream** (Twitch's simulcasting rules). A merged YouTube and Twitch chat is for you only, off stream. Platform rules change: check each platform's current rules before you go live.
7. **Optional** (parts D and E): a soft sound for new messages and a Stream Deck key to pause the pop-ups.

## Part A. The pop-up on your one monitor

### 1. What to use

| Tool | Open source? | YouTube and Twitch | See-through, on top, click-through | Verdict |
|---|---|---|---|---|
| **Social Stream Ninja (SSN) desktop app** | Yes (GPL-3.0) | Both, merged | Yes: "Force transparent background", right-click **Always on top** and **Make UnClickable** (its docs page "On-Screen Chat While Gaming") | **Suggested.** Its docs call it "a separate desktop window, not a game HUD injection", which is what keeps it out of OBS. |
| SSN in **Electron Capture** (a second app by the same author) | Yes | Same feed | Always on top yes; click-through: no evidence found | Fallback if the SSN app will not sign in. |
| **Stream Overlay** (Apache-2.0) | Yes | Twitch only | Borderless, transparent, click-through | Only for a Twitch-only pop-up. |
| **Chatterino** | Yes | Twitch; no YouTube support found | Normal window; no click-through found | A good Twitch reader, not the answer for two sites. |
| Streamlabs Chatbox | App closed source | Both | Its game overlay is injected into the game and "experimental" | Not suggested: injected overlays are the kind of thing that can end up in a capture, and it adds another login. |
| This kit's test pop-up (`chat\chat-popup-test.ps1`) | Yes (GPL-3.0) | Fake lines only | Yes (Windows parts only) | A test tool and size preview, not a chat reader. |

Social Stream Ninja is the one that does both sites and all three window tricks, so that is the suggestion. Its page for this is `socialstream.ninja/docs/on-screen-chat-overlay.html`. These tools are made by other people and may change: read their own pages.

### 2. Set it up (your steps; any sign-in is yours)

1. Make sure WoW is **borderless / windowed fullscreen**, not exclusive fullscreen. An exclusive-fullscreen game hides every pop-up window.
2. Download the SSN desktop app from `socialstream.ninja/docs/download`. Its docs say it is "still in development" and that some features lag the browser extension, so read its release notes first.
3. Sign in to YouTube and Twitch **inside the app** (its docs: the app has its own sign-in, separate from your browser). **Expect a snag here:** Google often refuses sign-in inside a non-browser window. If that happens, check SSN's release notes for the workaround it names.
4. In SSN's settings pick the **"Streaming Chat / Dock"** view (not "Featured Chat Overlay": that one shows only the message *you* click, which is no use mid-game). Tick **"Force transparent background"**.
5. Make messages disappear by themselves: the dock page documents the options `showtime=6000` (hide each message after 6 seconds), `fadeout`, `fadein`, and `limit=4` (never more than 4 on screen). These come from SSN's parameter list for the dock page. **Check** that they work in the app window, not only in a browser.
6. Open the link inside the app. Size it small (about 480 wide, 4 lines high) and put it in a corner of the monitor that has nothing you need (the corner away from your action bars and the Wuber lists).
7. Right-click the window: **Always on top**, then **Make UnClickable**. From then on clicks go through to the game.
8. **Write down the recovery hotkey now: `Ctrl+Shift+Alt+X`** toggles click-through back (SSN's docs). Typing it also reaches the game, so check it is not bound in WoW's key bindings. **Never put it on a Stream Deck key**: a key that sends a hotkey would land in the game.
9. Keep SSN's link private: it holds your session id. Never open it in OBS, never paste it in chat or on screen.

### 3. Do not let the pop-up steal focus (auto-protect)

The auto-protect rules (`AUTO-PROTECT.md`) cut away from Wuber - Live whenever the focused window is not exactly "World of Warcraft". A click-through, always-on-top window **never takes focus**, so it does not trigger that. But **if you click on the overlay (or SSN grabs focus when a message arrives) the stream will cut to Auto away**. That is the safe direction, but it will look like a glitch. The recording test below checks it: new messages must arrive with the scene staying on "Wuber - Live". The kit's own test pop-up is built so that it never takes focus: use it to see the difference.

### 4. Does OBS Game Capture show this window? No. Why, plainly

- **Game Capture** works by hooking the game's own drawing. OBS receives the pictures **the game** makes, one by one. The pop-up is another program's window, drawn by Windows on top of the screen, after and outside the game's pictures, so it is not in what OBS receives.
- **The one case where it would be:** overlays that **inject themselves into the game** (the Discord overlay, the Steam overlay, NVIDIA and AMD overlays, Overwolf). They draw inside the game's own pictures. OBS has a Game Capture tick box for them, **"Capture third-party overlays"**. **Keep it off** (it is off by default; the kit's collection has it off).
- **What would also show it:** Display Capture or Monitor Capture (they record the whole screen, pop-ups included). The kit never uses them, and the checklist on the START HERE page turns red if one appears.
- This comes from SSN's docs, the Streamlabs page for its own overlay ("viewers won't see the overlay if you are using a game capture source") and OBS forum reports on the tick box. It is documentation, not a measurement on your PC. Hence section 5.

### 5. The recording test (once, five minutes, before the first live stream)

It proves the pop-up is on your monitor and **not** in the video. Use a local recording.

1. Game on your monitor (borderless), OBS on the Wuber collection, scene **Wuber - Live**.
2. First with the kit's own test pop-up (no install, nothing to sign in to). In PowerShell, from the kit folder: `powershell -ExecutionPolicy Bypass -File chat\chat-popup-test.ps1 -Corner TopLeft`
3. **Start the recording before the pop-up appears.** For about 40 seconds you will see five fake lines, each starting "TEST (not real chat)". **Look at your monitor while it runs and check you can see them.** If you cannot, the test proves nothing (exclusive fullscreen? wrong corner?).
4. While recording, click on the game with the mouse where the pop-up sits: the click must reach the game, not the pop-up.
5. Stop the recording, open the file and **scrub the whole thing.** **Pass: no pop-up and no "TEST (not real chat)" text anywhere**, and the scene stayed on "Wuber - Live" the whole time (no AFK cut).
6. Repeat with **SSN's real pop-up** (use an unlisted test stream and post three lines from your phone into its chat). Same pass rule. Then watch the unlisted test stream on your phone for the same 30 seconds: no pop-up there either.
7. If a pop-up appears in the video: stop, and do not go live. Check "Capture third-party overlays" is off and that the scene has no Display or Window Capture, then run it again.
8. Repeat this test after an OBS update, a game-mode change or an SSN update.

## Part B. The filter: nothing bad pops up

There are **four layers**; each catches what the one before missed.

| Layer | Where | What it does | Catches it before the pop-up? |
|---|---|---|---|
| 1. **Platform pre-approval** | Twitch **AutoMod** (Creator Dashboard, Settings, Moderation) and YouTube Studio **Community settings** ("Hold potentially inappropriate messages for review" and "Blocked words") | Holds risky messages until a moderator approves them; blocked words never post | **Yes**: a held message never appears in chat, so the pop-up never sees it. This is the strongest layer. Set it first. (Menu names move around: look for those two features.) |
| 2. **Bot** (Nightbot or StreamElements: both work on YouTube and Twitch) | Their spam-protection and chat-moderation pages | **Links** (allow list or `!permit`), **caps**, **repetition**, **symbols and emotes**, **banned words** | **No, with a catch**: a bot deletes **after** the message is posted, so the pop-up may already have shown it for a second. Hence layers 3 and 4. |
| 3. **The pop-up's own filter** | SSN's settings (it has filtering options; check the exact names for bad words and links in your version) | Hides messages before drawing them | Yes, when set. If SSN's options are too thin, use layer 4. |
| 4. **The kit's own filter**, `chat\popup_filter.py` (tested) | A small rule list you can put in front of any pop-up | Shows only public YouTube and Twitch chat. Hides **links** (also "evil dot com" and www.), **over 120 characters**, **repeated letters or words**, **shouting** (mostly capitals), **mention floods**, **invisible or odd characters**, **blocked words** (also spelled f.u.c.k, f u c k, fuuuck, sh1t), blocked words in the **name**, more than one pop-up per person every 8 seconds, and more than 20 a minute. **Anything it cannot read is hidden.** | Yes. Starter list: `chat\blocked-words.txt`; paste your platform's blocked-word list into it. Try it: `python chat\popup_filter.py "your test line"` |

**Add a small delay if the tool lets you** (2 to 3 seconds before a message pops up): it gives the bot time to delete a bad message first.

**What the pop-up can never show:** the game's own chat, whispers, Discord, Battle.net, mail. It reads public YouTube and Twitch chat only, and the kit's filter refuses any other source.

**A hidden message is not lost:** it is still in the chat on your phone (part C).

## Part C. The phone or tablet on a stand (the backup, and where you answer)

Goal: **one merged YouTube and Twitch chat, no web browser on your monitor.**

| Option | Needs | Merged? | Notes |
|---|---|---|---|
| **1. SSN "dock" page on the phone or tablet** | The same SSN session that feeds the pop-up on the PC; open its dock link in the phone's browser | **Yes, one list** | **Suggested**: no extra tool, no extra login, same filter. Needs the PC app running. Keep the phone's screen awake and the tab open (SSN's docs warn a hidden tab pauses). Chat text travels through SSN's relay: it is public chat only. Keep the link private. |
| 2. **YouTube app and Twitch app side by side** | Your own YouTube and Twitch accounts on the phone; split screen | No, two panels | The surest way to **answer** (replies and moderation come from the official apps). Two apps, but no new tools. |
| 3. **Restream Chat** | A Restream account linked to both channels | Yes | Gives Restream access to both chats. Only worth it if option 1 fails. Check its current terms. |
| 4. **Streamlabs Chat Box** | A Streamlabs login | Yes | Not suggested: closed source, another login, and its game overlay is the injected kind. |

**Suggestion: option 1 for reading, option 2 for answering.** To answer, say it out loud on the stream (the simplest), type from the YouTube or Twitch app on the phone, or use a bot command.

**Placement:** a stand to the side of the monitor, screen brightness low, notifications off for everything except those two apps, so a private message cannot light up the phone in a way a viewer could see if you ever add a camera. The phone is not part of the OBS picture.

## Part D. A new-message sound (optional, off by default)

- A soft sound for each new message is heard by **you** in your own headphones. The scenes carry **game audio only**, so a PC sound cannot go out on the stream. If you ever switch to "Desktop audio", this stops being true: do not.
- In SSN: its settings have sound options (check the name). Keep it quiet and short, and only for new messages that passed the filter.
- For the kit's test pop-up: `-Sound` plays one system sound per line.

## Part E. A Stream Deck key to pause pop-ups

An **Open** action on `chat\toggle-popups.vbs`. It runs with **no window** (so no focus is taken and auto-protect does not cut to AFK), flips `chat\popups-paused.txt` between "on" and "paused", types nothing and deletes nothing. **Limit:** it pauses the kit's own pop-up (the test tool and, later, a relay). SSN has no pause switch that the kit's authors could confirm. For SSN's own window, close the window or use SSN's own recovery hotkey (never on a Stream Deck key).

## What has not been tested

- That the pop-up stays out of an OBS recording on your PC: it follows from how Game Capture works and from the tools' own docs, but the recording test is the proof.
- SSN's app: Google sign-in inside it, message auto-hide in the app window, a no-focus mode, filter option names, reply sending, the sound option. Its docs describe the desktop app as a developing preview.
- Twitch's and YouTube's own moderation pages: the menu names are from how those features work and may have moved.
- The kit's test pop-up was parse-checked, not run, by its authors: it puts a window on your screen. Run it once and tell us if it does not behave as described.

## The tests in the kit

`tests\test_popup_filter.py` covers the filter (normal chat shows; links, spelled-out swears, long text, spam, shouting, mention floods, invisible characters, unknown sources, name checks and cooldowns are hidden). Run them from the kit folder: `python -m unittest discover -s tests -v`.

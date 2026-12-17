# Field notes: the WoW Forever client

These are notes from building Wuber for WoW Forever (interface 16001), shared in case they help other addon authors. Some entries are proven in our own game tests; some are read from other addons' public code and are marked as not proven. The client changes, so check in game before you build on any of them.

**The client.** World of Warcraft: Forever, client 1.60.1, TOC `## Interface: 16001`, Lua 5.1. Builds named in the notes: 70938 (before 13 Nov 2026), 70959 (13 Nov 2026, whose update added new addon restrictions) and 71037 (20 Nov 2026). The client runs on a modern retail-style client, so modern addon rules (secret values, chat lockdown in encounters) apply.

**How each entry is written.** The rule in one line; what happens if you break it ("Break it"); how it was found ("Found"); what guards it in Wuber's own tools ("Guard"). The labels matter:
- **Proven in game** means we saw it in the real client.
- **From our design notes** means we wrote it down while planning and the notes record no game test of it.
- **Seen in other addons' code, not yet proven** (sections 12 and 13) means we read it in other Forever addons' public code, or in the game's own public UI code, and have not measured it ourselves.
- Where two notes disagree, or the evidence is thin, the entry says so. We have kept the contradictions rather than pick a side: see 4.1 and 4.6 against 13.1, 3.7 against 11.8, and 4.3 against 13.3.

The facts and rules here are in our own words. We have not copied any other addon's code.

Contents: 1. Lua and loading. 2. Frames, text and animation. 3. Secure actions, combat and taint. 4. Chat, whispers and addon messages. 5. Forbidden API. 6. Saved variables and reloads. 7. Maps and positions. 8. Screenshots and what an addon can observe of itself. 9. Anything else. 10. API that differs from old Classic guides. 11. Checking a fake game against the real client. 12. Seen in a group-finder addon's code and the game's UI code, not yet proven in game. 13. Seen in other Forever addons' code, not yet proven in game. 14. Reported by another addon author, not proven on our side: layers and /who.

---

## 1. Lua and loading

**1.1 Lua 5.1 only.**
- Rule: no `goto`, no `//`, no integer division, no bit operators; use `unpack`, `loadstring`, `%`.
- Break it: the file does not compile, so it does not load.
- Found: our house rules. LuaJIT gives a different table order and different random numbers, so tests must run on real Lua 5.1 too.
- Guard: `tools/check.lua` (every TOC file compiled by Lua 5.1).

**1.2 At most 200 locals alive at once in a function or a file's main chunk.**
- Rule: keep each file's top level well under 200 locals; put constants in a table or a `do ... end` block.
- Break it: "main function has more than 200 local variables": the file fails to load, every file after it fails too, and the whole addon is gone.
- Found: a code review (one file had reached 190). Our other addon's notes give the same limit.
- Guard: `tools/check.lua` (warns over 150, fails over 170).

**1.3 At most 60 upvalues per function.**
- Rule: a function may use at most 60 outer locals.
- Break it: the notes do not say what the client shows; we treat it as a hard limit.
- Found: our house rules.
- Guard: `tools/check.lua` (warns over 50, fails over 60).

**1.4 A new file needs a full game restart.**
- Rule: `/reload` does not load a file that the TOC newly lists. Say "restart the game" in the release notes of any build that adds a file.
- Break it: a half-loaded addon after a /reload. Wuber shows a "restart the game to finish updating" toast, and its new code skips quietly when the new file is missing.
- Found: proven in game many times.
- Guard: nothing in game; the release notes must say it.

**1.5 An error inside pcall is silent in game.**
- Rule: code wrapped in `pcall` (most window code, every handler) fails without a word.
- Break it: a feature quietly missing, or a forbidden call that never shows in tests.
- Found: a typo in pcall'd window code was silent in game; a forbidden call inside pcall could pass our offline suite.
- Guard: Wuber's fake game records violations even under pcall and the test fails; its strict widget API names an unknown method.

**1.6 Addons load by name, with their dependencies first.**
- Rule: do not rely on loading before another addon unless you list it as a dependency.
- Break it: the notes do not say for certain; a code review thought it decided which addon's login handler ran first, and so whose key binding won.
- Found: from our fake game, which follows this order (18 Nov). The review's case was plausible, not proven.
- Guard: the fake game loads in this order.

**1.7 Turning another addon off takes effect at the next reload.**
- Rule: `C_AddOns.DisableAddOn` changes nothing until a reload.
- Break it: the other addon keeps running this session.
- Found: from our fake game (18 Nov). Whether it works from a button click was on an in-game list; the notes do not record the answer.
- Guard: the fake game models it.

---

## 2. Frames, text and animation

**2.1 Never Scale-animate a frame that holds text.**
- Rule: animate alpha, position, or the width and height of frames without text.
- Break it: text set during a Scale animation is drawn at the animated size and stays tiny.
- Found: proven in game, 17-18 Nov.
- Guard: nothing automatic. Code reviews read for it. Test it in game.

**2.2 An alpha change on a texture is ignored while an Alpha animation plays on it or on a frame above it.**
- Rule: do not change a texture's alpha (`SetVertexColor` alpha or the texture's `SetAlpha`) at the moment a fade plays; show or hide a second texture instead. The colour (r, g, b) does change.
- Break it: a tab or pill keeps its old look: a tab stays lit after you leave it, or turns into a solid white pill.
- Found: two bugs in game (20 Nov), then a four-swatch probe in game on 20 Nov: plain faint, hidden-frame faint, under-animation solid, hidden-texture faint. So a drawn-then-hidden frame and a hidden texture do take the change; only the animation case is ignored. A frame's or a font string's own `SetAlpha` was not probed.
- Guard: Wuber's fake game holds the alpha during an animation.

**2.3 The addon's own font loads after login; text laid out before then keeps the wrong widths.**
- Rule: set every text again once the addon's font has loaded (and once more a second later for shown ones). Setting the same text again changes nothing: the text must really change, or be set after the font is ready.
- Break it: labels cut at login, fixed only by reopening the window. A label measured about 60 before the font loaded and 90 after. A self-test comparing a font's width with Arial Narrow says the font is "not working".
- Found: proven in game (18 and 20 Nov).
- Guard: the fake game's late font; `tools/layout-check.lua` reports "cut: laid out before its font".

**2.4 Small text is drawn about 6% wider than its letters' advance widths.**
- Rule: give every label spare room; never size a label to exactly its measured width.
- Break it: words that "just fit" are cut with "...".
- Found: a review of in-game screenshots, 19 Nov. Each glyph lands on whole screen pixels.
- Guard: the fake game's cut model (a 1.06 margin); `tools/layout-check.lua`.

**2.5 How the game cuts text.**
- Rule: a font string with a width (set, or anchored left and right) is cut with "..." when its text is wider and it may not wrap, or when wrapped text needs more lines than `SetMaxLines`.
- Break it: cut labels, chips and pills.
- Found: in-game screenshots, 19 Nov.
- Guard: the fake game's truncation model; `tools/layout-check.lua`.

**2.6 A view reports a height of 0 just after its window widens.**
- Rule: treat a 0 height as "not laid out yet": use the last real height and lay out again when the real one comes.
- Break it: every row counts as "under the scroll cue" and is hidden: an empty list with only the cue.
- Found: proven in game.
- Guard: nothing offline (our fake gives the real height at once). Test it in game.

**2.7 Right after a frame is built, it may have no layout yet.**
- Rule: do not fit text to the room in the same moment the frame is made; fit again after it is placed.
- Break it: fit-to-room code finds no room, does not shrink the text, and the game cuts it.
- Found: the most likely cause of one cut label (`GetLeft` gave nothing when the fit ran); not proven.
- Guard: nothing. Test it in game.

**2.8 The game's tooltip is see-through, and UI addons may replace its back.**
- Rule: a tooltip that must be solid brings its own solid back (inset so a skin's border still shows), and gives the game's look back when it hides.
- Break it: rows show through the tooltip. With a UI replacement addon's tooltip skin, the game's back is hidden and the skin's own see-through shell drawn, so a solid colour set on the game's back never shows.
- Found: in-game screenshots, 19 Nov (the game's NineSlice centre is about 80% opaque), and a later in-game test.
- Guard: the fake game draws the see-through tooltip; nothing draws another addon's skin. Test it in game.

**2.9 SetGradient differs between clients.**
- Rule: try the CreateColor form under pcall, then `SetGradientAlpha`, then a flat colour.
- Break it: the notes do not say what this client does with the wrong form.
- Found: from our design notes.
- Guard: the fake game lists it as "signature differs between clients".

**2.10 Use textures over BackdropTemplate; the modern frame API is here.**
- Rule: `CreateFrame`, `SetColorTexture`, `SetTexCoord`, font strings with `SetFont(path, size, flags)`, animation groups with Alpha, Translation, Scale and Rotation all work; `BackdropTemplate` exists. `Fonts\ARIALN.TTF` and `Fonts\FRIZQT__.TTF` are the game's fonts.
- Break it: n/a (a list of what works).
- Found: proven in game, 17 Nov.
- Guard: the fake game's strict widget API (unknown methods are errors).

---

## 3. Secure actions, combat and taint

**3.1 Addons cannot send chat lines. Only a click on a secure macro button can.**
- Rule: whispers, `/p`, `/ra`, `/cast` and `/target` go in a secure button's macro (`SecureActionButtonTemplate`, `type = "macro"`), sent when the player clicks it. Never `SendChatMessage` from code.
- Break it: the game blocks the call (ADDON_ACTION_BLOCKED).
- Found: proven in game, 17 Nov. Party and raid lines from a macro click were allowed.
- Guard: the fake game (`SendChatMessage` is a violation; macros are parsed).
- See also 11.8, where a whisper from code was reported to work, and 13.10.

**3.2 In a macro, a whisper target is written with a hyphen.**
- Rule: `/w First-Surname text`, never a space.
- Break it: the whisper goes to the wrong name or to nobody.
- Found: proven in game, 17 Nov.
- Guard: the fake game parses `/w First-Surname`; an unknown macro line is a violation.

**3.3 A macro is at most 255 characters.**
- Rule: split long work over two clicks (greet first, cast on the next click).
- Break it: the notes do not say what the client does with a longer macro.
- Found: our design notes and a 40-person raid test.
- Guard: the fake game (over 255 is a violation).

**3.4 Secure frames: make them at login, never touch them in combat.**
- Rule: create secure frames at PLAYER_LOGIN only. Never show, hide, move, size, scale them or change their attributes while `InCombatLockdown()`; set attributes in PreClick only out of combat; empty the macro on PLAYER_REGEN_DISABLED.
- Break it: ADDON_ACTION_BLOCKED; `SetAttribute` raises an error.
- Found: proven in game, 17 Nov.
- Guard: the fake game's combat lock.

**3.5 Never parent or anchor a secure button to your own window.**
- Rule: parent it to UIParent and place it over the visual control by coordinates, out of combat.
- Break it: a protected child makes the whole window protected in combat, so the window cannot open, close or move in a fight.
- Found: from our design notes.
- Guard: the fake game (every frame holding a secure button is protected).

**3.6 Register a secure button for one click, or it acts twice.**
- Rule: `RegisterForClicks("LeftButtonUp")` and `SetAttribute("useOnKeyDown", false)`.
- Break it: PreClick, PostClick and the macro run twice (on down and on up).
- Found: from our design notes. The fake also follows the `ActionButtonUseKeyDown` setting.
- Guard: the fake game (a click sends down, then up, to a button registered for both).

**3.7 Accepting needs the player's click; inviting does not.**
- Rule: `AcceptGroup` (then mark the invite popup `inviteAccepted = 1` before hiding it), `C_SummonInfo.ConfirmSummon` (under pcall) and `AcceptTrade` only inside a click. `C_PartyInfo.InviteUnit` needs no click.
- Break it: the call is refused; hiding the invite popup without the mark declines the invite.
- Found: proven 17 Nov for the summon and invite; from our design notes for `AcceptTrade`. **The notes disagree on AcceptGroup:** our fake game later let `AcceptGroup` and `LeaveParty` run from events and timers, and 11.8 records `AcceptGroup` working from the event 32 times out of 32. Treat the click rule as the safe side, not a proven limit.
- Guard: the fake game (strict for summons and trades; a switch for groups).

**3.8 Hooking a secure button in combat can raise a blocked-action warning.**
- Rule: call `HookScript` on secure frames only out of combat.
- Break it: a blocked-action warning at a login in combat.
- Found: a code review (plausible, from the code; fixed before it was seen).
- Guard: nothing automatic. Test it in game.

**3.9 The taint log is how you find what was blocked.**
- Rule: in game `/console taintLog 1`, then `/reload`. The file is `Logs\taint.log` in the game's `_forever_` folder; it starts again at every game start, so copy it first. This client leaves the blocked function's name empty (the popup says "UNKNOWN()"), so read the addon line at the top of the stack. "Execution tainted by" lines are notes only (no popup). An addon can read the taintLog setting; we could not prove it can switch it on itself.
- Break it: without it, a blocked action shows only as a popup with no name.
- Found: our in-game test on 19 Nov (7 blocked actions in the log).
- Guard: `tools/taint.lua` reads a taint log and lists the addon lines.

**3.10 Spell ids and another player's spell events may not be visible.**
- Rule: do not depend on reading another unit's spell id; treat it as possibly hidden.
- Break it: a check waiting for a helper's portal click never passes. In one in-game test the helper's window logged no spellcast events at all during the step.
- Found: our in-game test on 18 Nov; a code review ("the client may hide ids"). The notes do not settle which event fires.
- Guard: the fake game can hide spell ids. Test it in game.

---

## 4. Chat, whispers and addon messages

**4.1 Addon messages work on a joined custom channel and by whisper.** (Contradicted for live realms by 13.1.)
- Rule: register the prefix at login (`C_ChatInfo.RegisterAddonMessagePrefix`), send with `C_ChatInfo.SendAddonMessage(prefix, text, "CHANNEL", index)` or `(..., "WHISPER", "First Surname")`. They arrive as `CHAT_MSG_ADDON(prefix, text, channel, sender, ...)`.
- Break it: n/a (what works).
- Found: proven in game, 17 Nov. Section 13.1 records that other addons say live realms refuse or drop channel addon messages; we have not settled which is true today.
- Guard: the fake game delivers them the same way.

**4.2 An addon message is at most 255 bytes.**
- Rule: keep each message at 250 bytes or less; shorten text fields, never drop fields.
- Break it: an error, as in the client.
- Found: proven 17 Nov.
- Guard: the fake game (over 255 is an error and the test fails).

**4.3 Addon messages are throttled per prefix.**
- Rule: send through one paced queue per prefix; retry when the send returns 3.
- Break it: messages wait or are dropped; important facts get stuck behind bulk sync.
- Found: **our notes give different numbers.** The 17 Nov notes: about one a second on average, bursts of 5 or less. Later notes: an allowance of 10 per prefix, plus 1 a second (13.3 reports the same from other addons). One note says whispers do not count against the allowance. We have not measured it.
- Guard: the fake game's token bucket (answers 3 when empty; a throttled message fails the test).

**4.4 Channel and guild addon messages come back to the sender.**
- Rule: drop your own echo.
- Break it: the addon reacts to its own message.
- Found: our design notes; our other addon uses the guild echo to learn the player's full name.
- Guard: the fake game echoes channel messages to the sender.

**4.5 Joining a custom channel takes care.**
- Rule: join with `JoinTemporaryChannel` (or `JoinChannelByName`) only after `GetChannelList()` shows one of the game's own channels by name (General, Trade and the rest, in every language), or after a minute with none, so General and Trade keep /1 and /2; the 10 s fallback let a player's slow login give Wuber /1 (5 Dec 2026). `GetChannelName` returns 0 until joined. A loading screen can drop the channel: check every 30 s. A player has at most 10 channels. Hide it from the chat windows.
- Break it: the addon cannot hear anyone; the player's channel numbers shift. A login check that runs before the join says the network failed: re-check about 60 s after login.
- Found: proven 17 Nov; an in-game test on 18 Nov. Proven: a fresh login has no channel at all until about 3 s after the loading screen, and a channel joined then takes the next free number. Guessed (5 Dec 2026, from one player's report and other addons' code): a game channel whose number is taken takes the lowest free one, Trade comes in later on entering a city, and `C_ChatInfo.SwapChatChannelsByChannelIndex` (on this client's interface, used by another addon) moves Wuber's channel back after them; never measured by us.
- Guard: the fake game (join delay, 10 channels, dropped channels after a loading screen, game channels taking the lowest free number); tests/look260/channel_slot_test.lua.

**4.6 One custom channel reaches every layer and internal realm copy.** (Contradicted for live realms by 13.1.)
- Rule: a channel beacon is heard across the realm's hidden copies; whispers are only a backup.
- Break it: n/a. Wuber's help page told players the opposite for a day.
- Found: **our notes changed their mind.** On 17-18 Nov they said channels split across Forever's internal realms. On 20 Nov a channel beacon was seen crossing between two internal realms in an in-game test, and the help text was rewritten. Section 13.1 adds that other addons report live realms refusing or dropping channel addon messages, which would undercut this.
- Guard: nothing. Test it in game with characters on different copies.

**4.7 Names are "First Surname"; the player's own name may come back shorter.**
- Rule: compare names in every form the client gives. `UnitName("player")` returned only the first name, while chat and addon senders arrived as "First Surname". Senders may carry "-Realm", and realm names contain spaces, so drop the realm first, then split.
- Break it: the same player counted twice (once listed on a leaderboard under each form); a guild member's cooldown kept under two keys.
- Found: a user report (10 Nov) and a later fix in our other addon; a code review (one-part names with a realm: plausible only). 13.10 adds that `UnitName`'s second return is the surname.
- Guard: the fake game sends "First Surname" or "First-Surname". Nothing checks every form: test it in game.

**4.8 A whisper to someone offline gives a "No player named ..." line.**
- Rule: do not whisper players you have not heard from lately.
- Break it: system-line spam on the sender's screen.
- Found: a code review (an offline window got this spam).
- Guard: the fake game counts failed whispers.

**4.9 Emotes need C_ChatInfo.PerformEmote, and it works from a timer.**
- Rule: call `C_ChatInfo.PerformEmote(token, name)` (fall back to `DoEmote`). The second argument aims it at a player by name without changing the target. It fires from a `C_Timer` callback with no key press.
- Break it: the notes do not say what happens with `DoEmote` alone.
- Found: proven in game by a user of our other addon, 10 Nov.
- Guard: nothing in Wuber. Test it in game.

**4.10 Chat may lock down in encounters.**
- Rule: gate anything automatic on "not in lockdown, not in combat".
- Break it: the notes do not say.
- Found: from the modern client's rules; not tested by us.
- Guard: nothing. Test it in game.

**4.11 Communities: joining works, inviting is forbidden.**
- Rule: a player can join a community through the game; an addon may not send invitations (see 5.2). `C_Club.AcceptInvitation` needs a click in our fake game.
- Break it: see 5.2.
- Found: our in-game test on 19 Nov (joining still passed its login check).
- Guard: the fake game.

---

## 5. Forbidden API

**5.1 The combat log is forbidden to addons.**
- Rule: never register or unregister `COMBAT_LOG_EVENT_UNFILTERED`, never call `CombatLogGetCurrentEventInfo`, never `RegisterAllEvents` (it brings the combat log with it).
- Break it: the "blocked from an action only available to the Blizzard UI" popup, on every window, at login.
- Found: proven in our in-game test on 19 Nov with the taint log on, on client build 70959 (13 Nov). The night before, on 70938, the same code was clean. Enemy players can still be seen through their nameplates and the zone's PvP type.
- Guard: `tools/forbidden.lua` (read by `tools/check.lua` and the fake game).

**5.2 Community invitations from addons are forbidden, even from a click.**
- Rule: never call `C_Club.SendCharacterInvitation`.
- Break it: the same popup.
- Found: proven in our in-game test on 19 Nov, build 70959: the game blocks it from a click too.
- Guard: `tools/forbidden.lua`.

**5.3 Putting gold into a trade is forbidden.**
- Rule: never call `C_TradeInfo.SetTradeMoney`; the old global `SetTradeMoney` no longer exists. Tell the player what to type instead.
- Break it: ADDON_ACTION_FORBIDDEN ("only available to the Blizzard UI").
- Found: proven in game, 17-18 Nov.
- Guard: the fake game raises it; Wuber's code rules forbid the name.

**5.4 A client update can add restrictions without notice.**
- Rule: after every client update, play once with the taint log on before trusting a release.
- Break it: popups for players on code that worked the day before.
- Found: build 70938 to 70959 (our 19 Nov test).
- Guard: nothing offline can know. `tools/taint.lua` turns a fresh taint log into new lines for the forbidden list.

See also 13.10: another addon's code says `C_BattleNet.SearchFriends` is forbidden on Forever (not proven by us).

---

## 6. Saved variables and reloads

**6.1 Saved variables are written at logout and /reload.**
- Rule: declare them in the TOC (`## SavedVariables:` for the account, `## SavedVariablesPerCharacter:`); tools read the files in the WTF folder after the game has written them. The game keeps a .bak copy of each.
- Break it: a report read mid-session misses what happened since the last save.
- Found: our in-game tests (reports read from the saved variables after logout, 18 Nov on).
- Guard: n/a.

**6.2 PLAYER_ENTERING_WORLD tells a login from a reload.**
- Rule: if a feature should run "once per login", remember the login until the feature has really run: a player may /reload before using it.
- Break it: Wuber's login tip never showed: the tester reloaded 60 s after login, before opening the window, and the rule "a reload is not a login" switched the tip off for the session.
- Found: an in-game failure, 21 Nov.
- Guard: nothing in the client. Test the "reload before first use" path offline and in game.

**6.3 A /reload wipes everything held only in memory.**
- Rule: save any cooldown, queue or ride state that must survive (in epoch seconds, not `GetTime`).
- Break it: an instant repeat after a reload (an automatic emote gap reset); a saved queue missing two fields, so a ride got stuck at "arrived".
- Found: bugs in our addons and a code review.
- Guard: the fake game can reload a window and keep the saved variables.

**6.4 A default saved as a value cannot later be told from the player's choice.**
- Rule: leave defaults unsaved (nil means "default"), so a new default can reach everyone.
- Break it: Wuber once had to switch a setting off for everyone, because its old default "on" was saved for every player.
- Found: our own release history.
- Guard: nothing. A design rule.

---

## 7. Maps and positions

**7.1 Map position works through C_Map, but not in instances.**
- Rule: `C_Map.GetBestMapForUnit("player")` gives a uiMapID (for example 1458, Undercity); `C_Map.GetPlayerMapPosition(mapID, "player"):GetXY()` gives 0..1; `C_Map.GetMapInfo(mapID).name`. Inside instances these can be nil.
- Break it: a nil error, or a pin in the wrong place.
- Found: proven in game, 17 Nov.
- Guard: the fake game's geography.

**7.2 Which way TaxiNodePosition's v runs is not settled.**
- Rule: work out north from the data, not from a guess.
- Break it: north and south swapped on a map drawn from flight-master positions.
- Found: **the notes disagree.** We could not confirm it and made the code read the direction from its own points. A code review says v runs from the bottom ("likely", not proven).
- Guard: nothing. Test it in game.

**7.3 The flight map's reads work; what a character can fly to is known only while the map is open.**
- Rule: `TAXIMAP_OPENED`, `NumTaxiNodes`, `TaxiNodeName`, `TaxiNodeGetType` and `TaxiNodeCost` work. With the flight map shut, the game cannot tell whether a character knows any flight paths. `TaxiFrame` always exists.
- Break it: a step that waits for a flight the character cannot take.
- Found: in-game logs ("1 of 22 nodes reachable" on each of 9 opens).
- Guard: the fake game's flight map. Nothing for "knows no paths": test it in game.

**7.4 Flight costs differ by faction (and maybe reputation).**
- Rule: key learned flight costs by faction, from and to.
- Break it: an Alliance alt's cost shown to a Horde main as exact.
- Found: a code review (plausible: neutral towns have both factions' flight masters).
- Guard: nothing. A design rule.

**7.5 "Here" needs the same map, not just a visible unit.**
- Rule: to tell whether someone has arrived, compare maps, not `UnitIsVisible`.
- Break it: Undercity sits under the Ruins, so a player above can look "here".
- Found: proven in game, 17-18 Nov.
- Guard: nothing. Test it in game.

**7.6 Continent maps and real shapes.**
- Rule: the continent maps are 1414 and 1415; map u runs along the world's -Y and v along -X.
- Break it: offline pictures squash the continents; crops that look right offline cut coasts in game.
- Found: from our design notes and later in-game screenshots.
- Guard: a layout rule checks the geometry; only the game shows the real art.

---

## 8. Screenshots and what an addon can observe of itself

**8.1 One screenshot file per second.**
- Rule: files are named `WoWScrnShot_MMDDYY_HHMMSS.jpg`. Wait at least 1.1 s and a new clock second between shots.
- Break it: a second shot in the same second overwrites the first (3 shots of one tour had no file).
- Found: our in-game photo tour, 19 Nov.
- Guard: Wuber's test addon takes at most one shot a second.

**8.2 Wait for the game to say a shot is saved.**
- Rule: wait for `SCREENSHOT_SUCCEEDED` or `SCREENSHOT_FAILED` before changing the screen.
- Break it: shots taken mid-animation, or lost.
- Found: our in-game photo tours.
- Guard: Wuber's test addon waits for it (up to 2 s).

**8.3 Screenshots from a timer worked in our tour.**
- Rule: a photo tour can shoot from timers; keep a click-per-shot fallback.
- Break it: the notes record no refusal.
- Found: our tour saved files with no click per shot (two files one second apart).
- Guard: n/a.

**8.4 What the game draws is not what its settings file says.**
- Rule: measure the real scale from a screenshot. On one 2662 x 2089 window the game drew 2.0 pixels per UI unit (an effective UI scale of 0.7353), though the settings file said 1.01. Display gamma and contrast change the colours in shots.
- Break it: offline pictures and layout checks at the wrong size.
- Found: measured from our 19 Nov screenshots.
- Guard: the layout check includes that window size and scale.

**8.5 Hiding the game's UI hides your own frames too.**
- Rule: frames are children of UIParent; hiding it hides them. Moving frames that hold secure buttons to another parent is not something an addon should do. Ask the player to close other windows instead.
- Break it: an empty screenshot.
- Found: building Wuber's test addon.
- Guard: nothing.

**8.6 GetTime counts from start-up; time() is the real clock.**
- Rule: never mix them. Save times with `time()`.
- Break it: a 12-second-old entry shown as "6 hours ago".
- Found: a code review, and a bug in our other addon.
- Guard: nothing. A design rule (a fake game with one clock for both will not show this).

**8.7 Several game windows on one PC share one clock.**
- Rule: logs from several windows can be merged by time.
- Break it: n/a.
- Found: building Wuber's test addon.
- Guard: n/a.

**8.8 An addon can see the game's and other addons' frames, and should keep clear of them.**
- Rule: read where the chat frame, action bars, micro menu and party frames really are (the game's own and a UI addon's) before placing a default window. Faded bars still count: they come back in a fight.
- Break it: the addon's window opens on top of the player's action bars or chat.
- Found: in-game tests.
- Guard: nothing offline draws another addon's bars. Test it in game.

---

## 9. Anything else

**9.1 Any API value may be secret.**
- Rule: pass every value from the game through a "plain value" helper before comparing, joining or doing maths with it.
- Break it: an error the moment the value is used.
- Found: our design notes (17 Nov) and the modern client's rules. See 11.4 for when values are secret.
- Guard: the fake game's secret values.

**9.2 Nameplates: one anchor, never read their size, check IsForbidden.**
- Rule: one `SetPoint("BOTTOM", plate, "TOP", 0, gap)` and an explicit `SetSize`; never read a plate's size, scale or position (it can be secret); check `IsForbidden()` (instance plates); release on NAME_PLATE_UNIT_REMOVED (unit tokens are reused); change nameplate settings only out of combat and only when the player asks.
- Break it: a secret-value error; "Attempt to access forbidden object from code tainted by an AddOn"; a badge on the wrong player.
- Found: nameplate work in our other addon, adopted by Wuber.
- Guard: the fake game (reading plate geometry is a violation; forbidden plates raise; tokens are reused).

**9.3 The friendly-nameplate setting's name is not confirmed.**
- Rule: we try `nameplateShowFriends` and `nameplateShowFriendlyPlayers`.
- Break it: friendly plates stay off.
- Found: assumed, unconfirmed.
- Guard: nothing. Test it in game.

**9.4 There is no API for the camera's direction.**
- Rule: assume the camera sits behind the player.
- Break it: a model meant to face the camera faces the wrong way.
- Found: confirmed by another addon author's probe (we did not repeat it).
- Guard: nothing.

**9.5 Trade events may come in the "wrong" order.**
- Rule: on TRADE_CLOSED, keep the money you had before and wait a few seconds for "Trade complete." and the money change.
- Break it: a player who paid is shown as unpaid.
- Found: a code review (plausible: the last player to accept may get no "both accepted" update, and the "Trade complete." line can come after the close).
- Guard: the fake game can deliver trade events in this order.

**9.6 Other addons' errors can look like yours.**
- Rule: label errors by the addon that raised them.
- Break it: a UI addon's own errors after a group member left were logged as the addon under test.
- Found: an in-game test.
- Guard: Wuber's test addon names the other addon in its log.

**9.7 Players multibox.**
- Rule: test with several windows of one player at once: key broadcasting clicks the same button in every window, and followers target the main.
- Break it: two windows act on the same thing at the same instant (two summons on one raider; four windows emoting at once).
- Found: a code review, and the main cause of emote spam in our other addon.
- Guard: the fake game runs several clients in one world.

**9.8 CurseForge and the TOC.**
- Rule: keep `## Interface: 16001`; no Retail-only TOC lines such as `## AddonCompartmentFunc` (register the compartment in Lua instead); keep `## X-Curse-Project-ID`; build the zip so each file has normal file attributes (Python `zipfile` with `external_attr = 0x81B60000`), never PowerShell's `Compress-Archive`; save the TOC and Lua as UTF-8 without BOM, LF line endings. The store's game version entry is "WoW Forever 1.60.1 (Interface 16001)".
- Break it: CurseForge files the addon under Retail, or its Linux scanner cannot read the TOC (this broke one of our releases).
- Found: our release history.
- Guard: `tools/make_release_zip.py` checks the TOC version and project id. The notes do not say it checks the zip's file attributes.

---

## 10. API that differs from old Classic guides

From the notes only. "Proven" means seen working (or refused) in this client.

**Here, but missing in old Classic guides:**
- `C_ChatInfo.SendAddonMessage`, `C_ChatInfo.RegisterAddonMessagePrefix` (proven).
- `C_ChatInfo.PerformEmote` (proven).
- `C_PartyInfo.InviteUnit` (proven), `C_SummonInfo.ConfirmSummon` (proven, from a click).
- `C_Map.GetBestMapForUnit`, `C_Map.GetPlayerMapPosition` returning a vector with `:GetXY()`, `C_Map.GetMapInfo` (proven).
- `C_Timer` (proven: timed emotes).
- `C_Club` communities (joining proven; invitations forbidden).
- `C_TradeInfo.SetTradeMoney` (exists; forbidden).
- Secret values and `issecretvalue` (the rule is proven; our fake offers `issecretvalue` and `canaccessvalue`, and the notes do not record them being tried in game).
- `BackdropTemplate`, a NineSlice tooltip back, modern animation groups (proven).
- `TooltipDataProcessor` and `Enum.TooltipDataType` (our fake's default; not proven here).
- `AddonCompartmentFrame:RegisterAddon` (used from Lua; not recorded as proven).
- `CreateLine` (Wuber's world map uses it; whether its dashes draw right has no recorded answer).

**In old guides, but missing or different here:**
- The global `SetTradeMoney`: gone (proven).
- `SendChatMessage`: exists, blocked for addons (proven; see 13.10 for the detail other addons report).
- `UnitIsGroupAssistant`, `UnitIsRaidOfficer`: do not exist on 1.60.1; read the rank from `GetRaidRosterInfo` (a real-client fix, 18 Nov).
- `COMBAT_LOG_EVENT_UNFILTERED`, `CombatLogGetCurrentEventInfo`: forbidden since build 70959 (proven).
- `DoEmote`: kept only as a fallback after `C_ChatInfo.PerformEmote`; the notes do not say it is missing.
- The `OnTooltipSetUnit` script: our fake's default client has none; the notes do not record which the real client has.
- `SetGradient`: its signature differs between clients; use the fallbacks in 2.9.
- `PromoteToLeader`: listed as not protected for this client by a wiki; untried in game.

---

## 11. Checking a fake game against the real client

Source: a research pass over Wuber's fake game, 23 Nov 2026, checked against the game's public UI source and API documentation. Evidence levels: "source" = Blizzard's own public code or API documentation for this build; "measured" = seen in the real client; "other addons" = code of other Forever addons; "wiki" = a wiki summary (weakest).

**11.1 Check a fake against Blizzard's public UI source and API documentation before you trust it.**
- Rule: Blizzard's UI code and machine-readable API documentation for this client are public (the `forever` branch of the `wow-ui-source` repository on GitHub; the research read version 1.60.1.71037). Keep a local text copy and look a call up there before you believe a fake or a guide. It settled about a third of our open questions with no game time. In the documentation, `MayReturnNothing`, `SecretArguments`, `HasRestrictions` and the event payload lists are the useful fields.
- Break it: the fake answers one value where the game answers nothing, or two, or eleven; a test passes offline and the call errors in game.
- Found: the research found 62 mismatches between our fake game and the documentation (protected methods not refused in combat, event argument counts, calls that may return nothing, return shapes, one constant).
- Evidence: source.
- Guard: `tools/apidocs-check.lua` compares calls with a copy of the documentation; compare any new fake API with the documentation when you add it.

**11.2 A getter may return nothing, not nil.**
- Rule: in the documentation 670 functions are flagged `MayReturnNothing`, among them `GetLeft`, `GetRight`, `GetTop`, `GetBottom`, `GetCenter`, `GetRect`, `GetScaledRect`, `GetPoint`, `GetVertexColor`, `GetTextColor`, and calls such as `C_Map.GetMapInfo` and `UnitClass` in their empty case. Nothing is not nil: `tonumber(f:GetLeft())` and `tostring(f:GetTop())` raise "value expected", and `select("#", ...)` is 0. Guard the call (`local l = f:GetLeft()` then test `l`) before passing its answer on. `GetWidth`, `GetHeight` and `GetSize` are not on the flagged list.
- Break it: a Lua error at every login. One addon had it 41 times on 21 Nov.
- Evidence: source, and one real failure.
- Guard: the fake's edge getters return nothing for a region with no place.

**11.3 Small constants and payloads a fake can get wrong.**
- Rule: `WOW_PROJECT_ID` is 18 (`WOW_PROJECT_CLASSIC` stays 2); `ADDON_LOADED` carries two values (name, containsBindings); `GetBuildInfo` returns six values, `UnitCastingInfo` and `UnitChannelInfo` eleven; `RegisterAddonMessagePrefix` and a bad `SendAddonMessage` answer with a result number rather than raising. Do not gate on `WOW_PROJECT_ID == WOW_PROJECT_CLASSIC`.
- Break it: a gate that is true offline and false in game (or the other way round); a feature that reads a return that is not there.
- Evidence: source.
- Guard: the fake gives 18 and the two `ADDON_LOADED` values. Read the other shapes from the documentation.

**11.4 Secret values: when they apply is not measured.**
- Rule: the client has "secret values" (about 3,950 argument flags in its documentation). Whisper, say, party, channel and system chat payloads, unit names, and spell cooldowns can be secret, depending on a restriction (combat, encounter, challenge mode, rated match, map, chat). `issecretvalue(v)` tells; `canaccessvalue(v)` is the reverse for the value. In a fight or an instance a plain `==`, `..` or maths on such a value is an error. The documentation hides one `UnitClass` return, not all three.
- Break it: a cooldown read as 0 ("ready") when it is secret; a whisper dropped without a word; a group member whose name is secret vanishing from your roster. Code that tests `cd == 0` on a secret answer is a bug a fake never shows unless a test turns secrets on.
- Found: the research counted 3,954 `SecretArguments` flags; two other Forever addons say chat payloads are secret in encounters, M+ and rated matches. Nothing was secret outside instances in our measured logs (41 of 41 invites).
- Evidence: that it exists: source. When each rule applies: other addons only; nobody we know measured it.
- Guard: the fake's secret values, as a switch. Run the code paths that read cooldowns, names and chat once with it on.

**11.5 Order and timing of events: do not assume.**
- Rule: the documented order is: an addon's files run, then its saved variables are loaded, then `ADDON_LOADED` fires for it, then the next addon. So at file level a saved global is still nil (or your default): a table you keep from file level is replaced when the saved one arrives. Do your reading in `ADDON_LOADED` (or later). Only globals on the TOC's `SavedVariables` line are saved; two authors report saved variables coming back nil after a cold start. A /reload is not a login (the channel list is kept). Timers fire late, and `OnUpdate` times vary; never assume "next frame". The flight map: `TAXIMAP_OPENED` does fire, and `TAXIMAP_CLOSED` also fires with no map open, several times a session; handle a close with nothing open.
- Break it: lost settings; a stale reference to a default table; a "close" handler that runs at a moment no test made. Of 57 offline-pass, in-game-fail cases in our project, 10 were timing or event order, the largest family after covering and mouse hits.
- Evidence: load order: wiki (a summary) and other addons. Taxi events: measured. Others: not measured.
- Guard: the fake can load saved data in the game's order (an option per client). Test with it on.

**11.6 Text width: a fake's numbers are a guess; only the game gives the real ones.**
- Rule: the game's widths were 4 to 4.2 percent wider than a width table for long lines, and some labels were cut on screens the offline check called fine. A flat "letters times size times 0.5" width treats ten W like ten i. If your check measures with your own table, an error in the table cannot be seen. Give long labels room, and measure real strings in game once rather than trust a model.
- Break it: cut words, a line more than planned, text over its neighbour.
- Evidence: measured (22 Nov); the exact numbers need the game.
- Guard: the layout check and the fake's text rules help, but their margin is the one we measured.

**11.7 What the mouse hits is mostly engine-side.**
- Rule: hit rectangle insets, clipping, `SetPropagateMouseClicks` and `SetPassThroughButtons` exist and are documented (three Forever addons say the last is refused in combat). A fake that picks the frame under the mouse from rectangles alone will let a row scrolled out of a clipping parent take a click. Look at it in game.
- Break it: "the button is covered", a tooltip that never shows. 8 of 41 client-caused failures in our project.
- Evidence: methods: source. That clipping also cuts the mouse: not measured.
- Guard: nothing. Left to in-game tests.

**11.8 A belief can be wrong in both directions.** (Contradicts the safe-side rules in 3.1 and 3.7.)
- Rule: an addon may call `AcceptGroup` from the event and `C_SummonInfo.ConfirmSummon` from a timer with no click (measured: 32 of 32, and a timer call worked), a whisper from code worked, `GetRealmName` returned an empty string on build 71037, and `UnitFullName`'s second value is the surname, not the realm. Do not make the realm name part of a rule or a key without a fallback. `AcceptTrade` still needs a click. GUILD and CHANNEL chat from a timer were reported blocked by other authors; SAY, PARTY and RAID are unmeasured.
- Break it: a code path guarded by a rule that is stricter or looser than the game.
- Evidence: measured for the accepts and the realm; other addons for GUILD and CHANNEL.
- Guard: Wuber still keeps the stricter rules. Verify a protected action in game once before you build on it.

**11.9 Keep one list of what your fake is known to get wrong.**
- Rule: when you find that your fake differs from the game, write it down with its evidence level; when you measure something, keep it as a fixture named after the client build, and make a test fail when the fake disagrees. Fixtures that the fake itself produced are not facts about the client: do not quote them as real. A new client build means: run your measuring check again and read what changed.
- Evidence: process, from the research.

---

## 12. Seen in a group-finder addon's code and the game's UI code, not yet proven in game

Read on 24 Nov 2026 in the public code of a Forever group-finder addon, and checked against the game's own UI code for build 71037. Every entry here is **seen in that addon's code, not yet proven in game**, unless it says it comes from the game's own UI code instead. We have measured none of it ourselves.

**12.1 /who can be asked from addon code, one player at a time, and read without opening a window.**
- Rule: `C_FriendList.SetWhoToUi(true)`, then `C_FriendList.SendWho` with the player's full name in quotes (the x- and n- tags do not find a player) and `Enum.SocialWhoOrigin.Social`. The answer comes as WHO_LIST_UPDATE; read `C_FriendList.GetNumWhoResults()` and `C_FriendList.GetWhoInfo(i)` (fullName, level, classStr, area, guild). At most 50 rows. Switched off when the game rule `IngameWhoListDisabled` is active.
- Break it: the game's Who list also hears WHO_LIST_UPDATE and opens the Group Finder on the Who tab on every answer. The addon stops that frame listening while its question is out (only when the frame is hidden) and lets it listen again a frame after reading the answer. Writing a field on that frame tainted the player's Group Finder key in an earlier version of the addon.
- Found: the addon's code (its author reports a probe from /run, in and out of combat); the 50-row limit and the game rule from the game's UI code. `SendWho` is flagged `HasRestrictions` in the documentation. The addon only sends it from a click; from a timer or event it is unproven. The server's own /who throttle is not in the code.
- Guard: none.

**12.2 A Group Finder search result names each member's zone, but carries no GUID and is secret in lockdown.**
- Rule: `C_LFGList.GetSearchResultPlayerInfo(resultID, i)` gives name, level, areaName, className, classFilename, specName, assignedRole, lfgRoles, isLeader (game documentation). No GUID. While chat messaging is locked (dungeon, raid, restricted map) the whole return is secret; only `partyGUID` of `GetSearchResultInfo` is never secret.
- Break it: comparing, joining or indexing with a secret field errors.
- Found: the addon's code and the game documentation.
- Guard: none.

**12.3 `C_LFGList.Search` needs a click; it works in combat and in a dungeon.**
- Rule: start a search only from the player's click (or key). From an event it is refused.
- Found: the addon's code and its author's comment that it was tested in the client.
- Guard: none.

**12.4 A whisper's sender GUID is the 12th argument of CHAT_MSG_WHISPER; `GetPlayerInfoByGUID` gives class and level.**
- Rule: `GetPlayerInfoByGUID(guid)` returns localizedClass, englishClass, localizedRace, englishRace, sex, name, realmName, level (game documentation: a secret GUID may be passed). Name, text and GUID of a whisper are secret in lockdown.
- Found: the addon's code and the game documentation.
- Guard: none.

**12.5 A group member's name, class, level and GUID stay readable; a new member may first read UNKNOWNOBJECT.**
- Rule: read party1..N on GROUP_ROSTER_UPDATE and again on UNIT_NAME_UPDATE for a party unit. The second return of `UnitNameUnmodified` is the surname.
- Found: the addon's code.
- Guard: none.

**12.6 The guild roster is empty until asked.**
- Rule: call `C_GuildInfo.GuildRoster()` before `C_GuildInfo.MemberExistsByName(name)` can find anyone. The old friend system was switched off in the beta (`C_FriendList.IsLegacyFriendSystemEnabled()` guards it).
- Found: the addon's code.
- Guard: none.

**12.7 (game UI code, not the addon) A group member on another layer reads as "Sharding".**
- Rule: `UnitPhaseReason("party1")` returns `Enum.PhaseReason.Sharding` (1) when that member is on another shard; Phasing 0, WarMode 2, RuleSet 5 are the other reasons, nil when you see them. The game's own party and raid frames show the "other phase" icon from it. It is secret when unit identity is restricted.
- Found: the game's UI code and documentation only. Neither group-finder addon we read uses it. Whether Forever's layers count as "shards" for this call is exactly what needs a look in game (13.5 reports one addon reading it that way).
- Guard: none.

**12.8 (game UI code, and our own in-game test on 26 Nov 2026) The Group Finder's Note box refuses paste and addon text.**
- Rule: the listing comment's edit box switches off `SetText` from addons and paste when it loads (UI 1.60.1.71037). Ctrl+V does nothing and `SetText` from an addon is refused: the player must type the note. There is no getter, so an automatic check cannot probe it.
- Found: the game's UI code, then our in-game test on 26 Nov.
- Guard: none.

---

## 13. Seen in other Forever addons' code, not yet proven in game

Read on 24 Nov 2026 in the public code of 15 popular WoW Forever addons. Every entry here is **seen in other Forever addons' code, not yet proven in game**. Several are those authors' own dated measurements on live Forever, given here in our own words. We have measured none of it ourselves. Where an entry contradicts an earlier section, it says so; the earlier entry is left as it was.

**13.1 Live realms may refuse or drop addon messages on a custom channel.** (Contradicts 4.1 and 4.6 for live realms.)
- One layer-hopping addon says the live realms do not let an addon post on a custom channel (a realm setting read through `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted`; beta realms allowed it): the server answers "That operation is not permitted in this channel" and addon messages in its channel are refused.
- A social addon says Forever accepts addon messages sent to a custom channel and never delivers them, so its channel only shows who is online.
- A second layer-hopping addon does not use its channel for addon messages, and says the general addon-chat restriction flag gave a wrong answer on build 71037.
- Two other addons still send addon messages on their own channels, so they assume it works.
- Proof wanted: an in-game probe with the flag's value, the send result, the echo and who else heard it.

**13.2 A custom channel can get an account's channel use disabled.**
- One layer-hopping addon's notes say that on 7 Nov 2026 the game disabled the channel for the account of a player who had only joined it, and refused another player's rejoin at login after two accepted lines. The cause is not known.

**13.3 Hidden addon whispers reach strangers; budget about 10 per prefix, then about 1 a second.**
- One layer-hopping addon calls hidden addon whispers the one message type the live realms still carry between strangers, and budgets about 10 messages per prefix at once, then about one a second (the send answers 3 past that). Another addon states the same numbers. This matches the later numbers in 4.3.
- `SendAddonMessage` result codes as one addon names them: 0 queued, 1 invalid prefix, 2 invalid message, 3 throttled, 4 invalid chat type, 5 not in group, 6 target required, 7 invalid channel, 8 channel throttled, 9 general error, 10 not in guild, 11 addon lockdown, 12 target offline.

**13.4 Creature GUIDs no longer give a layer from build 71037.**
- One layer-hopping addon says that from build 71037 (20 Nov 2026) every creature carries a number of its own in its GUID, so creatures on one layer no longer share one; before that, the layer was the first number of the GUID's server part.
- A social addon says Forever obscures the server and spawn parts of GUIDs.
- A second layer-hopping addon still reads that part, but calls the readings observations, not verified layer ids.

**13.5 Layer moves: 10 an hour, same zone only, no refusal message.**
- One layer-hopping addon caps moves at 10 an hour, counted from the first move; on build 71037 a refused move cannot be told from a host who is already on your layer. A move comes 0.6-1.1 s after joining the group. Only a host in your own zone moves you.
- Another layering addon says a group invite cannot move a player to another layer unless the group leader is in the same zone.
- `UnitPhaseReason(partyN) == 1` is read as "on another layer" (sharding) and nil as "on the same layer" (compare 12.7).

**13.6 /who filters by map and class, at most 50 rows, and reaches every layer.**
- One layer-hopping addon says `SendWho`'s third argument filters by map, class and race, while the text filter for a zone gave only 7 or 11 of 50 rows in that zone, and that the search reaches every layer of the realm. Another addon passes a table of class ids, race ids and map ids as that argument.

**13.7 GetRealmName can be blank for a whole session.**
- A trading addon's library says `GetRealmName` gave an empty text for a whole session on Forever (first login after the client update of 20 Nov 2026; a reload did not bring it back; other addons saw the same). This matches 11.8.
- Realm names contain spaces; other addons match them in a spaced and an unspaced form.
- One addon reads that `GetPlayerInfoByGUID` puts a realm in the slot where `UnitName` puts the surname.

**13.8 The channel member list and join notices.**
- A social addon says a channel's member list marks the owner and moderators and mixes "First Last" and "Name-Realm" forms. A channel with only you in it may send no list, and the list can keep showing someone who logged out.
- Another addon reads the names with `C_ChatInfo.GetChannelRosterInfo(index, i)`.

**13.9 "No player named" after a hidden whisper.**
- Two addons note that a hidden addon whisper to someone who has logged off prints the "No player named ... is currently playing." line (`ERR_CHAT_PLAYER_NOT_FOUND_S`), which they hide only within a few seconds of their own whisper. Wuber already does this (see 4.8 and `Wuber/Net/Base.lua`).

**13.10 Other client facts.**
- Interface 16000-19999 means Forever, read from `GetBuildInfo`'s 4th return. `WOW_PROJECT_ID` is 18 on current builds and was 1 on build 69913.
- `UnitName`'s second return is the surname on Forever (one addon says this was verified in game).
- One addon says `C_Timer` callbacks are strongly tainted, so a guild chat line sent from one is blocked, and that addon chat is blocked for a whole encounter. That is about guild chat lines; the same addon still sends addon messages from timers.
- Posting to a public channel needs a hardware event; whispers do not.
- Your own GUILD addon messages echo back (as in 4.4).
- `C_BattleNet.SearchFriends` is forbidden on Forever. It is not in Wuber's forbidden list; Wuber does not use it.
- `SendChatMessage` refuses SAY and YELL outside instances, except from a secure macro click.
- Missing on Forever: the global `LeaveParty` (use `C_PartyInfo.LeaveParty`), `MuteSoundFile`, `SetDesaturation`, `C_Seasons`.
- Trial accounts cannot send addon whispers. This matches a note in Wuber's own `Wuber/Net/Transport.lua`. The Warcraft Wiki's page on `C_ChatInfo.SendAddonMessage` (read 17 Dec 2026) says more: since 1.60.1 (4 Nov 2026) trial and veteran accounts on Forever can send no addon message at all, so the party and raid channels are closed to them too. They still hear them. Not measured by us.

## 14. Reported by another addon author, not proven on our side: layers and /who

Added 5 Dec 2026. Another Forever addon author shared notes on two things Wuber does not use yet. Every entry here is **reported by another addon author, not proven on our side**. It is written in our own words, and none of that addon's code or text is used. Each entry ends with the open questions and what the Lab's probes (the Game facts panel's "Layer check" and "Who probe", `lab/WuberLab/GameFacts6.lua`) will settle.

**14.1 UnitPhaseReason may tell a party member on another layer from one on yours.**
- Reported: calling `UnitPhaseReason` on a party member returns a number when that member is on another layer of the same zone, and nil when you share a layer, so an addon can ask a rider to wait a moment before the summon instead of casting a portal the rider cannot see. This matches 13.5 and the call named in 12.7.
- Open questions: does Forever return a value at all for a party member, or nil every time? Which number (the `Enum.PhaseReason` name) means "another layer"? Does the answer change by itself when one account moves across a layer, and how fast? What does it return for a member in another zone, or offline? Can the value be secret?
- What the probe settles: "Layer check" reads the call on every group member at the press, on each layer, zone and roster event, and every 15 seconds for 5 minutes. Each reading has the time, the value or the error, the member's zone and whether it is ours, and whether the game can see the member. A two-account test across a layer and back answers all of the questions above except the secret one, which it answers only if it happens.

**14.2 /who (SendWho) as a way to find drivers.**
- Reported: `C_FriendList.SendWho` works only from a click, not from a timer; the server refuses a second search within about 2 seconds; a search gives at most 50 rows; and the filter can be given as a table (class, race, map) as well as written into the search text. Reports differ on whether the table filter is honoured or ignored (13.6 says a table works and a zone written as text misses most rows).
- Also reported as a risk: the game's own Who window can open by itself when the results come, which would get in a player's way.
- Open questions: is a call from a C_Timer blocked on Forever, and how does the block show (an error, a blocked-action event, nothing)? Is the class filter honoured as text, as a table, or both? How many rows come back (`C_FriendList.GetNumWhoResults`: shown and total)? Is a second call within 2 seconds refused, and silently? Does the Who window open by itself?
- What the probe settles: "Who probe" is pressed three times. Step 1 puts the class and a level range into the search text, then makes the same call once from a timer 6 seconds later (never retried). Step 2 gives the level as text and the class as a table. Step 3 makes two calls in one click with different level ranges, and the rows that come back show which call was answered. After each call it logs the result or error, every results event, the row counts, the classes, levels and number of zones in the rows (never a name or a guild), any blocked-action event or error text, and whether the Who window opened. It never opens the Who window itself and sends nothing to any player.

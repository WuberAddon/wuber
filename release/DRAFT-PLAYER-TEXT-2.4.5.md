# Wuber 2.4.5: player text (DRAFT: the wording is for the maintainer to approve)

Player-facing text for the next version, written from the technical draft in `release/DRAFT-CHANGELOG-2.4.5.md`. The draft wins wherever the two differ. The version number is the maintainer's to confirm. Nothing in 2.4.5 has been played in the real game yet.

## File page changelog

# Wuber 2.4.5

This update covers everything since Wuber 2.4.4.

### Important

* **Full game restart needed:** Close World of Warcraft completely and start it again after updating. A `/reload` is not enough, because this update adds a new file. If you only reload, Wuber shows "Restart the game to finish updating Wuber." instead of an error. One full restart finishes the whole update.
* **Not played in the real game yet:** all of 2.4.5 passes its automatic tests in an offline copy of the game, but none of it has been played in the real game. Please do not count on it yet. A short checklist of what to try is further down.

### New

* **Portal request whispers for drivers (on by default):** When someone in public chat asks a mage for a portal to a single place you serve, Wuber whispers them once: "No portal here, but I can summon you to <place>. Whisper me to be invited, then accept the summon." (#226)
* **Where to find it:** Settings, Driving, "Also answer portal requests" (tooltip: "Whispers once to someone asking a mage for a portal to your place, to offer a summon instead. Needs Whisper back to public requests."). It is on by default. It needs "Whisper back to public requests" (already on by default) and is greyed out while that one is off.
* **Group invite option (off by default):** "Invite public chat riders" stays off by default. If you turn it on, Wuber also sends a group invite and the whisper says: "No portal here, but I can summon you to <place>. I've sent you a group invite: accept it, then accept the summon."
* **Limits:** Wuber only answers when exactly one place you serve is named. It never answers an offer to sell or a price, so a line like "WTB port wine" is not read as a request. Portal answers are capped at 10 an hour, inside the usual 30 whispers an hour.
* **Five more colour themes (optional):** Ember ("Warm charcoal-brown with copper and amber highlights."), Contrast ("Pure black surfaces with maximum-contrast text."), Parchment ("Warm paper surfaces with rich brown ink."), Ocean ("Deep blue-teal with crisp seafoam highlights.") and Rose ("Soft pink paper with deep plum ink."). That makes nine themes. Classic is unchanged and stays the default, so you only see a new theme if you pick one. The new names turn up in the Settings search (for example "paper", "blue", "pink"). (#194, #231)
* **Optional performance probe (off by default, needs the full restart):** `/wuber perf on` times Wuber's own handlers and timers. `/wuber perf report` prints the five slowest by total time and by worst single time (at most 600 characters). `/wuber perf off` stops it. It says "Performance probe: on (auto-off in 10 min)." and switches itself off after 10 minutes. It is never saved as on, so a reload or a new login starts with it off. While it is on, a bug report includes its numbers. While it is off it costs nothing. (#224)

### Changed

* No existing words in Wuber were changed or shortened.
* **A rider who leaves right after your summon without paying (drivers, automatic):** Wuber no longer blocks them by itself. If they leave within 30 seconds of your summon, or while you were still summoning or waiting, the driver window shows a card titled "Left after the summon", with the line "left after the summon, unpaid · owes <amount>" and two buttons. "Block" (tooltip: "Won't be served again. Undo it in Blocked.") blocks them. "Dismiss" (tooltip: "Hide this card without blocking.") hides the card. When the rider accepts the summon with Wuber's own "Accept summon" button, their Wuber now sends yours one small message; if it arrives, Wuber treats it as an arrival and the existing unpaid-rider handling runs. A rider who accepts in the game's own summon box does not send that message. (#234)
* **Crew helpers pass summon requests on (drivers, automatic):** When a helper in your crew (a Warlock or a non-Warlock helper) sees a clear summon request in public chat, it passes it to the crew leader, whatever the helper's own "Invite public chat riders" setting is. The leader's own setting decides: on, the leader invites at once; off, the person is listed as a lead. A person already listed is not added or asked twice. The leader does not whisper these ordinary requests. (#229)
* **Crew helpers pass portal requests on too (drivers, automatic):** The leader invites and whispers by the same rules as for its own chat, so with "Whisper back to public requests" on it sends the portal whisper above. (#226)
* **Cards wait for a calm moment (everyone, automatic):** Cards that Wuber opens by itself now wait while you are in a fight, during a cinematic, for the short delay after login and while the world map is open, and they wait for each other. Cards that a fight or cinematic closes come back instead of being lost. (#204, #217)
  * What waits: the milestone card, the title card, the raincheck offer, the mid-flight offer, favourite and watched-place toasts (held in a fight instead of dropped), the newer-version toast, the login tip, the crew offer card, the What's new card, the first-open guide and the "Wuber is simpler now" note.
  * The pay window waits while you are in a fight and during a cinematic, and it waits for the open world map, but opens anyway after 20 seconds of an open map, because money is owed.
  * Full-screen moments do not play during a cinematic.
  * The crew offer's 60-second timer now counts only the seconds the card can be seen.
* **Daylight theme and theme buttons (everyone, automatic):** Daylight has slightly adjusted teal, amber and gold text colours for easier reading. The theme preview buttons in Settings now sit in a grid of three across.
* **Long bug reports are trimmed before you paste them (everyone, automatic):** A report over 3000 characters is cut; a short report is unchanged. The least useful lines go first (events, then other addons, blocked actions, changed settings, wrong invites, errors), the oldest line of a log first. The top lines (version, game build, UI scale, window, role, character, service, ride), your own words, the "Changed settings:" header and the "Other addons: N loaded" count always stay. When anything was cut, the report ends with one new line, for example "Trimmed to fit: 14 lines left out (events, other addons)." The 3000 is a guess, because no public page gives the real size limit of a CurseForge comment. (#205)

### Fixed

* **The small Drive window hides while the world map is open (#227).** This is for drivers (crew drivers saw the world map and the small window cover each other).
* **The minimap button steps away from the big Drive button (#215).** This is for drivers, who have the big Drive button; the minimap button also keeps clear of the small Drive window.
* **The milestone card can be clicked while the "Skip the bird" card is showing (#158).** This is for anyone who sees both cards at once; the milestone card now takes the click and opens Wuber on the Trips tab.
* Like everything in 2.4.5, these three fixes have not been played in the real game yet.

### Behind the scenes

* Wuber is now licensed under the GNU General Public License, version 3 only, instead of the MIT License. The addon folder carries a copy as `Wuber/LICENSE`, and the table of contents names the licence. Versions released before this change stay under the MIT License. Nothing about how the addon works changes. (#189)
* The README and the CurseForge page text list the current slash commands, the theme switcher and the portal setting. (#201)

## Short version

Wuber 2.4.5 adds portal-request whispers for drivers, calmer pop-up cards and five more themes. It needs one full game restart after updating. None of it has been played in the real game yet.

* **Full restart needed:** close and reopen World of Warcraft once after updating; `/reload` alone will not load the new file.
* **Portal request whispers (drivers):** on by default, switched in Settings, Driving, "Also answer portal requests".
* **A choice before blocking (drivers):** a rider who leaves unpaid right after your summon brings up a "Left after the summon" card with Block and Dismiss, instead of an automatic block.
* **Calmer cards (everyone):** cards Wuber opens by itself wait for fights, cinematics, the login delay and the open world map. The crew relay passes public summon requests from helpers to the leader.
* **Also new:** five more colour themes, trimming of long bug reports, an optional performance probe (off by default) and three small window fixes.

## Player test checklist

None of Wuber 2.4.5 has been played in the real game yet. After a full game restart, any of these checks helps. Every step says what you should see; if you see something else, please say what.

1. **Portal replies in a busy city (drivers):** stand in a capital with "Also answer portal requests" on and a place you serve. When someone asks in public chat for a mage portal to that one place, check that Wuber whispers once and the game lets it through, that it ignores sale posts and lines naming several places, that it stays within 10 portal whispers an hour, and that a group invite goes out only if "Invite public chat riders" is on.
2. **The "Left after the summon" card (drivers, with a friend who has Wuber):** summon your friend and have them leave the group without paying within 30 seconds. Try it once with them accepting through Wuber's "Accept summon" button and once through the game's own summon box. Say when the "Left after the summon" card appeared, and check that "Block" and "Dismiss" both work on a click.
3. **Crew relay (drivers, a leader and a helper):** with the helper near public chat, when it sees a summon request, check that the leader's window invites the person at once when "Invite public chat riders" is on for the leader, and lists the person as a lead when it is off.
4. **Cards and the pay window (everyone):** with the world map open, or during a real cinematic or a fight, let a Wuber card or toast come up. It should wait, and come back afterwards if the fight or cinematic closed it. If you owe a fare, the pay window should wait in a fight and during a cinematic, and open after 20 seconds if the world map stays open.
5. **Themes:** open Settings and try Ember, Contrast, Parchment, Ocean, Rose and Daylight, and search for "paper" or "blue". You should see three preview buttons per row and colours you can read.
6. **Minimap button and small Drive window (drivers):** with the big Drive button on screen, check that the minimap button does not sit on top of it. Open the world map and check that the small Drive window hides while the map is open and returns when you close it.
7. **Milestone card and "Skip the bird" (everyone):** when a milestone card shows while the "Skip the bird" card is on screen, click the milestone card. It should open Wuber on the Trips tab.
8. **Performance probe:** type `/wuber perf on`, play normally for a minute, then `/wuber perf report`. You should see "Performance probe: on (auto-off in 10 min).", a report of the five slowest items in at most 600 characters, and the probe off again after 10 minutes (or at once with `/wuber perf off`).
9. **A long bug report:** after playing long enough to build up a long log, open the bug report. If it was cut, you should see your top lines and your own words intact and a "Trimmed to fit" line at the end. Please tell us whether the cut report fits into the CurseForge comment box when you paste it; the 3000 characters is only a guess.

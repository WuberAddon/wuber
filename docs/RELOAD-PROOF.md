# The /reload proof

Players update the addon's folder while the game runs and type `/reload`, often in the middle of a ride. The game then runs a Wuber
that is half new: the old files in their new form, and none of the files that are new since the game was started. This page says what
is proven about that, how, and what only the real game can show.

Run it: `python tools/reload-proof.py` (all of it, about 15 minutes) or one file, `lua5.1 tests/run.lua --files=reload/rider_290_early_test`.
The hosted checks run the tests in the shards of the suite, and `python tools/reload-proof.py --hosted` once a pull request: the packs
are what the tags hold, and no file or test of the proof is gone or left out.

## What the proof does

1. Two players run a **released** Wuber: its own code, from a pack in `tests/fixtures/reload/` (`tools/reload-pack.py` writes a pack
   from the release's tag and checks it against the tag, byte code for byte code). The big button and the invisible Request and
   Cancel buttons are live, and clicks land on them where they are drawn.
2. At a moment of the ride one of them (or both) replaces the folder with this tree's and types `/reload`. Only the files the old
   file list knew are loaded, in the new .toc's order. The saved variables go through text and back, as on disk, and arrive after the
   files have run and before `ADDON_LOADED`.
3. The ride goes on to its end by clicks: the driver's card on Home, Request, invite, summon, clickers, accept, trade, gold, the
   driver's thank-you, and the rider's Done (a rider whose Wuber is still the old one gives five stars, as it asks for them). The rider pays what his own screen tells him to pay, and that has to be the fare. What
   an old partner sends has to arrive: the driver's yes with his price, the place in the queue, "summoning". A click on Request or
   Cancel sends its one whisper with the right words. A button that shows only a picture the running game lacks counts as not there.
4. Then: one invite, one summon, one trade, the fare moved once, in the purse, in the driver's earnings and log and in the rider's
   trips once; no kind of message sent more often than its ceiling (`MOST` and `AGAIN` in `tests/lib/reload_ride.lua`); every setting
   and price as the player had it, and every saved value the same before and after; every secure button there again; no Lua error in
   any window, also none that Wuber caught itself; the restart message seen on the screen if a file was missing, not if none was.

| Tests in `tests/reload/` | What they play |
|---|---|
| `rider_*`, `driver_*`, `both` | each packed release, 12 moments: looking, asking, queued, invited, in the group, portal up, summon box open, summon accepted and on the way, landed, trade open, trade accepted, paid |
| `open` | the driver is closed at the `/reload` and then clicks Open, with an advert due and just after one |
| `fight` | the `/reload` comes in a fight: the big button, Request and Cancel are made when it ends, and a click on Request or Cancel while it goes on still works; and a fight that starts after the `/reload` |
| `again` | the player does what the message says: some seconds after the `/reload` he leaves the game, comes back with every file, and the ride goes on |
| `german` | rides and the restart message in a German game |
| `later` | the driver's no after the update, ten quiet minutes, every word of the chat command |
| `cancel_*` | the rider calls the ride off after the update |
| `unsure` | the other answer where nobody knows what the game does (below) |
| `lost_*` | a `/reload` of 8 s with everything sent meanwhile lost |
| `needs` | every line of every old file is read: none names a table, function, module or global that only a new file makes, not even to ask for it first (`tests/lib/reload_needs.lua`). `Needs.KNOWN` is the place for an exception, with what the player sees until the restart |
| `clicks*` | the screens of the photo tour in the half-new Wuber (the walk of `tests/buttons/`): the mouse over every control, and a click on each that the walk may click. An error, a control that is gone, and a click that does something else than in a whole Wuber are red |
| `message` | the restart message for each new code file alone, for none, and for pictures |
| `broken_*` | copies of this tree broken on purpose (a new file needed while an old one loads, on a click in the ride, on a click elsewhere, a button silently gone, a button that asks first and then does nothing, a list or a ride not restored, no restart message): the proof goes red on each, and green on the same copy written as it should be |
| `list` | no test, moment, release or screen group has gone missing; no saved variable is new in the .toc |

A test whose name ends with "(known red)" holds a fault of today's addon: it passes while the fault is there and fails when it is gone, so that the
mark is taken off (`tests/lib/known_red.lua`). It never counts as skipped.

## What is known

| About | Known | From |
|---|---|---|
| A file that is new since the game was started | is not loaded by `/reload`; the game says nothing | seen in game many times, `docs/FIELD-NOTES-WOW-FOREVER.md` 1.4; other addons warn their players of the same |
| A changed old file | is loaded in its new form | the same |
| A new picture | is not drawn before a restart of the game | `docs/FX-WIRING-PROPOSAL.md`, the release notes of 2.4.8, 2.8.1, 2.9.1 and 2.9.2; other addons say the same |
| The order: files, saved variables, `ADDON_LOADED` | so in the fake game | `docs/FIELD-NOTES-WOW-FOREVER.md` 11.5 |
| Events after a `/reload` | `PLAYER_ENTERING_WORLD(false, true)`, no zone event, the chat channels are kept | recorded 26 times (`login.pew.reload`, `login.channels.reload`) |
| How long it takes | about 9 s in one recording | the same |
| The summon box | comes back: the game's code asks for it again after every `PLAYER_ENTERING_WORLD` while a summon waits | 71037 interface code, `Blizzard_Game/Vanilla/EventImplementation.lua` |
| The invite box | nothing in the interface code asks for a waiting invite again: only `PARTY_INVITE_REQUEST` opens it. Whether the game sends that again is open (below) | 71037 interface code, `Blizzard_Game/Classic/EventRouting.lua` |
| The trade window | does not come back by itself: only `TRADE_SHOW` and `TRADE_UPDATE` open it | 71037, `TradeFrame.lua` |
| A picture the game does not know | after `Texture:SetTexture`, `GetTextureFileID` answers nil, and a number for one it knows. `SetTexture` itself answers true for both, so it cannot tell | seen in game on 27 Dec 2026 with a test addon, for a picture that is there and a name that is not |

`ReloadUI()` is one call into the game itself (`C_UI.Reload`). The interface code holds nothing about which files are read again, so
everything about files rests on what was seen in game.

## What only the real game can show

The tests take the first answer, `unsure` and `lost_*` the other one, except where the table says that nothing plays it.

| Question | Why it matters | Played |
|---|---|---|
| Does `/reload` read the .toc again (the order of the files, the header), or keep the list from the start? | a file moved in the order may then run too early | both orders |
| Does a new `SavedVariables` name in the .toc work after a `/reload`? | a player's data would be lost | not played; the `list` test forbids a new name |
| Is a **changed** picture drawn in its new form or still in its old one? | the look only | no |
| Does the game send a waiting invite again after a `/reload`? | without it Wuber's own Accept invite button is the only way in: it is there for 60 s after the `/reload` | both |
| Does `AcceptGroup()` still take an invite from before the `/reload`? | that button; if not, one click takes it away and the page waits for the next invite | both |
| How does a missing picture look: nothing, or a green box? | the look only | no; the fake game draws nothing, and its `SetTexture` answers false where the real one says true |
| Does `GetTextureFileID` answer nil for a picture that was copied in while the game ran, as for one that is not there? | if not, an update of pictures alone gives no restart message. Nobody is asked wrongly either way | nil only |
| Does the server keep an open trade over a `/reload`? | the payment | both |
| Does the driver's channel go on? | the summon | both |
| Are messages, invites and a trade that come during the `/reload` handed over afterwards or lost? | the driver's answer, the invite | both |
| Is the file list read again when the player logs out to the character list and comes back? | whether "restart the game" is more than is needed | no |
| Is a `/reload` in combat any different? Secure buttons cannot be made in combat | the invisible buttons | yes, as the interface code has it: nothing secure is made before the fight ends |

And what the tests leave out: Eats orders, raid summons, a second Warlock and the Mage's scroll in a ride with a `/reload`; about 115 of
Wuber's 297 inline click handlers, which neither a ride nor the walk clicks in the half-new Wuber (counted on 22 Dec 2026; `needs` reads
them all); a name an old file puts together while it runs.

To find out in game: put a new file with one `print` in it and a new picture into a test addon while the game runs, type `/reload`,
look, log out to the character list and back, look again, restart, look again. For the trade and the channel: two characters, `/reload`
with the window open and while casting.

## Adding a release

After a release with a new or removed code file (`docs/RELEASING.md`): `python tools/reload-pack.py --add <x.y.z>`, add the version to `Old.versions` in
`tests/lib/oldwuber.lua`, copy the four files `rider_*` and `driver_*` for it. `python tools/reload-pack.py --check` says when a
released file list has no pack. `--report` lists what this tree adds to each packed release, pictures too.
The hosted checks say so on every pull request and fail on a release branch.

A new picture: name it in `NEWEST_PICTURE` (`Wuber/UI/Commands.lua`), one name for all pictures of the release. A new code file has to be named in `W.MissingParts` (`Wuber/UI/Commands.lua`), and no old file may need it or ask for it: what old
files use stays in old files. The `message`, `needs` and `clicks` tests turn red otherwise. No code file is ever new to the .toc without a restart being asked of the player, so a
change that many players should get by `/reload` stays inside the old files.

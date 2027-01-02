-- Module: Net.ChannelSlots
-- Purpose: The channel slots of 2.6.5 (the network spec v4 of 13 Dec 2026, part B, on top of Net.Channels' name walk).
--   Whispers are the network; one small hidden channel per world sits on top, where only open drivers speak.
--   B1: only those who use it now are in it. An open driver holds LIVE and NEXT from the start of her shift until
--   K.AFTER s after she closes; a rider holds her name(s) while her Wuber window is open and K.AFTER s after it closes.
--   A Wuber Eats Mage who is Delivering holds them as a rider does, window shut too (her courier beacon goes only there),
--   and K.AFTER s after Delivering stops. (4.2.1) A player who eats, drinks or is low joins nothing for it any more: that place
--   is for who drives and rides. (3.0.0) A player with a bell on (W.AnyWatch: "Tell me when a driver
--   opens", a watched place, a wish) listens as a rider does, window shut, and sends nothing, or the bell could never ring with the window shut; it ends with the bell,
--   after 24 h at the latest. Once a name of the walk has refused a player who only listens (a bell), she holds nothing and
--   joins nothing more until she uses Wuber herself.
--   Nobody else is in any Wuber name; nothing is joined at login. At most one join of ours every K.JOIN_GAP s; every
--   name hidden, nothing printed. Leftovers (v3): for as long as Wuber is not in use, every look (K.TICK s) leaves any walk
--   name found joined (the game brings a crashed session's channels back seconds after the first screen).
--   Faction first (the maintainer's question of 13 Dec 2026, Claude's pick): every name of the walk is the faction's own;
--   WuberNet is no place of it. 2.9.20: nobody holds WuberNet any more (W.CHANNEL_OLD_ON, off): the bridges, the looks and the
--   swap described below are not used, but for one: a rider whom the first name does not let in (refused, or full and silent)
--   and who has listed nobody for K.RIDER_OLD_WAIT s asks there once and leaves it (W.CHANNEL_OLD_ASK, Mod.oldVisit); with room for
--   two names she asks as soon as her window opens, listing somebody or not, at most once in K.AWAY_REST s for that; with room
--   for one (2.9.21) few drivers count like none (lacksDrivers). Why: an
--   open driver of 2.6.5 to 2.9.19 who heard a 2.6.4 client speaks on the first name and WuberNet only. To go once those are
--   rare. The 2.6.4 bridge: an open driver (or one in her K.AFTER s) who heard a 2.6.4 client in
--   the last K.OLD_KEEP s (any route; the version a D, Q or R carries: Mod.noteVersion) holds WuberNet in NEXT's slot
--   instead of NEXT and speaks there as B4 says: her D every NETK.BEACON_EVERY s and on a change, her X when she closes,
--   one old answer to a channel Q in K.OLD_ANSWER_GAP s, all inside Net.Channels' one budget. Her control and her look
--   down take that slot briefly (Net.Channels leaves WuberNet; it is joined again once nothing is held there). A join
--   of WuberNet that does not take, a lock, or K.OLD_MISSES of her D there with no echo: skipped by Net.Channels' ladder,
--   NEXT again. Never a third Wuber name. The rider's bridge (14 Dec 2026: release-day riders saw no 2.6.4 driver): a
--   rider holds WuberNet as her second Wuber name, only while she heard a 2.6.4 client in the last K.OLD_KEEP s, or lists
--   no driver K.RIDER_OLD_WAIT s after her faction name was joined, and K.AFTER s more (her one look a session, K.OLD_LOOK
--   s, while her saved world says a 2.6.4 client was heard in K.OLD_DAYS, or she never looked); once there she sends ONE
--   cold Q on it (2.6.4 drivers answer it with their D). WuberNet is never her LIVE and names no place. The one-slot swap
--   (14 Dec 2026): a rider with room for one Wuber name only (Mod.riderFree) who lists no driver K.RIDER_OLD_WAIT s after
--   her faction name was joined, while her saved world says a 2.6.4 client was heard in K.OLD_DAYS (or she never looked),
--   holds WuberNet in that slot instead (Mod.oneSlotSwap); back when no 2.6.4 client was heard for K.OLD_KEEP s and
--   K.AFTER s more, or she listed nobody there for K.SWAP_NOBODY s, then her faction name for K.SWAP_REST s at least.
--   2.6.6 (14 Dec 2026, the never-worse grid): the swap also starts K.SWAP_NOD s after her first cold Q there came back
--   with no driver's answer, and ends when only 2.6.5 drivers answered her; a 2.6.5 driver whose saved world heard a 2.6.4
--   client in K.OLD_DAYS takes one listen-only look at WuberNet (K.OLD_LOOK s, once a session, driverLook).
--   B2 v4: a driver two slots (LIVE and NEXT, Net.Channels.nextAfter(LIVE): never a name it has skipped or written dead),
--   never a third: while Net.Channels holds a name for its control, a look down or a test (Mod.holds), that name takes
--   NEXT's slot and NEXT is left. A rider one (a second only as B13's bridge). Free slots only, COUNTED: never past
--   Net.Channels' limit (18, or N - 2 once the game's own line was seen) joined in all. A channel that is not ours is never
--   left.
--   B3: only open drivers send on a channel, and only D and X (W.SendChannel asks Mod.maySend); an X whose echo does not
--   come back within K.X_ECHO s goes once more K.X_AGAIN s after the first. Riders never send there, except (ChatGPT's
--   review, item 8) "Find clickers" (H), a bounty (W), the Wuber Eats courier beacon (E) and (2.8.2) the BALLER
--   shades (U), which have no other way to players nobody whispered: anybody holding a name of ours may send them,
--   K.SIDE_MAX in K.SIDE_WINDOW s at most between them.
--   B8 (with Net.Channels, which owns the test, the control and the look down): a driver's join that did not take, with room
--   in her counted list and no limit line, is a dead sign at once (Net.Channels.sign "nojoin").
--   B9 v3: there is no saved place. A driver's LIVE is Net.Channels' lowest usable name; the last name on which her OWN
--   message came back is written (live / liveAt, server time) only as a note for the Helper and the netreport.
--   B10: every open driver listens on LIVE and NEXT, so a driver who moves is heard by every driver: no split.
--   B11 v3: another driver's word only counts as a voice: from a driver this client lists first-hand as open now, one a
--   driver, her latest (gone with her X, a bounce or her row). v4: voices tell riders where to listen (B13), nothing else:
--   no driver moves, tests or runs a control on any voice.
--   B12 v3: W.ChannelPlaceFlag() for a table's first header field: the place she speaks on whenever her own message came
--   back there in the last 10 minutes (Net.Channels.aliveFor; place 1 is "1", the byte 2.6.4 reads as "I hear the
--   channel"); "0" with no channel, paused
--   or resting in an outage.
--   B13 v4: riders never test or walk. A rider holds the place most voices name (v4: a tie goes to the place of the freshest
--   voice). v4, a silent name: when the name she is in has delivered no message at all for K.SILENT s (since its last
--   message, or since she was in it) and K.SILENT_VOICES or more voices name it, the voices naming it that are older than
--   its last message are set aside until those drivers speak again (Mod.noteNamed), or until the name she went to has
--   given her nothing at all for K.ASIDE_LAPSE s either (then they count again). 2.9.11, a deaf name: a rider can sit in a
--   name and be given nothing (put out of it, or it is full; the game tells her neither). Quiet alone proves nothing: at a
--   quiet hour a driver speaks every nine minutes. It is deaf when a voice names it and her own question there did not come
--   back, nor the one she asks again after K.SILENT s of nothing there (one message may be lost), or two voices name it and
--   it gave her nothing for K.DEAF_WAIT s, longer than any driver may be silent, while another name gave her a message in the
--   last K.DEAF_SEEN s or a voice names another one. Then it is no place of hers for K.DEAF_FIRST s, then she tries it
--   beside her name (3.0.0, S.trial), or with one slot she is in it again; when it gives her nothing for K.SILENT s she asks one question there, and without its echo it is deaf for
--   K.DEAF_KEEP s. Or until the name she went to gives her nothing for K.DEAF_BACK s. 2.9.20: a name whose join the game has not
--   answered in K.JOIN_NONE s is deaf at once (neverIn). 3.0.0, a full name at the start: when
--   neither her first question nor the one K.COLD_PEEK s later comes back and the next name gives her something meanwhile, the
--   first one is deaf for K.DEAF_FIRST s at once (fullName). The bridge: the next
--   place too only when K.VOICES_MIN or more voices, and at least K.BRIDGE_SHARE of all, name it; at most K.BRIDGE_MAX s,
--   and not again until the most-named place changes. No voice: the name she last heard a driver on (saved apart,
--   heardLive), else the Helper's live name (W.HelperChannelHint), else place 1 (the faction's first name, or the first
--   name after it Net.Channels holds usable) at once, as 2.6.4 joined WuberNet. A whispered D names a place only from a driver she asked. A join of
--   hers that does not take is tried once more after K.RETRY_SOON s, then not for K.RETRY_LATER s; nothing counts within
--   K.LOAD_QUIET s of a loading screen. v4: a join that met a lock (Net.Channels was told of a password, a ban or a kick
--   on that name within K.LOCK_LOOK s) waits Net.Channels.lockWait (the ladder: 30 min, 2 h, 8 h); the password dialog
--   itself is Net.Channels' (passwordAsked). A name of ours it no longer holds is left again at most once in its skip time
--   (Net.Channels.mayLeaveAgain: a kicked or banned name stays listed, in game 13 Dec 2026). Her names are never ones Net.Channels holds unusable (Mod.usable).
--   2.9.17, many riders at once: the drivers' whispered answers run out within seconds, so one driver says a D on the name for
--   everybody nothing reached (coldPublic, Mod.publicLook), the others hear it and are silent, and who asks later gets the next
--   one. A rider listens first and lets the others' question count for hers too (coldHold). 4.2.1: with fewer than K.OWN_FEW others
--   on the name an open driver whom a question leaves silent says her own row there within seconds, once in K.OWN_GAP s (sayOwn).
--   (4.2.1) While fewer than K.FEW drivers name the first name, a rider asks there before the others' word takes her away (firstStays).
--   Saved per world (WuberDB.chanCycle.worlds[world], beside Net.Channels' dead names; the Helper reads it after logout):
--   live / liveAt (a driver's note) and heardLive / heardAt (a rider's), server times.
--   The channel log for the test addon (W.ChannelLogOn, set by it only; nil for players): the last K.LOG_MAX events.
-- API: W.CHANNEL_SLOTS_ON (the switch, on), W.ChannelSlots (diagnostics), W.ChannelWalkLine (netreport), W.ChannelLog,
--   W.ChannelLogText, W.channelLog, W.ChannelPlaceFlag
-- Internals: K (the constants), Mod.on, Mod.inUse, Mod.role, Mod.tester, Mod.liveFrom, Mod.walkedTo, Mod.placeOf, Mod.noteNamed,
--   Mod.named, Mod.plan, Mod.tick, Mod.heard, Mod.echo, Mod.sent, Mod.maySend, Mod.blockJoin,
--   Mod.signGate, Mod.listed, Mod.provenLive, Mod.place, Mod.lastChan, Mod.leftAt, Mod.leftovers, Mod.drop,
--   Mod.noteLeft, Mod.coldGiven, Mod.status, Mod.reset (tests)
-- Uses: Core.Base, Net.Base, Net.Channels; at call time Net.Beacons (beaconFor), Net.ChannelScale (noteHeard),
--   Net.HelperChannels (W.HelperChannelHint, when in the build)
-- Later: Net.Base (blockJoin, sent), Net.Inbox (heard, echo), Net.Transport (maySend), Net.Channels (liveFrom, walkedTo, signGate, noteLeft), Net.ChannelScale (noteNamed, place, lastChan, leftAt), Net.FindLog (W.ChannelLog), UI.Bug
--   (W.ChannelLogText, W.ChannelWalkLine), the rider's ring list (W.ChannelPlaceFlag, noteNamed from a table header)
-- Events: login (a 5 s clock), PLAYER_ENTERING_WORLD (leftovers, the loading-screen quiet)
-- Standalone: no
-- Test: tests/net/channel_slots_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelSlots", { "Core.Base", "Net.Base", "Net.Channels" })

if W.CHANNEL_SLOTS_ON == nil then W.CHANNEL_SLOTS_ON = true end
-- (2.9.20, the maintainer's decision of 25 Dec 2026) Wuber no longer uses WuberNet, the one channel of 2.6.4 and older: no bridge, no
-- look, no swap, no message there, and the second seat is always the next name's. The four places that could want it ask this
-- (Mod.bridgeOn, Mod.riderBridgeOn, Mod.oneSlotSwap, coldNod); whatever this file says of WuberNet holds only while it is on.
if W.CHANNEL_OLD_ON == nil then W.CHANNEL_OLD_ON = false end
-- ... but for a rider's one question there (Mod.oldVisit), as long as drivers of 2.6.5 to 2.9.19 are about.
if W.CHANNEL_OLD_ASK == nil then W.CHANNEL_OLD_ASK = true end

local K = {
	STANDBY = 1,        -- names an open driver holds after LIVE (NEXT)
	TICK = 5,           -- s between two looks at the plan
	JOIN_GAP = 4,       -- s between two joins of ours
	LEFT_LISTED = 20,   -- s after a leave in which the name still counts as one she is in
	LOOSE_MAX = 2,      -- listed names she is not in that take no seat, at most (seatsTaken) ...
	LOOSE_MORE = 2,     -- ... (3.0.0) and so many more while the list, the player's own channels counted, leaves LOOSE_FREE places of the
	LOOSE_FREE = 3,     --     game's limit free: with four names that refuse her she was in none at all, though the fifth took her
	JOIN_LOOK = 4,      -- s after a join before it is judged (the game takes up to half a second)
	AFTER = 120,        -- s a driver (after her close) or a rider (after her window closed) stays in her names
	VOICES_MIN = 2,     -- voices naming the next place for a rider's bridge
	BRIDGE_SHARE = 0.2, -- ... and for the bridge at least this share of all voices
	BRIDGE_MAX = 180,   -- s a rider holds the bridge's second name at most (once per pair of places ...)
	BRIDGE_FORGET = 1800, -- ... in this many seconds: drivers split between two names flip the most-named, and each flip
	                    -- must not give her a fresh bridge
	PLACE_MAX = 400,    -- places of the walk a voice may name (and looked at when a name's place is wanted)
	RETRY_SOON = 60,    -- s: a rider's join that did not take is tried once more after this ...
	RETRY_LATER = 600,  -- ... and after a second failure not for this long
	LOAD_QUIET = 30,    -- s after a loading screen in which a rider's failed join counts for nothing
	LOCK_LOOK = 30,     -- s: a lock Net.Channels was told of this recently makes a rider's failed join wait the ladder
	SILENT = 90,        -- s with no message at all on the name a rider is in ...
	SILENT_VOICES = 10, -- ... while this many voices name it: the voices older than its last message are set aside
	DEAF_WAIT = 600,    -- (2.9.11) s with no message at all on a name two voices name (an open driver speaks at least every 540 s,
	--                     Net.ChannelScale FLOOR_MAX) ...
	DEAF_SEEN = 1800,   -- ... while another name gave her a message in these s, or a voice names one ...
	DEAF_FIRST = 300,   -- ... and it is no place of hers this long the first time ...
	DEAF_KEEP = 1800,   -- ... and this long when it goes on giving her nothing
	DEAF_BACK = 330,    -- s: the name she went to gave her nothing at all this long: the deaf one is a place again
	JOIN_ASK = 14,      -- (2.9.20) s after a join the game has not answered: she asks one question there ...
	JOIN_NONE = 20,     -- ... and from here on the name is deaf when that did not come back either (neverIn) ...
	JOIN_NONE_ALL = 40, -- ... or from here on, then after twice, four times ... as long, while no name at all has worked: the game may be
	--                     slow with every answer
	SLOW_MORE = 10,     -- s longer than an answer that came later than that: so long the next ones are waited for (Mod.lateAnswer)
	ASIDE_LAPSE = 45,   -- s: the name she went to after that gave her nothing at all this long: the set-aside voices count again
	X_ECHO = 10,        -- s her X has to come back in ...
	X_AGAIN = 20,       -- ... else it goes once more this long after the first
	LOG_MAX = 500,      -- lines of the test addon's channel log
	-- The cold ask (13 Dec 2026, the never-worse grid: a cold rider's first driver took 20-40 s on a live WuberNet, 2.6.4
	-- 2-9 s): a rider who lists nobody sends ONE channel Q carrying a request id; a few open drivers, chosen by a hash of
	-- the rider's and their own names, answer it by whisper with their D and a table tagged with that id.
	COLD_TRIES = 2,     -- channel Qs of one cold request at most ...
	COLD_GAP = 6,       -- ... this many seconds apart, while nothing came
	COLD_BACK = 3,      -- (2.9.17) a question that came back, or never went, is no try: it goes again after this many s, then twice ...
	COLD_BACK_MAX = 30, -- ... and twice that, up to this (Net.Channels lets six channel messages a minute go)
	COLD_COOL = 120,    -- s after the last try before a rider who still lists nobody asks again
	COLD_CROWD = 55,    -- ... or, when others asked there too, this many s after the first: drivers before 2.9.17 have new whispers then
	COLD_LISTEN = 1,    -- (2.9.17) s a rider listens before the first question ...
	COLD_HOLD = 3,      -- ... and up to this many while others are heard asking there
	COLD_KEEP = 15,     -- s after a try in which a table tagged with its id is taken
	COLD_SENDERS = 3,   -- drivers whose tagged tables one request takes
	COLD_KNOWN = 300,   -- s a driver heard open on a name counts for the ranking, while she is on the list as open (coldKnown)
	COLD_TOP = 2,       -- drivers who answer a cold Q (the first by the hash) ...
	COLD_TOP_FEW = 3,   -- ... this many when the answering driver knows fewer than COLD_FEW others on that name
	COLD_FEW = 4,
	COLD_WAIT_MIN = 1,  -- s: a driver who knows nobody else there answers after a wait of this ...
	COLD_WAIT_MAX = 4,  -- ... up to this, unless enough open drivers were heard there meanwhile to answer before her
	COLD_BUDGET = 6,    -- cold answers a driver gives in COLD_WINDOW s at most (then the public answer below)
	COLD_WINDOW = 60,
	COLD_RIDER_GAP = 30, -- s: one rider gets one cold answer from this driver at most (another id is the same rider)
	-- (2.9.17) The public answer: a D on the name serves everybody who asked there before it (coldPublic)
	PUBLIC_MIN = 0.3,   -- s after the question nobody answered ...
	PUBLIC_SPREAD = 1.5, -- ... up to this many more (each driver's own draw: the first one speaks, the others hear it and are silent) ...
	PUBLIC_AGAIN = 3,   -- ... later still for one who has spoken so in K.COLD_WINDOW s (the others first)
	PUBLIC_GAP = 2.5,   -- s from one D there to the next public answer, ...
	PUBLIC_BUSY = 6,    -- ... twice that from this many D there in a minute on
	PUBLIC_MAX = 4,     -- public answers of one driver in K.COLD_WINDOW s at most (Net.Channels lets a driver send six messages a minute there)
	PUBLIC_ROUNDS = 2,  -- ... and with this many given none for the whole list any more: the rest is for riders who list nobody (2.9.18)
	PUBLIC_KEEP = 20,   -- s a question waits for one
	PUBLIC_CROWD = 5,   -- this many riders asking there within ...
	PUBLIC_NEAR = 10,   -- ... this many s are a crowd: one D of each driver then costs less than a whisper to each rider
	PUBLIC_REST = 1,    -- s after the last such question, or the crowd's last one, the drivers who were silent say theirs too ...
	PUBLIC_OVER = 1.5,  -- ... spread over this many ...
	PUBLIC_ALL = 10,    -- ... until this many D were heard there since: then who came lists them all, or enough of them
	-- (4.2.1) A driver whom a question leaves silent says its own row there as well (sayOwn)
	OWN_MIN = 1,        -- s after the question ...
	OWN_SPREAD = 3,     -- ... up to this many more, each driver's own draw
	OWN_GAP = 25,       -- s from its last row there to this one at least: nobody who asks waits longer than half a minute for it
	OWN_FEW = 8,        -- ... only while it knows fewer others than this to be open there: the rows of more would fill the name
	COLD_PEEK = 2,      -- (3.0.0) ... and with nothing back this soon (a full name gives nothing) she asks on the next name as well (coldPeek)
	COLD_ECHO = 5,      -- s her cold Q has to come back in, on a name where nothing at all was heard ...
	STEP_SKIP = 600,    -- ... else (and after a join that did not take), with no voice, she sets that name aside this long
	STEP_MAX = 3,       -- names set aside so in STEP_SKIP s at most (never a walk through every name)
	COLD_NOD = 3,       -- s after her last cold try came back with nobody listed: the name is set aside too (coldNod) ...
	NOD_SKIP = 120,     -- ... for this long only (drivers who were all busy then are heard there again soon)
	NOD_LOOKS = 12,     -- looks (K.COLD_NOD s apart) for a queued try or her WuberNet Q's answer time, at most
	-- The look ahead (14 Dec 2026): on her faction's first name an unanswered cold ask moves her nowhere. Her second slot
	-- looks at the next K.STEP_MAX names, one at a time, with one cold Q each; a driver's answer names her place.
	LOOK_WAIT = 6,      -- s after her Q on a looked-at name before the next one
	LOOK_MAX = 20,      -- s for one name at most (a join that does not take, a leave waiting out a fight)
	TRIAL_MAX = 30,     -- (3.0.0) s in a name she tries beside her own (beside) while her questions there are refused or never leave
	LOOK_REST = 600,    -- s before she looks ahead again while she still lists nobody
	-- (2.9.6) The look round: a rider who lists somebody, but fewer than K.FEW drivers first-hand, looks at K.STEP_MAX other
	-- names in the same way. On a quiet realm nobody is there; where whoever owns the first name keeps the other drivers off
	-- it, they are.
	FEW = 5,
	FEW_WAIT = 15,      -- s in her name first (among several drivers she has heard K.FEW of them by then)
	ROUND_REST = 180,   -- s from one round to the next, which goes on with the next names ...
	ROUND_ASKED = 3600, -- ... as a name she asked on is passed over this long: nine questions an hour at most
	ROUND_PLACES = 18,  -- places of the walk it goes through, every second one
	-- (Fable's sweep, M11) a rider's saved name (the last name she heard a driver on) ages: older than this it names no
	-- place; and when it gives her no driver's D for SAVED_QUIET s since she was in it (no voice), it is set aside
	SAVED_LIFE = 86400,
	SAVED_QUIET = 60,
	SIDE_MAX = 4,       -- H (clickers wanted), W (a bounty) and E (a courier) on the channel: at most this many ...
	SIDE_WINDOW = 60,   -- ... in this many seconds
	-- Faction first, the 2.6.4 bridge (13 Dec 2026)
	OLD_KEEP = 1800,    -- s: a driver who heard a 2.6.4 client this recently holds WuberNet in NEXT's slot
	OLD_VER = "2.6.5",  -- a client that says an older version (or a Q that says none) is a 2.6.4 client
	OLD_ANSWER_GAP = 15, -- s: one old answer to a channel Q on WuberNet at most (B4, as 2.6.4: NETK.Q_QUIET)
	OLD_X_KEEP = 10,    -- s WuberNet stays held after her X there (the X leaves before the name does)
	OLD_ECHO = 10,      -- s her D on WuberNet has to come back in ...
	OLD_MISSES = 2,     -- ... this many in a row that do not: WuberNet is skipped (Net.Channels' ladder, "silent")
	-- The rider's bridge (14 Dec 2026)
	RIDER_OLD_WAIT = 15, -- s in her faction name listing no driver before a rider holds WuberNet as her second name
	OLD_LOOK = 60,      -- s her one look at WuberNet in a session lasts (a 2.6.4 client heard there keeps her: OLD_KEEP)
	OLD_DAYS = 604800,  -- s (server time): a 2.6.4 client heard this recently (saved per world) gives her the look again
	OLD_WHISPERS = 3,   -- known drivers her cold ask also asks by whisper when she lists nobody
	SAME_FAIL = 5,      -- s in which a second word of a rider's failed join of one name is the same failure
	-- The one-slot swap (14 Dec 2026): a rider with room for one Wuber name only
	SWAP_NOBODY = 60,   -- s listing nobody on WuberNet before her one slot goes back to her faction name ...
	SWAP_REST = 600,    -- ... where it then stays this long before WuberNet is tried again (no ping-pong)
	-- 2.6.6 (14 Dec 2026, the never-worse grid's one-slot cells: 20-37 s to the first 2.6.4 driver, 2.6.4 2-4 s)
	SWAP_NOD = 6,       -- s after her first cold Q on her faction name went (and came back) with no driver listed: the swap
	                    -- starts then, not only after K.RIDER_OLD_WAIT
	-- (2.9.20) The first name from her second seat (lookHome): at once when the window opens, then so many s after each refusal, and
	-- every last one's while the window is open (each a third shorter or longer, by chance)
	HOME_AGAIN = { 30, 60, 120, 300, 600 },
	HOME_ASKED = 600,   -- s to the next time after she was in it, when it was left again
	FIRST_ASK = 18,     -- (4.2.1) s in the first name in which her question there has to go while the drivers name a later one (firstStays)
	-- (2.9.20) The one question on WuberNet (Mod.oldVisit)
	VISIT_STAY = 22,    -- s she waits there for an answer: a driver answers one question in K.OLD_ANSWER_GAP s, within 3 s
	VISIT_PLAIN = { 6, 15 }, -- s after it: nobody has answered, so she asks every driver there (visitPlain)
	VISIT_MAX = 40,     -- s in all, whatever keeps her from getting in or asking
	VISIT_REST = 300,   -- s from one visit to the next (a driver who opens later is found by then) ...
	VISIT_REST_ONE = 3600, -- ... and with room for one Wuber name only (it costs her own name for that long)
	VISIT_CUT = 30,     -- ... this long after one cut short by her window, with room for two, or by a ride before her question ...
	VISIT_CUTS = 3,     -- ... for so many of them in K.VISIT_CUT_IN s at most
	VISIT_CUT_IN = 600,
	AWAY_WAIT = 1,      -- s after her window opened one with room for two names asks there, whomever she lists (S.visitAway) ...
	AWAY_ANSWER = 4,    -- (a D there within so many s of her question answers it: every driver there says theirs within 3 s) ...
	AWAY_STAY = 8,      -- ... leaves so many s after an answered question, else K.VISIT_STAY s after it ...
	AWAY_REST = 3600,   -- ... and does not ask again for that long
}
Mod.K = K

local BaseMod = W.Mod("Net.Base")
local now = BaseMod.now
local function chan() return W.Mod("Net.Channels") end

local function lower(s)
	if type(s) ~= "string" or W.Plain(s) == nil then return nil end -- (a string the client keeps secret: nothing)
	return (s:lower():gsub("^%d+%.%s*", ""))
end

-- WuberNet, the name 2.6.4 and older clients sit on: no place of the walk (faction first), only the bridge's.
local function oldName()
	local C = chan()
	return (type(C.CHK) == "table" and C.CHK.OLD) or "WuberNet"
end
local function isOld(l) return l ~= nil and l == oldName():lower() end

-- The name a channel message came on: the client's, or by its number when the client keeps the name secret.
local function nameOf(chanName, localID)
	local n = lower(chanName)
	if n and n ~= "" then return n end
	local id = tonumber(localID)
	if id and id > 0 and type(GetChannelName) == "function" then
		local ok, _, name = pcall(GetChannelName, id)
		if ok then return lower(name) end
	end
	return nil
end

-- The server's time (v3: saved times are the server's; the PC clock only where the client lacks GetServerTime).
local function clock()
	local fn = rawget(_G, "GetServerTime")
	if type(fn) ~= "function" then fn = rawget(_G, "time") end
	if type(fn) ~= "function" then return 0 end
	local ok, t = pcall(fn)
	return ok and tonumber(t) or 0
end

---------------------------------------------------------------------------
-- The channel log (the test addon's only; nothing is kept unless it set W.ChannelLogOn)
---------------------------------------------------------------------------
function W.ChannelLog(kind, text)
	if W.ChannelLogOn ~= true then return end
	local log = W.channelLog
	if type(log) ~= "table" then log = {}; W.channelLog = log end
	log[#log + 1] = string.format("%.1f %s %s", tonumber(now()) or 0, tostring(kind), text ~= nil and tostring(text) or "")
	while #log > K.LOG_MAX do table.remove(log, 1) end
end

-- The log as text for /wuber netreport (nil when it is off or empty).
function W.ChannelLogText()
	local log = W.channelLog
	if W.ChannelLogOn ~= true or type(log) ~= "table" or #log == 0 then return nil end
	return "channel log (" .. #log .. "):\n" .. table.concat(log, "\n")
end
local say = W.ChannelLog

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local function freshStats()
	return { joins = 0, leaves = 0, failed = 0, held = 0, moves = 0, nextHeard = 0, retries = 0, bridges = 0, xAgain = 0,
		leftovers = 0, asides = 0, lockWaits = 0, coldAsks = 0, coldAnswers = 0, coldSkipped = 0, coldTaken = 0, steps = 0, looks = 0, lookAsks = 0,
		oldD = 0, oldX = 0, oldAnswers = 0, oldSkips = 0, riderBridges = 0, riderOldQ = 0, oldLooks = 0, coldWhispers = 0,
		oneSlotSwaps = 0, swapBacks = 0, driverLooks = 0, signs = {} }
end

local S = {
	driveAt = nil,     -- the last look at which this client was an open driver (B1: she stays K.AFTER s after her close)
	uiAt = nil,        -- the last look at which her Wuber window was open (B1: a rider stays K.AFTER s after)
	eatsAt = nil,      -- the last look at which Wuber Eats "Delivering" was on (B1: a courier stays K.AFTER s after)
	drove = false,     -- this client was an open driver this session (her X may still go)
	pending = {},      -- [lower name] = when our join of it went
	leaving = {},      -- [lower name] = true while we leave it
	retry = {},        -- [lower name] = { fails, nextAt }: a rider's join that did not take
	named = {},        -- [driver key] = { i = place, at = now() }: the place each driver named (her latest)
	bridges = {},      -- [best .. "+" .. best + 1] = when a rider's bridge over that pair began (B13 v3; K.BRIDGE_FORGET)
	msgAt = {},        -- [lower name] = now(): the last message heard on that name (any kind; B13 v4, the silent name)
	inSince = {},      -- [lower name] = now(): since when that name is in her list (the look that first saw it)
	aside = {},        -- [driver key] = true: her voice is set aside by the silent-name rule until she speaks again
	deaf = {},         -- [lower name] = until when it is no place of hers: it gave her nothing (2.9.11); deafName: the last one
	gaveAt = {},       -- [lower name] = when it last gave her anything, her own words among it (fullName)
	wasDeaf = {},      -- [lower name] = true: it was deaf, and nothing came on it since
	trial = nil,       -- { name, at, inAt, step }: the name she tries beside her own (beside)
	triedAt = -1e9,    -- when such a try last came to nothing
	peekAt = -1e9,     -- when the early look (coldPeek) last found her second seat taken: it is due again a second later
	echoOf = {},       -- [lower name] = now(): our last own message heard back on that name (2.9.20)
	noneIn = 0,        -- how many names in a row never let her in, with none that works (neverIn)
	left = {},         -- [lower name] = true: set aside by neverIn
	slowJoin = 0,      -- s the game has taken for its slowest answer, and K.SLOW_MORE: neverIn waits that long (Mod.lateAnswer)
	lockSeen = {},     -- [lower name] = now(): a lock told on that name already counted for a rider's wait
	asideName = nil,   -- the silent name whose voices were set aside
	askedOn = {},      -- [lower name] = now(): her last cold Q on that name (the look round passes it over, K.ROUND_ASKED)
	leftAt = {},       -- [lower name] = now(): when we left it (a channel row's life after that, Net.ChannelScale)
	lastJoin = -1e9,
	lastLive = nil,    -- the name she spoke on at the last look (a change is a move)
	liveSince = -1e9,  -- since when she speaks on lastLive
	loadAt = -1e9,     -- the last loading screen
	sentAt = nil,      -- our last channel send the game took (for the echo time)
	echoAt = -1e9,     -- our last own message heard back on a channel
	x = nil,           -- { at, again }: her last channel X, for B3's second X
	lastChan = nil,    -- the channel of the message Net.Inbox is reading now
	places = {},       -- [faction .. lower name] = place (cache)
	cold = nil,        -- a rider's cold request: { id, tries, sentAt, firstAt, name, senders = { [driver key] = true } }
	coldSending = false, -- true while her cold Q is handed to W.SendChannel (Mod.maySend lets it through)
	coldSeen = {},     -- [rider key .. "|" .. id] = now(): cold Qs a driver has looked at
	coldRider = {},    -- [rider key] = now(): a driver's last cold answer to that rider
	coldLater = {},    -- [rider key] = a cold Q heard inside her K.COLD_RIDER_GAP, looked at again when it ends
	coldAnswers = {},  -- times of a driver's cold answers (her budget)
	public = {},       -- [lower name] = { asked = the last question there nobody answered, crowd = a crowd's last one, came = { { at, key } }:
	--                    the riders who asked there, due = my timer runs } (coldPublic)
	saidAt = {},       -- [lower name] = now(): my last row there as an open driver
	publicAt = {},     -- times of my public answers in the last K.COLD_WINDOW s, and of my own rows for a question (sayOwn)
	ownAsked = -1e9,   -- now() of the last question on my name that left me silent; ownDue = my row for it waits (sayOwn)
	openAt = {},       -- [lower name] = times of the D of open drivers heard there in the last 60 s
	openOn = {},       -- [lower name] = { [driver key] = now() }: D heard there that said open (coldKnown asks the list as well)
	otherDAt = {},     -- [lower name] = now(): the last D heard there
	skip = {},         -- [lower name] = until: a rider with no voice set that name aside (dead, refused, no echo)
	uiWas = false,     -- her window was open at the last quick look
	sideAt = {},       -- now() of each H, W, E or U let on the channel in the last K.SIDE_WINDOW s (Mod.maySend)
	-- the 2.6.4 bridge (faction first)
	oldAt = nil,       -- now() a 2.6.4 client was last heard (Mod.noteVersion)
	oldD = -1e9,       -- now() her last D went on WuberNet
	oldSig = nil,      -- that D's signature (a change goes at once)
	oldNext = -1e9,    -- when her next D on WuberNet is due (NETK.BEACON_EVERY, moved by NETK.BEACON_JITTER)
	oldOnline = false, -- a D of hers went on WuberNet since she last sent her X there
	oldXAt = -1e9,     -- her X on WuberNet (the name is held K.OLD_X_KEEP s more)
	oldAnswerAt = -1e9, -- her last old answer to a Q heard on WuberNet
	oldEchoAt = -1e9,  -- her own message last came back on WuberNet
	oldMiss = 0,       -- her D on WuberNet with no echo, in a row
	-- the rider's bridge
	rbUntil = -1e9,    -- a rider holds WuberNet until then (K.AFTER s after her last reason)
	rbOn = false,      -- she held it at the last look (for the log and the count)
	lookFrom = nil,    -- now() her one look at WuberNet this session began
	looked = false,    -- that look was decided (once a session)
	rOldQIn = nil,     -- the WuberNet stay (its inSince) in which her Q went there
	rOldQAt = -1e9,    -- now() her last Q on WuberNet went
	-- the one-slot swap
	swapAt = nil,      -- now() her one slot went to WuberNet (nil: her faction name holds it)
	swapListAt = nil,  -- now() she last listed a driver while swapped
	swapRest = -1e9,   -- no swap before then (K.SWAP_REST after a swap ended)
	-- the one question on WuberNet (2.9.20)
	visitAt = nil,     -- now() the visit under way began
	visitRest = -1e9,  -- no other one before then
	visitPlains = 0,   -- her questions to every driver there in this one
	visitCuts = {},    -- times of those cut short by her window or a ride in the last K.VISIT_CUT_IN s
	aloneAt = nil,     -- since when her window is open and she lists nobody
	homeAt = nil, homeN = 0, -- (lookHome) when she asks the first name from her second seat next, and how often it was asked in a row
	homeIn = nil,      -- when she was in it last
	awayAt = nil,      -- since when it is open while the first name gives her nothing, with room for two
	awayRest = -1e9,   -- none for that reason alone before then
	visitAway = false, -- whether the visit under way is one for that reason
	visitFew = false,  -- whether she listed somebody when it began (lacksDrivers)
	visitD = nil,      -- now() a driver first said their D on WuberNet after her question there
	visited = {},      -- [driver key] = now(): heard there last (Mod.farDriver)
	-- the driver's look (2.6.6)
	dLookFrom = nil,   -- now() her look at WuberNet began (driverLook)
	dLooked = false,   -- that look was decided (once a session)
	stats = freshStats(),
}

---------------------------------------------------------------------------
-- Who and what
---------------------------------------------------------------------------

-- Whether the slots are on (both switches; Net.Channels' pause is asked separately).
function Mod.on()
	return W.CHANNEL_SLOTS_ON == true and W.CHANNEL_CYCLE_ON == true
end

local function driving()
	local B = W.Mod("Net.Beacons")
	local on = B.beaconFor ~= nil and B.beaconFor(nil) ~= nil
	if on then S.drove = true end
	return on
end

-- Drivers test and walk; riders hold what their drivers name (B13).
function Mod.tester()
	return driving()
end

local function uiShown()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

-- Whether this Mage is Delivering for Wuber Eats now.
local function delivering()
	local E = W.Eats
	if type(E) ~= "table" or type(E.Delivering) ~= "function" then return false end
	local ok, on = pcall(E.Delivering)
	return ok and on == true
end

-- (3.0.0) Whether this player asks for clickers or has said that they can click (Net.Clickers): 30 minutes at most.
local function clickersOn()
	local C = W.Clickers
	return type(C) == "table" and type(C.Holds) == "function" and C.Holds() == true
end

local function recent(at, t)
	return at ~= nil and t - at <= K.AFTER
end

local refusedAny -- (below, with the places)

-- B1: "driver" (an open driver, or one who closed less than K.AFTER s ago), "rider" (her window is open or she is a
-- Delivering courier, or either ended less than K.AFTER s ago; 3.0.0: or a bell
-- is on, or this player looks for clickers or for a driver to click for), or nil (not in use: no Wuber name is held).
function Mod.role()
	local t = now()
	if driving() then S.driveAt = t end
	if uiShown() or W.Mod("Net.Discovery").mapHolds() then S.uiAt = t end -- (3.0.0: or a map that has looked is still open)
	if delivering() or clickersOn() then S.eatsAt = t end
	if recent(S.driveAt, t) then return "driver" end
	if recent(S.uiAt, t) or recent(S.eatsAt, t) then return "rider" end
	-- (3.0.0: a bell) listens only: every send of a rider waits for her window, S.uiAt. Not once a name of the walk has
	-- refused her: a listener holds nothing then and joins nothing more (no dead names while Wuber is not in use)
	-- (4.2.1: a player who is low on food or water, and only might want a Mage, listened in the same way. No more: those places are for riders and drivers)
	if W.AnyWatch and W.AnyWatch() and not refusedAny() then return "rider" end
	return nil
end

function Mod.inUse()
	return Mod.role() ~= nil
end

local function myKey()
	if W.myKey and W.myKey ~= "?" then return W.myKey end
	return type(W.Key) == "function" and type(W.UnitName) == "function" and W.Key(W.UnitName("player")) or nil
end

local function worldState()
	local C = chan()
	local s = C.state and C.state() or nil
	if type(s) ~= "table" then return { dead = {} } end
	if type(s.dead) ~= "table" then s.dead = {} end
	return s
end

-- The place of one of our names in this client's walk (1 = the faction's first name; WuberNet has none), or nil.
function Mod.placeOf(name)
	local l = lower(name)
	if not l then return nil end
	local C = chan()
	if not (C.Name and C.isName and C.isName(l)) then return nil end
	local f = type(W.Faction) == "function" and tostring(W.Faction() or "") or ""
	local ck = f .. "|" .. l
	local kept = S.places[ck]
	if kept ~= nil then return kept or nil end
	for i = 1, K.PLACE_MAX do
		local n = C.Name(i, f)
		if n and n:lower() == l then
			S.places[ck] = i
			return i
		end
	end
	S.places[ck] = false -- (3.0.3: a name of the other faction's walk has no place here: not looked for again at every message on it)
	return nil
end

-- Whether channels are off for this client now: paused (B14) or resting in an outage (B8).
local function silenced()
	local C = chan()
	return (C.off and C.off()) or (C.resting and C.resting()) or false
end

-- The place of W.CHANNEL while this client is in it, not paused and not resting (D field 27, B12), else nil.
function Mod.place()
	if not Mod.on() or not (W.OnNetwork and W.OnNetwork()) or silenced() then return nil end
	-- (as the table header: only a place her own message came back on in the last 10 minutes; a name that took her
	-- join and never echoed, or a kicked one, is named to nobody)
	local C = chan()
	if not (C.aliveFor and C.aliveFor(W.CHANNEL)) then return nil end
	return Mod.placeOf(W.CHANNEL)
end

-- A voice named a place (a driver's D field 27, her table's header, her D heard on a name). Not herself; whole places of
-- the walk only (1 to K.PLACE_MAX); one voice a driver, her latest. It counts only while she is a voice (Mod.named).
function Mod.noteNamed(key, i)
	i = tonumber(i)
	if not Mod.on() or type(key) ~= "string" or key == myKey() or not i or i < 1 or i > K.PLACE_MAX or i ~= math.floor(i) then
		return
	end
	local was = S.named[key]
	S.named[key] = { i = i, at = now() }
	S.aside[key] = nil -- (she spoke again: B13 v4's silent-name rule no longer sets her aside)
	if not was or was.i ~= i then say("named", i) end
end

-- B11 v3: a voice is a driver this client lists first-hand (not told) as open now. Her X, a bounce of a whisper to her or
-- her row's end take the row (or its open state) away, and with it the voice: one player's alts that logged off, or a
-- liar nobody lists, name nothing.
local function isVoice(key)
	local d = type(W.drivers) == "table" and W.drivers[key] or nil
	return type(d) == "table" and not d.told and d.state == "open"
end

-- (2.9.11) Whether place i gives this rider nothing (the header's deaf name).
-- (2.9.17) or refuses her (Net.Channels): voices naming it cannot take her there either.
local function deafTo(i)
	local C = chan()
	local n = i and C.Name and C.Name(i)
	local u = n and S.deaf[n:lower()]
	return u ~= nil and now() < u or n ~= nil and C.refuses ~= nil and C.refuses(n)
end

-- The places named by voices now: { [place] = voices }, all the voices, and { [place] = the newest voice's time }. A name
-- that is no longer a voice is forgotten (her next D or table names her place again); a voice set aside by the silent-name
-- rule (B13 v4) is not counted until she speaks again.
function Mod.named()
	local counts, total, fresh = {}, 0, {}
	for key, e in pairs(S.named) do
		if not isVoice(key) then
			S.named[key], S.aside[key] = nil, nil
		elseif not S.aside[key] and not deafTo(e.i) then
			counts[e.i] = (counts[e.i] or 0) + 1
			total = total + 1
			if not fresh[e.i] or e.at > fresh[e.i] then fresh[e.i] = e.at end
		end
	end
	return counts, total, fresh
end

-- The most-named place (B13 v4: a tie goes to the place of the freshest voice; still even: the lower) and its voices, or nil.
local function mostNamed(counts, fresh)
	local best, bn
	fresh = fresh or {}
	for i, n in pairs(counts) do
		local better = not best or n > bn
		if not better and n == bn then
			local fi, fb = fresh[i] or -1e9, fresh[best] or -1e9
			better = fi > fb or (fi == fb and i < best)
		end
		if better then best, bn = i, n end
	end
	return best, bn
end

-- (4.2.1) Whether the drivers name a later place than the first name, while fewer than K.FEW of them name that one. Most drivers open on the
-- first name, and those she has not heard yet can tell her nothing. So she asks there before she goes (firstStays, firstFew).
local function drawnOff()
	local counts, _, fresh = Mod.named()
	return (mostNamed(counts, fresh) or 1) > 1 and (counts[1] or 0) < K.FEW
end

-- Her one question on a name (l) that was deaf, after she came back to it, or whose first question gave no echo: its echo
-- clears the name (Mod.echo), none proves it.
function Mod.deafAsk(l)
	local B = W.Mod("Net.Beacons")
	if type(B.qArgs) ~= "function" or type(W.SendChannelOn) ~= "function" then return end
	local args, t = B.qArgs(""), now()
	for i = #args + 1, 7 do args[i] = "" end
	args[8] = Mod.coldId()
	if not W.SendChannelOn(W.CHANNEL, "Q", unpack(args, 1, math.max(8, #args))) then return end
	S.deafAskAt, S.askedOn[l] = t, t
	W.After(K.COLD_ECHO, function()
		if S.deafAskAt ~= t or lower(W.CHANNEL) ~= l or (S.takenAt or -1e9) < t then return end
		if (S.gaveAt[l] or -1e9) < t then -- (3.0.0: on this very name; a question on another one may be back meanwhile)
			S.noEcho, S.deafSilent = l, t
			if not S.wasDeaf[l] then Mod.tick() end -- (she has waited K.SILENT s already: she goes now, not at the next look)
		end
	end)
end

-- The name she is in (l, its place) has given her nothing for quiet s (K.SILENT at least); counts: the voices by place
-- (Mod.named). Deaf by proof only (the header): others who name another place never take her off a name that is merely quiet.
local function deafName(l, place, quiet, counts)
	local voices, life = counts[place] or 0, false
	if voices >= 1 and S.wasDeaf[l] and (S.deafAskAt or -1e9) < (S.inSince[l] or 0) then Mod.deafAsk(l) end
	if voices < 1 or S.noEcho ~= l and (voices < 2 and not S.wasDeaf[l] or quiet < K.DEAF_WAIT) then return end
	for i in pairs(counts) do life = life or i ~= place end
	for other, at in pairs(S.msgAt) do
		life = life or other ~= l and not isOld(other) and Mod.placeOf(other) ~= nil and now() - at <= K.DEAF_SEEN
	end
	if not life then return end
	-- (one question may be lost on a sound name: she asks once more, and goes when that one does not come back either)
	if S.noEcho == l and not S.wasDeaf[l] and (voices < 2 or quiet < K.DEAF_WAIT)
		and (S.deafSilent or -1e9) <= math.max(now() - quiet, S.echoAt or -1e9) then
		if now() - (S.deafAskAt or -1e9) >= K.SILENT then Mod.deafAsk(l) end
		return
	end
	S.deaf[l], S.deafName, S.noEcho = now() + (S.wasDeaf[l] and K.DEAF_KEEP or K.DEAF_FIRST), l, nil
	S.wasDeaf[l] = true
	S.stats.deaf = (S.stats.deaf or 0) + 1
	say("deaf", place)
end

-- (2.9.20) The game has not answered her join of the name she is in (l) for K.JOIN_NONE s: it may never do so, and then the name
-- gives her nothing. Her one question there settles it: a name she was in already, or a slow answer, gives it back. When it does
-- not, she goes at once, not after K.DEAF_WAIT s: to a name that gave her own words back in the last K.DEAF_SEEN s, or, when there
-- is none, to the next one that may let her in, more slowly each time (S.noneIn).
-- The name is no place of hers for K.DEAF_FIRST s, the next time K.DEAF_KEEP s (S.deafName stays as it is: quiet on the name she
-- goes back to must not send her there again before that).
local function neverIn(l, place)
	local at, t, other = BaseMod.noAnswerSince(l), now(), false
	if not at or t - at < K.JOIN_ASK or math.max(S.msgAt[l] or -1e9, S.echoOf[l] or -1e9) >= at then return end
	for n, e in pairs(S.echoOf) do
		other = other or n ~= l and t - e <= K.DEAF_SEEN and not deafTo(Mod.placeOf(n)) and not BaseMod.turnedAway(n)
	end
	local wait = math.min(math.max(other and K.JOIN_NONE or K.JOIN_NONE_ALL * 2 ^ S.noneIn, S.slowJoin), K.DEAF_WAIT)
	local ask = S.deafAskAt or -1e9
	if ask < at then return Mod.deafAsk(l) end
	-- (the game took the question, or gave it back; one that never went settles nothing)
	if t - at < wait or t - ask < K.COLD_ECHO or math.max(S.takenAt or -1e9, S.backAt or -1e9) < ask then return end
	S.deaf[l], S.wasDeaf[l], S.noEcho = t + (S.wasDeaf[l] and K.DEAF_KEEP or K.DEAF_FIRST), true, nil
	S.stats.deaf, S.noneIn, S.left[l] = (S.stats.deaf or 0) + 1, other and 0 or S.noneIn + 1, true
	say("never_in", place)
end

-- (Net.Base joinAnswered) The game let her into a name only now, late s after she asked. Later than neverIn waits: the game is slow, and
-- the names set aside before were left too early. They are places of hers again, and she waits longer from now on.
function Mod.lateAnswer(late)
	if late < K.JOIN_NONE then return end
	S.slowJoin = math.min(math.max(S.slowJoin, late + K.SLOW_MORE), K.DEAF_WAIT)
	for l in pairs(S.left) do S.left[l], S.deaf[l], S.wasDeaf[l] = nil, nil, nil end
	say("late_answer", math.floor(late))
end

-- B13 v4, a silent name: the name a rider is in has delivered no message at all for K.SILENT s (since its last message, or
-- since she was in it) while K.SILENT_VOICES or more voices name it: the voices naming it that are older than its last
-- message (or than her being in it) are set aside until those drivers speak again (Mod.noteNamed). Returns how many.
local function silentName()
	local l = lower(W.CHANNEL)
	local place = l and Mod.placeOf(l)
	local since = l and S.inSince[l]
	if not place or not since then return 0 end
	neverIn(l, place)
	-- (2.9.20: nor while it has been hers for less than that: it was her second name before, and the drivers there had just answered her)
	local last = math.max(S.msgAt[l] or -1e9, since, S.lastLive == l and S.liveSince or -1e9)
	if now() - last < K.SILENT then return 0 end
	local counts = Mod.named()
	deafName(l, place, now() - last, counts)
	if (counts[place] or 0) < K.SILENT_VOICES then return 0 end
	local ref = S.msgAt[l] or since
	local n = 0
	for key, e in pairs(S.named) do
		if e.i == place and e.at < ref and not S.aside[key] then
			S.aside[key] = true
			n = n + 1
		end
	end
	if n > 0 then
		S.asideName = l
		S.stats.asides = S.stats.asides + n
		say("silent", place .. " " .. n)
	end
	return n
end

-- The other half of the silent-name rule: once she is on another name, and that name too has given her nothing at all
-- for K.ASIDE_LAPSE s since she was in it, the move found no life either (two liars naming a quiet name, say): the
-- voices set aside count again, so a rider is never kept off her honest drivers' name for long.
local function asideLapse()
	local was = S.asideName
	local l = lower(W.CHANNEL)
	local quiet = l and S.inSince[l] and now() - math.max(S.msgAt[l] or -1e9, S.inSince[l])
	-- (3.0.0: not while a try of such a name beside her own, trialAsk, is less than that ago: it settled the same, and would begin again
	-- at every look)
	if S.deafName and quiet and l ~= S.deafName and quiet >= K.DEAF_BACK and now() - S.triedAt >= K.DEAF_BACK then S.deaf, S.deafName = {}, nil end
	if not was or not l or l == was or not S.inSince[l] then return end
	local last = math.max(S.msgAt[l] or -1e9, S.inSince[l])
	if now() - last < K.ASIDE_LAPSE then return end
	S.aside, S.asideName = {}, nil
	say("aside_lapse", l)
end
Mod.silentName = silentName -- (tests)
Mod.nameOf = nameOf -- (Net.Inbox)

local stepAside -- (below)

-- Whether name l is where a rider belongs while nothing else is known: place 1, or (2.9.17) the first name that does not refuse
-- her: the drivers of the names before it hold it as their second one, so she stays there however quiet it is.
local function home(l)
	local C, i = chan(), Mod.placeOf(l)
	if not i then return false end
	for k = 1, i - 1 do if not (C.refuses and C.refuses(C.Name(k))) then return false end end
	return true
end

-- Whether her saved name was saved from a D heard on name l since she was in it (this stay), not in an earlier session.
local function heardHere(l)
	local since = S.inSince[l]
	local at = tonumber(worldState().heardAt)
	return since ~= nil and at ~= nil and clock() - at <= now() - since
end

-- (Fable's sweep, M11) A rider on her saved name with no voice: once it has given her no driver's D for K.SAVED_QUIET s
-- since she was in it, it is set aside (stepAside), so her walk falls back to the Helper's name or place 1, where her
-- world's drivers may have moved back to. Returns whether it was set aside.
local function savedQuiet()
	if S.placeFrom ~= "saved" then return false end
	local l = lower(W.CHANNEL)
	local since = l and S.inSince[l]
	if not since or Mod.placeOf(l) ~= Mod.placeOf(worldState().heardLive) then return false end
	-- (never place 1, whatever its name: her walk falls back there anyway, and her drivers come online there: a rider who
	-- opened Wuber while no driver was online was moved onto place 2 for K.STEP_SKIP s)
	if home(l) then return false end
	if now() - math.max(since, S.otherDAt[l] or -1e9) < K.SAVED_QUIET then return false end
	if not stepAside(l, "quiet") then return false end
	W.After(1, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end -- (her next name at once, not after the 10 s join wait)
		W.CheckChannel(true)
	end)
	return true
end
Mod.savedQuiet = savedQuiet -- (tests)

-- (A, the never-worse grid) A rider with no voice whose name gave her nothing (a join that did not take, a password, her
-- cold Q not back on a name where nothing at all was heard) sets that name aside for K.STEP_SKIP s, so her walk goes on
-- to the next name of her faction, where the drivers walk too. Voices decide alone when there are any; at most K.STEP_MAX
-- names set aside at once (nothing is hammered: one join each, K.JOIN_GAP apart). Returns whether it was set aside.
function stepAside(l, why)
	if not l or Mod.tester() then return false end
	-- (only the place nothing named; and her saved name once it stayed quiet: savedQuiet)
	-- (and, on her cold Q's answer, nod: a Helper's name, or a saved name that gave her nobody to list; never a saved place 1
	-- from before this stay there, M11: her drivers come online there)
	local from = S.placeFrom
	local savedOk = from == "saved" and (why == "quiet" or (why == "nod" and (not home(l) or heardHere(l))))
	if from ~= "fallback" and not savedOk and not (from == "helper" and why == "nod") then
		return false
	end
	local _, total = Mod.named()
	if total > 0 then return false end
	local t, n = now(), 0
	for k, u in pairs(S.skip) do
		if t >= u then S.skip[k] = nil else n = n + 1 end
	end
	if S.skip[l] or n >= K.STEP_MAX then return false end
	S.skip[l] = t + (why == "nod" and K.NOD_SKIP or K.STEP_SKIP)
	S.stats.steps = S.stats.steps + 1
	say("step", l .. " " .. tostring(why))
	return true
end
Mod.stepAside = stepAside -- (tests)

-- Whether a rider set place i aside (stepAside).
local function setAside(i)
	local C = chan()
	local n = i and C.Name and C.Name(i)
	local u = n and S.skip[n:lower()]
	return u ~= nil and now() < u or deafTo(i)
end

-- (Net.Channels.sync's start of a shift) Whether this client came to name by her own rider walk past names she set aside,
-- with no driver's voice to keep her there. Such a name is no start for a driver, though her cold Q came back on it: she
-- starts at the first usable name, where drivers come online (her rider's set-asides and waits do not hold a driver).
function Mod.walkedTo(name)
	local i = Mod.placeOf(name)
	if not i then return false end
	local _, total = Mod.named()
	if total > 0 then return false end
	for j = 1, i - 1 do
		if setAside(j) then return true end
	end
	return false
end

-- (3.0.0) Voices name a place that gave her nothing before (S.wasDeaf), and its time as a deaf name is over. With a second slot she
-- stays on the name that gives her something and tries that one beside it (S.trial, trialTick), so she misses nothing meanwhile: moving
-- there first cost her everything said on her own name for K.SILENT s. An echo or a message there clears it, and she goes there.
-- A try that has begun ends by its own answer (trialTick), also when the drivers name her own place again meanwhile: left and joined anew
-- within seconds, that name could not be left for two minutes and kept the seat, and a refusal there was not noticed.
local function beside(best)
	local C, here = chan(), lower(W.CHANNEL)
	local p, since = here and Mod.placeOf(here), here and S.inSince[here]
	local name = best == p and S.trial and S.trial.name or C.Name and C.Name(best)
	local l = lower(name)
	if not l or not S.wasDeaf[l] or l == here or not p or not since or deafTo(p) or (S.gaveAt[here] or -1e9) < since or Mod.riderFree() < 2 then
		S.trial = nil
		return best
	end
	-- (one seat beside her own: a look or the visit to WuberNet that is on ends first)
	if (S.look or S.visitAt) and not S.trial then return p end
	if not S.trial or S.trial.name ~= name then S.trial = { name = name, at = now() } end
	return p
end
-- Her two questions there, K.COLD_PEEK s apart (one may be lost); neither back: a deaf name for K.DEAF_KEEP s.
local function trialAsk(try, n)
	local B, l, t = W.Mod("Net.Beacons"), lower(try.name), now()
	if type(B.qArgs) ~= "function" or type(W.SendChannelOn) ~= "function" then return end
	local args = B.qArgs("")
	for i = #args + 1, 7 do args[i] = "" end
	args[8] = Mod.coldId()
	if not W.SendChannelOn(try.name, "Q", unpack(args, 1, math.max(8, #args))) then try.step = nil return end
	try.step = n
	W.After(n == 1 and K.COLD_PEEK or K.COLD_ECHO, function()
		if S.trial ~= try or not S.wasDeaf[l] then return end
		if (S.takenAt or -1e9) < t then try.step = nil return end -- (never sent: asked again at the next look)
		if n == 1 then return trialAsk(try, 2) end
		S.deaf[l], S.deafName, S.trial, S.triedAt = now() + K.DEAF_KEEP, l, nil, now()
		S.stats.deaf = (S.stats.deaf or 0) + 1
		say("deaf", l)
		Mod.tick()
	end)
end

-- Whether she may hold these two names now (pair: "1+2").
function Mod.pairKept(pair)
	local t, at = now(), S.bridges[pair]
	if not at or t - at > K.BRIDGE_FORGET then
		at = t
		S.bridges[pair] = at
		S.stats.bridges = S.stats.bridges + 1
		say("bridge", pair)
	end
	return t - at <= K.BRIDGE_MAX
end

-- (3.0.0) Whether a name of the walk has refused her this session: a place she gives up may not be hers again then.
local REFUSED_PLACES = 12 -- (more than she can ever have in her list, seatsTaken)
function refusedAny()
	local C = chan()
	for i = 1, REFUSED_PLACES do
		local n = C.Name and C.Name(i)
		if not n then return false end
		if C.refuses and C.refuses(n) or BaseMod.turnedAway(n) then return true end
	end
	return false
end

-- (3.0.0) Once a name refused her: another name of the walk that let her in (not place a), which she keeps as her second one, so
-- that she can go back without asking the game. Second result: whether anybody was heard there in the last K.DEAF_SEEN s; then no
-- look and no visit takes that seat.
local function keptPlace(a)
	if Mod.tester() or not refusedAny() then return nil, false end
	local C, list, best, at = chan(), Mod.listed(), nil, nil
	for l in pairs(S.inSince) do
		local i = list[l] and not isOld(l) and Mod.placeOf(l)
		if i and i ~= a and (not best or i < best) and not S.leaving[l] and not S.pending[l] and BaseMod.answered(l) and not setAside(i)
			and (not C.usable or C.usable(l)) then best, at = i, S.msgAt[l] end
	end
	return best, best ~= nil and at ~= nil and now() - at <= K.DEAF_SEEN
end
local function keepsHeard()
	return (select(2, keptPlace(Mod.placeOf(W.CHANNEL))))
end

-- (4.2.1) A rider does not leave the first name before the drivers who are there have had time to answer her question (drawnOff;
-- K.LOOK_WAIT s). No wait on a name that gives her nothing: her own question is back within K.COLD_PEEK s, or she goes.
local function firstStays()
	local _, _, l = Mod.inFirst()
	if not l or l ~= lower(W.CHANNEL) or setAside(1) or BaseMod.turnedAway(l) or not drawnOff() then return false end
	local t, scale, asked = now(), W.Mod("Net.ChannelScale"), S.askedOn[l] or -1e9
	if t - asked < (scale.K and scale.K.ASKED_LIVE or 660) then return t - asked < ((S.gaveAt[l] or -1e9) >= asked and K.LOOK_WAIT or K.COLD_PEEK) end
	return t - (S.inSince[l] or BaseMod.joinedAt(l) or -1e9) < K.FIRST_ASK -- (not asked yet: firstFew)
end

-- A rider's places (B13 v4): the most named (a tie: the freshest voice's place); the next one too as the bridge (K.VOICES_MIN voices and
-- K.BRIDGE_SHARE of all, K.BRIDGE_MAX s at most, once per pair of places in K.BRIDGE_FORGET s). No voice: her saved name, else the Helper's.
local function riderPlaces()
	local counts, total, fresh = Mod.named()
	local best = mostNamed(counts, fresh)
	-- (2.9.20: she is in the first name, which may not let her in again: another one takes her away only with twice its voices)
	if best and best > 1 and (counts[1] or 0) * 2 > counts[best] and Mod.inFirst() then best = 1 end
	if best and best > 1 and firstStays() then best = 1 end
	-- (3.0.0: the same for any name she is in, once a name refused her: with a driver on each, every message of theirs moved her)
	local here = best and lower(W.CHANNEL)
	local p = here and Mod.placeOf(here)
	if p and p ~= best and (counts[p] or 0) * 2 > counts[best] and S.inSince[here] and BaseMod.answered(here) and refusedAny() then best = p end
	best = best and beside(best)
	if best then
		local up = counts[best + 1] or 0
		if up >= K.VOICES_MIN and up >= total * K.BRIDGE_SHARE and not S.trial then -- (3.0.0: the name she tries has that seat)
			if Mod.pairKept(best .. "+" .. (best + 1)) then S.placeFrom = "voices" return best, best + 1 end
		end
		S.placeFrom = "voices"
		return best, nil
	end
	local ws = worldState()
	local heardAt = tonumber(ws.heardAt)
	local C = chan()
	local function canUse(i)
		local n = i and C.Name and C.Name(i)
		if not n or setAside(i) then return false end
		return (C.usable and C.usable(n)) or (not C.usable and not ws.dead[n:lower()])
	end
	-- (M11: it ages; a name saved with no time, by an earlier 2.6.5 build, is kept until she hears a driver again)
	local saved = not (heardAt and clock() - heardAt > K.SAVED_LIFE) and Mod.placeOf(ws.heardLive) or nil
	if saved and canUse(saved) then S.placeFrom = "saved" return saved, nil end
	if type(W.HelperChannelHint) == "function" then -- (the Helper's live name: a stand-in, never a voice)
		local ok, name = pcall(W.HelperChannelHint, C.world and C.world() or nil)
		local i = ok and Mod.placeOf(name) or nil
		if i and canUse(i) then S.placeFrom = "helper" return i, nil end
	end
	-- (nothing names a place: place 1, the faction's first name, at once, as 2.6.4 joined WuberNet; or the first name after
	-- it Net.Channels holds usable. Her voices move her on from there: a new rider with no Helper is never left out of
	-- every channel. Faction first: never WuberNet, which is no place of the walk)
	for i = 1, K.PLACE_MAX do
		local n = C.Name and C.Name(i)
		if not n then break end
		if (not C.usable or C.usable(n)) and not setAside(i) then S.placeFrom = "fallback" return i, nil end
	end
	return nil
end

-- (2.9.20) The other name of the walk she is in, while her place is a: she keeps it as her second one for K.BRIDGE_MAX s, once per pair
-- in K.BRIDGE_FORGET s, as the bridge. A place given up is taken by the next player: a full name that had let her in did not
-- do so again ten seconds later, and with it went the drivers who speak there. Only the first name, and only when a driver spoke on it
-- or names it: any other is left as before, or she would go on speaking on a name its drivers had left. Not while a look, a trial
-- (beside) or the visit needs that seat.
local homeDue
local function otherSeat(a)
	if S.trial then return nil end
	local kept, heard = keptPlace(a)
	if heard then return kept end
	if S.look or S.visitAt or homeDue(now()) then return nil end
	if kept or a == 1 then return kept end
	local inIt, n, l = Mod.inFirst()
	if not inIt or S.pending[l] or setAside(1) or chan().usable and not chan().usable(n) then return nil end
	if (S.otherDAt[l] or -1e9) < (S.inSince[l] or 0) and not Mod.named()[1] then return nil end
	return Mod.pairKept("1+" .. a) and 1 or nil
end

-- Net.Channels.current starts its walk here: a rider at the place her drivers name (B13). A driver's walk is
-- Net.Channels' alone (B9 v3: no saved place): 1.
function Mod.liveFrom()
	if not Mod.on() or Mod.role() == "driver" then return 1 end
	return (riderPlaces()) or 1
end

---------------------------------------------------------------------------
-- The plan
---------------------------------------------------------------------------

-- The game's channel list: { [lower name] = index }, how many channels are listed (greyed refused ones too: they hold a
-- slot until logout), and how many of them are ours.
function Mod.listed()
	local out, total, ours = {}, 0, 0
	if type(GetChannelList) ~= "function" then return out, 0, 0 end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out, 0, 0 end
	local C = chan()
	for i = 2, table.maxn(res), 3 do
		local name = lower(res[i + 1])
		if name then
			out[name] = tonumber(res[i]) or 0
			total = total + 1
			if C.isName and C.isName(name) then ours = ours + 1 end
		end
	end
	return out, total, ours
end

-- The Wuber names a rider may hold in all: the game's limit (Net.Channels' spare + 2) minus the channels that are not ours.
function Mod.riderFree()
	local C = chan()
	local _, total, ours = Mod.listed()
	local spare = (C.limit and C.limit()) or (C.CHK and C.CHK.LIMIT_SPARE) or 18
	return spare + 2 - (total - ours)
end

-- What this client should hold in its world now: { { role, name }, ... }, cut to the free slots; and the slots Wuber may
-- hold in all (Net.Channels' limit minus the channels that are not ours). Not in use, paused or off: nothing.
function Mod.plan()
	local C, out = chan(), {}
	local role = Mod.on() and Mod.role() or nil
	if not role or not C.current or (C.off and C.off()) then return out, 0 end
	local s = worldState()
	if role == "driver" then
		S.swapAt, S.swapListAt, S.visitAt, S.trial = nil, nil, nil, nil -- (2.9.20: a rider's; she drives now)
		local live = C.current()
		if not live then return out, 0 end
		out[1] = { role = "live", name = live }
		-- B2 v4: NEXT is Net.Channels' next usable name after LIVE (never one it skipped or wrote dead), and only while it
		-- holds no name of its own (the control, the look down, a test in place): that name takes NEXT's slot.
		local held = false
		if C.holds then
			local ok, names = pcall(C.holds)
			held = ok and type(names) == "table" and #names > 0
		end
		-- (the name she speaks on while it is not LIVE, the control's, is in NEXT's slot too: kept, and nothing beside it)
		local here = lower(W.CHANNEL)
		if not held and here and here ~= live:lower() and not isOld(here) and C.isName and C.isName(here) then
			out[2] = { role = "next", name = W.CHANNEL }
		elseif not held and Mod.bridgeOn() then
			-- (faction first: a 2.6.4 client heard lately: WuberNet in NEXT's slot, the bridge; never a third name)
			out[2] = { role = "old", name = oldName() }
		else
			local nx = (not held and C.nextAfter) and C.nextAfter(live) or nil
			if nx and nx:lower() ~= live:lower() and K.STANDBY > 0 then out[2] = { role = "next", name = nx } end
		end
	elseif Mod.oneSlotSwap() then
		-- (the one-slot swap: room for one Wuber name only, and WuberNet holds it; her faction name waits)
		out[1] = { role = "old", name = oldName() }
	else
		local a, b = riderPlaces()
		if not a then return out, 0 end
		b = b or otherSeat(a)
		for _, p in ipairs({ { "live", a }, { "next", b } }) do
			local name = p[2] and C.Name(p[2]) or nil
			-- (never a name Net.Channels holds unusable for her: dead, or skipped)
			local use = name and ((C.usable and C.usable(name)) or (not C.usable and not s.dead[name:lower()]))
			if use then out[#out + 1] = { role = p[1], name = name } end
		end
		-- (her second name: the one she looks ahead at, else the rider's bridge on WuberNet; never her first, never a third)
		if #out == 1 and S.trial then
			out[2] = { role = "look", name = S.trial.name }
		elseif #out == 1 and S.look then
			out[2] = { role = "look", name = S.look.names[S.look.i] }
		elseif #out == 1 and Mod.riderBridgeOn() then
			out[2] = { role = "old", name = oldName() }
		end
	end
	local _, total, ours = Mod.listed()
	local spare = (C.limit and C.limit()) or (C.CHK and C.CHK.LIMIT_SPARE) or 18 -- (N - 2 once the game's limit line was seen)
	local room = spare - (total - ours)
	-- (B, the never-worse grid: with one or two slots free a new rider never joined, 2.6.4 joined at 2 s) a rider's one name,
	-- LIVE, may take any free slot of the game's limit (spare + 2), as 2.6.4's did; the two spare slots stay for her bridge
	-- and for a driver's NEXT and tests
	if role ~= "driver" and room < 1 and spare + 2 - (total - ours) >= 1 then room = 1 end
	-- (the rider's bridge or look ahead may take the second of those two spare slots, never one that is not free)
	if role ~= "driver" and out[2] and (out[2].role == "old" or out[2].role == "look") and room < 2 then
		room = math.max(room, math.min(2, spare + 2 - (total - ours)))
	end
	while #out > math.max(0, room) do table.remove(out) end
	return out, room
end

-- A rider's join that did not take waits (K.RETRY_SOON, then K.RETRY_LATER): whether the name may be joined now.
local function retryOk(l)
	local r = l and S.retry[l]
	return not r or now() >= r.nextAt
end

-- Whether a listed name of ours takes one of her two seats. (2.9.20) Not one the game refused her, nor one whose leave did nothing:
-- it can stay in the list until she logs out, she is not in it, and a driver counted so never got into the next name. (3.0.0) A name
-- that still gives her something K.JOIN_LOOK s and more after the leave has her in it: it counts.
local function seated(l)
	local left = S.leftAt[l]
	return not BaseMod.turnedAway(l)
		and not (left and now() - left >= K.LEFT_LISTED and left > (BaseMod.joinedAt(l) or -1e9)
			and (S.gaveAt[l] or -1e9) < left + K.JOIN_LOOK)
end

-- How many of her two seats are taken: names listed (list, total: Mod.listed) or being joined. At most K.LOOSE_MAX names go
-- uncounted (seated), K.LOOSE_MORE more while K.LOOSE_FREE places of the game's limit (Net.Channels' and two) stay free, and none
-- once the list holds as many as Net.Channels' limit: when name after name refuses her and none can be left, the last free places
-- stay the player's.
local function seatsTaken(list, total)
	local C, mine, loose = chan(), 0, 0
	for l in pairs(list) do
		if C.isName and C.isName(l) then
			if seated(l) then mine = mine + 1 else loose = loose + 1 end
		end
	end
	for l in pairs(S.pending) do if not list[l] then mine = mine + 1 end end
	local limit = C.limit and C.limit() or 18
	local may = total >= limit and 0 or K.LOOSE_MAX + (limit + 2 - total > K.LOOSE_FREE and K.LOOSE_MORE or 0)
	return mine + math.max(0, loose - may)
end

-- (3.0.0) Whether name after name refused her and none is left to try: she is in none, and those that refused her stand in the list until
-- she logs out, so no further one is joined (seatsTaken). Net.Slots and "Can riders see you?" tell her then.
function Mod.shutOut()
	if not Mod.on() or W.OnNetwork() or next(S.pending) then return false end
	local C, list, total = chan(), Mod.listed()
	local refused = false
	for l in pairs(list) do
		if C.isName and C.isName(l) then
			if BaseMod.turnedAway(l) then refused = true elseif seated(l) then return false end
		end
	end
	return refused and seatsTaken(list, total) >= 2
end

-- Net.Base W.CheckChannel: no join of W.CHANNEL when Wuber is not in use, when there is no free slot for it, or (a rider)
-- while her failed join of it waits.
function Mod.blockJoin()
	if not Mod.on() then return false end
	if not Mod.inUse() then return true end
	local C0 = chan()
	if C0.xName and C0.xName(W.CHANNEL) then return true end -- (no faction yet: never an X name)
	local plan = Mod.plan()
	if #plan == 0 then return true end
	-- (B2 v4: never a third name of ours: with two of ours listed or being joined and W.CHANNEL not among them, a leave
	-- waiting out a fight or a name the game keeps after a kick, nothing more is joined until one is gone)
	local list, total = Mod.listed()
	local here, mine = lower(W.CHANNEL), seatsTaken(list, total)
	if here and not list[here] and not S.pending[here] and mine >= 2 then return true end
	-- (a rider with room for one Wuber name: nothing is joined while another of ours still holds it, a leave waiting out a
	-- fight or the swap's WuberNet; and her faction name not at all while the swap holds that slot)
	if not Mod.tester() and here and not list[here] and not S.pending[here] then
		if S.swapAt and not isOld(here) then return true end
		if mine >= 1 and Mod.riderFree() <= 1 then return true end
	end
	-- (the wait is a rider's: once she is an open driver her live name is tried at once, so the walk can judge it)
	return not Mod.tester() and not retryOk(here)
end

-- A rider's join that did not take (B13 v2): once more after K.RETRY_SOON s, then not for K.RETRY_LATER s. Nothing within
-- K.LOAD_QUIET s of a loading screen. v4: when Net.Channels was told of a lock on that name (a password asked or refused,
-- a ban, a kick) in the last K.LOCK_LOOK s, and that lock was not counted yet, the wait is Net.Channels.lockWait
-- (the ladder: 30 min, 2 h, 8 h; it counts, so it is asked once per lock told).
local function lockedJoin(l)
	local C = chan()
	if not (C.lockedSince and C.lockWait) then return nil end
	local from = math.max(now() - K.LOCK_LOOK, (S.lockSeen[l] or -1e9) + 0.001)
	if not C.lockedSince(l, from) then return nil end
	S.lockSeen[l] = now()
	S.stats.lockWaits = S.stats.lockWaits + 1
	return C.lockWait(l)
end

local function riderFailed(l)
	if not l then return end
	if now() - S.loadAt < K.LOAD_QUIET then return end
	local r = S.retry[l] or { fails = 0, nextAt = 0 }
	-- (one join told twice, the game's refusal notice and the look that finds her not joined: one failure)
	if r.at and now() - r.at < K.SAME_FAIL then return end
	r.at = now()
	r.fails = r.fails + 1
	local lockWait = lockedJoin(l)
	r.nextAt = now() + (lockWait or ((r.fails % 2 == 1) and K.RETRY_SOON or K.RETRY_LATER))
	S.retry[l] = r
	S.stats.retries = S.stats.retries + 1
	say("rider_retry", l .. " " .. (r.nextAt - now()))
	if not isOld(l) then Mod.silentAt = now(); stepAside(l, lockWait and "lock" or "nojoin") end -- (WuberNet is no place to step from)
end

-- Net.Channels.sign, first: false = no sign (riders never test: B13; her failed join waits, riderFailed). Counts the
-- signs by kind for the netreport.
function Mod.signGate(name, why)
	if not Mod.on() then return true end
	local k = tostring(why)
	S.stats.signs[k] = (S.stats.signs[k] or 0) + 1
	if Mod.tester() then return true end
	if why == "nojoin" or why == "refused" then -- (a rider sends nothing: "refused" is her join's own notice)
		local l = lower(name)
		riderFailed(l)
		W.After(1, function() Mod.drop(l) end) -- (a refused join stays listed but deaf: out, to be joined again)
	end
	return false
end

---------------------------------------------------------------------------
-- Joining, leaving, hiding
---------------------------------------------------------------------------

local function hide(name)
	local n = tonumber(NUM_CHAT_WINDOWS) or 10
	for i = 1, n do
		local f = _G["ChatFrame" .. i]
		if f then
			if type(ChatFrame_RemoveChannel) == "function" then
				pcall(ChatFrame_RemoveChannel, f, name)
			elseif type(ChatFrameUtil) == "table" and type(ChatFrameUtil.RemoveChannel) == "function" then
				pcall(ChatFrameUtil.RemoveChannel, f, name)
			elseif type(f.RemoveChannel) == "function" then -- (3.0.0: the window's own, should the game take the old names away)
				pcall(f.RemoveChannel, f, name)
			end
		end
	end
end

local function indexOf(name)
	if type(GetChannelName) ~= "function" then return nil end
	local ok, id = pcall(GetChannelName, name)
	id = ok and tonumber(id) or nil
	return (id and id > 0 and BaseMod.answered(name)) and id or nil
end

-- (3.0.0: the name she tries beside her own, beside)
local function trialTick()
	local try = S.trial
	if not try or try.step then return end
	local l = lower(try.name)
	local over = false
	if indexOf(try.name) and not S.pending[l] and not S.leaving[l] then
		-- (a question that left settles it within K.COLD_PEEK + K.COLD_ECHO s; with none of them taken it would keep the seat for good)
		try.inAt = try.inAt or now()
		over = now() - try.inAt >= K.TRIAL_MAX
		if not over then return trialAsk(try, 1) end
	end
	-- (it refuses her: no deaf name, it is asked again as every name that refused her, the first one by lookHome)
	if BaseMod.turnedAway(l) and (BaseMod.joinedAt(l) or -1e9) >= try.at then
		chan().refusedSecond(l)
		S.trial = nil
		if Mod.placeOf(l) == 1 then S.homeAt = nil end -- (its waits count from this refusal)
		return
	end
	-- (it never let her in, or took no question of hers: tried again when that time is over)
	if over or now() - try.at >= math.max(K.LOOK_MAX, S.slowJoin) then S.deaf[l], S.trial, S.triedAt = now() + K.DEAF_FIRST, nil, now() end
end

-- (2.9.20) Whether she is in the first name of the walk now, and that name.
function Mod.inFirst()
	local C = chan()
	local n = C.Name and C.Name(1)
	local l = n and n:lower()
	return l ~= nil and indexOf(n) ~= nil and not S.leaving[l] and BaseMod.answered(n), n, l
end

---------------------------------------------------------------------------
-- Faction first: the 2.6.4 bridge
---------------------------------------------------------------------------


-- Net.Inbox, every decoded message from another player, by any route: a 2.6.4 client is one whose D (field 11) or R
-- (field 6) says a version older than K.OLD_VER, or whose Q says an older one or none (2.6.4's Q has no field 7). A D
-- or R that says no version is no released client's (a test double): it counts for nothing.
function Mod.noteVersion(key, kind, f)
	if type(f) ~= "table" or type(key) ~= "string" or key == myKey() then return end
	local ver
	if kind == "D" then ver = f[11] elseif kind == "Q" then ver = f[7] elseif kind == "R" then ver = f[6] else return end
	ver = type(ver) == "string" and ver:gsub("%-.*$", "") or ""
	if ver == "" then
		if kind ~= "Q" then return end
	elseif not ver:match("^%d+[%d%.]*$") or W.VerAtLeast(ver, K.OLD_VER) then
		return
	end
	if not S.oldAt then say("old_heard", kind) end
	S.oldAt = now()
	if not Mod.on() then return end -- (slots off: nothing saved; WuberDB gets no chanCycle from this alone)
	local ws = worldState() -- (the rider's bridge: her look in later sessions, K.OLD_DAYS)
	if type(ws) == "table" then ws.oldHeardAt = clock() end
end

-- Whether her saved world asks for a look at WuberNet: a 2.6.4 client heard on it in K.OLD_DAYS, or nobody ever looked.
local function oldLookDue(ws)
	if type(ws) ~= "table" then return false end
	local heard = tonumber(ws.oldHeardAt)
	return ws.oldLookAt == nil or (heard ~= nil and clock() - heard <= K.OLD_DAYS)
end

-- Whether a 2.6.4 client was heard in the last K.OLD_KEEP s (or her X on WuberNet went K.OLD_X_KEEP s ago or less).
local function oldFresh(t)
	return (S.oldAt ~= nil and t - S.oldAt <= K.OLD_KEEP) or t - S.oldXAt < K.OLD_X_KEEP
end

-- 2.6.6 (14 Dec 2026, the never-worse grid: a one-slot rider among mixed drivers listed only the 2.6.5 half for minutes:
-- no 2.6.5 driver had heard a 2.6.4 client yet in this session, so none held WuberNet and no table named the 2.6.4 half;
-- the bridge only began when a 2.6.4 client happened to whisper one of them). The driver's look: once a session, at the
-- start of her first shift, while her SAVED world says a 2.6.4 client was heard in the last K.OLD_DAYS (never on a world
-- where none was heard: a fresh driver takes no look), she holds WuberNet in NEXT's slot for K.OLD_LOOK s and LISTENS
-- only (no D, no Q of hers goes there for it). A 2.6.4 driver's D (every 60 s) or rider's Q heard there starts the bridge
-- itself. Returns whether the look holds WuberNet now.
local function driverLook(t)
	if S.dLookFrom then
		local inAt = S.inSince[oldName():lower()]
		local from = (inAt and inAt >= S.dLookFrom) and inAt or S.dLookFrom
		return t - from < K.OLD_LOOK and t - S.dLookFrom < K.OLD_LOOK * 2 -- (a join that never takes ends it too)
	end
	if S.dLooked or not driving() then return false end
	S.dLooked = true
	local ws = worldState()
	local heard = type(ws) == "table" and tonumber(ws.oldHeardAt) or nil
	if not (heard and clock() - heard <= K.OLD_DAYS) then return false end
	S.dLookFrom = t
	S.stats.driverLooks = S.stats.driverLooks + 1
	say("old_look", "driver")
	return true
end

-- Whether this client holds WuberNet now as the bridge, in NEXT's slot: a driver (open, or in her K.AFTER s) who heard a
-- 2.6.4 client in the last K.OLD_KEEP s (or whose X there went K.OLD_X_KEEP s ago or less), or whose look holds it
-- (driverLook), channels not off, and WuberNet usable for her (Net.Channels: not skipped, not dead).
function Mod.bridgeOn()
	if not W.CHANNEL_OLD_ON or not Mod.on() or Mod.role() ~= "driver" then return false end
	local t = now()
	if not oldFresh(t) and not driverLook(t) then return false end
	local C = chan()
	if C.off and C.off() then return false end
	return not C.usable or C.usable(oldName()) == true
end

-- Her D on WuberNet (B4: as 2.6.4 spoke there), inside Net.Channels' one budget. A D the budget dropped (not taken by
-- the game within K.OLD_ECHO s) goes again at the next look; K.OLD_MISSES taken ones in a row that never came back skip
-- WuberNet (Net.Channels' ladder, "silent"): NEXT again.
local function sendOldD(sig)
	local name = oldName()
	if type(W.ChannelTestD) ~= "function" or not W.ChannelTestD(name) then return false end
	local t = now()
	local NETK = BaseMod.NETK or {}
	S.oldD, S.oldSig, S.oldOnline = t, sig, true
	S.oldNext = t + (NETK.BEACON_EVERY or 60) + (math.random() * 2 - 1) * (NETK.BEACON_JITTER or 0)
	S.stats.oldD = S.stats.oldD + 1
	say("old_d", name)
	W.After(K.OLD_ECHO, function()
		if S.oldEchoAt >= t then S.oldMiss = 0 return end
		if (S.oldTakenAt or -1e9) < t then -- (dropped by the budget or a hold: not a miss; the next look sends it)
			if S.oldD == t then S.oldNext = now() end
			return
		end
		S.oldMiss = S.oldMiss + 1
		if S.oldMiss >= K.OLD_MISSES then
			S.oldMiss = 0
			local C = chan()
			if C.skipBridge and C.skipBridge("silent") then
				S.stats.oldSkips = S.stats.oldSkips + 1
				say("old_skip", "silent")
			end
		end
	end)
	return true
end

-- Her X on WuberNet when she closes (Net.Beacons' W.SendBeacon, with the X on her LIVE). Returns whether one went.
function Mod.bridgeX()
	if not S.oldOnline then return false end
	S.oldOnline = false
	local name = oldName()
	if not indexOf(name) or type(W.SendChannelOn) ~= "function" then return false end
	S.oldXAt = now()
	S.stats.oldX = S.stats.oldX + 1
	say("old_x", name)
	return W.SendChannelOn(name, "X") == true
end

-- Net.Beacons' heardPing: a channel Q heard on WuberNet (a 2.6.4 rider's) is answered there, the old way: her D after
-- 0.5 to 3 s, one in K.OLD_ANSWER_GAP s at most. Returns whether it was the bridge's (true: nothing goes on LIVE for it).
function Mod.bridgeAnswer(chanName, localID)
	if not isOld(nameOf(chanName, localID)) then return false end
	-- (the network merge, 14 Dec 2026: with the slots off, or while WuberNet is the name she speaks on, it is the plain
	-- channel of old and its Q gets the plain answer; the hosted suite's 49 old-channel tests heard no driver at all)
	if not Mod.on() or isOld(lower(W.CHANNEL)) then return false end
	if not driving() or not Mod.bridgeOn() or not indexOf(oldName()) then return true end
	local t = now()
	if t - S.oldAnswerAt < K.OLD_ANSWER_GAP then return true end
	S.oldAnswerAt = t
	W.After(0.5 + math.random() * 2.5, function()
		if not (driving() and indexOf(oldName())) then return end
		local B = W.Mod("Net.Beacons")
		local b = B.beaconFor and B.beaconFor(nil)
		if b and sendOldD(B.signature and B.signature(b) or nil) then S.stats.oldAnswers = S.stats.oldAnswers + 1 end
	end)
	return true
end

-- One look (Mod.tick): while the bridge holds WuberNet and she is in it, her D goes there every NETK.BEACON_EVERY s and
-- on a change (NETK.BEACON_GAP apart); after her close her X (once).
local function bridgeTick()
	if not Mod.bridgeOn() or not indexOf(oldName()) then return end
	if not oldFresh(now()) and not S.oldOnline then return end -- (her look listens only: nothing of hers goes there)
	if not driving() then
		if S.oldOnline then Mod.bridgeX() end
		return
	end
	local B = W.Mod("Net.Beacons")
	local b = B.beaconFor and B.beaconFor(nil)
	if not b then return end
	local sig = B.signature and B.signature(b) or nil
	local t, NETK = now(), BaseMod.NETK or {}
	if t >= S.oldNext or (sig ~= S.oldSig and t - S.oldD >= (NETK.BEACON_GAP or 5)) then sendOldD(sig) end
end
Mod.bridgeTick = bridgeTick -- (tests)

-- Whether the plan holds name l now.
local function planned(l)
	local ok, plan = pcall(Mod.plan)
	if not ok or type(plan) ~= "table" then return false end
	for _, p in ipairs(plan) do if p.name:lower() == l then return true end end
	return false
end

local function leave(name, after, why)
	local l = lower(name)
	if not l or S.leaving[l] or type(LeaveChannelByName) ~= "function" then return end
	S.leaving[l] = true
	local was, waited, round = planned(l), false, 0
	local function go()
		local fight = type(W.InCombat) == "function" and W.InCombat()
		if fight or BaseMod.leaveShut() then
			waited = true
			-- (2.6.6: also the moment the fight ends, not up to 5 s later; a one-slot rider's swap waits on this leave.
			-- Whichever comes first goes; the other is spent.)
			round = round + 1
			local mine = round
			local function again()
				if mine ~= round then return end
				round = round + 1
				go()
			end
			if fight and type(W.AfterCombat) == "function" then W.AfterCombat(again) end
			W.After(5, again)
			return
		end
		-- (a leave that waited out a fight looks again: a name the plan did not hold then and holds now stays)
		if waited and not was and planned(l) then
			S.leaving[l] = nil
			say("leave_kept", l)
			return
		end
		local C = chan()
		if C.leaveSent then C.leaveSent(l) end -- (first: the game's list may change at once, and Net.Channels looks then)
		BaseMod.leaveOurs(name, why) -- (2.7.3: never a name of the game's or the player's)
		S.leaving[l] = nil
		S.leftAt[l] = now()
		S.stats.leaves = S.stats.leaves + 1
		say("leave", l)
		if after then after() end
	end
	go()
end

-- Net.Channels: it left one of our names itself (a lock, a skip, a pause, the control): the row life after leaving
-- counts from then too.
function Mod.noteLeft(name)
	local l = lower(name)
	if l then S.leftAt[l] = now() end
end

-- When this client last left one of our names (nil: not since login). Net.ChannelScale: a row's life after leaving.
function Mod.leftAt(name)
	local l = lower(name)
	return l and S.leftAt[l] or nil
end

local function join(name)
	local l = name:lower()
	local fn = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
		or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
	if not fn then return end
	local CX0 = chan()
	if CX0.xName and CX0.xName(name) then return end -- (no faction yet: never an X name)
	if (BaseMod.slowUntil or 0) > now() then return end -- (2.9.17: names refuse her one after the other: no storm of joins)
	local t = now()
	S.pending[l], S.lastJoin = t, t
	local C0 = chan()
	if C0.forgetLeave then C0.forgetLeave(l) end
	BaseMod.joinAsked(name)
	pcall(fn, name)
	say("join", l)
	W.After(K.JOIN_LOOK, function()
		S.pending[l] = nil
		if BaseMod.joinedAt(name) ~= t then return end -- (joined anew since)
		if BaseMod.turnedAway(name) then return chan().refusedSecond(name) end -- (refused: Net.Channels was told; 2.9.20: a rider's second name too)
		local id = indexOf(name)
		if id then
			S.stats.joins = S.stats.joins + 1
			S.retry[l] = nil
			hide(name)
			say("joined", l .. " " .. id)
			return
		end
		S.stats.failed = S.stats.failed + 1
		say("join_failed", l)
		local C = chan()
		if not Mod.tester() then
			riderFailed(l)
			return
		end
		-- B8 v3: a driver's failed join with room in her COUNTED list and no limit line from the game just now is a dead
		-- sign at once (Net.Channels.joinFailed counts the room); nothing is read from other joins
		if C.joinFailed then C.joinFailed(name)
		elseif not (C.atLimit and C.atLimit()) and C.sign then C.sign(name, "nojoin") end
	end)
end

-- Whether her look holds this name now (Net.Channels: a name that refused her is not left while she asks there).
function Mod.lookingAt(name)
	return S.look ~= nil and lower(S.look.names[S.look.i]) == lower(name)
end

-- Every walk name listed while Wuber is not in use is left (B1: after the K.AFTER s, and the leftovers of a crash or an
-- older version at the first screen). (3.0.0) After a /reload they stay K.AFTER s, as after a close: a name given up in the moment
-- of a /reload was often not to be had again when the window opened. Nothing is joined or sent for it. Returns how many were left.
function Mod.leftovers()
	if not Mod.on() or Mod.inUse() or recent(S.reloadAt, now()) then return 0 end
	local C, n = chan(), 0
	for l in pairs((Mod.listed())) do
		if C.isName and C.isName(l) and not S.pending[l] and not S.leaving[l]
			and not (C.mayLeaveAgain and not C.mayLeaveAgain(l)) then -- (a name the game keeps after a kick: not hammered)
			leave(l, function() W.After(1, function() W.CheckChannel(false) end) end, "wuber-is-not-in-use")
			n = n + 1
		end
	end
	if n > 0 then
		S.stats.leftovers = S.stats.leftovers + n
		say("leftovers", n)
	end
	return n
end

-- One look: leave our names the plan does not hold, join the first one it holds that is missing (W.CHANNEL is Net.Base's).
-- A rider's refused name: left (if still listed), W.CheckChannel then joins it again once its retry wait allows.
function Mod.drop(l)
	if not l or not (Mod.listed())[l] or S.leaving[l] then return end
	leave(l, function() W.After(1, function() W.CheckChannel(false) end) end, "the-game-does-not-let-me-in")
end

function Mod.tick()
	if not Mod.on() then return end
	local C = chan()
	if C.off and C.off() then return end -- (Net.Channels' sync leaves every name of ours)
	if not W.loggedIn or (BaseMod.joinReady and not BaseMod.joinReady()) then return end
	if not Mod.inUse() then
		S.trial = nil -- (3.0.0: a try that Wuber's closing cut short says nothing about that name)
		Mod.leftovers()
		return
	end
	bridgeTick() -- (faction first: her D, or her X, on WuberNet, before the plan may let it go)
	Mod.riderOldTick() -- (the rider's bridge: her one Q there)
	local live = lower(W.CHANNEL)
	if live ~= S.lastLive then
		if S.lastLive then
			S.stats.moves = S.stats.moves + 1
			say("move", S.lastLive .. " -> " .. tostring(live))
			-- (a rider's failed joins were the old name's: her new name is not held to Net.Base's once a minute after two)
			if not Mod.tester() and BaseMod.resetJoinTry then
				W.net.joinFails = 0
				BaseMod.resetJoinTry()
			end
		end
		S.lastLive, S.liveSince = live, now()
	end
	local list, total = Mod.listed()
	for l in pairs(S.inSince) do if not list[l] then S.inSince[l] = nil end end
	for l in pairs(list) do if C.isName and C.isName(l) and not S.inSince[l] then S.inSince[l] = now() end end
	-- (2.9.20: a refused name in the list, also one left over from before a /reload, is noted before the plan can take it for hers)
	if C.refusedSecond then for l in pairs(list) do C.refusedSecond(l) end end
	if not Mod.tester() then asideLapse(); silentName(); savedQuiet(); trialTick() end -- (B13 v4, before the plan reads the voices)
	local plan = Mod.plan()
	-- (3.0.0: she keeps the name before as her second one, keptPlace, and is in the new one: that is where she speaks now. Net.Channels
	-- moves her only when the name before is gone from the list. 4.2.1: the same while drawnOff, or she would ask nobody in the new one)
	if plan[2] and plan[2].role == "next" and plan[2].name:lower() == live and Mod.role() == "rider" and indexOf(plan[1].name) and (refusedAny() or drawnOff()) then
		W.CHANNEL = plan[1].name
		live = lower(W.CHANNEL)
		W.CheckChannel(false)
	end
	local want = {}
	for _, p in ipairs(plan) do want[p.name:lower()] = p end
	-- (the names Net.Channels holds beside the one she speaks on: a doubted name, the control's candidate, the look down's
	-- name: its own business; Mod.holds gives them as a list)
	local held = {}
	if C.holds then
		local ok, names = pcall(C.holds)
		if ok and type(names) == "table" then
			for _, h in ipairs(names) do if type(h) == "string" then held[h:lower()] = true end end
		end
	end
	for l in pairs(list) do
		-- (a driver's W.CHANNEL is Net.Channels' too: during a control it is not the plan's LIVE)
		local keep = want[l] or S.pending[l] or held[l] or (l == live and (Mod.tester() or Mod.role() == "driver"))
		-- (in game 13 Dec 2026: a kicked or banned name stays listed and its leave can do nothing for minutes; it is left
		-- again at most once in its skip time, Net.Channels.mayLeaveAgain; 2.9.20: it keeps its slot meanwhile only for
		-- K.LEFT_LISTED s, and not at all when it refused her: seated)
		-- (mayLeaveAgain counts a try: asked last, only when a leave really goes: not while one of it waits out a fight,
		-- and never the name W.CHANNEL holds while the plan has none)
		if C.isName and C.isName(l) and not keep and not S.leaving[l] and (l ~= live or plan[1])
			and not (C.mayLeaveAgain and not C.mayLeaveAgain(l)) then
			if l ~= live then
				leave(l, nil, Mod.inUse() and "not-in-the-plan-now" or "wuber-is-not-in-use")
			else
				-- (W.CHANNEL is no longer held: leave it; Net.Channels' sync then takes the plan's LIVE)
				leave(l, function() W.After(1, function() W.CheckChannel(true) end) end, "another-name-comes-first-now")
			end
		end
	end
	-- (faction first: an open driver's LIVE comes before anything beside it: while it is missing, Net.Base's join of it
	-- goes now, not at its own next look, and nothing else is joined; at most once in K.JOIN_GAP * 2 s for one name)
	local p1 = plan[1]
	if p1 and (Mod.tester() or retryOk(live)) and p1.name:lower() == live and not list[live] and not S.pending[live] then
		if S.liveKick ~= live or now() - (S.liveKickAt or -1e9) >= K.JOIN_GAP * 2 then
			S.liveKick, S.liveKickAt = live, now()
			if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
			W.CheckChannel(true)
		end
		return
	end
	if now() - S.lastJoin < K.JOIN_GAP then return end
	-- (the one-slot swap: WuberNet is joined only once her faction name is gone from the game's list)
	if S.swapAt and live and not isOld(live) and (S.leaving[live] or (Mod.listed())[live]) then return end
	-- (B2 v4: never a third Wuber name, whoever holds the other two: a name being left still counts until it is gone)
	if seatsTaken(list, total) >= 2 then
		for l in pairs(want) do if list[l] then hide(want[l].name) end end
		return
	end
	for _, p in ipairs(plan) do
		local l = p.name:lower()
		-- (2.9.20: a first name that refused her and could not be left is asked under its old entry: Net.Base before)
		local free = not list[l] or S.look ~= nil and S.look.home and BaseMod.turnedAway(l)
		if l ~= live and free and not S.pending[l] and not S.leaving[l] and (Mod.tester() or retryOk(l)) and not held[l] then
			join(p.name)
			return
		end
	end
	for l in pairs(want) do
		if list[l] then hide(want[l].name) end
	end
end

---------------------------------------------------------------------------
-- Hearing (Net.Inbox) and sending (Net.Transport, Net.Base)
---------------------------------------------------------------------------

-- B9 v3: the last name on which her OWN message came back, written as live / liveAt (server time) in the world's table
-- (WuberDB.chanCycle.worlds[world], which the Helper reads after logout): a note only, nothing starts from it.
local function provenLive(l)
	if W.CHANNEL_CYCLE_ON ~= true or not l or l ~= lower(W.CHANNEL) then return end
	local C = chan()
	local s = C.state and C.state() or nil
	if type(s) ~= "table" or (type(s.dead) == "table" and s.dead[l]) then return end
	s.live, s.liveAt = W.CHANNEL, clock()
end
Mod.provenLive = provenLive

-- The channel of the message Net.Inbox is reading now (Net.ChannelScale: a channel row's life), or nil.
function Mod.lastChan()
	return S.lastChan
end

-- Net.Inbox, for every addon message heard over a channel (not the community's). Returns nil (as always).
function Mod.heard(kind, key, f, chanName, localID)
	local l = nameOf(chanName, localID)
	S.lastChan = l
	if not Mod.on() then return nil end
	local C = chan()
	if not l or not (C.isName and C.isName(l)) then return nil end
	S.msgAt[l], S.deaf[l], S.wasDeaf[l] = now(), nil, nil -- (B13 v4: the name delivered a message)
	W.FindLog.NameHeard(l, key)
	S.gaveAt[l] = now()
	if S.mute then W.Safe("full name", Mod.fullName) end
	if kind == "D" and isOld(l) then S.visitD, S.visited[key] = S.visitD or now(), now() end
	if S.noEcho == l then S.noEcho = nil end
	local live = lower(W.CHANNEL)
	local scale = W.Mod("Net.ChannelScale")
	-- (2.9.11: a D whose field 27 names another name of the walk is a copy, Net.ChannelScale: not in the count here)
	local own = kind == "D" and type(f) == "table" and tostring(f[27]):match("^[1-9]%d?$") or nil
	if scale.noteHeard and not (own and tonumber(own) ~= Mod.placeOf(l)) then scale.noteHeard(l == live, kind, key) end
	if scale.noteThere and Mod.tester() then W.Safe("both names", scale.noteThere, l, kind, key, f) end
	if (kind == "D" or kind == "X") and key then -- (the cold ask: who is open there)
		S.openOn[l] = S.openOn[l] or {}
		S.openOn[l][key] = (kind == "D" and type(f) == "table" and f[7] == "open") and now() or nil
		if kind == "D" then S.otherDAt[l] = now() end
		if S.openOn[l][key] then
			local at = S.openAt[l] or {}
			S.openAt[l], at[#at + 1] = at, { at = now(), key = key }
			while at[1] and now() - at[1].at >= 60 do table.remove(at, 1) end
		end
	end
	if kind == "D" and key then
		-- (a D heard on a channel names that channel; 2.9.11: a copy names the driver's own place for a rider whom that name
		-- gave a message in the last K.DEAF_SEEN s, else also the one it is heard on: a rider the first name gives nothing stays
		-- where the drivers are heard, and nobody else is drawn away from it)
		local at = Mod.placeOf(l)
		local home = own and tonumber(own) ~= at and C.Name and lower(C.Name(tonumber(own))) or nil
		if home and S.msgAt[home] and now() - S.msgAt[home] <= K.DEAF_SEEN and not deafTo(tonumber(own)) then at = tonumber(own) end
		Mod.noteNamed(key, at)
		if l ~= live then S.stats.nextHeard = S.stats.nextHeard + 1 end
		local place = Mod.placeOf(l)
		if place and not Mod.tester() then -- (a rider saves the last name she heard a driver on, apart from a driver's place)
			local s = C.state and C.state() or nil
			if type(s) == "table" then s.heardLive, s.heardAt = C.Name(place), clock() end
		end
	end
	return nil
end

-- Net.Inbox: our own message came back over a channel: her note (B9), B3's X, the echo time.
-- kind (2.9.19): what came back: a copy of her D is told by it.
function Mod.echo(chanName, localID, kind)
	local l = nameOf(chanName, localID)
	Mod.echoOn = l -- (Net.Beacons OwnEcho: the name our own D has just come back on)
	if isOld(l) then S.oldEchoAt = now() return end -- (the bridge's own: no LIVE echo, no note)
	W.FindLog.NameBack(l)
	if chan().isCopy and chan().isCopy(l, kind) then return end -- (2.9.11: a copy's, Net.ChannelScale: it proves nothing about LIVE)
	S.echoAt = now()
	if l then S.echoOf[l], S.noneIn, S.skip[l] = S.echoAt, 0, nil end -- (3.0.0: a name set aside works again, so it is a place again)
	if S.noEcho == l then S.noEcho = nil end
	S.deaf[l or ""], S.wasDeaf[l or ""] = nil, nil
	S.gaveAt[l or ""] = now()
	if S.mute then W.Safe("full name", Mod.fullName) end
	provenLive(l)
	if not Mod.on() then return end
	local scale = W.Mod("Net.ChannelScale")
	if scale.noteHeard and l == lower(W.CHANNEL) then scale.noteHeard(true, "echo", nil) end
	if scale.echoed and l == lower(W.CHANNEL) then W.Safe("second name", scale.echoed) end -- (2.9.11: now my copy may go)
	if S.sentAt and W.ChannelLogOn == true then
		say("echo", tostring(l) .. " " .. string.format("%.1f", now() - S.sentAt))
		S.sentAt = nil
	end
end

-- (2.9.17) Net.Base, after a channel send the game gave back; Net.Transport, after a question that never went.
function Mod.returned(name)
	if not isOld(lower(name)) then S.backAt = now() end
end

-- Net.Base, after every channel send the game took (name: where it went).
function Mod.sent(name, kind)
	if isOld(lower(name)) then S.oldTakenAt = now() return end -- (the bridge's: Net.ChannelSlots' own echo look)
	S.sentAt, S.takenAt = now(), now()
	-- (2.9.19, 4.2.1: only a D is her offer: a "Find clickers" line counted as one would keep the D back that the riders who had just
	-- come wait for)
	if driving() and kind == "D" then
		S.saidAt[lower(name) or ""] = now()
		if S.ownSoon and now() - S.ownSoon <= 5 then S.publicAt[#S.publicAt + 1] = now() end
		S.ownSoon = nil
	end
end

---------------------------------------------------------------------------
-- The cold ask (the never-worse grid, 13 Dec 2026; the maintainer's bar: a cold rider on a working channel lists her
-- first open driver within about 10 s)
---------------------------------------------------------------------------
-- A rider who lists no driver sends ONE channel Q when she is in her name (Net.Beacons onJoined, and the look), with a
-- request id as field 8 (fields 4 to 6 stay empty: 2.6.4 reads them; 2.6.4 drivers answer it with a public D, as always).
-- No answer: once more K.COLD_GAP s later, then nothing for K.COLD_COOL s. A try counts only when W.SendChannel took it and
-- the game did not give it back (coldBack). She listens before the first one (coldHold).
-- A 2.6.5 open driver who hears it answers only when she is among the first K.COLD_TOP (K.COLD_TOP_FEW when she knows
-- fewer than K.COLD_FEW others there) of the drivers she heard open on that name in K.COLD_KNOWN s plus herself, ranked by
-- a hash of the rider's key and theirs: the same few for every listener, never a lottery. One who knows nobody there waits
-- K.COLD_WAIT_MIN..MAX s and ranks again with whom she has heard by then. (2.9.9) Only a driver on her own list counts, open
-- and heard first-hand (coldKnown): one a rider would see too. The answer is a table question's
-- (Net.Beacons turnAnswer: her D, then her table with the id in its fourth field), at most K.COLD_BUDGET in
-- K.COLD_WINDOW s and one per rider in K.COLD_RIDER_GAP s. The rider takes tagged tables from K.COLD_SENDERS drivers within
-- K.COLD_KEEP s of a try (the turn code, under the rules of a turn's answer); the D makes the first listing. (4.2.1) Where few
-- drivers are, each of the others says her own row on the name as well (sayOwn).

local COLD_DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function coldId()
	local out = {}
	for i = 1, 4 do
		local k = math.random(1, #COLD_DIGITS)
		out[i] = COLD_DIGITS:sub(k, k)
	end
	return table.concat(out)
end
-- Her request on the name l: how often she asked (tries), and how often in a row the question came back or never went (back);
-- oldAt: when it went on WuberNet too (Mod.oldVisit).
local function newCold(id, l, t) return { id = id, name = l, sentAt = t, tries = 0, back = 0, senders = {} } end

-- A string's hash (djb2, whole numbers below 2^32: the same on every client).
Mod.coldId = coldId
local function coldHash(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
	return h
end
Mod.coldHash = coldHash -- (tests)

-- Whether she lists any driver (key: that driver).
local function listsAnyone(key)
	local d = type(W.drivers) == "table" and W.drivers or nil
	if key then return d ~= nil and d[key] ~= nil end
	return d ~= nil and next(d) ~= nil
end

-- (2.9.6) Whether she lists somebody, but fewer than K.FEW drivers (4.2.1: or than most) she heard herself (a told row proves nobody).
local function listsFew()
	local n = 0
	for _, d in pairs(type(W.drivers) == "table" and W.drivers or {}) do
		if type(d) == "table" and not d.told then
			n = n + 1
			if n >= K.FEW then return false end
		end
	end
	return listsAnyone()
end

-- A name her cold ask found empty is set aside (stepAside); her next name is joined at once, not after the 10 s join wait.
local function coldStep(l, why)
	if not stepAside(l, why) then return false end
	W.After(1, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
	return true
end

-- (3.0.0) Neither her first question on a name nor the one two seconds later (coldPeek) came back, and that name gave her nothing, while
-- another name of ours gave her something in the same seconds (her question there, or a driver's word): the first one is full. It is a
-- deaf name from now on (deafTo): the word of a driver who still names it does not take her back there, and she stays where the next
-- drivers come. One lost question proves nothing, and neither does quiet with nothing from elsewhere (deafName has those).
local function fullName()
	local m, t = S.mute, now()
	if not m or Mod.tester() or t - m.since > K.SILENT then S.mute = nil return end
	local l = m.name
	if (S.gaveAt[l] or -1e9) >= m.since then S.mute = nil return end
	if not m.twice or (S.takenAt or -1e9) < m.twice or t - m.twice < K.COLD_PEEK then return end
	local other = false
	for o, at in pairs(S.gaveAt) do other = other or o ~= l and at >= m.since and not isOld(o) and Mod.placeOf(o) ~= nil end
	if not other then return end
	S.mute = nil
	S.deaf[l], S.deafName, S.noEcho = t + K.DEAF_FIRST, l, nil
	S.wasDeaf[l] = true
	S.stats.deaf = (S.stats.deaf or 0) + 1
	say("full", l)
	W.After(1, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

Mod.fullName = fullName -- (Mod.heard, Mod.echo)

-- Her cold Q's echo did not come back and nothing at all was heard on that name: with no voice, the name is set aside.
-- (2.9.11) With one, by whisper, it is noted: the name may give her nothing (deafName).
local function coldEcho(c, name, at)
	if S.cold ~= c or not c.name or c.name ~= name then return end
	if c.askedAt ~= at then return end -- (2.9.17: she has asked again since: that question has its own look)
	-- (the look's question on the next name, coldPeek, may be back by now: only what came on her own name counts)
	if (S.gaveAt[name] or -1e9) >= at or (S.echoAt or -1e9) >= at and c.sentAt == at or (S.takenAt or -1e9) < at then return end
	local heard = S.msgAt[c.name]
	if heard and heard >= (S.inSince[c.name] or c.sentAt) then return end
	S.noEcho = c.name
	W.FindLog.NameSilent(c.name, "question")
	S.mute = { name = c.name, since = at, twice = c.twice }
	W.Safe("full name", fullName)
	if listsAnyone() then return end
	Mod.silentAt = now() -- (Net.ChannelSpread: her own message did not come back)
	coldStep(c.name, "silent")
end

-- Starts a look ahead (K.LOOK_WAIT): the names after her own, held one at a time as her second (Mod.plan).
local function lookStart(c)
	local t = now()
	if S.look or (S.lookedAt and t - S.lookedAt < K.LOOK_REST) then return end
	local C, names = chan(), {}
	local i = Mod.placeOf(c.name)
	while i and i < K.PLACE_MAX and #names < K.STEP_MAX do
		i = i + 1
		local n = C.Name and C.Name(i)
		if not n then break end
		if (not C.usable or C.usable(n)) and not setAside(i) then names[#names + 1] = n end
	end
	if #names == 0 then return end
	S.look, S.lookedAt = { cold = c, names = names, i = 1, at = t }, t
	S.stats.looks = S.stats.looks + 1
	say("look", c.name)
	Mod.tick()
end

-- (3.0.0) A full name takes her in and gives her nothing, not even her own words, and only that silence tells her. Her own words are
-- back within a second as a rule, so she does not sit out K.COLD_ECHO first: she holds the next name too and asks there. Her name is
-- not set aside for it (coldEcho does that), so words that were only late cost one question. The second seat may be another's for these
-- seconds, the first name's (lookHome) or WuberNet's (Mod.oldVisit): the look waits for it, her second question on her own name does not.
-- A visit that has not begun waits for this look: a name that gives her nothing costs her every driver, not only the older ones.
local function coldPeek(c)
	local t, taken = now(), S.takenAt or -1e9
	if S.cold ~= c or not c.name or lower(W.CHANNEL) ~= c.name or listsAnyone() or taken < c.sentAt or (S.echoAt or -1e9) >= c.sentAt then return end
	if (S.msgAt[c.name] or -1e9) >= (S.inSince[c.name] or c.sentAt) or Mod.riderFree() < 2 then return end
	if not c.twice then
		Mod.deafAsk(c.name) -- (one message may be lost: the same question there once more, fullName)
		if S.deafAskAt == t then c.twice = t end
	end
	if S.visitAt or S.trial or S.look and S.look.home then
		if t - c.firstAt < K.SILENT then S.peekAt = t W.After(1, function() W.Safe("cold peek", coldPeek, c) end) end
		return
	end
	lookStart(c)
	if S.look then S.look.peek, S.look.since = c.name, c.sentAt end
end

-- (2.9.6) The look round (K.FEW), from the first name on. An open driver holds two names in a row (her own and the next), so
-- every second name is enough. Never on a ride, nor with room for one Wuber name only.
local ROUND = { 1 }
for i = 2, K.ROUND_PLACES, 2 do ROUND[#ROUND + 1] = i end
local function lookRound()
	local t, here = now(), lower(W.CHANNEL)
	if S.look or S.trial or S.visitAt or (S.roundAt and t - S.roundAt < K.ROUND_REST) or Mod.tester() or Mod.role() ~= "rider" then return end
	if not here or not (W.OnNetwork and W.OnNetwork()) or silenced() or S.leaving[here] or not planned(here) then return end
	if not S.inSince[here] or t - S.inSince[here] < K.FEW_WAIT or not listsFew() or keepsHeard() then return end
	if W.RideActive and W.RideActive() or Mod.riderFree() < 2 or W.Mod("Net.Discovery").mapOnly() then return end -- (3.0.0: nor for the world map alone)
	local C, names = chan(), {}
	for _, i in ipairs(ROUND) do
		local n = C.Name and C.Name(i)
		local l = n and n:lower()
		-- (2.9.17: a name that refused her too, once it is due: her question coming back there is what ends the refusal)
		local open = (not C.usable or C.usable(n)) and not setAside(i) or C.lookDue ~= nil and C.lookDue(n)
		-- (2.9.20: not the first name, lookHome asks that one)
		if l and i > 1 and l ~= here and open and t - (S.askedOn[l] or -1e9) >= K.ROUND_ASKED then
			names[#names + 1] = n
			if #names >= K.STEP_MAX then break end
		end
	end
	S.roundAt = t
	if #names == 0 then return end
	-- (2.9.17: heard the drivers before she had to ask: on her own name first, or those there take her for a rider of the other
	-- name, Net.ChannelScale noteThere, and say their D on that one too)
	local scale = W.Mod("Net.ChannelScale")
	if t - (S.askedOn[here] or -1e9) >= (scale.K and scale.K.ASKED_LIVE or 660) then table.insert(names, 1, W.CHANNEL) end
	local c = S.cold
	if not c or c.name ~= here then c = newCold(coldId(), here, t) end
	S.cold = c
	S.look = { cold = c, names = names, i = 1, at = t, few = true }
	S.stats.looks = S.stats.looks + 1
	say("look_round", here)
	Mod.tick()
end

-- (2.9.20) Full in the evening, the first name refuses a rider, and lets the next one in a minute later; most drivers speak there.
-- On another name (her saved one, or since it refused her) she asks it from her second seat, so nothing she has is given up:
-- when the window opens, and K.HOME_AGAIN s after each refusal. Never on a ride, nor with room for one Wuber name only: a name that
-- refuses her can stay in the game's list, and with it the place.
local function homeWait() return K.HOME_AGAIN[math.max(1, math.min(S.homeN, #K.HOME_AGAIN))] * (1 + (math.random() * 2 - 1) / 3) end
function homeDue(t)
	local inIt, n, l = Mod.inFirst()
	local C, here = chan(), lower(W.CHANNEL)
	if inIt then S.homeIn = t end
	if not l or not uiShown() or Mod.tester() or Mod.role() ~= "rider" or here == l or inIt then
		S.homeAt, S.homeN = nil, 0
		return nil
	end
	-- (3.0.0: a refusal that came since then counts from its own moment, whatever asked the name: before, she asked again K.HOME_ASKED s on)
	local no, last = C.refuses ~= nil and C.refuses(n), BaseMod.joinedAt(n)
	if not S.homeAt or no and S.homeN == 0 then
		S.homeN = no and 1 or 0
		S.homeAt = math.max(t, no and last and last + homeWait() or (S.homeIn or -1e9) + K.HOME_ASKED)
	end
	-- (locked, or silent: the ladder's; one she set aside for another reason than a refusal, or that never answered, waits too)
	local asked = last or -1e9
	if t < S.homeAt or t - asked < K.HOME_AGAIN[1] * 2 / 3 or not no and (C.usable and not C.usable(n) or (S.skip[l] or -1e9) > t) or (S.deaf[l] or -1e9) > t then return nil end
	if W.RideActive and W.RideActive() or Mod.riderFree() < 2 or silenced() or keepsHeard() then return nil end
	return n
end
local function lookHome()
	local t, here = now(), lower(W.CHANNEL)
	local n = homeDue(t)
	if not n or S.look or S.trial or S.visitAt or W.InCombat() or not (W.OnNetwork and W.OnNetwork()) or S.leaving[here] or not planned(here) then return end
	for l in pairs((Mod.listed())) do -- (the name of the look before this one is left first: never three at once)
		if l ~= here and chan().isName(l) and seated(l) and not planned(l) then return end
	end
	S.look = { names = { n }, i = 1, at = t, home = true }
	S.retry[n:lower()] = nil -- (the waits after a refusal are this one's)
	S.homeN = S.homeN + 1
	S.homeAt = t + homeWait()
	S.stats.looks = S.stats.looks + 1
	say("look_home", S.homeN)
	Mod.tick()
end

-- One second of a look ahead (Mod.quick): her one cold Q on the name she holds for it, then the next name. It ends when she
-- lists a driver (the driver's D names her place: the plan takes her there) or has looked at every name.
function Mod.lookTick()
	local L = S.look
	if not L then return end
	local t = now()
	-- (3.0.0: a look because her name gave her nothing goes on to its first answer, also when a whisper has listed somebody)
	local peek = L.peek and L.i == 1 and (S.gaveAt[L.peek] or -1e9) < L.since and (S.gaveAt[L.names[1]:lower()] or -1e9) < L.since
	if not L.home and (S.cold ~= L.cold or listsAnyone() and not (L.few and listsFew()) and not peek) or Mod.role() ~= "rider" or not recent(S.uiAt, t) or silenced()
		or Mod.riderFree() < 2 then
		S.look = nil
		return Mod.tick()
	end
	local name = L.names[L.i]
	local l = name:lower()
	if L.home and not L.asked then -- (her own question's id, once it has gone; a new one when she lists somebody already)
		L.cold = S.cold and S.cold.name == lower(W.CHANNEL) and S.cold.tries > 0 and S.cold or nil
		if not L.cold and (listsAnyone() or t - L.at >= K.LOOK_WAIT) then L.cold = newCold(coldId(), lower(W.CHANNEL), t) S.cold = L.cold end
	end
	if not L.asked and L.cold and indexOf(name) and not S.leaving[l] and not (S.pending[l] and not ((L.home or L.peek) and BaseMod.answered(name))) then
		local B = W.Mod("Net.Beacons")
		if type(B.qArgs) == "function" and type(W.SendChannelOn) == "function" then
			local args = B.qArgs("")
			for i = #args + 1, 7 do args[i] = "" end
			args[8] = L.cold.id
			if W.SendChannelOn(name, "Q", unpack(args, 1, math.max(8, #args))) then
				-- (her open request's newest try: a tagged table is taken for K.COLD_KEEP s from now)
				L.asked, L.cold.sentAt, S.askedOn[l] = t, t, t
				S.stats.lookAsks = S.stats.lookAsks + 1
				say("look_ask", l)
				-- (and the drivers she knows, by whisper, as a cold ask's first try on a name does: a 2.6.4 driver answers
				-- only that where WuberNet is locked; the never-worse grid's password cell)
				W.Safe("cold whispers", function() Mod.coldWhispers() end)
			end
		end
	elseif (L.asked and t - L.asked >= K.LOOK_WAIT) or t - L.at >= K.LOOK_MAX or BaseMod.turnedAway(name) and (BaseMod.joinedAt(name) or -1e9) >= L.at then
		if BaseMod.turnedAway(name) then
			chan().refusedSecond(name)
			if L.home then S.lastJoin = -1e9 end -- (2.9.20: a no costs nothing, the seat is free for WuberNet at once)
		end
		L.i, L.at, L.asked = L.i + 1, t, nil
		if not L.names[L.i] then S.look = nil end
	end
	Mod.tick()
end

-- (14 Dec, drivers kicked off places 1 and 2: they lock-skip both and settle further on, while a new rider with no voice
-- sat on place 1 for good, as her own Q comes back there) Her last try came back, K.COLD_NOD s ago, and she still lists
-- nobody: no driver answered either try (K.COLD_GAP + K.COLD_NOD s since the first, longer than any answer's wait).
-- That is also every quiet realm, where the next driver comes online on the first name: on it (her fallback, or place 1)
-- she stays, and looks ahead from her second slot (lookStart). On a later name the Helper or a saved place gave her, the
-- name is set aside as a silent one, and she goes back.
-- Never with room for one Wuber name only (Mod.oneSlotSwap's). A try still in the send queue, or taken but not yet back,
-- and her Q on WuberNet (Mod.riderOldTick) are waited for, one not yet sent too (K.COLD_NOD s at a time, K.NOD_LOOKS
-- times at most; a Q on WuberNet still not sent and answered then holds her no longer).
local function coldNod(c, n)
	if S.cold ~= c or not c.name or listsAnyone() then return end
	if Mod.riderFree() < 2 then return end -- (room for one Wuber name only: the one-slot swap decides that slot)
	local back, t = S.echoAt or -1e9, now()
	n = (n or 0) + 1
	local function again(s) if n <= K.NOD_LOOKS then W.After(s, function() coldNod(c, n) end) end end
	if back < c.sentAt then
		local taken = S.takenAt or -1e9
		if taken < c.sentAt or t - taken < K.COLD_ECHO then again(K.COLD_NOD) end
		return
	end
	if t - back < K.COLD_NOD then return again(K.COLD_NOD - (t - back)) end
	-- (her WuberNet look first, where 2.6.4 drivers answer: she walks on only once her Q there had its answer time, or
	-- WuberNet is no use to her)
	local C = chan()
	local oldUsable = W.CHANNEL_OLD_ON and not (C.off and C.off()) and (not C.usable or C.usable(oldName()) == true)
	if not W.CHANNEL_OLD_ON then -- (2.9.20: the same for her one question there, if she is one who asks it: Mod.oldVisit)
		local on, soon = Mod.oldVisit()
		if (on or soon) and n <= K.NOD_LOOKS then return again(K.COLD_NOD) end
	end
	-- (rOldQIn: nil until a Q went, and again when the game did not take it)
	if oldUsable and n <= K.NOD_LOOKS and not (S.rOldQIn and t - S.rOldQAt >= K.OLD_ECHO) then return again(K.COLD_NOD) end
	local from = S.placeFrom
	if from == "fallback" or home(c.name) then
		-- (a saved place 1 from an earlier session too: she stays on it, M11, and looks ahead as a new rider does, so drivers
		-- kicked off it are found)
		return lookStart(c)
	end
	coldStep(c.name, "nod")
end
Mod.coldNod = coldNod -- (tests)

-- (2.9.17) Whether her last question came back or never went: nobody heard it, so it is no try.
local function coldBack(c)
	return c ~= nil and (S.backAt or -1e9) >= c.sentAt and (S.takenAt or -1e9) < c.sentAt
end

-- (2.9.17) Whether another rider asked on the name l at that time or later (noteCame).
local function othersAsked(l, from)
	for _, e in ipairs(S.public[l] and S.public[l].came or {}) do if e.at >= from then return true end end
	return false
end
-- (3.0.0, Net.Discovery) Whether another rider was heard asking on the name I am in, at that time or later.
function Mod.ridersAsk(from)
	local here = lower(W.CHANNEL)
	return here ~= nil and othersAsked(here, from)
end
-- Whether she has asked often enough for now.
local function coldRests(c, t)
	if not c or c.tries < K.COLD_TRIES then return false end
	if c.crowd and c.firstAt then return t - c.firstAt < K.COLD_CROWD end -- (sentAt goes on with the look ahead's questions)
	return t - math.max(c.sentAt, c.oldAt or -1e9) < K.COLD_COOL
end
-- (2.9.17) How long her first question on the name l still waits (0: it goes now). Who comes with a crowd hears the others ask
-- and the drivers answer on the name: that serves her too, and the drivers' few whispers are left for those nothing reached.
local function coldHold(l, t)
	local h = S.hold
	if not h or h.name ~= l or t - h.seen > K.COLD_GAP then
		h = { name = l, at = math.max(t - K.COLD_LISTEN, math.min(t, S.inSince[l] or t)) } -- (3.0.0: a name she looked ahead on: she has listened there)
		S.hold = h
	end
	h.seen = t
	return math.max(0, h.at + (othersAsked(l, h.at - 0.5) and K.COLD_HOLD or K.COLD_LISTEN) - t)
end
local function coldHeld(l, t)
	local wait = coldHold(l, t)
	if wait <= 0.05 then return false end
	local h = S.hold
	if not h.told then -- (the drivers she knows are asked by whisper at once: one who answers now makes the question needless)
		h.told = true
		W.Safe("cold whispers", function() Mod.coldWhispers() end)
	end
	if not h.due then
		h.due = true
		W.After(math.min(wait, 1), function()
			h.due = nil
			if S.hold == h then W.Safe("cold ask", Mod.coldAsk) end
		end)
	end
	return true
end

-- (3.0.0) Whether she has not asked on this name since her window opened (nor in the time the drivers there count a question,
-- Net.ChannelScale) and heard fewer than K.FEW drivers herself: one driver's word just before her first question is no answer to
-- it, and with room for one Wuber name nothing else asks for the others. One question, no second try; never on a ride. While
-- others are heard asking there the drivers' answers to them serve her too: then only after K.FEW_WAIT s in the name.
-- (4.2.1: on the first name also when many drivers were heard, but their word takes her away from it: drawnOff)
local function firstFew(l, t)
	local scale = W.Mod("Net.ChannelScale")
	local asked = S.askedOn[l or ""] or -1e9
	return l ~= nil and asked < (S.openedAt or -1e9) and t - asked >= (scale.K and scale.K.ASKED_LIVE or 660)
		and (listsFew() or Mod.placeOf(l) == 1 and drawnOff())
		and not (W.RideActive and W.RideActive()) and (t - (S.inSince[l] or t) >= K.FEW_WAIT or not othersAsked(l, t - K.PUBLIC_NEAR))
end

-- The rider's cold Q (joined: the game has just let her in, so one that came back before goes at once). Returns whether one went.
function Mod.coldAsk(joined)
	if not Mod.on() or Mod.tester() or Mod.role() ~= "rider" then return false end
	local D = W.Mod("Net.Discovery")
	if D.mapOnly() and not D.mapAsks() then return false end -- (3.0.0: the world map listens first)
	if not recent(S.uiAt, now()) then return false end -- (a courier with her window shut is not looking for a ride)
	if not (W.OnNetwork and W.OnNetwork()) or silenced() then return false end
	-- (only on the name her plan holds: never on one she is leaving, whose echo would also clear its leave tries)
	local here = lower(W.CHANNEL)
	if listsAnyone() and not firstFew(here, now()) then return false end
	if not here or S.leaving[here] or not planned(here) then return false end
	local t, c = now(), S.cold
	-- (a cold request belongs to its name: one moved off a silent name, by savedQuiet or her cold echo, asks afresh on the
	-- new name, not after the old name's K.COLD_COOL wait)
	if c and c.name ~= here then S.coldWas, c = c, nil end -- (3.0.0: a look may have asked here a moment ago with the old id: coldMatch)
	local back = coldBack(c)
	if back then
		if not joined and t - c.sentAt < math.min(K.COLD_BACK * 2 ^ c.back, K.COLD_BACK_MAX) then return false end
	elseif c and c.tries >= K.COLD_TRIES then
		if coldRests(c, t) then return false end
		c = nil
	end
	if c and not back and t - c.sentAt < K.COLD_GAP then return false end
	if not c and coldHeld(here, t) then return false end
	local B = W.Mod("Net.Beacons")
	if type(B.qArgs) ~= "function" then return false end
	local args = B.qArgs("")
	for i = #args + 1, 7 do args[i] = "" end
	local id = c and c.id or coldId()
	-- (2.9.17: her second try carries a "2" behind the id. For a driver before 2.9.17 that is no id: it says its D on the name, the
	-- old answer, instead of nothing because it has seen the first)
	args[8] = c and c.tries - (back and 1 or 0) > 0 and id .. "2" or id
	S.coldSending = true
	local ok, sent = pcall(W.SendChannel, "Q", unpack(args, 1, math.max(8, #args)))
	S.coldSending = false
	if not (ok and sent) then return false end -- (not sent: no wait starts)
	c = c or newCold(id, here, t)
	if back then c.tries, c.back = c.tries - 1, c.back + 1 end
	c.tries, c.sentAt, c.name = c.tries + 1, t, lower(W.CHANNEL)
	c.askedAt, c.firstAt = t, c.firstAt or t
	c.crowd = c.crowd or othersAsked(c.name, t - K.PUBLIC_NEAR)
	S.cold, S.askedOn[c.name] = c, t
	S.stats.coldAsks = S.stats.coldAsks + 1
	say("cold_ask", c.tries .. " " .. tostring(c.name))
	if c.tries == 1 then W.Safe("cold whispers", function() Mod.coldWhispers() end) end
	if c.tries == 1 then W.After(K.COLD_PEEK, function() W.Safe("cold peek", coldPeek, c) end) end
	local asked = c.name
	W.After(K.COLD_ECHO, function() coldEcho(c, asked, t) end)
	if c.tries >= K.COLD_TRIES then W.After(K.COLD_NOD, function() coldNod(c) end) end
	if c.tries < K.COLD_TRIES then
		W.After(K.COLD_GAP, function()
			if S.cold == c then W.Safe("cold ask", Mod.coldAsk) end
		end)
	end
	return true
end

-- Tests: an open cold request with this id, as if its first try had just gone.
function Mod.coldSet(id)
	S.cold = newCold(id, lower(W.CHANNEL), now())
	S.cold.tries = 1
end

-- The turn code asks: whether a table tagged with id from driver key belongs to her open cold request (it then counts that
-- driver among its K.COLD_SENDERS).
function Mod.coldMatch(key, id)
	local c = S.cold
	if c and c.id ~= id and S.coldWas and S.coldWas.id == id then c = S.coldWas end
	if type(key) ~= "string" or not c or c.id ~= id or now() - math.max(c.sentAt, c.oldAt or -1e9) > K.COLD_KEEP then return false end
	if c.senders[key] then return true end
	local n = 0
	for _ in pairs(c.senders) do n = n + 1 end
	if n >= K.COLD_SENDERS then return false end
	c.senders[key] = true
	S.stats.coldTaken = S.stats.coldTaken + 1
	return true
end

function Mod.coldGiven(t) -- (how many cold answers in the last K.COLD_WINDOW s, and their times)
	local keep = {}
	for _, at in ipairs(S.coldAnswers) do if t - at < K.COLD_WINDOW then keep[#keep + 1] = at end end
	S.coldAnswers = keep
	return #keep, keep
end
-- The other drivers she knows (below).
local coldKnown

-- (faction first; 2.9.17) A question on the name l that no whisper answers: the asked drivers have given their K.COLD_BUDGET, or
-- the rider asks again. A D there serves everybody who asked before it, so ONE driver says it, soon; the others hear it and are
-- silent. More come only for riders who asked after it, K.PUBLIC_GAP s apart. (Before, each driver out of answers said one
-- at once and none for a minute: when many riders came, all of them spoke in the same second, and who asked after it waited
-- three minutes.) 2.9.18: on a loud name too (Net.ChannelScale's K.T a minute), at the longer gap: the drivers' own lines
-- make it loud (questions are not counted), and one D serves every rider who waits. Only the rush's round is left out there.
local function publicOf(l)
	local P = S.public[l]
	if not P then P = { asked = -1e9, crowd = -1e9, came = {} } S.public[l] = P end
	return P
end
local function publicDue(l, wait)
	local P = publicOf(l)
	if P.due then return end
	P.due = true
	W.After(wait, function()
		P.due = nil
		if S.public[l] == P then W.Safe("public answer", Mod.publicLook, l) end
	end)
end
local function publicGiven(t)
	local keep = {}
	for _, at in ipairs(S.publicAt) do if t - at < K.COLD_WINDOW then keep[#keep + 1] = at end end
	S.publicAt = keep
	return #keep
end
local function coldPublic(l)
	local t = now()
	publicOf(l).asked = t
	publicDue(l, K.PUBLIC_MIN + math.random() * K.PUBLIC_SPREAD + (publicGiven(t) > 0 and K.PUBLIC_AGAIN or 0))
end
-- Every new question on l, whoever answers it: many in a few seconds are a crowd.
local function noteCame(l, key)
	local P, t, keep, n = publicOf(l), now(), { { at = now(), key = key } }, 1
	for _, e in ipairs(P.came) do
		if e.key ~= key and t - e.at < K.PUBLIC_NEAR then n = n + 1 keep[n] = e end
	end
	P.came = keep
	if n >= K.PUBLIC_CROWD and driving() then
		P.crowd = t
		publicDue(l, K.PUBLIC_REST + math.random() * K.PUBLIC_OVER)
	end
end
function Mod.publicLook(l)
	local P, t = publicOf(l), now()
	local since = math.max(P.asked, P.crowd)
	if not driving() or l ~= lower(W.CHANNEL) or t - since > K.PUBLIC_KEEP then return end
	-- (the last D there of a driver riders can list, or mine; how many in the last minute, and since the last of these riders came)
	local mine, n, after, known = S.saidAt[l] or -1e9, 0, 0, {}
	local last = mine
	local B, scale, C = W.Mod("Net.Beacons"), W.Mod("Net.ChannelScale"), chan()
	local loud = scale.rate and scale.K and scale.rate() >= scale.K.T
	for _, k in ipairs(coldKnown(l)) do known[k] = true end
	for _, e in ipairs(S.openAt[l] or {}) do
		if t - e.at < 60 then
			n = n + 1
			if e.at >= since then after = after + 1 end
			if known[e.key] then last = math.max(last, e.at) end
		end
	end
	if last >= P.asked then -- (everybody whom no whisper answers has heard one: mine once they have all come, for the whole list)
		local came = 0
		for _, e in ipairs(P.came) do if since - e.at < K.PUBLIC_NEAR then came = came + 1 end end
		if mine >= since or after >= K.PUBLIC_ALL or came < 2 or loud or publicGiven(t) >= K.PUBLIC_ROUNDS then return end -- (one rider alone gets the list by whisper from that driver)
		if P.rest ~= since then
			P.rest = since
			return publicDue(l, math.max(0, since + K.PUBLIC_REST - t) + math.random() * K.PUBLIC_OVER)
		end
	else
		local gap = K.PUBLIC_GAP * ((loud or n >= K.PUBLIC_BUSY) and 2 or 1)
		if t - last < gap then return publicDue(l, last + gap - t + math.random() * K.PUBLIC_SPREAD) end
	end
	if publicGiven(t) >= K.PUBLIC_MAX or C.room and not C.room() then return end
	local b = B.beaconFor and B.beaconArgs and B.beaconFor(nil)
	if b and W.SendChannel("D", B.beaconArgs(b, "")) then
		S.publicAt[#S.publicAt + 1] = t
		S.stats.coldPublic = (S.stats.coldPublic or 0) + 1
		say("cold_public", l)
	end
end

-- (4.2.1) A question on my name that leaves me silent (the few others answer it, or I have no whisper left): my own row goes on the
-- name as well, K.OWN_MIN s later or a little more, so that a rider finds every open driver there. One row serves all who asked before
-- it, so there is one in K.OWN_GAP s at most; a question that comes sooner waits for the end of that time and is not forgotten. It is my
-- "still here" brought forward (Net.Beacons dSoon: every rule for those holds), and it counts among my K.PUBLIC_MAX answers a minute
-- there: two of my six messages stay free for my own changes. Not while I can take nobody, nor with K.OWN_FEW others or more there.
local function ownRest(l, t) -- (s until my next one may go)
	local rest = (S.saidAt[l] or -1e9) + K.OWN_GAP - t
	if publicGiven(t) >= K.PUBLIC_MAX then rest = math.max(rest, S.publicAt[#S.publicAt - K.PUBLIC_MAX + 1] + K.COLD_WINDOW - t) end
	return math.max(0, rest)
end
local function othersThere(l) -- (only rows that name a version: those are asked again, and go when nobody is there)
	local n = 0
	for _, k in ipairs(coldKnown(l)) do
		local d = W.drivers[k] or W.hiddenDrivers and W.hiddenDrivers[k]
		if d and d.ver and W.VerAtLeast(d.ver, "2.6.5") then n = n + 1 end
	end
	return n
end
local function sayOwn(l, again)
	if l ~= lower(W.CHANNEL) or othersThere(l) >= K.OWN_FEW then return end
	local t = now()
	if not again then S.ownAsked = t end
	if S.ownDue then return end
	S.ownDue = true
	W.After(math.max(again and 0 or K.OWN_MIN, ownRest(l, t)) + math.random() * K.OWN_SPREAD, function()
		S.ownDue = nil
		t = now()
		if l ~= lower(W.CHANNEL) or (S.saidAt[l] or -1e9) >= S.ownAsked then return end -- (said since: all who asked have it)
		local B = W.Mod("Net.Beacons")
		local b = B.beaconFor(nil)
		if not b or b.state ~= "open" then return end -- (nobody can ride with me now)
		if ownRest(l, t) > 0 then return sayOwn(l, true) end
		S.ownSoon = t
		S.stats.coldOwn = (S.stats.coldOwn or 0) + 1
		say("cold_own", l)
		B.dSoon()
	end)
end

-- One cold answer (within her budget): the rider is owed a table question's answer, tagged with her id. l: the name she asked on.
local function coldAnswer(addr, key, id, ver, l)
	local t = now()
	if not driving() then return false end
	local n, keep = Mod.coldGiven(t)
	if n >= K.COLD_BUDGET then
		S.stats.coldSkipped = S.stats.coldSkipped + 1
		coldPublic(l)
		sayOwn(l)
		return false
	end
	local B = W.Mod("Net.Beacons")
	if type(B.heardWhisperPing) ~= "function" then return false end
	keep[#keep + 1] = t
	S.coldRider[key] = t
	S.stats.coldAnswers = S.stats.coldAnswers + 1
	say("cold_answer", id)
	B.heardWhisperPing(addr, key, nil, { "", "", "", "", "l", "", ver, cold = id })
	return true
end

-- (2.9.9) The other drivers she knows to be open on the name l now: heard open there in K.COLD_KNOWN s, and on her list (or
-- hidden from it) as open from their own word. What the list did not take (no fare, another faction or realm type) is nobody
-- a rider finds, so it answers for nobody.
function coldKnown(l, rider)
	local t, me, on, known = now(), myKey(), S.openOn[l] or {}, {}
	for k, at in pairs(on) do
		if t - at > K.COLD_KNOWN then on[k] = nil
		elseif k ~= me and k ~= rider then
			local d = type(W.drivers) == "table" and W.drivers[k] or type(W.hiddenDrivers) == "table" and W.hiddenDrivers[k] or nil
			if type(d) == "table" and d.state == "open" and not d.told then known[#known + 1] = k end
		end
	end
	return known
end

-- Whether she is among the few who answer this rider, by the hash over the drivers in known and herself.
local function coldTurn(known, rider)
	local me = myKey()
	local top = #known < K.COLD_FEW and K.COLD_TOP_FEW or K.COLD_TOP
	known[#known + 1] = me
	local h = {}
	for _, k in ipairs(known) do h[k] = coldHash(rider .. "|" .. k) end
	table.sort(known, function(a, b)
		if h[a] ~= h[b] then return h[a] < h[b] end
		return a < b
	end)
	for i = 1, math.min(top, #known) do
		if known[i] == me then return true end
	end
	return false
end

-- (Net.Call) Whether I am among the few by the same measure, of the drivers on the name l; and those of them I know to be open there.
function Mod.few(l, rider) return coldTurn(coldKnown(l, rider), rider) end
Mod.openThere = coldKnown

-- Net.Inbox, a Q heard on a channel of ours: true when it is a cold ask (a version and a request id) that this handles,
-- so the old public answer is not given; false for any other Q (an older rider's: answered the old way).
function Mod.coldHeard(addr, key, f, chanName, localID, late)
	if not Mod.on() or type(f) ~= "table" or type(key) ~= "string" then return false end
	local id = type(f[8]) == "string" and f[8]:match("^(%w%w%w%w)2?$") or nil
	local ver = type(f[7]) == "string" and W.Clean(f[7], 12) or ""
	if not id or ver == "" then return false end
	local t, me = now(), myKey()
	if key == me or select(2, W.Mod("Net.Beacons").claimType(f[9])) then return true end -- (3.0.0: of another realm type: no whisper gets there)
	local l = nameOf(chanName, localID) or lower(W.CHANNEL) or ""
	if not driving() then
		noteCame(l, key) -- (coldHold)
		return true
	end
	for k, at in pairs(S.coldSeen) do
		if t - at > K.COLD_COOL then S.coldSeen[k] = nil end
	end
	local seen = key .. "|" .. id
	if S.coldSeen[seen] then
		-- (2.9.17: her second try: nobody's answer reached her)
		if t - S.coldSeen[seen] >= K.COLD_GAP / 2 then coldPublic(l) end
		return true
	end
	S.coldSeen[seen] = t
	if not late then noteCame(l, key) end
	local last = S.coldRider[key]
	if last and t - last < K.COLD_RIDER_GAP then
		S.stats.coldSkipped = S.stats.coldSkipped + 1
		-- (14 Dec 2026) a rider who asks again inside the gap still lists nobody (she lost the answer, or started afresh):
		-- this Q is looked at again once the gap ends, not dropped, or her next ask is K.COLD_COOL s away. One per rider.
		if not S.coldLater[key] then
			local later = { seen = seen }
			S.coldLater[key] = later
			W.After(last + K.COLD_RIDER_GAP - t, function()
				if S.coldLater[key] ~= later then return end -- (a reset since)
				S.coldLater[key] = nil
				S.coldSeen[seen] = nil
				W.Safe("cold heard", Mod.coldHeard, addr, key, f, chanName, localID, true)
			end)
		end
		return true
	end
	local known = coldKnown(l, key)
	if #known == 0 and late then -- (she has waited the gap already: no second wait)
		W.Safe("cold answer", coldAnswer, addr, key, id, ver, l)
		return true
	end
	if #known == 0 then
		W.After(K.COLD_WAIT_MIN + math.random() * (K.COLD_WAIT_MAX - K.COLD_WAIT_MIN), function()
			if not coldTurn(coldKnown(l, key), key) then
				S.stats.coldSkipped = S.stats.coldSkipped + 1
				sayOwn(l)
				return
			end
			W.Safe("cold answer", coldAnswer, addr, key, id, ver, l)
		end)
		return true
	end
	if coldTurn(known, key) then coldAnswer(addr, key, id, ver, l) else sayOwn(l) end
	return true
end

---------------------------------------------------------------------------
-- The rider's bridge (14 Dec 2026, Claude's pick of options b and c on the faction-first grid: with 2.6.4 drivers a
-- 2.6.5 rider found nobody, as she never joined WuberNet)
---------------------------------------------------------------------------

-- Her one look a session: while her saved world says a 2.6.4 client was heard in the last K.OLD_DAYS, or she never looked.
local function lookDue()
	if S.looked then return false end
	return oldLookDue(worldState())
end

-- Why a rider wants WuberNet now: "old" (a 2.6.4 client heard in K.OLD_KEEP s), "nobody" (she lists no driver
-- K.RIDER_OLD_WAIT s after her faction name was joined), "look" (her one look a session, K.OLD_LOOK s), or nil.
local function riderOldWant(t)
	if S.oldAt and t - S.oldAt <= K.OLD_KEEP then return "old" end
	local here = lower(W.CHANNEL)
	local since = here and S.inSince[here]
	if since and not isOld(here) and indexOf(W.CHANNEL) then
		if not listsAnyone() and t - since >= K.RIDER_OLD_WAIT then return "nobody" end
		if lookDue() then
			S.looked, S.lookFrom = true, t
			local ws = worldState()
			if type(ws) == "table" then ws.oldLookAt = clock() end
			S.stats.oldLooks = S.stats.oldLooks + 1
			say("old_look", here)
		end
	end
	if S.lookFrom and t - S.lookFrom < K.OLD_LOOK then return "look" end
	return nil
end

-- Whether every driver on WuberNet has answered her question there: not when they had just answered somebody else's (K.OLD_ANSWER_GAP).
local function visitAnswered()
	return S.visitD ~= nil and S.visitD - S.rOldQAt <= K.AWAY_ANSWER
end

-- (2.9.21) Whether this rider's own name gives too little: nobody at all; with room for one Wuber name also fewer than K.FEW drivers she
-- heard herself, as one of them kept her from all who speak on the first name and WuberNet only. (With two places she asks there anyway.)
-- A visit that began with nobody listed ends with the first driver, as before (S.visitFew). Few drivers are no reason while a ride is asked
-- for or on: her own name is left for the visit, and a fight that begins meanwhile keeps her off it.
local function lacksDrivers()
	local ride = W.RideActive ~= nil and W.RideActive()
	if S.visitAt and S.visitFew and ride then return false end -- (also when the last of them went off her list meanwhile)
	if not listsAnyone() then return true end
	return (not S.visitAt or S.visitFew) and Mod.riderFree() < 2 and not ride and listsFew()
end

-- (2.9.20) Whether this rider is on WuberNet now for her one question. Only one whom the faction's first name gives nothing
-- (she is on another name, or it refuses her, or her question did not come back there), whose window is open, who has listed
-- nobody (lacksDrivers) for K.RIDER_OLD_WAIT s and whose question on her present name had K.SWAP_NOD s for an answer. The visit ends with the first
-- driver she lists, K.VISIT_STAY s after her question (visitPlain asks again meanwhile), or after K.VISIT_MAX s; WuberNet is left then. Not again before K.VISIT_REST
-- s (K.VISIT_REST_ONE; K.VISIT_CUT when her window shut before an answer), nor for CHK.REFUSED_KEEP s once WuberNet refused
-- her: the game may keep a refused name in her list, and with it the place. The second result: not yet, but within seconds (coldNod waits for it).
-- Also when she does list drivers of her own name, she lacks those who speak on the first name and WuberNet only, for minutes, or for good
-- when no table names them. So with room for two names she asks there first of all (S.visitAway): K.AWAY_WAIT s after her window opened,
-- one question that every driver there answers with their D, one more when that was not answered (visitPlain); she leaves K.AWAY_STAY s
-- after an answered one, and does not ask for that reason again for K.AWAY_REST s. The table of one of them, asked in turn, keeps the
-- others' rows from then on (Mod.farDriver).
function Mod.oldVisit()
	local C, t, here = chan(), now(), lower(W.CHANNEL)
	local one = C.Name and lower(C.Name(1))
	local rider = W.CHANNEL_OLD_ASK == true and not W.CHANNEL_OLD_ON and Mod.on() and uiShown() and one ~= nil and here ~= nil and Mod.role() == "rider"
	local alone = rider and lacksDrivers()
	S.aloneAt = alone and (S.aloneAt or t) or nil
	local inOne = Mod.inFirst()
	local lost = rider and (here ~= one and not inOne or S.noEcho == one or deafTo(1)) -- (the first name gives her nothing)
	local away = lost and Mod.riderFree() >= 2 and not (W.RideActive and W.RideActive())
	S.awayAt = away and (S.awayAt or t) or nil
	local may = lost and alone or away
	if S.visitAt then
		local stay = S.visitAway and visitAnswered() and K.AWAY_STAY or K.VISIT_STAY
		local waited = S.rOldQAt >= S.visitAt and t - S.rOldQAt >= stay
		if (S.visitAway and away or not S.visitAway and lost and alone) and not waited and t - S.visitAt < K.VISIT_MAX then return true, false end
		if BaseMod.turnedAway(oldName()) then worldState().oldNo = clock() end
		if S.rOldQAt < S.visitAt then S.visitRest = math.min(S.visitRest, t + K.VISIT_REST) end -- (she never got to ask)
		-- (she shut the window before an answer: when she opens it again she does not wait the whole rest)
		-- (3.0.0: nor when a ride began before her question went: the drivers there are still not asked)
		local ride = S.rOldQAt < S.visitAt and W.RideActive and W.RideActive()
		if not waited and (ride or not uiShown() and not listsAnyone() and Mod.riderFree() >= 2) then
			local cuts = S.visitCuts
			while cuts[1] and t - cuts[1] >= K.VISIT_CUT_IN do table.remove(cuts, 1) end
			if #cuts < K.VISIT_CUTS then cuts[#cuts + 1], S.visitRest = t, math.min(S.visitRest, t + K.VISIT_CUT) end
		end
		-- (either kind: she has asked there; or she never got in)
		if waited or S.rOldQAt >= S.visitAt and listsAnyone() or S.visitAway and t - S.visitAt >= K.VISIT_MAX then S.awayRest = t + K.AWAY_REST end
		S.visitAt = nil
		say("old_visit_over", listsAnyone() and "listed" or "nobody")
		W.After(1, function() W.Safe("old visit over", Mod.tick) end) -- (WuberNet is left at once, not at the next K.TICK)
		return false, false
	end
	-- (not in a fight: no channel can be left in one, neither her own for WuberNet nor WuberNet again)
	if not may or keepsHeard() or S.look or S.trial or homeDue(t) or t < S.visitRest or W.InCombat() or (C.off and C.off()) or (C.usable and C.usable(oldName()) ~= true) then return false, false end
	local no, free = tonumber(worldState().oldNo), Mod.riderFree()
	if free < 1 or no and clock() - no < ((C.CHK and C.CHK.REFUSED_KEEP) or 21600) then return false, false end
	local since = indexOf(W.CHANNEL) and not BaseMod.turnedAway(here) and S.inSince[here]
	if not since then return false, false end
	since = math.min(since, BaseMod.joinedAt(here) or since) -- (inSince is written by the look every K.TICK s)
	local first = away and t >= S.awayRest
	if first and math.min(t - since, t - S.awayAt) < K.AWAY_WAIT then return false, alone end
	if not first and not alone then return false, false end
	if not first and (t - since < K.SWAP_NOD or t - S.aloneAt < K.RIDER_OLD_WAIT) then return false, true end
	-- (3.0.0: a name of her own that gives her nothing is found out first: her question there went a second ago and nothing at all has come
	-- since she is in it, or the early look, coldPeek, waits for this seat. A question that has only just gone holds nothing up)
	local c, taken = S.cold, S.takenAt or -1e9
	if not listsAnyone() and (t - S.peekAt < 1.5 or c and c.name == here and c.tries == 1 and t - c.sentAt <= K.COLD_PEEK + 1 and taken >= c.sentAt and t - taken >= 0.9
		and (S.gaveAt[here] or -1e9) < since) then
		return false, true
	end
	S.visitAt, S.visitPlains, S.visitRest, S.visitAway, S.visitFew = t, 0, t + (free < 2 and K.VISIT_REST_ONE or K.VISIT_REST), first, listsAnyone()
	S.stats.riderBridges = S.stats.riderBridges + 1
	-- (3.0.0: with room for one name she leaves her own for it, also when she did a moment ago, for a visit that was cut)
	if S.leftAt[here] and S.inSince[here] > S.leftAt[here] and C.forgetLeave then C.forgetLeave(here, true) end
	say("old_visit", here)
	return true, false
end

-- (2.9.20, for her question in turn) Whether this rider heard that driver on WuberNet in the last hour, in a visit: where they speak she is not.
-- since: ... and that long ago at least.
function Mod.farDriver(key, since)
	local at = S.visited[key]
	return at ~= nil and now() - at < K.AWAY_REST and now() - at >= (since or 0)
end

-- Whether this rider holds WuberNet now as her second name (her reasons, riderOldWant, and K.AFTER s after the last of
-- "old" and "nobody"; the look has no tail). Never a driver's (hers is Mod.bridgeOn), never while channels are off or
-- WuberNet is unusable for her (Net.Channels: skipped, dead).
function Mod.riderBridgeOn()
	local visit = Mod.oldVisit()
	if not (W.CHANNEL_OLD_ON or visit) or not Mod.on() or Mod.tester() or Mod.role() ~= "rider" then return false end
	-- (a Delivering Wuber Eats Mage with her window shut is a rider only for her courier beacon: she looks for no driver)
	if not recent(S.uiAt, now()) then
		S.rbOn = false
		return false
	end
	-- (room for one Wuber name only: no second name; the one-slot swap decides that slot, Mod.oneSlotSwap)
	if Mod.riderFree() < 2 then
		S.rbOn = false
		return false
	end
	local C = chan()
	if (C.off and C.off()) or (C.usable and C.usable(oldName()) ~= true) then return false end
	if visit then return true end
	local t = now()
	local why = riderOldWant(t)
	if why and why ~= "look" then S.rbUntil = t + K.AFTER end
	local on = why ~= nil or t < S.rbUntil
	if on ~= S.rbOn then
		S.rbOn = on
		if on then S.stats.riderBridges = S.stats.riderBridges + 1 end
		say(on and "rider_bridge" or "rider_bridge_off", tostring(why))
	end
	return on
end

-- (2.9.20) Nobody has answered her question on WuberNet in K.VISIT_PLAIN s: it asks a few drivers for a whisper, the same few
-- answer nearly every rider (coldTurn), and they give K.COLD_BUDGET a minute; on their own name they say a D then, on WuberNet
-- nothing. So she asks again without an id, and every driver there says their D (Mod.bridgeAnswer: one in K.OLD_ANSWER_GAP s
-- each, for all who are there). The second time is that gap after the first question: whoever stayed silent for the gap answers.
local function visitPlain(name)
	local asked = S.visitAt and S.rOldQAt >= S.visitAt
	local at = asked and (S.visitAway and S.visitPlains == 0 and K.OLD_ANSWER_GAP or K.VISIT_PLAIN[S.visitPlains + 1])
	-- (S.visitAway: her first one was without an id already; once more when that was not answered)
	if not at or now() - S.rOldQAt < at or (S.visitAway and (S.visitPlains > 0 or visitAnswered()) or not S.visitAway and not lacksDrivers()) then return end
	if W.SendChannelOn(name, "Q", unpack(W.Mod("Net.Beacons").qArgs(""))) then
		S.visitPlains = S.visitPlains + 1
		say("rider_old_plain", name:lower())
	end
end

-- One look (Mod.tick, Mod.quick): a rider in WuberNet as her bridge sends ONE cold Q there a stay (2.6.4 drivers answer a
-- channel Q with their D; a bridging 2.6.5 driver as a cold ask), and again every K.COLD_COOL s while she lists nobody.
-- Her Q not back within K.OLD_ECHO s while nothing at all was heard there: WuberNet is skipped (the ladder, "silent").
function Mod.riderOldTick()
	local swapped = S.swapAt ~= nil and Mod.oneSlotSwap()
	if not swapped and not Mod.riderBridgeOn() then return end
	local name = oldName()
	local l = name:lower()
	-- (2.9.20: once the game has let her in she asks, not only at the look K.JOIN_LOOK s after the join)
	if not indexOf(name) or S.pending[l] and not (S.visitAt and BaseMod.noAnswerSince(name) == nil) or S.leaving[l] or BaseMod.turnedAway(name) then return end
	-- (swapped, WuberNet is her only name: W.OnNetwork, which asks for her faction name, is not asked)
	if not (swapped or (W.OnNetwork and W.OnNetwork())) or silenced() or type(W.SendChannelOn) ~= "function" then return end
	local t = now()
	S.inSince[l] = S.inSince[l] or t
	local since = S.inSince[l]
	if S.rOldQIn == since and (listsAnyone() or t - S.rOldQAt < K.COLD_COOL) then return visitPlain(name) end
	local B = W.Mod("Net.Beacons")
	if type(B.qArgs) ~= "function" then return end
	local args, plain = B.qArgs(""), S.visitAt ~= nil and S.visitAway
	if not plain then
		for i = #args + 1, 7 do args[i] = "" end
		args[8] = S.cold and S.cold.id or coldId()
	end
	if not W.SendChannelOn(name, "Q", unpack(args, 1, math.max(plain and 0 or 8, #args))) then return end
	S.rOldQIn, S.rOldQAt, S.visitD = since, t, nil
	if S.cold and S.visitAt and not plain then S.cold.oldAt = t end -- (2.9.20: the same request: its tables are taken, and it is one of her questions)
	S.stats.riderOldQ = S.stats.riderOldQ + 1
	say("rider_old_q", l)
	W.After(K.OLD_ECHO, function()
		if S.oldEchoAt >= t or (S.msgAt[l] or -1e9) >= since then return end
		if (S.oldTakenAt or -1e9) < t then S.rOldQIn = nil return end -- (not taken by the game: asked again at the next look)
		local C = chan()
		if C.skipBridge and C.skipBridge("silent") then
			S.stats.oldSkips = S.stats.oldSkips + 1
			say("old_skip", "rider silent")
		end
	end)
end

-- The one-slot swap (14 Dec 2026, the maintainer's question on the rider-bridge grid, decided in chat: with one free
-- slot a rider who lists nobody held her faction name, and 2.6.4 drivers speak only on WuberNet). Ends the swap.
local function swapEnd(why, rest)
	if not S.swapAt then return false end
	S.swapAt, S.swapListAt = nil, nil
	if rest then S.swapRest = now() + K.SWAP_REST end
	S.stats.swapBacks = S.stats.swapBacks + 1
	say("one_slot_back", tostring(why))
	W.After(1, function() W.Safe("one slot back", Mod.tick) end) -- (WuberNet left, her faction name joined: one look)
	return false
end

-- Whether a rider with room for one Wuber name only (Mod.riderFree) holds WuberNet in it now instead of her faction name.
-- It starts when her faction name lists no driver K.RIDER_OLD_WAIT s after it was joined, while her saved world says a
-- 2.6.4 client was heard in the last K.OLD_DAYS (or she never looked). It ends when no 2.6.4 client was heard for
-- K.OLD_KEEP s and the K.AFTER s tail, or she listed nobody for K.SWAP_NOBODY s on WuberNet: then her faction name for
-- K.SWAP_REST s before another try. Never a driver's; never while channels are off or WuberNet is unusable for her.
function Mod.oneSlotSwap()
	local visit = Mod.oldVisit()
	if not (W.CHANNEL_OLD_ON or visit) or not Mod.on() or Mod.tester() or Mod.role() ~= "rider" then return swapEnd("role") end
	if not recent(S.uiAt, now()) then return swapEnd("role") end -- (a courier with her window shut: her faction name)
	local C = chan()
	if (C.off and C.off()) or (C.usable and C.usable(oldName()) ~= true) then return swapEnd("unusable", true) end
	if Mod.riderFree() ~= 1 then return swapEnd("room") end -- (none: nothing at all; two: the rider's bridge)
	local t = now()
	if visit then
		if not S.swapAt then
			S.swapAt, S.swapListAt = t, nil
			S.stats.oneSlotSwaps = S.stats.oneSlotSwaps + 1
		end
		return true
	end
	if S.swapAt then
		if listsAnyone() then S.swapListAt = t end
		local base = math.max(S.swapListAt or -1e9, S.inSince[oldName():lower()] or S.swapAt)
		if t - base >= K.SWAP_NOBODY then return swapEnd("nobody", true) end
		-- (2.6.6: a swap that began on an unanswered cold ask, K.SWAP_NOD) she lists a driver, while no 2.6.4 client was
		-- heard since the swap, K.OLD_ECHO s after WuberNet was joined: 2.6.5 drivers answered late, by whisper; her
		-- faction name is where they speak
		local inOld = S.inSince[oldName():lower()]
		if listsAnyone() and (S.oldAt or -1e9) < S.swapAt and inOld and t - inOld >= K.OLD_ECHO then
			return swapEnd("new", true)
		end
		if t - math.max(S.oldAt or -1e9, S.swapAt) > K.OLD_KEEP + K.AFTER then return swapEnd("old_gone", true) end
		return true
	end
	if t < S.swapRest then return false end
	local here = lower(W.CHANNEL)
	local since = here and S.inSince[here]
	if not since or isOld(here) or not indexOf(W.CHANNEL) or listsAnyone() then return false end
	-- (2.6.6) K.RIDER_OLD_WAIT s on her faction name, or sooner: her first cold Q there went K.SWAP_NOD s ago, came back,
	-- and no driver answered it (2.6.5 drivers answer a cold Q by whisper within K.COLD_WAIT_MAX s)
	local c = S.cold
	local nod = c ~= nil and c.name == here and c.firstAt ~= nil and c.firstAt >= since - K.TICK and (S.echoAt or -1e9) >= c.firstAt
		and t - c.firstAt >= K.SWAP_NOD
	if t - since < K.RIDER_OLD_WAIT and not nod then return false end
	local ws = worldState()
	local heard = tonumber(ws.oldHeardAt)
	if not (ws.oldLookAt == nil or (heard ~= nil and clock() - heard <= K.OLD_DAYS)) then return false end
	S.swapAt, S.swapListAt = t, nil
	ws.oldLookAt = clock() -- (a try is her look: with no 2.6.4 client heard since, none in her later sessions)
	S.stats.oneSlotSwaps = S.stats.oneSlotSwaps + 1
	say("one_slot_swap", here)
	return true
end

-- (option c) A rider who lists nobody: her cold ask also asks up to K.OLD_WHISPERS known drivers by whisper (a plain Q,
-- Net.Discovery's per-minute cap; one not asked in NETK.Q_GAP s and not listed). Returns how many went.
local function coldWhispers()
	local D = W.Mod("Net.Discovery")
	if type(D.sendMentionQ) ~= "function" or type(W.KnownDrivers) ~= "function" then return 0 end
	if D.mapOnly() then return 0 end -- (3.0.0: the world map has a round of its own when nobody answers)
	local ok, list = pcall(W.KnownDrivers)
	if not ok or type(list) ~= "table" then return 0 end
	local t, n, fb = now(), 0, BaseMod.fb
	local gap = (BaseMod.NETK and BaseMod.NETK.Q_GAP) or 45
	for _, e in ipairs(list) do
		if n >= K.OLD_WHISPERS then break end
		local asked = fb and type(fb.qAt) == "table" and fb.qAt[e.key] or nil
		if e.key and e.addr and not e.unconfirmed and not listsAnyone(e.key) and not (asked and t - asked < gap)
			and not (BaseMod.away and BaseMod.away(e.key, t)) then
			if not D.sendMentionQ(e.key, e.addr) then break end -- (the cap is spent)
			n = n + 1
		end
	end
	if n > 0 then
		S.stats.coldWhispers = S.stats.coldWhispers + n
		say("cold_whispers", n)
	end
	return n
end
Mod.coldWhispers = coldWhispers

-- B3 v2: her channel X, looked for K.X_ECHO s; none came back: once more, K.X_AGAIN s after the first.
local function xSent()
	local x = { at = now() }
	S.x = x
	W.After(K.X_ECHO, function()
		if S.x ~= x or S.echoAt >= x.at then return end
		W.After(K.X_AGAIN - K.X_ECHO, function()
			if S.x ~= x or S.echoAt >= x.at or driving() then return end
			x.again = true
			S.stats.xAgain = S.stats.xAgain + 1
			say("x_again", lower(W.CHANNEL))
			W.SendChannel("X")
		end)
	end)
end

-- Net.Transport W.SendChannel: whether this kind may go on the channel (B3). Only an open driver sends there, and only D
-- and X (her X also in the K.AFTER s after she closed); anything else stays off the channel. The message's fields
-- follow the kind (2.8.2: a U is judged by its flag).
function Mod.maySend(kind, ...)
	if not Mod.on() then return true end
	if kind == "D" and driving() then return true end
	-- (ChatGPT's review, item 8) a bounty (W) and "Find clickers" (H, Net.Clickers) have only the channel to reach players she never
	-- whispered: while she holds a name of ours they go there, K.SIDE_MAX in K.SIDE_WINDOW s at most (each module
	-- already sends at most one a minute). The Wuber Eats courier beacon (E) is the same: a delivering Mage is never a
	-- driver, and the channel is how buyers who never whispered her see her (one a minute while Delivering is on)
	-- (2.8.2) BALLER shades (U) are shades everyone sees: a rider is never a driver, so they go through the same side
	-- window, no budget of their own: the shades going on ("1", "2", "4" with their seconds; the "4" reminder comes at most
	-- every W.BALLER_SHADES_EVERY and never in combat, an instance or while this account cannot send) and coming off
	-- ("0" undo, "3" hidden). Any other flag stays off the channel.
	local side = kind == "H" or kind == "W" or kind == "E"
	if kind == "U" then
		local flag = select(2, ...)
		side = flag == "0" or flag == "1" or flag == "2" or flag == "3" or flag == "4"
	end
	if side and Mod.inUse() then
		local t, keep = now(), {}
		for _, at in ipairs(S.sideAt) do if t - at < K.SIDE_WINDOW then keep[#keep + 1] = at end end
		S.sideAt = keep
		if #keep < K.SIDE_MAX then
			keep[#keep + 1] = t
			return true
		end
	end
	if kind == "X" and (S.drove or driving()) then
		if not (S.x and S.x.again == true and now() - S.x.at <= K.X_AGAIN + 1) then xSent() end
		return true
	end
	if kind == "Q" then -- (her cold ask: Mod.coldAsk; in a test build a call instead, while one runs: Net.Call)
		local call = W.Mod("Net.Call")
		if call.callsNow and call.callsNow() then if call.callOut() then return true end
		elseif S.coldSending then return true end
	end
	S.stats.held = S.stats.held + 1
	-- (a held Q still counts as asked for the silent-channel whisper round; the rejoin check never judges a channel by it)
	if kind == "Q" and BaseMod.fb then BaseMod.fb.pingHeld = true end
	return false
end

-- B12 v3: the first header field of a 2.6.5 table: the place she speaks on whenever her own message came back there in
-- the last 10 minutes (Net.Channels.aliveFor), whether or not anybody else is heard there (a lone driver must be findable;
-- any place reads as 2.6.4's "I hear the channel"); "0" with no channel, paused or resting.
function W.ChannelPlaceFlag()
	if not Mod.on() or not (W.OnNetwork and W.OnNetwork()) or silenced() then return "0" end
	local C = chan()
	local i = Mod.placeOf(W.CHANNEL)
	if not i or not (C.aliveFor and C.aliveFor(W.CHANNEL)) then return "0" end
	return tostring(i)
end

---------------------------------------------------------------------------
-- Reports
---------------------------------------------------------------------------

-- Diagnostics: the plan, what is joined, the counters.
function Mod.status()
	local plan, room = Mod.plan()
	local list = Mod.listed()
	local rows = {}
	for _, p in ipairs(plan) do
		rows[#rows + 1] = { role = p.role, name = p.name, joined = list[p.name:lower()] ~= nil and indexOf(p.name) ~= nil }
	end
	local stats = {}
	for k, v in pairs(S.stats) do stats[k] = v end
	return { on = Mod.on(), role = Mod.role(), used = Mod.inUse(), room = room, plan = rows, stats = stats, place = Mod.place() }
end
W.ChannelSlots = Mod.status

-- B15, one line of the netreport: numbers only (no channel or player names).
function W.ChannelWalkLine()
	if not Mod.on() then return nil end
	local C = chan()
	local st = C.status and C.status() or {}
	local signs = {}
	for k, v in pairs(S.stats.signs) do signs[#signs + 1] = k .. ":" .. v end
	table.sort(signs)
	local x = S.stats
	local fmt = "channel walk: place=%s dead=%d strikes24=%d paused=%s sent=%d dropped=%d throttled=%d held=%d signs=%s"
		.. " joinfail=%d bridges=%d xagain=%d riderretries=%d leftovers=%d old=%s oldd=%d oldx=%d oldanswers=%d oldskips=%d"
		.. " stuck=%d inside=%d"
	return fmt:format(tostring(Mod.placeOf(W.CHANNEL) or "-"), type(st.dead) == "table" and #st.dead or 0,
		tonumber(st.kills24) or 0, st.off and "yes" or "no", tonumber(st.sent) or 0, tonumber(st.capped) or 0,
		tonumber(st.throttled) or 0, x.held, #signs > 0 and table.concat(signs, ",") or "-", x.failed,
		x.bridges, x.xAgain, x.retries, x.leftovers, Mod.bridgeOn() and "yes" or "no", x.oldD, x.oldX, x.oldAnswers,
		x.oldSkips, tonumber(st.looksStuck) or 0, tonumber(st.looksInside) or 0)
end

-- Tests: forget the session.
function Mod.reset()
	S.driveAt, S.uiAt, S.drove, S.pending, S.leaving, S.retry, S.named = nil, nil, false, {}, {}, {}, {}
	S.look, S.lookedAt, S.roundAt, S.askedOn = nil, nil, nil, {}
	S.homeAt, S.homeN, S.homeIn = nil, 0, nil
	S.eatsAt = nil
	S.bridges, S.leftAt, S.x = {}, {}, nil
	S.msgAt, S.inSince, S.aside, S.lockSeen, S.asideName = {}, {}, {}, {}, nil
	S.noneIn, S.left, S.slowJoin = 0, {}, 0
	S.deaf, S.wasDeaf, S.echoOf, S.deafName, S.noEcho, S.deafAskAt, S.deafSilent = {}, {}, {}, nil, nil, nil, nil
	S.gaveAt, S.mute, S.reloadAt = {}, nil, nil
	S.lastJoin, S.lastLive, S.liveSince, S.loadAt = -1e9, nil, -1e9, -1e9
	S.sentAt, S.echoAt, S.lastChan, S.places, Mod.silentAt = nil, -1e9, nil, {}, nil
	S.coldWas, S.trial, S.triedAt, S.peekAt = nil, nil, -1e9, -1e9
	S.cold, S.coldSending, S.coldSeen, S.coldRider, S.coldAnswers, S.coldLater = nil, false, {}, {}, {}, {}
	S.sideAt = {}
	S.openOn, S.otherDAt, S.skip, S.uiWas, S.takenAt, S.placeFrom = {}, {}, {}, false, nil, nil
	S.oldAt, S.oldD, S.oldSig, S.oldNext, S.oldOnline, S.oldXAt = nil, -1e9, nil, -1e9, false, -1e9
	S.oldAnswerAt, S.oldEchoAt, S.oldMiss, S.oldTakenAt = -1e9, -1e9, 0, nil
	S.liveKick, S.liveKickAt, S.driveWas, S.backAt = nil, nil, false, nil
	S.public, S.publicAt, S.openAt, S.saidAt, S.hold = {}, {}, {}, {}, nil
	S.ownAsked, S.ownDue = -1e9, nil
	S.rbUntil, S.rbOn, S.lookFrom, S.looked, S.rOldQIn, S.rOldQAt, S.rbJoinLook = -1e9, false, nil, false, nil, -1e9, nil
	S.swapAt, S.swapListAt, S.swapRest = nil, nil, -1e9
	S.visitAt, S.visitRest, S.visitCuts, S.visitPlains, S.aloneAt = nil, -1e9, {}, 0, nil
	S.awayAt, S.awayRest, S.visitAway, S.visitD, S.visited = nil, -1e9, false, nil, {}
	S.dLookFrom, S.dLooked = nil, false
	S.stats = freshStats()
end

W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	S.loadAt = now()
	if isReloadingUi then S.reloadAt = now() end
	if isInitialLogin or isReloadingUi then
		-- (B1: a walk name left joined by a crash or an older version is left at the first screen, before anything else)
		W.After(1, function() W.Safe("channel leftovers", Mod.leftovers) end)
	end
end)

-- A rider who just opened her window is looked at at once (her name joined now, not at the next K.TICK or the next
-- 10 s check), and a rider in her name who lists nobody sends her cold ask (Mod.coldAsk keeps its own waits).
function Mod.quick()
	if not Mod.on() then return end
	Mod.lookTick()
	-- (faction first: a driver who just opened is looked at at once: her LIVE joined now, not at the next K.TICK)
	local drv = driving()
	if drv and not S.driveWas then S.driveWas = true; Mod.tick() elseif not drv then S.driveWas = false end
	local open = uiShown() or W.Mod("Net.Discovery").mapBegun() -- (3.0.0: or the world map looks for drivers)
	local opened = open and not S.uiWas
	S.uiWas = open
	if opened then S.openedAt = now() end
	if not open then return end
	if opened and not driving() then
		Mod.tick()
		-- (a rider with contacts whom nothing names a place yet waits for their whispered answers, which name it: the next
		-- look joins; a rider who knows nobody joins at once)
		local seen = W.db and W.db.seenDrivers
		local wait = riderPlaces() and S.placeFrom == "fallback" and type(seen) == "table" and next(seen) ~= nil
		if not (W.OnNetwork and W.OnNetwork()) and not wait then W.CheckChannel(true) end
	end
	local c = S.cold
	if (not listsAnyone() or firstFew(lower(W.CHANNEL), now())) and (coldBack(c) or not coldRests(c, now())) then Mod.coldAsk() end
	W.Safe("look home", lookHome)
	W.Safe("look round", lookRound)
	-- (the rider's bridge: WuberNet joined at once when it is wanted, and her one Q there as soon as she is in)
	if not driving() then
		local want = Mod.riderBridgeOn() or Mod.oneSlotSwap()
		if want and not indexOf(oldName()) then
			-- (2.6.6: the swap's leave of her faction name has gone: WuberNet is joined now, not at the next K.TICK)
			local here = lower(W.CHANNEL)
			local gone = S.swapAt ~= nil and not (here and not isOld(here) and (S.leaving[here] or (Mod.listed())[here]))
			local stage = gone and 2 or 1
			-- (3.0.0: for the visit at every look: her second seat may still count for the name she just left, and the next K.TICK is seconds
			-- away; Mod.tick keeps K.JOIN_GAP and the two seats itself)
			if (S.rbJoinLook or 0) < stage or S.visitAt and not S.pending[oldName():lower()] then S.rbJoinLook = stage; Mod.tick() end
		elseif not want then S.rbJoinLook = nil end
		Mod.riderOldTick()
	end
end

W.OnLogin(function()
	W.Every(K.TICK, function() W.Safe("channel slots", Mod.tick) end)
	W.Every(1, function() W.Safe("channel slots quick", Mod.quick) end)
end)

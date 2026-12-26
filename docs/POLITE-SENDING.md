# Polite sending

Every limit on what Wuber sends to other players, in plain sentences, each with its constant, its value and the file that sets it. Times are seconds, sizes are bytes. Nothing here changes behaviour: it only writes down what the code does. The test `tests/polestar/p19_polite_limits_test.lua` reads the tables below and fails if a value or the file no longer sets it from the code, so when you change a limit, change this file in the same commit.

## Strangers and contacts (whispers to people Wuber has not confirmed, or only knows as contacts)

| Limit | Constant | Value | Where |
|---|---|---|---|
| A round of whispered Q asks at most this many names. | `NETK.ROUND_MAX` | 8 | `Wuber/Net/Discovery.lua` |
| Whispered Qs in a round go this many seconds apart. | `NETK.ROUND_STEP` | 1 | `Wuber/Net/Discovery.lua` |
| A round runs at most this often (seconds) while the Wuber window is open. | `NETK.OPEN_EVERY` | 60 | `Wuber/Net/Discovery.lua` |
| ... and this often (seconds) while it is closed (favourites every 300 s, other drivers every 600 s, all every 300 s while a place is watched). | `NETK.CLOSED_EVERY` | 300 | `Wuber/Net/Discovery.lua` |
| While the window is closed, non-favourite drivers wait this many seconds between whispered Qs (unless a place is watched). | `NETK.CLOSED_OTHERS` | 600 | `Wuber/Net/Discovery.lua` |
| After a channel ping with no other player heard on the channel, a rider asks for a rejoin after this many seconds, only if its own ping did not come back on the channel either; Net.Base refuses it. (2.6.5: no whisper round any more: a looking rider asks open drivers in turn.) | `NETK.SILENT_AFTER` | 75 | `Wuber/Net/Discovery.lua` |
| A channel rejoin is asked for at most once per this many seconds, and never by a client that has heard its own message or another player on the channel since it joined; Net.Base refuses it, so the channel is not left. | `NETK.REJOIN_GAP` | 300 | `Wuber/Net/Discovery.lua` |
| At most one whispered Q to the same driver per this many seconds. | `NETK.Q_GAP` | 45 | `Wuber/Net/Discovery.lua` |
| At most this many whispered Qs in any 60 seconds, except the one opening round of at most 40, at most once per 120 s, and a rider's confirm turn (up to 2 above it: RingRider `K.CONFIRM_MAX`). (2.9.21) Five table questions in 70 s go whatever plain questions have left (RingRider `K.OWN_ROOM`). (2.9.14) In the minute of an opening round the questions of `NETK.REACH_PING_GAP` may use what is left of that round's 40. | `NETK.Q_CAP` | 16 | `Wuber/Net/Discovery.lua` |
| Opening the Wuber window asks at most this many known drivers at once. | `NETK.OPEN_MAX` | 40 | `Wuber/Net/Discovery.lua` |
| An opening burst runs at most once per this many seconds. | `NETK.OPEN_BURST_GAP` | 120 | `Wuber/Net/Discovery.lua` |
| A driver heard on the channel this recently (seconds) gets no whispered Q. | `NETK.CHANNEL_FRESH` | 90 | `Wuber/Net/Discovery.lua` |
| After "No player named", no Q to that player for this many seconds. | `NETK.OFFLINE_FOR` | 300 | `Wuber/Net/Discovery.lua` |
| ... for a built-in starter name that is not a founder's, this many seconds; also for any player whose name bounces a second time in a row. | `NETK.OFFLINE_FOUNDER` | 1800 | `Wuber/Net/Discovery.lua` |
| ... from the third bounce in a row on (a built-in name: the second), this many seconds. While it runs, no Q, K, D, X, list, "booked" note or bounty is whispered to that player; a ride's own messages still go. Any whisper from that player ends it. | `NETK.OFFLINE_AGAIN` | 3600 | `Wuber/Net/Discovery.lua` |
| A saved driver last heard more than this many seconds ago (not a favourite, not last seen at a watched place, not one who is usually on at this hour) is not asked by the rounds of a closed window, and is left alone after her first "No player named" as long as after a second one: 1800 s, then 3600 s. | `NETK.SEEN_STALE` | 86400 | `Wuber/Net/Base.lua` |
| A driver heard only by whisper is asked one Q this many seconds before her row would lapse (inside the cap below), if the window is open, she is a favourite or at a watched place, or this is a founder's client. | `NETK.KEEP_ASK` | 90 | `Wuber/Net/Discovery.lua` |
| At most this many known drivers are asked (when the Wuber Helper list is loaded, its drivers join the pool 40 at a time, newest first, and any that answered or backed off make room for the next). | `NETK.KNOWN_MAX` | 40 | `Wuber/Net/Discovery.lua` |
| At most this many starter-list seeds are kept in KnownDrivers (the list's own order, newest seen first, in blocks of 8, each block in the client's own order; a seed that bounced, or did not answer for `NETK.SEED_SILENT`, goes to the back, so the whole list is walked 8 at a time). | `NETK.SEEDS_KNOWN` | 8 | `Wuber/Net/Discovery.lua` |
| At most this many starter-list seeds are asked in one whisper round (while the rider lists no driver at all: every kept seed, `NETK.SEEDS_KNOWN`; the round's own cap `NETK.ROUND_MAX` and `NETK.Q_CAP` still hold). | `NETK.SEEDS_PER_ROUND` | 2 | `Wuber/Net/Discovery.lua` |
| A starter name that did not answer our question goes to the back of the kept seeds for this many seconds. | `NETK.SEED_SILENT` | 1800 | `Wuber/Net/Discovery.lua` |
| Of the kept seeds, this many come from the client's own place in the list past its first 8, in place of the first block's last (oldest-seen) names, which follow the second block: with the list's head offline a new rider still reaches open drivers further down in her first round. Same number of questions. | `NETK.SEEDS_OWN` | 3 | `Wuber/Net/Discovery.lua` |
| At most this many unconfirmed names are asked to confirm. | `NETK.UNCONFIRMED_MAX` | 60 | `Wuber/Net/Discovery.lua` |
| ... on a founder's client (the hub), this many. | `NETK.UNCONFIRMED_FOUNDER` | 150 | `Wuber/Net/Discovery.lua` |
| An unconfirmed name gets at most this many Qs before it is dropped. | `NETK.UNCONFIRMED_TRIES` | 2 | `Wuber/Net/Discovery.lua` |
| The sender of a "[Wuber]" advert line is asked for this many seconds. | `NETK.ADVERT_FRESH` | 120 | `Wuber/Net/Discovery.lua` |
| A name that says "wuber" in public chat gets one hidden Q per this many seconds. | `NETK.MENTION_GAP` | 3600 | `Wuber/Net/Discovery.lua` |
| ... at most this many such Qs in any hour. | `NETK.MENTION_CAP` | 12 | `Wuber/Net/Discovery.lua` |
| ... at most one per this many seconds. | `NETK.MENTION_STEP` | 10 | `Wuber/Net/Discovery.lua` |
| ... at most this many wait to be sent. | `NETK.MENTION_QUEUE` | 5 | `Wuber/Net/Discovery.lua` |
| ... none in the first this many seconds after login or reload. | `NETK.MENTION_QUIET` | 60 | `Wuber/Net/Discovery.lua` |
| At most this many contacts are kept. | `NETK.PEERS_MAX` | 30 | `Wuber/Net/Discovery.lua` |
| A community member list seeds at most this many whispered asks. | `CX.SEEDS_MAX` | 10 | `Wuber/Net/Community.lua` |
| A gossip K names at most this many drivers. | `NETK.GOSSIP_NAMES` | 8 | `Wuber/Net/Discovery.lua` |
| Only drivers heard directly in the last this many seconds are passed on. | `NETK.GOSSIP_FRESH` | 1800 | `Wuber/Net/Discovery.lua` |
| At most one K to the same contact per this many seconds. | `NETK.GOSSIP_PEER_GAP` | 600 | `Wuber/Net/Discovery.lua` |
| At most this many Ks in any 60 seconds. | `NETK.GOSSIP_CAP` | 6 | `Wuber/Net/Discovery.lua` |
| Fewer live names than this: recently seen ones follow. | `NETK.GOSSIP_LIVE_MIN` | 6 | `Wuber/Net/Discovery.lua` |
| ... at most this many recently seen names follow. | `NETK.GOSSIP_SEEN` | 4 | `Wuber/Net/Discovery.lua` |
| A K goes to a contact only when it holds a name that contact has not had from us, nor told us itself, in the last this many seconds. | `NETK.GOSSIP_TOLD_KEEP` | 1800 | `Wuber/Net/Discovery.lua` |
| A name another player passes on as "seen N minutes ago" is asked only when N is under this many minutes, and not at all while its own whisper from here bounced and that player has not been heard since. | `NETK.GOSSIP_AGED_ASK` | 10 | `Wuber/Net/Discovery.lua` |
| (2.9.18) No K goes to an open driver of this version or newer whose own last beacon says that they hear others on the channel, and an open driver sends none to an asker of this version or newer whose question says so. A founder's client still sends them. | `K.TABLES_VER` | "2.6.5" | `Wuber/Net/Rings.lua` |
| A founder's client passes on a name of its directory only when it still lists that driver from their own message, or heard them in the last this many seconds, and they have not said they closed since and a whisper to them did not bounce. A driver whose whisper bounced, or who said she closed, is in nobody's K until she is heard again. | `NETK.DIRECTORY_FRESH` | 600 | `Wuber/Net/Discovery.lua` |
| A driver announces itself to a founder at most once per this many seconds. | `NETK.ANNOUNCE_EVERY` | 900 | `Wuber/Net/Discovery.lua` |
| ... to at most this many founders. | `NETK.ANNOUNCE_MAX` | 4 | `Wuber/Net/Discovery.lua` |

## Drivers (what a driver sends, and to whom)

| Limit | Constant | Value | Where |
|---|---|---|---|
| A beacon goes out every this many seconds ... | `NETK.BEACON_EVERY` | 60 | `Wuber/Net/Base.lua` |
| ... plus or minus this many seconds of jitter. | `NETK.BEACON_JITTER` | 10 | `Wuber/Net/Base.lua` |
| A change is beaconed at most once per this many seconds. | `NETK.BEACON_GAP` | 5 | `Wuber/Net/Base.lua` |
| A driver answers at most one Q in this many seconds. | `NETK.Q_QUIET` | 15 | `Wuber/Net/Base.lua` |
| A rider who whispered a Q is told when the driver opens or closes, for this many seconds, once each, after every waiting answer. A change while open (busy, price, destination) is not sent: they hear it when they ask again. | `NETK.RIDER_KEEP` | 330 | `Wuber/Net/Beacons.lua` |
| ... memory cap of remembered askers (oldest go first; drained at most one a second). | `NETK.PUSH_MAX` | 600 | `Wuber/Net/Beacons.lua` |
| One whispered answer per rider per this many seconds (same beacon). A rider's own question after that gets the beacon again, also when the words are the same as last time. | `NETK.REPLY_QUIET` | 5 | `Wuber/Net/Beacons.lua` |
| A rider who booked with us gets no answers or pushes for this many seconds. | `NETK.BOOKED_FOR` | 600 | `Wuber/Net/Beacons.lua` |
| The same request heard again is answered this often for one rider. | ASKS.again (rule) | 3, then one per 8 s | `Wuber/Net/Requests.lua` |
| New rides one rider asks for one after the other are taken this often; the ride they have stays. | ASKS.ride (rule) | 4, then one per 15 s | `Wuber/Net/Requests.lua` |
| Portal answers to public requests (inside the 30/hr whisper limit). | DR.PORTAL_REPLY_HOURLY | 10 / hr | `Wuber/Drive/AutoReply.lua` |
| A relayed public summon request is answered by the leader inside the same 1/hr/person and 30/hr whisper limits. | DR.REPLY_HOURLY | 30 / hr | `Wuber/Drive/AutoReply.lua` |
| Manual Reply button on a chat lead: one whisper per click inside the same 30/hr and 8 s limits, re-allowed after a newer public request with this floor (seconds). | DR.REPLY_AGAIN | 10 s | `Wuber/Drive/AutoReply.lua` |
| A clicker on your own window forwards at most one heard chat line (HRD, bulk lane, info only) every this many seconds. | DR.HEARD_GAP | 5 s | `Wuber/Drive/Leads.lua` |

One driver answers a public request, however many hear it: each works out from the beacons whose turn it is. (2.9.9) When that driver's beacon tells of a ride on the way, the next open driver in line answers in their place, inside the same limits. Both must be on 2.9.9 or newer, and the one who stands in must have heard of that ride on the channel name they speak on themselves (one who came there after it was told: from that driver's whisper), be heard there for 15 s or more, and have the lowest number of all who may stand in; when that is not sure, nobody stands in and the person hears from a driver when they ask again. Everybody who hears a request remembers for the hour whose it was (kept over a reload), so a person who asks again hears from the same driver, not from both. One driver never whispers the same person twice in an hour by themselves. Two drivers can, in this and in every older version, because nobody hears another driver's whisper: when the person asks again after the first driver closed, went off the list or says busy, or after another driver opened. From 2.9.9 on that can also happen when the one who stands in opened, or came back, after the first request.

The "wuber" Q above is also shared between a player's own windows (crew, captain, own accounts): together they send one Q per name per hour, an own character is never asked, and the hour is kept over a reload or relog.

GLOW UP adds no message: its bars are one character on the beacon, and only a change of tier sends the beacon early.

## Riders (what a rider sends to a driver or shares)

| Limit | Constant | Value | Where |
|---|---|---|---|
| A rider sends Q at most once per this many seconds. | `NETK.PING_GAP` | 20 | `Wuber/Net/Base.lua` |
| A channel driver with no realm type gets at most one reachability Q whisper per this many seconds. (2.9.14) So does one who says another type than mine, listed while mine is in doubt. For as long after a driver bounced ("No player named") who had just been heard, so does every other listed driver nothing vouches for: my own type not known or in doubt, or only picked. A name that bounced gets the next one for its own word on the channel: at once when it had been silent for 11 minutes (`NETK.REACH_SILENT`), else 45 s, then 5, then 30 minutes after its bounces in a row (`NETK.REACH_AGAIN`; only a bounce of such a question counts). All of them count in `NETK.Q_CAP`: the last ones up to all of it, the others up to 4 less. | `NETK.REACH_PING_GAP` | 1800 | `Wuber/Net/Beacons.lua` |
| (2.9.15) A driver known from another driver's word alone gets one such question before they are listed, after everybody heard first-hand: at most this many in any 70 seconds, and only while these and all other whispered Qs together stay 4 below `NETK.Q_CAP`; in the minute of an opening round (2.9.18) more, as long as fewer than `NETK.REACH_OPEN` 28 whispered Qs in all went in that minute. A question to somebody heard first-hand does not wait for them. After a bounce the name is left alone as above, 5 minutes at least. | `NETK.REACH_TOLD` | 12 | `Wuber/Net/Beacons.lua` |
| (2.9.18) In the minute of an opening round a question to such a driver above the 12 goes only while fewer whispered Qs than this went in all. | `NETK.REACH_OPEN` | 28 | `Wuber/Net/Beacons.lua` |
| (2.9.18) Of the questions to such drivers at most this many wait in the outbox at a time (one that has not left after 20 s counts no longer): who speaks up on the channel meanwhile is not asked. | `NETK.REACH_QUEUE` | 4 | `Wuber/Net/Beacons.lua` |
| (2.9.21) Of the questions to such drivers the first this many in any 70 seconds go ahead of the rider's waiting questions to drivers of other days (`toldFirst` in Net.Beacons), as long as fewer than three of them (`NETK.REACH_MOSTLY`) were reached: once three are, all the others are listed at once, and they waited up to 7 s behind names of which most are not online. So does the question to a name that bounced on another day and was just heard on the channel. Never ahead of a favourite, of anybody listed first-hand, or of a table question. The number of messages stays the same. | `NETK.REACH_FIRST` | 4 | `Wuber/Net/Beacons.lua` |
| After the driver's note that the summon is under way or finishing, a rider whose game has not asked them for it says "no summon here" (kind V, word nosummon), once per note; nothing is repeated. | `NETK.OFFER_WAIT` | 20 | `Wuber/Net/Base.lua` |
| R is sent once more after this many seconds without A or N. | `NETK.RESEND_AFTER` | 8 | `Wuber/Net/Base.lua` |
| A booking asks at most this many open drivers one after another. | `NETK.BOOK_MAX` | 3 | `Wuber/Net/Base.lua` |
| A booking moves on to the next driver after this many seconds of silence (each ask may resend R once after 8 s). | `NETK.BOOK_STEP` | 20 | `Wuber/Net/Base.lua` |
| A shared flight price goes out at most once per this many seconds. | `NETK.FLY_GAP` | 60 | `Wuber/Net/Flights.lua` |
| At most this many shared flight messages in the cap window. | `NETK.FLY_CAP` | 4 | `Wuber/Net/Flights.lua` |
| A shared flight price goes out unasked only when nothing else waits to be sent, and never to an open driver. An asked price is answered. | (rule) | | `Wuber/Net/Flights.lua` |
| A flight price naming a 2.7.0 town goes unasked only to a peer known to be 2.7.0 or later (older copies drop it). The new towns add town pairs to share, so a 2.7.0 peer can get messages for longer; the limits on these rows do not change. | (rule) | | `Wuber/Net/Flights.lua` |
| Shared flight prices go to at most this many peers. | `NETK.FLY_PEER_MAX` | 10 | `Wuber/Net/Flights.lua` |
| A flight message holds at most this many entries. | `NETK.FLY_ENTRIES` | 6 | `Wuber/Net/Flights.lua` |
| A flight message is at most this many bytes. | `NETK.FLY_BYTES` | 250 | `Wuber/Net/Flights.lua` |
| Incoming flight messages accepted: at most this many in the cap window. | `NETK.FLY_IN_CAP` | 3 | `Wuber/Net/Flights.lua` |
| A flight-price ask names at most this many flights. | `NETK.FLY_WANTS` | 8 | `Wuber/Net/Flights.lua` |
| A listed driver's channel beacon is answered with a shared flight price at most this many times a session. | `NETK.FLY_CHAN_MAX` | 1 | `Wuber/Net/Flights.lua` |
| A flight-price reply to a channel beacon waits at least this many seconds. | `NETK.FLY_CHAN_MIN` | 10 | `Wuber/Net/Flights.lua` |
| A flight-price reply to a channel beacon waits at most this many seconds. | `NETK.FLY_CHAN_MAX_DELAY` | 180 | `Wuber/Net/Flights.lua` |
| At most this many flight-price messages wait in the send queue. | `NETK.FLY_QUEUED` | 3 | `Wuber/Net/Transport.lua` |
| At most this many V (raincheck) messages per ride each way. | `RK.PER_RIDE` | 3 | `Wuber/Net/Raincheck.lua` |
| An IOU fact is at most this many bytes. | `RK.IOU_MAX` | 90 | `Wuber/Net/Raincheck.lua` |
| A Mage sends at most one Scroll Hop ask (kind J) to the same driver per this many seconds. | `W.SCROLL_HOP_GAP` | 15 | `Wuber/Drive/ScrollHop.lua` |
| A rider whispers a thank-you to the same driver at most once per this many seconds. | `W.THANK_GAP` | 600 | `Wuber/Net/Rides.lua` |
| A rider sends at most this many thank-you whispers in any hour. | `W.THANK_PER_HOUR` | 6 | `Wuber/Net/Rides.lua` |

### Asking in turn (2.6.5, Wuber/Net/RingRider.lua section C and Wuber/Net/RingList.lua)

These limits live in the constants tables of the two ring files (their `K`), so they are written here as sentences, not table rows.

- A rider with the window open asks ONE open driver for her table every 45 s (RingRider `K.POLL`, each wait moved by up to a tenth), a different driver each time; never one asked in the last 45 s while another is left (`K.OPEN_SKIP`). The driver who answered the last turn is asked again only 60 s after that question (`K.SAME_GAP`), so a lone driver is asked once a minute. After a turn to a driver heard first-hand, a row only told by tables that has been held 50 s or more (a third of `K.ROW_LIFE`) is asked herself: a row one teller alone gives first (it goes at 150 s unless she answers herself), then the oldest.
- Opening the window asks two drivers she knows at once (`K.OPEN_ASK`), in a per-client order: favourites first, then drivers who answered her by whisper, the latest first, then the rest in an order drawn once a session by each client (nothing a channel sets alike in every client, such as "heard last", ranks a driver first), then her saved names, the latest seen first. It asks a third 5 s later only if neither answered (`K.OPEN_THIRD`) and a third 5 s later only if neither answered; when every one of them was asked in the last 45 s (she looks again right after a ride), the first turn comes after half a poll. The window's own opening round (the table above) still asks the names the turns do not cover; the old burst to every known driver does not go while the turn has somebody to ask. A rider who knows nobody runs the opening round of the table above.
- (2.9.9) While the channel names do not work for a rider (her own joins and her own message say so, or she met her drivers on a stop), a table that brought drivers she did not list is followed by the next turn after 3 s (RingRider `K.FILL_WAIT`), at most 6 times in 45 s (`K.FILL_MAX`), inside the 16 questions a minute.
- A saved name whose last two turn questions went unanswered is not asked by the turns for 300 s from the last (RingRider `K.UNKNOWN_GAP`), as the rounds let an unanswered name rest.
- A saved name the rider holds no row of (her version unknown) gets a plain question, never a table question: a 2.6.4 driver reads a table question as a list request and keeps a subscription 260 s. Her D says her version: a 2.6.5 driver is asked for her table as soon as that D lands; an older one stays with the rounds. At most four questions may have left in the last 60 s for that (`K.LANDED_CAP`); since 2.9.20 this does not hold for the opening's own two, whose table question went or not by chance.
- (2.9.21) A driver with more than four askers waiting answers a table question with the D alone. The rider then asks another driver heard first-hand at once, not at the next turn: up to three times (`K.ALONE_MAX`) in the first 60 s (`K.ALONE_FOR`) while no table has come, once a turn when one has, and never from 120 s after the opening on (`K.ALONE_END`): the turns alone go on then, as in 2.9.20.
- Every 4th turn (`K.UNKNOWN_EVERY`), and any turn with no driver left to ask, goes instead to one name that no table covers: a name to confirm first, else the name of her saved list seen last, each at most once in 300 s (`K.UNKNOWN_GAP`). A confirm turn (brought forward for rows waiting on a second teller) is never one of these and is not counted.
- (2.9.6) A driver's own word counts before others': a table does not change the state or price of a driver heard first-hand. When it says otherwise she gets a plain question herself at once, or as soon as 45 s have passed since the last one to her (`K.OPEN_SKIP`), at most 3 such questions in 45 s (`K.RECHECK_MAX`); her own answer brings the change. One thing is shown before that answer, and costs no question of its own: a busy driver a newer table calls open again, at the price she gave herself. She is asked at the next turn, in another driver's place (`TT.freed`); if she answers that she is busy, no table's "open again" of her counts for 150 s (`TT.denied`).
- With turns on, the rounds never ask a driver the turns cover (heard first-hand at this version, or a table's row). A driver of an older version is asked at most once per 60 s (`K.OLD_GAP`); a name passed on in a K is asked at once, as before; any other name is asked by the rounds, at most once per 60 s, only in the window's opening round or while an older driver is about.
- (2.6.6) While nobody can be asked in turn (no driver of this version listed first-hand, no table in the last 150 s) and an open 2.6.4 driver who speaks lists is listed first-hand, the rider asks one such driver for her list as 2.6.4 did (her "home"): one list question, a renewal every 200 s moved by up to a tenth (RingRider `K.RENEW`; 100 s, `K.RENEW_SHORT`, for a home that dropped her), and one second opinion, every question inside `NETK.Q_CAP`. A driver of this version heard ends it, and the turns ask again. (14 Dec 2026: a rider with no free channel slot among 2.6.4 drivers listed 40-45% of them at 5 minutes, 2.6.4 100%.)
- A table question with no answer after 12 s, or one that bounced, is followed by one question to another driver (`K.FAILOVER`), at most one such in 12 s and one per turn.
- Every question says the sender's version in field 7; fields 4 to 6 of a plain question stay empty. A table question may carry one name (field 9), when she has one a driver she holds by whisper only (the asked driver hears channel drivers herself): the asked driver asks that name at most once in 5 minutes (RingList `K.HINT_SAME`) and asks at most one such name in 20 s (`K.HINT_GAP`), through the outbox budget, never a name that bounced lately or was asked in the last 45 s.
- A driver answers a table question with up to three packed lists (RingList `K.TABLE_Z`) of at most 12 drivers each (`K.TABLE_ROWS`), her own row (state and price) first (an asker who reads no packed list: two M of 12 rows in all); when she holds more than 35 others, the 35 are drawn at random for each answer, never the freshest; its first header field is "0" or the place of the channel name she speaks on (1 to 400, RingList `K.CHAN_PLACE_MAX`; "1" on WuberNet, as a 2.6.4 table says it), and a 2.6.4 list keeps its "1"/"0"; at most once per asker in 10 s (`K.LIST_GAP`), and keeps no record of the asker: nothing is pushed to her later. Her whole D goes before the table only when the asker's question does not say (field 10) that she holds it, when none went to that asker in the last 300 s (Beacons `NETK.TURN_D_KEEP`), or when it changed beyond state and price; never the same D twice to one asker within 5 s, whatever her question says (Beacons `NETK.TURN_D_SAME`; until 2.6.6 15 s, which left a rider who had lost her rows with a table alone); when the table would name nobody else, the D alone is the answer. The answer waits with the answers to plain questions (the same queue, ranked with a first question, ahead of them once it has waited 6 s: `NETK.TURN_WAIT`), never behind other list work. One that could not go within 20 s (`NETK.TURN_LATE`), or comes while more than 4 askers wait (`NETK.TURN_BUSY`; open-notices waiting behind them do not count) from a rider who lacks the D, gets the D alone: her next table question brings the table. A rider takes a D with no table 3 s behind it as the answer (RingRider `K.D_ALONE`); a 2.6.4 list that came without its driver's D lets the rounds ask her again after 30 s instead of their 300 s for a name that did not answer; a table's word of a driver older than the X she said to the rider builds no row (RingList `K.X_KEEP`, 300 s). A table's own "closed" for a driver the rider holds on a channel's word alone (no whispered D of hers in the last 150 s) makes her row a told row at once (shown, not bookable), asked herself at the next turn and gone 150 s later (`K.ROW_LIFE`) unless she speaks herself; a row she whispered lately is never touched by a table: a channel only adds. For a driver the rider holds first-hand, another driver's row of her changes her state or price only when it is surely newer than her own D: heard by the teller more than 5 s (RingRider `K.TELL_LAG`) after it, counting the row's age back from the rider's question, so a table that waited in a queue never undoes her D; otherwise a row that says otherwise only gets her asked herself at the next turn; and her own row in a table changes nothing once a D of hers came after the question (the table may have waited behind it). A table's header place counts as her voice only when the table is taken as the answer to a question of the rider's (a late or unasked one names nothing). A rider takes up to 3 packed tables and 36 different rows for one table question (RingRider `K.TABLES`, `K.ANSWER_ROWS`; a row two tables carry counts once, anything past that is ignored), and 2.6.5 drivers send up to 3 (14 Dec 2026: with one, a rider who came after the drivers' first D on a name of 40 listed 82% at 60 s and lost rows before their next 5-minute "still here"). An open driver sends no names (K) with her answer to a table question (her table names the other open drivers); any other question gets names as before, also one that says a version (an asker whose lists are off never asks for a table), and so does a player who is not driving. A rider holds at most 12 told rows on one teller's word alone (RingRider `K.TOLD_PER_TELLER`; a row a second teller also gave does not count), of 60 in all (`K.TOLD_MAX`). A row past that cap waits 60 s (`K.TURN_KEEP`) and is taken, with both tellers, when a second teller gives it; a table that left rows waiting brings her next turn 2 s later (`K.CONFIRM_WAIT`), at most 2 times in 45 s (`K.CONFIRM_MAX`), and that question may go up to `K.CONFIRM_MAX` above `NETK.Q_CAP`. An owed answer whose asker's name bounced is dropped and the answers behind it go on. While she lists nobody, a turn waits on nobody: the rounds ask the Helper's drivers, founders and starter names as before, and the turn's own question to a saved name holds no starter name back (`NETK.OWN_WAIT` counts only the rounds' questions); the first updated driver who lands after a step that listed nobody is asked for her table at once.
- Each driver whose table gave the rider at least 2 rows that no other driver gave for 12 s (RingRider `K.SOLE_WAIT`) has up to 4 of them checked by the rider's own plain question (`K.SELF_CHECKS`), once a session, never in a look's first 10 s (`K.AUDIT_AFTER`), one driver's checks begun per 4 s (`K.AUDIT_GAP`), the questions themselves at most one per 4 s (Net.RingTrust `K.VERIFY_GAP`).
- A closed window asks nobody but its favourites and drivers last seen at a watched place: one question in 10 minutes in all (RingRider `K.CLOSED_GAP`).

## Crew offers (whispers to the captain's own crew)

| Limit | Constant | Value | Where |
|---|---|---|---|
| Crew offers that may go out at once. | `OFFERS.BURST` | 4 | `Wuber/Drive/Team.lua` |
| After that, one crew offer goes each this many seconds. | `OFFERS.EVERY` | 1 | `Wuber/Drive/Team.lua` |

A crew window whose button says that another Warlock of the crew summons a rider asks that Warlock's window, when no cast comes, whether it has the rider on its list (TURN): one group message 10 s after the line appeared (`DR.TURN_ASK` in Wuber/Drive/Queue.lua), the next after 20 s more, then 40 s, each time twice as long. The asked window answers only when it knows more, with one message (2.9.13).

A character Wuber already knows is offline (the group, the friends list or the guild roster says so) gets no crew whisper.

A captain who comes to a group where a crew member already is sends the crew's settings there by themselves: two group messages (CFG and SVC), once for each time the two meet, 5 s after the first hello heard from a crew member (`SETTINGS_WAIT` in Wuber/Drive/Team.lua), never again on later hellos, and not at all when a whole sync that was asked for has already carried them. They go through the crew's own send budget like everything else.

A crew member taken with "Add anyway" whose Wuber says hello in the group after all gets one crew offer by itself: once a session for each member (a /reload does not start a new session), at least a minute after the last offer to them (`OFFER_SHOWN`), never in raid summons and never for another captain's crew member. A window in no crew that hears itself in a captain's crew list as a helper without Wuber answers with one group hello, once for each captain.

## The channel and public chat

A rider who lists no driver asks on her channel name (ChannelSlots `K.COLD_TRIES` 2 tries, `K.COLD_GAP` 6 s apart, then none for `K.COLD_COOL` 120 s). On her faction's first name she stays there when nobody answers, and looks ahead from her second slot at the next `K.STEP_MAX` 3 names, one question each (`K.LOOK_WAIT` 6 s on a name), at most once in `K.LOOK_REST` 600 s.

(2.9.17) Before the first question the rider listens for `K.COLD_LISTEN` 1 s; while others are heard asking there it waits up to `K.COLD_HOLD` 3 s, as the answer they get may serve this rider too, and asks only when no driver was heard by then. A rider who got nothing while others were asking too starts again `K.COLD_CROWD` 55 s after the first question, not 120 s after the last. A question that came back or never went is no try: it goes again after `K.COLD_BACK` 3 s, then after twice as long each time up to `K.COLD_BACK_MAX` 30 s, inside the channel's own `CHK.PER_MIN` 6 messages a minute. A rider who heard the drivers while listening asks nothing; before the first look at other names one question goes on the own name (once in `ASKED_LIVE` 660 s), so that nobody takes the rider for one of another name.

(2.9.17) The public answer. The asked drivers answer by whisper, `K.COLD_BUDGET` 6 in `K.COLD_WINDOW` 60 s each. For a question they have no whisper left for, and for a rider who asks a second time, ONE driver says one beacon on the name, 0.3 to 1.8 s later; the others hear it and are silent. The next one comes `K.PUBLIC_GAP` 2.5 s after the last beacon there at the earliest, 5 s from `K.PUBLIC_BUSY` 6 beacons a minute on, and only when a rider asked after it. The second question carries a "2" behind its id, so a driver before 2.9.17 takes it for an old question and says its beacon on the name too (at most one in `Q_QUIET` 15 s, inside its governor) instead of nothing. When that rush of two riders or more is over, or `K.PUBLIC_CROWD` 5 riders asked within `K.PUBLIC_NEAR` 10 s, each driver who was silent says one, spread over `K.PUBLIC_OVER` 1.5 s, until `K.PUBLIC_ALL` 10 beacons were heard there since the last of them asked. One driver says at most `K.PUBLIC_MAX` 4 a minute, inside the channel's own budget. From `K.T` 20 messages a minute on the name (Net.ChannelScale) that last round of every driver is left out, as it is for a driver who has given `K.PUBLIC_ROUNDS` 2 of these 4, and the one answer goes on, 5 s after the last beacon a driver heard there (two drivers may still speak at the same moment) (2.9.18; before, a loud name got no answer, and the riders' own questions made it loud). (Before, every driver out of whispers said one at once, all in the same second, and nobody for a minute after that.)

| Limit | Constant | Value | Where |
|---|---|---|---|
| A "[Wuber]" advert is posted at most once per this many seconds. | `W.ADVERT_GAP` | 900 | `Wuber/Net/Outreach.lua` |
| An advert line is at most this many bytes. | `NETK.ADVERT_MAX` | 200 | `Wuber/Net/Outreach.lua` |
| A periodic D goes to the community this many seconds after the last copy. | `CX.EVERY` | 80 | `Wuber/Net/Community.lua` |
| A rider's Q copy to the community goes at most this often (seconds). | `CX.Q_GAP` | 60 | `Wuber/Net/Community.lua` |
| (2.8.2) A player still wearing BALLER MODE's Gold Aviator Shades (3 days after a paid BALLER ride) tells the channel at most once per this many seconds, with the time left (kind U "4"), plus once about 30 s after logging in; never with "Show my BALLER shades" off (turning it off sends one "3"), never in combat, in an instance or while this account cannot send (that one is skipped, the next comes at its time). A player who is not driving sends every U on the channel inside the side window that H, W and E share (Net.ChannelSlots `K.SIDE_MAX` = 4 in `K.SIDE_WINDOW` = 60 s), only while Wuber is in use. | `W.BALLER_SHADES_EVERY` | 1200 | `Wuber/Core/Base.lua` |

Channel slots (Wuber/Net/ChannelSlots.lua; these live in its constants table `K`, so they are written as sentences):

- (2.9.20) One rider still asks on WuberNet (`W.CHANNEL_OLD_ASK`): the one whom the first name does not let in (refused, or full and silent), whose window is open and who has listed nobody for 15 s (`K.RIDER_OLD_WAIT`). One question that a few drivers answer by whisper; 6 s and 15 s after it, while nobody has answered, one that every driver there answers with a D (`K.VISIT_PLAIN`: one D in 15 s each, for all who are there, `K.OLD_ANSWER_GAP`), as the few give 6 whispers a minute (`K.COLD_BUDGET`) and say nothing there after that; 22 s for an answer (`K.VISIT_STAY`; 40 s in all, `K.VISIT_MAX`), then WuberNet is left, at once when a driver is listed. Not again before 5 minutes (`K.VISIT_REST`: a driver who opens later is found by then, for about 6 joins an hour more than 2.9.19 made), with one free place an hour (`K.VISIT_REST_ONE`); with two, 30 s after a visit cut short because the window was shut before an answer (`K.VISIT_CUT`), three times in ten minutes at most (`K.VISIT_CUTS`), and 6 hours after WuberNet refused the rider. Why: an open driver of 2.6.5 to 2.9.19 who heard a 2.6.4 client speaks on the first name and on WuberNet only, so that rider shares no name with them. It can go once those versions are rare. (2.9.21) With room for one Wuber name a rider who lists fewer than five drivers heard first-hand (`K.FEW`) counts as one who lists nobody, for the visit and for its second question: one stray row kept that rider from every driver there. Never for that reason while a ride is asked for or on; one asked for in the visit ends it. Price: the own name is left for at most about 26 s, once an hour, with 2 more joins and 3 or 4 messages; the visit ends at the fifth driver (one that began with nobody listed at the first, as before).
- (2.9.20) With room for two names such a rider asks there first of all, whether drivers are listed or not: 1 s after the window opened (`K.AWAY_WAIT`), not during a ride. One question that every driver there answers with a D (one D in 15 s each, for all who are there), a second one 15 s later only when no D came within 4 s (`K.AWAY_ANSWER`: they had just answered somebody else); WuberNet is left 8 s after an answered question (`K.AWAY_STAY`), else after 22 s, and not asked for this reason again for an hour (`K.AWAY_REST`). In that hour: 1 join and 1 or 2 messages. 2.9.19 made that join too, and stayed 60 s. The rows found there would go after 150 s: at least every 80 s (`K.FAR_ASK`; since 2.9.21 not before the first 80 s are over, as every visitor hears the same few drivers there) the rider's question in turn goes to one of those drivers, whose table names the others, and a row that has run out goes on as that table's (told, not heard: `keepFar` in Net.RingTurn). The number of questions stays the same.
- (2.9.20) A refusal of an earlier session keeps a rider off the first name no longer: it is asked at once, and the next name is joined within a second when it refuses her again (one join more at such a login; a driver goes by the note as before). A rider with room for two names, the window open and no ride on asks a first name that is not hers again from her second seat (`K.HOME_AGAIN`: 30, 60, 120, 300 s after a refusal, then every 600 s, each a third shorter or longer by chance; about 10 joins in the first hour, 6 in each one after it, which the game answers with a refusal, no message; the looks at other names stay as many as they were): her own name stays hers meanwhile. When it lets her in she asks one question there, and keeps both names for up to 180 s (`K.BRIDGE_MAX`).
- (2.9.20) A driver known only from another driver's table, whose proof of the mark is saved, gets the next table question at once, one driver a second, each at most once in 45 s (`K.OPEN_SKIP`). While the window is open, a favourite or a driver with the mark who was heard on the channel gets one question `NETK.KEEP_ASK` 90 s before the row would lapse, inside the same limits as the rows heard by whisper: for each such driver one whisper 60 s after the rider left that channel, else one in 570 s.
- (2.9.20) A rider's question on the channel goes ahead of the rider's own whispers that wait (`priority` in Net.Transport), as a driver's beacon does: it reaches every driver on the name, and waited up to 22 s behind questions to drivers of other days. The number of messages stays the same.
- (2.9.20) Nobody else joins WuberNet any more and nothing else is sent there (`W.CHANNEL_OLD_ON`, off): 2.6.4 and older are not looked after. A driver's second channel is always the next name of the walk. The two lines below, and whatever else this page says of sends on WuberNet, held until 2.9.19.
- (2.6.6) A 2.6.5 driver whose saved world heard a 2.6.4 client in the last 7 days looks at WuberNet once a session, at the start of her first shift, for 60 s (`K.OLD_LOOK`), in NEXT's slot. She sends nothing there in it; a 2.6.4 client heard there starts the bridge, whose sends are counted as before. A driver whose world never heard a 2.6.4 client takes no look.
- (2.6.6) A rider with room for one Wuber name swaps it to WuberNet 6 s (`K.SWAP_NOD`) after her first cold Q on her faction name went, came back, and no driver answered it (else after 15 s, `K.RIDER_OLD_WAIT`). Nothing more is sent for it: her one Q on WuberNet, as before.

### Both channel names (2.9.11, Wuber/Net/ChannelScale.lua, its constants table `K`)

Some clients get nothing on the first channel name, so drivers and riders of one world can end up on two. A driver holds the next name beside their own as before (no channel more), and while nobody speaks or asks on it nothing here is sent.

- While a driver speaks on the second name (heard there in the last `K.THERE_KEEP` 660 s, and for `K.THERE_SURE` 60 s at least), or a rider asked there who had not asked on the first one in the 660 s before (`K.ASKED_LIVE`; it counts `K.ASKED_KEEP` 330 s), a driver's beacon goes there as well, just before the one on their own name when their last one there has come back to them, else once this one has (a driver whose messages do not come back sends no copy), and "closed" does. After a copy that had to wait and went alone, the driver's next beacon on their own name is due at once (after `NETK.BEACON_GAP` 5 s, and held back in a crowd like any unchanged one), only while a 2.9.9 or 2.9.10 driver is heard there. At most 4 such copies in 60 s (Channels `CHK.COPY_MAX`, `CHK.COPY_WINDOW`), an allowance of their own; one the game or the allowance refuses is not sent again for its own sake.
- The drivers who speak on that name go first: a copy goes only while they would still send at once after it, by their own rule ((`K.T` 20 - messages heard there in the last minute) x `K.SHARE` 3 / drivers heard there in 30 minutes is over 1; over `K.THERE_STILL` 2 for an unchanged beacon). Else it waits 2 to 4 s (15 to 30 s for an unchanged one), twice as long each time up to `K.THERE_MAX` 60 s. The first copies are spread over `K.THERE_FIRST` 20 s.
- A beacon on a channel names up to `K.PASS_ROWS` 5 drivers its sender hears on the other name and who are not heard on this one, as far as 250 bytes reach: news first, then whoever was named there longest ago, nobody without news twice in `K.PASS_AGAIN` 45 s. It costs no message of its own, but one: while under `K.PASS_T` 8 messages a minute are heard, news brings a driver's next beacon forward, after 3 to 48 s (the more drivers, the longer: `K.PASS_MIN`, `K.PASS_EACH`, `K.PASS_MOST`), once in `K.PASS_GAP` 30 s at most, and not when another driver has passed it on by then.
- A rider who reads something else there of a listed driver than the list says asks that driver, within 8 s (RingRider `K.PASS_SPREAD`), at most 6 times in 45 s (`K.PASS_ASKS`), inside the 16 questions a minute and never the same driver twice in 45 s. Whoever passed on something the answers prove wrong 2 times (`K.PASS_WRONG`) is not read again for `K.SOLE_BAN` 600 s.
- A rider leaves a name only on proof that it gives them nothing: their own question there did not come back, or two drivers name it and nothing came for `K.DEAF_WAIT` 600 s (ChannelSlots; an open driver speaks at least every 540 s). After `K.DEAF_FIRST` 300 s the rider is in it again and, when it stays silent for 90 s, asks one question there; without its echo the name is left for `K.DEAF_KEEP` 1,800 s.
- A driver who had to leave the first name tests it again after 90 s, then 3 minutes, then every 5 minutes (Channels `CHK.LOOK_BACK`, `CHK.LOOK_DOWN`; 2.9.17, up to 30 minutes before): one join and, only when the game lets the driver in, one beacon each time, out of the tests' allowance. After a login or a new shift that passed over a name which refused this player in the last 6 hours (`CHK.REFUSED_KEEP`) the first look comes 3 s after the start. A later name that stayed silent once takes its turn in the same looks. A driver the game refused a name says one more beacon on the next name, 9 to 12 s after the refusal (`CHK.AWAY_AGAIN`), for the drivers who take that name as their second one later; once, whatever the number of refusals. Nothing is sent on a name before the game has answered the join (Net.Base `ANSWER_MAX` 3 s at most), and from the third refusal in a row the joins are `CHK.JOIN_GAP` 4 s apart.

### The stops (2.9.9, Wuber/Net/ChannelSpread.lua; its constants table `K`)

A second set of channel names, used only while the first ones do not work for a client, or bring nobody. On a day with no trouble a driver with rides and a rider who books inside 90 s send and join nothing here.

- A driver whose own channel name was locked, refused or silent waits on `K.POSTS` 6 stops until `K.TROUBLE_KEEP` 600 s after the last such sign; a driver open for `K.IDLE_AFTER` 1,200 s without a paid ride waits on `K.POSTS_IDLE` 3. On each stop she sends one question when she joins, one `K.PROVE_FIRST` 45 s later, then after twice as long each time up to `K.PROVE_MAX` 600 s (up to `K.PROVE_SOON` 90 s while stops that worked go silent on her).
- A driver joins a stop every 3 s at most, after 30 joins every 10 s, after 60 every 30 s (`K.POST_GAP`). While her names do not work and she knows fewer than `K.MEET` 2 drivers she also looks at one stop every 10 s, after 20 looks every 120 s (`K.MEET_GAP`).
- A rider looks only while the window is open and no ride is on. With nobody listed: one stop every 2 or 3 s in the first two minutes, every 4 or 5 s up to six minutes, every 30 s up to fifteen, then one every two minutes (`K.PACE_BLOCKED`, `K.PACE_SILENT`); closing and opening the window does not start this again, `K.CALM` 1,800 s without a look do. With drivers listed and no ride after `K.ROUND_AFTER` 90 s: `K.ROUND` 10 stops, one after the other (she is in one at a time, about 8 s each, `K.ROUND_GAP` 4 s apart at the least), once in `K.ROUND_REST` 600 s (once in `K.ROUND_FOUND` 120 s while she lists fewer than `K.ROUND_FEW` 5 and the last round met a driver she did not list; for `K.ROUND_BAD` 2 rounds also when her own names do not work). The first round after the window opened has `K.ROUND_ASKED` 20 stops if she asked for a ride since then and nobody accepted. A list with nobody but drivers she knows from a table only, or who left her request without a ride while their sign says "open" (`W.LetDown`), counts as nobody listed after `K.NO_USE` 20 s.
- A look is one join, one short question, `K.ANSWER` 5 s and one leave; at most `K.AT_ONCE` 5 at a time. At most `K.SEND_MAX` 30 questions on stops go in `K.SEND_WINDOW` 60 s, inside the shared send budget and behind every whisper.
- An open driver answers a question on a stop by whisper with the cold ask's answer: at most `K.ANSWERS` 6 in `K.ANSWERS_IN` 60 s, and at most `K.ANSWERS_STOP` 2 of them on one stop; those on the channel names have their own six (the cold ask's limits above), and neither takes from the other. A question on a stop never brings a beacon on a channel. The same player gets at most one in `K.SAME_RIDER` 60 s, another driver she heard herself one in `K.SAME_DRIVER` 600 s, and a player who asked her by whisper in the last `K.KNOWS_ME` 330 s none. Nothing else said on a stop is read.
- When the game holds a question on a stop back or takes no joins, the stops rest `K.REST` 60 s (no join; after a held-back question no question either) and every pace is halved, up to `K.SLOW_MAX` 8 times slower; after `K.REST_FAILS` 8 names in a row without her own message back anywhere they rest 60 s, then twice as long each time up to `K.REST_MAX` 1,800 s. The first channel names are not slowed by this.
- `K.FREE` 4 of the game's 20 channel places always stay free, nothing is joined while number 1 or 2 is free, and nothing is joined, asked or left in a fight, in an instance or for `K.LOAD_QUIET` 30 s after a loading screen.
- A rider who met drivers on a stop passes their names on to a new rider who asks on the channel: one K, inside the limits of the gossip above.

## Wuber Eats (what a Mage and a buyer send each other)

| Limit | Constant | Value | Where |
|---|---|---|---|
| While Delivering is on, a Mage's courier beacon goes out every this many seconds (and on a fee change; never while it is off; nothing is posted to public chat when it goes on). | `EATS.BEACON_EVERY` | 60 | `Wuber/Eats/Net.lua` |
| A Mage has this many seconds to answer an order; no answer counts as busy and nothing is resent. | `EATS.ANSWER_WAIT` | 45 | `Wuber/Eats/Net.lua` |
| After a cancel, a buyer waits this many seconds before the next order. | `EATS.CANCEL_WAIT` | 30 | `Wuber/Eats/Net.lua` |
| A buyer sends at most this many orders in any 10 minutes. | `EATS.ORDERS_PER_10MIN` | 4 | `Wuber/Eats/Net.lua` |
| At most this many orders wait on one Mage. | `EATS.WAITING_PER_MAGE` | 3 | `Wuber/Eats/Net.lua` |
| A buyer has at most this many live orders. | `EATS.LIVE_ORDERS_PER_BUYER` | 1 | `Wuber/Eats/Net.lua` |
| Only after the accept, and only to the order's other party, a position goes at most once per this many seconds (never saved; it stops at once on cancel, delivery or timeout). | `EATS.POSITION_EVERY` | 15 | `Wuber/Eats/Net.lua` |
| At most this many positions per order, each way. | `EATS.POSITIONS_PER_ORDER` | 40 | `Wuber/Eats/Net.lua` |
| The Mage pin fades after this many seconds without a position ... | `EATS.PIN_FADE` | 45 | `Wuber/Eats/Net.lua` |
| ... and is hidden after this many. | `EATS.PIN_HIDE` | 180 | `Wuber/Eats/Net.lua` |
| After orders to this many different Mages with no answer, a buyer is told orders are not getting through (nothing is resent in a loop). | `EATS.SILENT_MAGES` | 3 | `Wuber/Eats/Net.lua` |
| (2.8.3) A buyer who opens Wuber Eats sends one "any Mages?" ask on the channel at most once in this many seconds (never by whisper, never for a Mage, never in an instance or with an order on the go). | `EATS.ASK_EVERY` | 60 | `Wuber/Eats/Net.lua` |
| (2.8.3) ... it is tried this long after Wuber Eats opened while the channel name is still being joined, then given up until the next opening. | `EATS.ASK_TRY` | 20 | `Wuber/Eats/Net.lua` |
| (2.8.3) A Delivering Mage answers asks with her normal beacon (on the channel) at most once in this many seconds. | `EATS.ASK_ANSWER_GAP` | 15 | `Wuber/Eats/Net.lua` |

Every Eats message is under 80 bytes and goes through the shared send budget below; order messages go by addon whisper only, to one player.

Two more limits of the order flow (Wuber/Eats/Order.lua, in Eats.TUNE): a client answers a message about an order it no longer knows (a /reload forgets orders) with one cancel per order id, at most 20 such answers in a session (answeredMax); and an accepted order ends by itself after 30 minutes (orderMax), with one cancel to the other side.

## Guild and group (the hidden question to your guild and group; one message per route, in the shared send budget)

| Limit | Constant | Value | Where |
|---|---|---|---|
| The first guild or group ask goes out this many seconds after login (plus up to 30). | `NETK.GROUP_FIRST` | 60 | `Wuber/Net/GroupRoute.lua` |
| Then one ask per route goes out every this many seconds ... | `NETK.GROUP_EVERY` | 600 | `Wuber/Net/GroupRoute.lua` |
| ... plus up to this many seconds of jitter. | `NETK.GROUP_JITTER` | 60 | `Wuber/Net/GroupRoute.lua` |
| A K (driver names) goes on the same route at most once per this many seconds; a Q goes in between. | `NETK.GROUP_K_EVERY` | 1800 | `Wuber/Net/GroupRoute.lua` |
| A roster change with a stranger in the group, or opening a driver shift while in a guild, brings the next ask on that route to this many seconds from now ... | `NETK.GROUP_SOON` | 10 | `Wuber/Net/GroupRoute.lua` |
| ... at most once per this many seconds. | `NETK.GROUP_SOON_GAP` | 120 | `Wuber/Net/GroupRoute.lua` |

Nothing goes out in combat or in an instance, with "Share drivers with my guild and group" off, or to a group of only your crew or your own characters. A driver who hears the ask answers by whisper under the answer limits above.

## Clickers wanted and Clickers available (kind H)

| Limit | Constant | Value | Where |
|---|---|---|---|
| A Warlock's ask for clickers, or a player's "I can click", lasts this many seconds. | `CL.LIFE` | 1800 | `Wuber/Net/Clickers.lua` |
| Each is sent again every this many seconds ... | `CL.EVERY` | 300 | `Wuber/Net/Clickers.lua` |
| ... at most this many times (only into an empty send queue, so a D is never delayed). | `CL.SENDS` | 6 | `Wuber/Net/Clickers.lua` |
| Never more than one H (ask, available or an end) per this many seconds. | `CL.GAP` | 60 | `Wuber/Net/Clickers.lua` |
| An end message (E or W) waits at most this many seconds for an empty queue. | `CL.END_TRY` | 60 | `Wuber/Net/Clickers.lua` |
| A place name in an ask or an "I can click" is at most this many bytes. | `CL.PLACE` | 32 | `Wuber/Net/Clickers.lua` |
| One offer to click per Warlock per this many seconds (both sides). | `CL.OFFER_GAP` | 60 | `Wuber/Net/Clickers.lua` |
| A Warlock keeps at most this many offers. | `CL.MAX_OFFERS` | 10 | `Wuber/Net/Clickers.lua` |
| Each board (Warlocks asking, clickers available) keeps at most this many rows. | `CL.MAX_ROWS` | 20 | `Wuber/Net/Clickers.lua` |
| A row goes this many seconds after its sender's last message. | `CL.ROW_KEEP` | 360 | `Wuber/Net/Clickers.lua` |
| One message per sender is counted per this many seconds. | `CL.SENDER_GAP` | 60 | `Wuber/Net/Clickers.lua` |

## Wishes (kind W, the rider's pinned bounty and the driver's wanted list)

| Limit | Constant | Value | Where |
|---|---|---|---|
| A wish lasts this many seconds (30 minutes), then it ends. | `BK.LIFE` | 1800 | `Wuber/Net/Bounty.lua:47` |
| A wish is sent again every this many seconds while it is active. | `BK.EVERY` | 300 | `Wuber/Net/Bounty.lua:48` |
| A wish is sent at most this many times. | `BK.SENDS` | 6 | `Wuber/Net/Bounty.lua:49` |
| Never more than one wish send a minute (the send waits a second longer than this, for the clock's whole seconds). | `BK.GAP` | 60 | `Wuber/Net/Bounty.lua:50` |
| Each wish send goes by whisper to at most this many drivers from the rider's whisper round. | `BK.WHISPERS` | 6 | `Wuber/Net/Bounty.lua:55` |
| Driver: one counted wish per sender is kept per this many seconds. | `BK.SENDER_GAP` | 60 | `Wuber/Net/Bounty.lua:51` |
| Driver: a changed wish (another place or price) from the same sender counts after this many seconds instead. | `BK.CHANGE_GAP` | 30 | `Wuber/Net/Bounty.lua:52` |
| Driver: at most this many senders' wishes are kept. | `BK.MAX_SENDERS` | 200 | `Wuber/Net/Bounty.lua:54` |
| Driver: a pledge over this many times the median is left out of the price range. | `BK.OUTLIER` | 3 | `Wuber/Net/Bounty.lua:56` |

## VIG marks (kind VG, 2.9.6)

A driver who shows the mark proves it with a VG; a rider asks for a missing one with an ordinary whispered Q (field 11), inside `NETK.Q_CAP`, only with the Wuber window open and never in combat, an instance or a ride. (2.9.19) A rider keeps a proof that checked out and checks it again when its sender claims the mark in a later session: then nobody is asked.

| Limit | Constant | Value | Where |
|---|---|---|---|
| A rider asks the same driver for the proof at most this many times a session. A question the driver answered with "I hold one" while the proof did not come (lost in a crowd) is not counted; after the first such miss the next question follows 65 to 70 s after that answer (`NETK.VIG_REPLY` and a little: a sooner one would be dropped), after a further one `NETK.VIG_ASK_GAP` times the misses plus one. | `NETK.VIG_ASKS` | 3 | `Wuber/Net/Vig.lua` |
| ... and with those at most this many times, whatever the answers. | `NETK.VIG_ASKS_ALL` | 6 | `Wuber/Net/Vig.lua` |
| ... with at least this many seconds between two questions (this much longer after each one that was not counted). | `NETK.VIG_ASK_GAP` | 180 | `Wuber/Net/Vig.lua` |
| A driver's proof follows her D on the channel at most once in this many seconds. | `NETK.VIG_CHANNEL` | 300 | `Wuber/Net/Vig.lua` |
| (2.9.19) When riders wait for it, an open driver's proof goes to the channel instead of a whisper to each, at most once in this many seconds. It counts among her six channel messages a minute; when they are used up, her D goes first for 10 s. | `NETK.VIG_PUBLIC` | 30 | `Wuber/Net/Vig.lua` |
| ... when at least this many wait (one alone gets a whisper; one who could not be whispered for 10 s is enough). | `NETK.VIG_WAITERS` | 2 | `Wuber/Net/Vig.lua` |
| ... and who waited for one and asks again within this many seconds gets a whisper. | `NETK.VIG_SERVED` | 600 | `Wuber/Net/Vig.lua` |
| The proof is whispered to the same player at most once in this many seconds, and only to one who asks (or, by a rider, to the driver being booked). | `NETK.VIG_REPLY` | 60 | `Wuber/Net/Vig.lua` |
| ... and to all players together at most this many times in 60 seconds. | `NETK.VIG_PER_MIN` | 12 | `Wuber/Net/Vig.lua` |

## Everything that leaves the addon (the shared send budget)

| Limit | Constant | Value | Where |
|---|---|---|---|
| Messages that may go out at once. | `NETK.BURST` | 4 | `Wuber/Net/Base.lua` |
| Messages a second after that. | `NETK.RATE` | 1 | `Wuber/Net/Base.lua` |
| At most this many messages wait in the queue. | `NETK.MAX_QUEUE` | 40 | `Wuber/Net/Base.lua` |
| A message is at most this many bytes. | `NETK.MAX_BYTES` | 255 | `Wuber/Net/Base.lua` |
| At most this many whisper-fallback messages (D, X, Q, K) wait. A K waits behind the others; when the line is full a new K is dropped, and anything else takes the place of the newest waiting K. | `NETK.MAX_LOW` | 12 | `Wuber/Net/Transport.lua` |
| The same D, X or K is not whispered to the same player twice within this many seconds, unasked. A D the player asks for is held back only for `NETK.REPLY_QUIET`. | `NETK.SAME_QUIET` | 15 | `Wuber/Net/Transport.lua` |
| After this many channel sends in a row are refused with "not in that channel" (or at once when a join is refused), the channel is given up: left once, and joined again after 10 min, then 30 min, then hourly, until a channel send is accepted. | `NETK.LOST_AFTER` | 2 | `Wuber/Net/Base.lua` |
| After "can't send", probe again no sooner than this many seconds. | `NETK.CANT_SEND_PROBE` | 300 | `Wuber/Net/Transport.lua` |

Other limits are not listed because the code already states them next to the number: for example the 250-byte addon message rule in AGENTS.md. The tables hold 125 limits.

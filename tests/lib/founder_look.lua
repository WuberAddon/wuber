-- tests/lib/founder_look.lua: the tests that play with the founder's look of before 3.0.0 (crown, gold pin, "Founder" tag, first at one fare).
-- 3.0.0 shows none of it: W.IsCreator is always false (Core/Base.lua; tests/fx/no_founder_look_test.lua holds that). The code that draws
-- it is still in the addon, so its tests still run: for the names below the fake game answers W.IsCreator as W.IsFounder does
-- (tests/harness.lua). When that code goes, these tests go with it, and this file. No new test belongs here.
local on = {}
for name in ([==[
FX: the driver's screen gets a burst on Paid and coins for a 5-star rating
cards: the creator's card has the Founder chip, a crown and the brightest glow; others don't
creator pins: bigger, crowned; other pins plain
creator: only W.CREATOR names, never claimable; W.Prominence and the tie-break in W.DriversSorted
dec h: the founder's floating crown has no tooltip and takes no click
fga g2: with no realm named a founder's name heard on the channel is no founder, and no founder is whispered
fga g: a world naming the founders' EU PvE realm: the founder is crowned and her summon gold
fx.arcane driver: the row's portal, the landing flourish and the title emblem hold still with effects off or Reduce motion on
fx.badge: the founder card keeps its crown and its badge side by side; with no effects module the badge is still the real icon
fx.emblem: a listed rider and driver get one on their plate (different colours); the founder keeps the crown; others nothing
fx.emblem: hidden in instances, by its own setting, and never on a forbidden plate
fx.emblem: the preview shows it over my own head and my target's plate, sends nothing, saves nothing and ends by itself
fx.nameplates: LookFor - the founder's crown wins, then a Pioneer, then a driver's badge; a hidden driver gets nothing
fx.nameplates: TurnOnFriendlyPlates switches them on and the founder's crown appears on a plate that was waiting
fx.nameplates: a new zone drops every frame and the sweep puts them back a second later
fx.nameplates: a plate token handed to someone else does not keep the old crown
fx.nameplates: the founder's own crown shows 34 px over her head, hides with the setting; others have none
fx.nameplates: the founder's plate gets a crown and loses it when the plate goes
fx.nameplates: the tooltip line - founder, driver with price and destination, Pioneer, nothing
fx.nameplates: with the plates setting off there are no crowns; turning it on again picks up plates already there
gold end to end: a founder's summon is gold on both windows (portal, ring, arrival, the founder's own cast)
gold moments: the founder's own cast (DRIVE_RITUAL c) plays gold once, only for a founder, only for me
guards2 b20 fx 1: Console rank card reserves RANK_EMBLEM_ROOM, shows founder crest, updates rung and hides on nil rung
guards2 b20 motion 4: FX.TitleEmblem SetTitle switching/hiding and FX.MyTitle founder vs needDriven
nameplates: "Crowns and badges over heads" off hides them (W.db.plates); Moo raises the crown 40 px
nameplates: a crown over the creator, nothing over others; one anchor, explicit size, no mouse
nameplates: forbidden plates skipped; a secret name makes no error and no frame, the 2 s sweep catches the late name
nameplates: released on NAME_PLATE_UNIT_REMOVED, recycled tokens, re-ADDED without REMOVED
net.portal: FounderSummon: G's short caster name (Drive.Kitchen's W.Short) counts only for the ride's payee or driver
net.portal: FounderSummon: a genuine founder's ride is gold; arrival needs the game's own summoner
net.portal: FounderSummon: forged or doubtful founders stay violet
net.portal: FounderSummon: the founder's own cast; a CONFIRM_SUMMON fills W.ride.summonedBy
over heads: with the pointer on your own crown, what is under it gets the hover, both buttons and the wheel
pioneer lookup: 100 drivers on one ruleset, 20 miss lookups under 1 ms; same answers as walk
r15 a: driver side - a Pioneer rider's queue row has the badge, its tooltip and menu header say so; raid rows too; a founder gets none
r15 a: nameplates - the Pioneer variant over a listed player (no mouse), its tooltip line; the founder keeps the crown
r15 a: the founder's look wins - a founder on the lists gets the crown and no Pioneer badge or line
r28 REC-02: realm unknown after an earlier named login: a founder's summon is gold and the founder crowned
r34 k: a crown over another player's plate sits in the background strata, under the Drive button's text
r47 l4: the founder's badge picker offers the Founder crown (name late)
r47 l4: the founder's badge picker offers the Founder crown (name ready)
r47 l: C53r-2: a crew helper (no fare pill shown) still gets the take shrunk and 'today' dropped for it
r47 m2: AUD-236  the founder's emblem preview sits on top of the founder's own crown
r47 o2: the founder's own crown stays hidden in full first person (zoom 0)
r53 c: end to end, the driver card shows the Founder badge for Anita Lift when the rider's GUID is on 6947
r53 c: no realm named, GUID on a founders' server (6947): EU-PvE, founders crowned, remembered
r54 b2: a founder with no badge saved at all is summed up as Founder (automatic), not none
r54 b: a founder can pick Star (label says Star, crown tile off), and the crown tile picks the crown again
r54 b: a founder with no pick shows the crown as the picked tile, named under the row
r6 review #12: 'Anita Lift' on a US realm gets no crown or top glow from others; the founders' own window keeps it
rec: real: a founder's summon is gold when the realm is named (the reference for the pending test below)
rec: real: realm unknown: Wuber knows no ruleset, its own founder character still counts (realm.name.empty71037)
rode with them: tooltip line wording for 0, 1 and 3 rides, and never for a heard seller
run1 k: no GetRealmName, UnitFullName names the EU PvE realm: the ruleset is found, the founder crowned, the seeds listed
speed: with the window shut the founder's own crown is the only OnUpdate, and it still turns
tooltip lines: "Wuber founder" and "Wuber driver · 1g to ..." (legacy)
tooltip lines: "Wuber founder" and "Wuber driver · 1g to ..." (processor)
ui.settings.panel: BRIEF22 T2 a founder sees 'Founder (automatic)' in Your badge; others do not; it is not clickable
v292 top ranks: over-head nameplate boundary 4999 vs 5000/99999, Reduce motion, combat/instance/precedence rules
v292 top ranks: rider row and Confirm card gold boundary (4999 white/muted vs 5000/99999 gold) and founder precedence
vig celebration: nothing over a VIG's own head during it or after, and the founder's crown never flickers
vig combat unlock: combat that interrupts the celebration leaves the founder's crown as it was and gives a VIG none
vig nameplates: priority, over head, own crown, and tooltip lines
vig part 1: proof check, spaces, saved for this character, silent wrong code
whisper: a rider in another channel copy sees the founder by whisper, gets her changes, books end to end
]==]):gmatch("[^\r\n]+") do on[name] = true end
return on

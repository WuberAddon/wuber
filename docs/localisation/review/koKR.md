# Korean (`koKR`) Localisation Review

- **Locale file:** `Wuber/Locales/koKR.lua`
- **Changed keys:** 88
- **Keys added / removed / renamed:** 0

## Changed Keys

| # | Key | Old text | New text | Reason |
|---|---|---|---|---|
| 1 | `Top worst:` | `최악 상위:` | `가장 느린 호출:` | "최악 상위:" ("worst upper rank") is unnatural literal translation; "가장 느린 호출:" naturally describes slowest single calls. |
| 2 | `Robin` | `개똥지빠귀` | `울새` | "개똥지빠귀" means dusky thrush and contains "개똥" ("dog dung"), unpleasant in a ride passphrase; "울새" is the accurate Korean word for robin. |
| 3 | `Driving` | `Driving` | `운행` | Translate English left by accident (also used as the "Driving" Settings section heading). |
| 4 | `Accept` | `Accept` | `수락` | Translate English left by accident (also used as UI "Accept" button label). |
| 5 | `Decline` | `Decline` | `거절` | Translate English left by accident. |
| 6 | `Status` | `Status` | `상태` | Translate English left by accident. |
| 7 | `Beacon` | `Beacon` | `비콘` | Translate English left by accident, matching "비콘" elsewhere in koKR. |
| 8 | `Drivers` | `Drivers` | `기사` | Translate English left by accident and satisfy glossary term "driver" = "기사". |
| 9 | `Queue` | `Queue` | `대기열` | Translate English left by accident, matching "대기열" elsewhere in koKR. |
| 10 | `Find and be found through the game's Group Finder` | `게임의 파티 찾기로 찾고, 또 찾아지세요` | `게임의 파티 찾기로 기사를 찾고 나를 알리세요` | Replace ungrammatical Korean passive "찾아지세요" ("be found") with natural Korean phrasing. |
| 11 | `List me in the Group Finder` | `나를 등록` | `파티 찾기에 등록` | Include "파티 찾기" ("Group Finder") for clarity and glossary consistency ("group" = "파티"). |
| 12 | `Dark obsidian with Warlock fel-green highlights.` | `어두운 흑요석색에 흑마법사 지옥불 녹색 강조.` | `어두운 흑요석색에 흑마법사 지옥 마력 녹색 강조.` | In WoW koKR, "지옥불" means fiery Hellfire, whereas Warlock green Fel magic is "지옥 마력". |
| 13 | `Fel` | `지옥불` | `지옥 마력` | Use WoW koKR Fel terminology ("지옥 마력") instead of "지옥불" (Hellfire). |
| 14 | `Stop` | `Stop` | `중지` | Translate English left by accident (used +7 times in UI including the Raid Summons Stop button). |
| 15 | `Move` | `Move` | `이동` | Translate English left by accident. |
| 16 | `Pop` | `Pop` | `팝업` | Translate English left by accident. |
| 17 | `Push` | `Push` | `밀기` | Translate English left by accident. |
| 18 | `Crown` | `Crown` | `왕관` | Translate English left by accident, matching "왕관" elsewhere in koKR. |
| 19 | `Badge` | `Badge` | `배지` | Translate English left by accident, matching "배지" elsewhere in koKR. |
| 20 | `That's you!` | `바로 당신이에요!` | `본인입니다!` | Replace confrontational/translationese pronoun "당신" with natural polite Korean UI phrasing. |
| 21 | `You're next` | `다음은 당신입니다` | `다음 순서입니다` | Replace unnatural/confrontational "다음은 당신입니다" with natural Korean queue status "다음 순서입니다". |
| 22 | `The people who made Wuber. Rides with them are the real deal.` | `Wuber를 만든 사람들입니다. 이들과의 탑승은 진짜입니다.` | `Wuber를 만든 사람들입니다. 믿고 맡길 수 있는 진짜 탑승입니다.` | Replace stiff literal calque "이들과의 탑승은 진짜입니다" with idiomatic Korean while keeping glossary term "탑승". |
| 23 | `Bounty offers: you are an open driver.` | `현상금 제안: 당신은 예약 가능한 기사입니다.` | `현상금 제안: 현재 예약 가능한 기사 상태입니다.` | Drop awkward translationese pronoun "당신은" in Korean UI status message. |
| 24 | `Next best to the same place` | `같은 장소로 가는 차선` | `같은 장소로 가는 다음 추천` | Avoid homonym "차선" (which reads as "traffic lane" in a driving theme rather than "second-best"). |
| 25 | `Next best driver` | `차선 기사` | `다음 추천 기사` | Avoid homonym "차선 기사" ("lane driver"); use clear "다음 추천 기사". |
| 26 | `theme colour color dark light daylight night classic fel ember warm contrast parchment paper ocean teal blue rose pink plum look appearance skin` | `테마 색 어두운 밝은 한낮 밤 클래식 지옥불 불씨 대비 양피지 종이 바다 청록 파랑 장미 분홍 외형 스킨 theme` | `테마 색 어두운 밝은 한낮 밤 클래식 지옥 마력 지옥불 불씨 대비 양피지 종이 바다 청록 파랑 장미 분홍 외형 스킨 theme` | Include updated Fel theme name "지옥 마력" in Settings search keywords. |
| 27 | `On: you and a Wuber rider see the same two words, so you know it's the right person. Your crew follows the captain.` | `켬: 나와 Wuber 승객에게 같은 두 단어가 보여서 맞는 사람인지 알 수 있습니다. 크루는 선장의 설정을 따릅니다.` | `켬: 나와 Wuber 승객에게 같은 두 단어가 보여서 맞는 사람인지 알 수 있습니다. 크루는 크루장의 설정을 따릅니다.` | Replace literal "선장" ("ship captain") with "크루장" ("crew leader"), matching lines 2214 and 2218. |
| 28 | `Follows your captain's setting.` | `선장의 설정을 따릅니다.` | `크루장의 설정을 따릅니다.` | Unify crew leader term on "크루장" instead of "선장" ("ship captain"). |
| 29 | `For Warlocks and crews: badge, adverts, invites, trades, the shift's split.` | `흑마법사와 크루용: 배지, 홍보, 초대, 거래, 교대 수익 분배.` | `흑마법사와 크루용: 배지, 홍보, 초대, 거래, 근무 수익 분배.` | Unify work "shift" on "근무" (matching Console.lua "이번 근무") rather than "교대" ("handover/swap"). |
| 30 | `Settings has a new Theme row: Classic, Daylight, Night or Fel. The window changes colour at once.` | `설정에 테마 줄이 생겼습니다: 클래식, 한낮, 밤, 지옥불. 창 색이 즉시 바뀝니다.` | `설정에 테마 줄이 생겼습니다: 클래식, 한낮, 밤, 지옥 마력. 창 색이 즉시 바뀝니다.` | Match updated Fel theme name L["Fel"] = "지옥 마력". |
| 31 | `New arcane effects on the rider and driver screens. Settings, Sound, "Effects" turns them down (Light) or off.` | `승객 화면과 기사 화면에 새로운 신비한 효과가 생겼습니다. 설정 > 소리의 "효과"에서 약하게 하거나 끌 수 있습니다.` | `승객 화면과 기사 화면에 새로운 비전 효과가 생겼습니다. 설정 > 소리의 "효과"에서 약하게 하거나 끌 수 있습니다.` | Use WoW koKR term "비전 효과" for "arcane effects", matching line 1321 right below it. |
| 32 | `Wuber reads public chat channels (Trade, LookingForGroup, Services, World, General) and invites players who seem to want your place. It can misread` | `Wuber는 공개 대화 채널(Trade, LookingForGroup, Services, World, General)을 읽고 내 장소를 원하는 것 같은 플레이어를 초대합니다. 잘못 읽을 수도 있습니다` | `Wuber는 공개 대화 채널(거래, 파티찾기, 서비스, 월드, 공개)을 읽고 내 장소를 원하는 것 같은 플레이어를 초대합니다. 잘못 읽을 수도 있습니다` | Localise public chat channel names to match Korean WoW client channels. |
| 33 | `too soon after the last whisper back` | `직전 귓속말 답장 후 너무 이름` | `직전 귓속말 답장 후 시간이 너무 짧음` | Avoid homograph "이름" ("name" vs "early"); express "too soon" unambiguously. |
| 34 | `Thank you, {name}! Enjoy {dest} - {service} is here whenever you need a lift.` | `감사합니다, {name}님! {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}가 있어요.` | `감사합니다, {name}님! {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}에서 도와드릴게요.` | Avoid batchim-sensitive subject particle "{service}가" after arbitrary service names; "{service}에서" works for all names. |
| 35 | `Thank you for the tip, {name}! Enjoy {dest} - {service} is here whenever you need a lift.` | `팁 감사합니다, {name}님! {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}가 있어요.` | `팁 감사합니다, {name}님! {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}에서 도와드릴게요.` | Avoid batchim-sensitive subject particle "{service}가" after arbitrary service names. |
| 36 | `Sorry {name}, {service} won't be summoning you: {reason}.` | `죄송해요 {name}님, {service}는 소환해 드릴 수 없어요: {reason}.` | `죄송해요 {name}님, {service}에서는 소환해 드릴 수 없어요: {reason}.` | Avoid batchim-sensitive topic particle "{service}는" after consonant-ending service names; "{service}에서는" is always grammatical. |
| 37 | `Thanks for riding {service}! Please open a trade with {payto} and type {price}.` | `{service}를 이용해 주셔서 감사합니다! {payto}에게 거래를 열고 {price}를 입력해 주세요.` | `{service} 이용해 주셔서 감사합니다! {payto}님에게 거래를 열고 {price} 입력해 주세요.` | Avoid batchim-sensitive object particles "{service}를"/"{price}를" and add polite "-님" to "{payto}". |
| 38 | `Thank you, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift.` | `감사합니다, {name}님! {payto}가 {paid}를 받았어요. {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}가 있어요.` | `감사합니다, {name}님! {payto}님이 {paid} 받았어요. {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}에서 도와드릴게요.` | Fix batchim-sensitive "{payto}가" / "{service}가" using polite "{payto}님이" and "{service}에서". |
| 39 | `Thank you for the tip, {name}! {payto} got your {paid} - enjoy {dest}, {service} is here whenever you need a lift.` | `팁 감사합니다, {name}님! {payto}가 {paid}를 받았어요. {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}가 있어요.` | `팁 감사합니다, {name}님! {payto}님이 {paid} 받았어요. {dest}에서 즐거운 시간 보내세요. 이동이 필요하면 언제든 {service}에서 도와드릴게요.` | Fix batchim-sensitive "{payto}가" / "{service}가" using polite "{payto}님이" and "{service}에서". |
| 40 | `no such message` | `no such message` | `해당 메시지 없음` | Translate English left by accident. |
| 41 | `not a text` | `not a text` | `텍스트가 아님` | Translate English left by accident. |
| 42 | `Raid summons stopped: the crew captain left the group.` | `공격대 소환 중지: 크루 선장이 파티를 나갔습니다.` | `공격대 소환 중지: 크루장이 파티를 나갔습니다.` | Unify crew leader term on "크루장" instead of "크루 선장" ("ship captain"). |
| 43 | `Pending` | `Pending` | `대기 중` | Translate English left by accident. |
| 44 | `Declined` | `Declined` | `거절됨` | Translate English left by accident. |
| 45 | `Join Trade or LookingForGroup first.` | `먼저 Trade나 LookingForGroup 채널에 들어가세요.` | `먼저 거래나 파티찾기 채널에 들어가세요.` | Localise Trade and LookingForGroup channel names to Korean WoW terms ("거래", "파티찾기"). |
| 46 | `Your captain starts and stops the raid summons.` | `선장이 공격대 소환을 시작하고 멈춥니다.` | `크루장이 공격대 소환을 시작하고 멈춥니다.` | Unify crew leader term on "크루장" instead of "선장" ("ship captain"). |
| 47 | `Join Trade or General first` | `먼저 Trade나 General 채널에 들어가세요` | `먼저 거래나 공개 채널에 들어가세요` | Localise Trade and General channel names to Korean WoW terms ("거래", "공개"). |
| 48 | `Your captain` | `내 선장` | `내 크루장` | Unify crew leader term on "크루장" instead of "선장" ("ship captain"). |
| 49 | `Summoners` | `Summoners` | `소환사` | Translate English UI heading left by accident on the Driver Raid screen. |
| 50 | `Only your crew's captain can add people` | `크루 선장만 사람을 추가할 수 있습니다` | `크루장만 사람을 추가할 수 있습니다` | Unify crew leader term on "크루장" instead of "크루 선장". |
| 51 | `Stations` | `Stations` | `정류장` | Translate live UI heading left in English in UI/Driver/Crew.lua and satisfy glossary "station" = "정류장". |
| 52 | `How the shift's gold is split` | `교대 골드 분배 방식` | `근무 골드 분배 방식` | Unify work "shift" on "근무" (matching Console.lua "이번 근무") rather than "교대". |
| 53 | `Shown on the end-of-shift card.` | `교대 종료 카드에 표시됩니다.` | `근무 종료 카드에 표시됩니다.` | Unify work "shift" on "근무" rather than "교대". |
| 54 | `How much of the shift's gold goes to the Warlocks who cast (shared by casts); the rest goes to the clickers.` | `교대 골드 중 시전한 흑마법사에게 가는 비율입니다 (시전 횟수로 나눔). 나머지는 클릭한 사람들에게 갑니다.` | `근무 골드 중 시전한 흑마법사에게 가는 비율입니다 (시전 횟수로 나눔). 나머지는 클릭한 사람들에게 갑니다.` | Unify work "shift" on "근무" rather than "교대". |
| 55 | `You stop helping this captain: no more portal calls, their invites aren't accepted for you. Click twice.` | `이 선장을 돕지 않게 됩니다: 더 이상 차원문 호출이 없고, 그쪽 초대도 대신 수락되지 않습니다. 두 번 클릭하세요.` | `이 크루장을 돕지 않게 됩니다: 더 이상 차원문 호출이 없고, 그쪽 초대도 대신 수락되지 않습니다. 두 번 클릭하세요.` | Unify crew leader term on "크루장" instead of "선장". |
| 56 | `You're in %s's crew: you get the call to click the portal, and their invites are accepted for you.` | `당신은 %s님의 크루입니다. 차원문을 클릭하라는 호출을 받고, 그쪽의 초대는 자동으로 수락됩니다.` | `%s님의 크루에 속해 있습니다. 차원문을 클릭하라는 호출을 받고, 크루 초대는 자동으로 수락됩니다.` | Remove translationese pronoun "당신은" in live Crew.lua text. |
| 57 | `captain` | `대장` | `크루장` | Unify crew leader badge/role label with "크루장" across koKR. |
| 58 | `Send You're next by itself` | `"다음은 당신입니다"를 자동으로 보내기` | `"다음 순서입니다"를 자동으로 보내기` | Match updated L["You're next"] = "다음 순서입니다" without "당신". |
| 59 | `This shift` | `이번 교대` | `이번 근무` | Unify work "shift" on "이번 근무", matching Console.lua line 1993. |
| 60 | `Fair split, this shift` | `이번 교대의 공평한 분배` | `이번 근무의 공평한 분배` | Unify work "shift" on "이번 근무". |
| 61 | `Shift complete` | `교대 완료` | `근무 완료` | Unify work "shift" on "근무 완료" ("교대 완료" sounds like character/turn swap complete). |
| 62 | `Back to your console. Earnings has every shift's numbers.` | `콘솔로 돌아갑니다. 수입에서 모든 교대의 숫자를 볼 수 있습니다.` | `콘솔로 돌아갑니다. 수입에서 모든 근무 기록을 볼 수 있습니다.` | Unify work "shift" on "근무" and replace literal "숫자" with natural "기록". |
| 63 | `Sorted` | `Sorted` | `정렬됨` | Translate English left by accident. |
| 64 | `SUMMON PORTAL` | `SUMMON PORTAL` | `소환 차원문` | Translate English left by accident in UI/Bug.lua and satisfy glossary terms "summon" ("소환") and "portal" ("차원문"). |
| 65 | `alert character` | `alert character` | `알림 캐릭터` | Translate English left by accident in UI/Bug.lua, matching L["Alert character"] = "알림 캐릭터". |
| 66 | `not driving` | `not driving` | `운행 중 아님` | Translate English left by accident in UI/Bug.lua. |
| 67 | `blocked actions` | `blocked actions` | `차단된 동작` | Translate English left by accident in UI/Bug.lua. |
| 68 | `other addons` | `other addons` | `다른 애드온` | Translate English left by accident in UI/Bug.lua. |
| 69 | `perf probe` | `perf probe` | `성능 측정` | Translate English left by accident in UI/Bug.lua, matching Core/Perf.lua. |
| 70 | `changed settings` | `changed settings` | `변경된 설정` | Translate English left by accident in UI/Bug.lua. |
| 71 | `wrong invites` | `wrong invites` | `잘못된 초대` | Translate English left by accident in UI/Bug.lua. |
| 72 | `Wuber bug report` | `Wuber bug report` | `Wuber 버그 보고서` | Translate English left by accident in UI/Bug.lua. |
| 73 | `What happened:` | `What happened:` | `무슨 일이 있었나요:` | Translate English left by accident in UI/Bug.lua, matching L["What happened?"]. |
| 74 | `(not filled in)` | `(not filled in)` | `(미입력)` | Translate English left by accident in UI/Bug.lua. |
| 75 | `Errors (last 10):` | `Errors (last 10):` | `오류 (최근 10개):` | Translate English left by accident in UI/Bug.lua. |
| 76 | `Events (last 20):` | `Events (last 20):` | `이벤트 (최근 20개):` | Translate English left by accident in UI/Bug.lua. |
| 77 | `Blocked actions (last 5, the Wuber code that made the call):` | `Blocked actions (last 5, the Wuber code that made the call):` | `차단된 동작 (최근 5개, 호출한 Wuber 코드):` | Translate English left by accident in UI/Bug.lua. |
| 78 | ` (the last Wuber call before it)` | ` (the last Wuber call before it)` | ` (직전의 마지막 Wuber 호출)` | Translate English left by accident in UI/Bug.lua (preserving leading space). |
| 79 | `Wuber calls the game may refuse (last 5):` | `Wuber calls the game may refuse (last 5):` | `게임이 거부할 수 있는 Wuber 호출 (최근 5개):` | Translate English left by accident in UI/Bug.lua. |
| 80 | `  none recorded` | `  none recorded` | `  기록 없음` | Translate English left by accident in UI/Bug.lua (preserving two leading spaces). |
| 81 | `Wrong invites (last 10):` | `Wrong invites (last 10):` | `잘못된 초대 (최근 10개):` | Translate English left by accident in UI/Bug.lua. |
| 82 | `Changed settings:` | `Changed settings:` | `변경된 설정:` | Translate English left by accident in UI/Bug.lua. |
| 83 | `Other addons: unknown` | `Other addons: unknown` | `다른 애드온: 알 수 없음` | Translate English left by accident in UI/Bug.lua. |
| 84 | `Why` | `Why` | `이유` | Translate English left by accident in UI/Commands.lua. |
| 85 | `Send` | `Send` | `보내기` | Translate English left by accident in UI/Commands.lua. |
| 86 | `Command` | `Command` | `명령어` | Translate English left by accident in UI/Commands.lua. |
| 87 | `Bug` | `Bug` | `버그` | Translate English left by accident in UI/Commands.lua. |
| 88 | `Show` | `Show` | `보기` | Translate English left by accident in UI/Commands.lua, matching " · 보기" elsewhere in koKR. |

## Missing / Intentionally Untranslated Keys

1. **12 commented-out foreign channel names in `Net/Outreach.lua` (lines 131–142):**
   `Allgemein`, `Generale`, `Geral`, `Comercio`, `Commerce`, `Commercio`, `Handel`, `Comercio (Servicios)`, `Commerce (Services)`, `Commercio (Servizi)`, `Comércio (Serviços)`, `Handel (Dienstleistungen)`.
   Left commented out (`-- L[...]`) as non-translatable European client channel names and per the rule never to add or uncomment keys.
2. **English chat-matching phrases & internal code identifiers in `(not converted yet)` sections:**
   - `Drive/Core.lua`: `services, trade, lookingforgroup, world, general` and `services, trade, lookingforgroup` (internal channel-key config strings).
   - `Drive/Careful.lua` & `Drive/AutoReply.lua`: `how much`, `dm for`, `dm me`, `msg for`, `pm for`, `w for`, `whisper me`, `can i`, `could i`, `i need`, `i want`, `can someone`, `can u`, `can you`, `could you`, `looking for`, `looking to`, `inv me`, `invite me`, `sum me`, `summ me`, `summon me`, `lock taxi`, `locks taxi`, `warlock taxi`, `port me`, `tp me` (English public-chat parser tokens; per `docs/localisation/README.md`, chat-matching patterns are never sent through `W.L`).
   - `Drive/Queue.lua`: `caster cashier castAt ...` and `astral recall` (lowercase spell/field check).
   - `Drive/Chat.lua`: `Dan Rider` / `dan rider` (preview dummy name; line 2209 also references `Dan`).
   - `Drive/Cast.lua`: `Enum` (`_G["Enum"]` Lua global table key).
   - `Drive/Button.lua` & `Drive/Net.lua`: `secure attribute`, `drive beacon`, `drive request`, `drive cancel`, `drive rating` (internal debug/error tags).
   - `Theme/Tokens.lua`: `uruuru uruuru` (Inter font width measurement probe).
   - `FX/Nameplates.lua`: `Moo`, `Sweep` (addon name / internal hook slot).
   - `UI/Commands.lua`: `BINDING_NAME_CLICK WuberDriveButton:LeftButton` (`_G` key name; the visible binding label is `L["Key for the big button"]`).

## Strings Unsure About for a Native Speaker

1. **`L["Open"] = "예약 가능"` vs button references `"열기"` (`UI/Rider/Cards.lua`, `UI/Driver/Build.lua`, `UI/Driver/Mini.lua`):**
   `L["Open"]` follows `docs/localisation/notes.lua` (`"예약 가능"`, driver status adjective), while several help strings refer to pressing the console's `Open` button as `"열기"`. Once `Build.lua` and `Mini.lua` are converted, separating `W.LC("button", "Open")` (`"운행 시작"` or `"열기"`) from status `W.L["Open"]` (`"예약 가능"`) will read much more naturally to Korean players.
2. **`L["Wanted"] = "수배"` and `L["Wanted nearby"] = "근처 수배"` (`UI/Driver/Demand.lua`):**
   Matches the Western `"Bounty"` (`"현상금"`) motif, though `"수배"` alone can read like a wanted criminal notice (`지명수배`) when applied to a destination town. A native Korean player may prefer `"요청 지역"` / `"인기 목적지"` if a less literal metaphor is desired.
3. **`L["Azeroth Wrapped"] = "아제로스 랩드"` and `L["Wrapped"] = "랩드"` (`UI/Rider/Wrapped.lua`):**
   `"랩드"` is a direct phonetic transliteration of Spotify Wrapped; Korean users sometimes say `"연말결산"` / `"월간 결산"` (`"아제로스 결산"`), so native speaker feedback on `"랩드"` vs `"결산"` would be valuable.
4. **Driver rank titles (`Core/Stats.lua`):**
   `Black Cab` (`"블랙 캡"`) and `Has The Knowledge` (`"모든 길을 아는 자"`). London's "Black Cab" and "The Knowledge" exam are UK-specific cultural references; `"모범 택시"` (Korea's iconic black deluxe taxi!) would be a fun culturally equivalent localisation for `Black Cab` if the maintainer approves.
5. **Glossary `"tip"` (`"팁"`) vs UI hint `"Tip"` / `"Tips"` (`"안내"`):**
   `i18n.lua check` emits benign glossary warnings where English `"Tip"` / `"Tips"` means a UI hint (`"안내"`) rather than a gratuity (`"팁"`). Keeping `"안내"` for hints and `"팁"` for gratuities is intentional and natural in Korean.

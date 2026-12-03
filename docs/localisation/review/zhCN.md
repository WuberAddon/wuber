# Simplified Chinese (`zhCN`) Localisation Review

Reviewed `Wuber/Locales/zhCN.lua` key by key against `docs/localisation/GLOSSARY.md`, `docs/localisation/KEYS.md`, `docs/localisation/notes.lua`, and `docs/localisation/widths.lua`.

- **Changed keys:** 55
- **Keys added / removed / renamed:** 0
- **Untranslated (`-- L[...]`) keys logged (not modified):** 12 foreign chat channel name literals in `Net/Outreach.lua` (`Allgemein`, `Generale`, `Geral`, `Comercio`, `Commerce`, `Commercio`, `Handel`, `Comercio (Servicios)`, `Commerce (Services)`, `Commercio (Servizi)`, `Comércio (Serviços)`, `Handel (Dienstleistungen)`), which are matched against non-Chinese game channel names and never displayed.

## Changed Keys

| Key | Old (`zhCN`) | New (`zhCN`) | Reason |
|---|---|---|---|
| `Top worst:` | `最差单次最高：` | `单次耗时最高：` | Fix contradictory wording (`最差单次最高`); profiler heading means slowest single call, parallel to `总耗时最高：`. |
| `That trade isn't with your driver.` | `这个交易不是和你的司机进行的。` | `这次交易的对象不是你的司机。` | Replace stiff machine-translated phrasing with natural WoW player phrasing while keeping glossary term `司机`. |
| `Frosty` | `霜冻` | `冰霜` | Use standard WoW `zhCN` term `冰霜` instead of agricultural/medical `霜冻` (frostbite). |
| `Leafy` | `多叶` | `绿叶` | Replace clinical botanical term `多叶` (multifoliate) with natural passphrase adjective `绿叶`. |
| `Sprite` | `精灵` | `林精` | Use WoW `zhCN` creature term `林精` for Sprite (`精灵` means Elf and collides with Wisp `小精灵`). |
| `Wisp` | `萤火` | `小精灵` | Use official Warcraft/WoW `zhCN` term `小精灵` for Night Elf Wisp instead of `萤火`. |
| `Driving` | `Driving` | `驾驶` | Translate untranslated English label used as the `Driving` section heading in Settings (`UI/Settings/Pages.lua`). |
| `Status` | `Status` | `状态` | Translate untranslated English label. |
| `Beacon` | `Beacon` | `信标` | Translate untranslated English label consistently with `信标` used elsewhere. |
| `Drivers` | `Drivers` | `司机` | Translate untranslated English label using glossary term `司机`. |
| `Queue` | `Queue` | `队列` | Translate untranslated English label consistently with `队列` used elsewhere. |
| `Stop` | `Stop` | `停止` | Translate untranslated English label used on the driver raid-summons Stop button (`UI/Driver/Build.lua`, `Draw.lua`, `Mini.lua`). |
| `Crown` | `Crown` | `皇冠` | Translate untranslated English badge label consistently with `皇冠`. |
| `Badge` | `Badge` | `徽章` | Translate untranslated English badge label consistently with `徽章`. |
| `You, as a driver` | `你，作为司机` | `作为司机的你` | Replace English word-order calque with natural Chinese heading while keeping glossary term `司机`. |
| `Hot drop` | `热点投放` | `危险落点` | Fix mistranslation (`热点投放` means Wi-Fi hotspot or ad placement); `Hot drop` warns of enemy PvP combat at the summon spot. |
| `Your raid leader runs summons at no charge for the raid with Wuber. Ask here instead of typing in raid chat.` | `你的团队团长使用Wuber为团队进行召唤，不收费。在这里提出请求，不必在团队频道打字。` | `你的团队队长使用Wuber为团队进行召唤，不收费。在这里提出请求，不必在团队频道打字。` | Fix redundant `团队团长` to standard `zhCN` WoW term `团队队长`. |
| `Someone summons there now: book them` | `现在有人在那里召唤：预订他们` | `现在有人召唤到那里：直接预订` | Fix English pronoun calque `预订他们` and clarify summoning *to* that destination. |
| `First-open guide: it shows on the Ride tab's first screen.` | `首次打开引导：显示在“乘车”标签的第一屏。` | `首次打开引导：显示在“行程”标签的第一屏。` | Match actual Ride tab label (`L["Ride"] = "行程"`) instead of Settings section `乘车`. |
| `Trips keeps your ride history; Azeroth Wrapped sums up your month.` | `“行程记录”保存你的行程历史；“艾泽拉斯年度回顾”总结你的一个月。` | `“行程记录”保存你的行程历史；“艾泽拉斯回顾”总结你的一个月。` | Fix mistranslation (`年度回顾` means annual review, contradicting the monthly summary `总结你的一个月`). |
| `The driver you've ridden with most.` | `你乘坐最多的司机。` | `带你完成行程最多的司机。` | Fix awkward literal phrasing `乘坐...司机` (riding the driver) with natural phrasing using glossary terms `司机` and `行程`. |
| `Ride streak` | `连续乘车` | `连续行程` | Use glossary term `行程` for `ride` consistently with the Trips screen. |
| `Azeroth Wrapped` | `艾泽拉斯年度回顾` | `艾泽拉斯回顾` | Fix mistranslation (`Azeroth Wrapped` is a monthly recap, not an annual `年度` review). |
| `A short line (32 letters at most) that rides on your regular beacon, so riders read it on your row and on the Confirm card before they ask you. ` | `一句简短的文字（最多32个字母），随你的常规信标一起发出，让乘客在你那一行和确认卡片上、在向你请求之前就能读到。 ` | `一句简短的文字（最多32个字符），随你的常规信标一起发出，让乘客在向你发出请求前就能在你那一行和确认卡片上看到。 ` | Use `字符` instead of `字母` for character limit and smooth awkward double-prepositional clause order. |
| `Invite public chat riders: off (the warning can't be shown right now).` | `邀请公共频道乘客：已关闭（现在无法显示警告）。` | `邀请公共频道的乘客：已关闭（现在无法显示警告）。` | Match exact setting title `邀请公共频道的乘客`. |
| `Give a lower price to a rider who has already had enough rides from you. Set both numbers: how many rides they need (1 to 99) and how much off your price, in percent (1 to 50). Wuber counts the rides in your own earnings log, never goes under its lowest fare, and a lower price the rider typed and you accepted still wins. The rider gets no new line about it: the lower price simply appears in your normal price message. Empty: off.` | `给已经乘坐你足够多次行程的乘客一个更低的价格。请设置两个数字：他们需要乘坐的次数（1到99）和你的价格减免的百分比（1到50）。Wuber根据你自己的收入记录统计行程，绝不低于其最低车费；乘客自己输入且你接受的更低价格仍然优先。乘客不会收到关于此事的新消息：更低的价格会直接出现在你的常规价格消息中。留空：关闭。` | `给已在你这里完成足够多次行程的乘客更低的价格。请设置两个数字：他们需要的行程次数（1到99）和你的价格减免百分比（1到50）。Wuber根据你自己的收入记录统计行程，绝不低于最低车费；乘客自行出价且你接受的更低价格仍然优先。乘客不会收到额外消息：更低的价格会直接出现在你的常规报价消息中。留空：关闭。` | Fix awkward phrasing `乘坐你足够多次行程` and smooth machine-translated wording while keeping all glossary terms. |
| `The public channels Wuber reads for riders. Usually: services, trade, lookingforgroup, world, general.` | `Wuber为寻找乘客而读取的公共频道。通常：服务、交易、寻求组队、世界、综合。` | `Wuber为寻找乘客而读取的公共频道。通常：services, trade, lookingforgroup, world, general（服务、交易、寻求组队、世界、综合）。` | Preserve literal channel keys typed in the input box alongside their Chinese channel names. |
| `Where your adverts go, in turn: the one posted to longest ago first. Usually services, trade, lookingforgroup.` | `你的广告按顺序发往哪里：上次发布最久的先发。通常是服务、交易、寻求组队。` | `你的广告按顺序发往的频道：最久未发的优先。通常为：services, trade, lookingforgroup（服务、交易、寻求组队）。` | Preserve literal channel keys typed in the input box alongside their Chinese channel names and smooth phrasing. |
| `Ask or search: how do I mute sounds?` | `询问或搜索：如何静音声音？` | `询问或搜索：如何关闭声音？` | Fix redundant `静音声音` (mute sounds) to natural `关闭声音`. |
| `A short hint on the Ride tab.` | `“乘车”标签上的一句简短提示。` | `“行程”标签上的一句简短提示。` | Match actual Ride tab label (`L["Ride"] = "行程"`). |
| `Shows a short Wuber tip again on the Ride tab.` | `在“乘车”标签上再次显示一条简短的Wuber提示。` | `在“行程”标签上再次显示一条简短的Wuber提示。` | Match actual Ride tab label (`L["Ride"] = "行程"`). |
| `Login tip: it shows on the Ride tab's first screen.` | `登录提示：显示在“乘车”标签的第一屏。` | `登录提示：显示在“行程”标签的第一屏。` | Match actual Ride tab label (`L["Ride"] = "行程"`). |
| `Drivers: a crew member who disconnects no longer counts as one of your 2 helpers, and the small console's Open is greyed out until your crew is in the group.` | `司机：断线的车队成员不再计入你的 2 名帮手，并且在车队加入小队之前，小控制台的“开放”按钮会呈灰色。` | `司机：掉线的车队成员不再计入你的2位帮手，并且在车队加入小队之前，小控制台的“开放”按钮会呈灰色。` | Use Mainland WoW idiom `掉线`, match `2位帮手` in the adjacent line, and remove inconsistent spaces around `2`. |
| `services, trade, lookingforgroup, world, general` | `服务, 交易, 寻求组队, 世界, 综合` | `services, trade, lookingforgroup, world, general` | Keep internal `watchChannels` default key list in English and remove mixed ASCII comma punctuation. |
| `services, trade, lookingforgroup` | `服务, 交易, 寻求组队` | `services, trade, lookingforgroup` | Keep internal `adChannels` default key list in English and remove mixed ASCII comma punctuation. |
| `in an instance` | `在地下城中` | `在副本中` | Use `副本` for `instance` (covers raids, battlegrounds, arenas, and dungeons; `地下城` means 5-player dungeon only). |
| `Sorry {name}, I've moved to {dest} - no summon to {from} right now.` | `抱歉{name}，我已搬到{dest}，目前没有从{from}出发的召唤。` | `抱歉{name}，我已换到{dest}，目前没有前往{from}的召唤。` | Fix mistranslation (`no summon to {from}` means no summon *to* old destination `{from}`, not departing *from* `{from}`). |
| `Paused: in an instance` | `已暂停：在地下城中` | `已暂停：在副本中` | Use `副本` for `instance` consistently with the `在副本中` setting label. |
| `you are in an instance` | `你在地下城中` | `你在副本中` | Use `副本` for `instance` consistently with the `在副本中` setting label. |
| `clear request; Invite public chat riders is off` | `明确的请求；“邀请公共频道乘客”已关闭` | `明确的请求；“邀请公共频道的乘客”已关闭` | Match exact setting label `邀请公共频道的乘客`. |
| `%s, this window: %d rides, %s in %.1f open hours%s; %d riders seen (%d for %s).` | `%s，本窗口：%d次行程，%s，开放%.1f小时%s；见到%d位乘客（%d位来自%s）。` | `%s，本窗口：%d次行程，%s，开放%.1f小时%s；见到%d位乘客（%d位前往%s）。` | Fix mistranslation (`%d for %s` counts riders asking *for* destination `%s`, not coming *from* `%s`). |
| `Wuber tip for` | `Wuber提示给` | `推荐Wuber给` | Use natural verb phrase before a player's name on the big button when whispering how to get Wuber. |
| `taken off the list: right-click their portrait to remove them` | `已从列表移除：右键点击其头像可移除他们` | `已从列表移除：右键点击其头像可移出小队` | Clarify that right-clicking the unit portrait removes the player from the party rather than repeating `移除`. |
| ` rider is` | ` 位乘客仍和你在一起。仍要关闭吗？` | ` 位乘客` | Translate only the key fragment itself without baking in the concatenated tail ` still with you. Close anyway?`. |
| ` riders are` | ` 位乘客仍和你在一起。仍要关闭吗？` | ` 位乘客` | Translate only the key fragment itself without baking in the concatenated tail ` still with you. Close anyway?`. |
| `Everyone who rode with you: your notes, gifts and their rides. Search by name.` | `所有乘坐过你的人：你的备注、礼物和他们的行程。可按名字搜索。` | `所有搭过你车的乘客：你的备注、赠送记录和他们的行程。可按名字搜索。` | Fix awkward/inappropriate phrasing `乘坐过你的人` (literally 'people who rode you') to polite gamer phrasing. |
| `Paying riders from anywhere: they find you on the map and in chat, and pay the Warlock who summons them.` | `随处收费的乘客：他们在地图上和聊天中找到你，并向召唤他们的术士付款。` | `来自各处的付费乘客：他们在地图上和聊天中找到你，并向召唤他们的术士付款。` | Fix mistranslation (`随处收费的乘客` meant 'riders who charge fees everywhere' instead of 'paying riders from anywhere'). |
| ` No Wuber: nobody sees their Soul Shards.` | ` 没有Wuber：没人能看到自己的灵魂碎片。` | ` 没有Wuber：没人能看到其灵魂碎片。` | Fix mistranslation in `UI/Driver/Console.lua` (`their` refers to that Warlock without Wuber, not `自己的` 'one's own'). |
| `Stations` | `Stations` | `站点` | Translate untranslated English heading/tooltip on the live Crew screen (`UI/Driver/Crew.lua`) using glossary term `站点`. |
| `Remove` | `Remove` | `移除` | Translate untranslated English button/tooltip label on the live Crew screen (`UI/Driver/Crew.lua`). |
| `Takes them out of your crew. They're told, and are treated like anyone else again.` | `将他们移出你的车队。他们会收到通知，并重新被当作普通人对待。` | `将他们移出你的车队。对方会收到通知，并恢复按普通玩家处理。` | Replace awkward/condescending `被当作普通人对待` with natural in-game phrasing `按普通玩家处理`. |
| `not heard lately` | `最近没有收到` | `近期无响应` | Fix incomplete verb phrase (`最近没有收到` lacked an object) for the crew member heartbeat status label. |
| `\"Get Wuber\" whispers a rider who asked in chat how to get Wuber. It isn't offered to` | `“获取Wuber”会向在聊天中询问如何获取Wuber的乘客发密语。它不会发给` | `“获取Wuber”会向在聊天中提出请求的乘客密语如何获取Wuber。它不会提供给` | Fix syntactic misparse (`whispers [a rider who asked in chat] [how to get Wuber]` was mistranslated as a rider asking how to get Wuber). |
| ` stamped gifted ` | ` 已盖上已赠送标记 ` | ` 已盖上赠送标记 ` | Remove repetitive `已...已` wording in toast fragment. |
| `Driver mode isn't loaded, so riders can't see you yet.` | `驾驶模式未加载，所以乘客还看不到你。` | `司机模式未加载，所以乘客还看不到你。` | Use glossary term `司机` for `Driver mode`. |

## Strings Unsure About / Native Speaker & Maintainer Notes

- **London cab driver rank titles (`Core/Stats.lua`):** `Learner` (`学徒`), `Cabbie` (`出租车司机`), `Black Cab` (`黑色出租车`), `Chauffeur` (`专职司机`), and `Has The Knowledge` (`熟知全城`) reference London taxi culture (`Black Cab` and `The Knowledge` exam). A native `zhCN` player may prefer more idiomatic Chinese driver-rank flavours (e.g. `金牌专车` / `活地图`), depending on whether the maintainer wants to keep the British taxi nod.
- **Group Finder (`Net/GroupFinder.lua`):** Kept Blizzard's official `zhCN` UI name `队伍查找器` (`i18n.lua` emits informational warnings because `glossary.lua` maps `group` to `小队`, whereas Blizzard names the feature `队伍查找器` rather than `小队查找器`). Also check the exact Forever 16001 client button labels inside Group Finder (`自行登记`, `自定义`, `登记我`) in game.
- **English chat-matching phrases (`Drive/Careful.lua`, `Drive/AutoReply.lua`):** Keys such as `how much`, `dm for`, `can i`, `summon me`, `lock taxi`, `port me`, and `tp me` are in `(not converted yet)` tables used to parse public English chat, not UI labels. Their existing `zhCN` translations were left untouched so no unnecessary churn is introduced before code conversion excludes them.
- **Diagnostic bug report dump (`UI/Bug.lua`):** Lines inside `UI.Bug.Report()` (`Wuber bug report`, `Errors (last 10):`, `SUMMON PORTAL`, etc.) are `(not converted yet)` diagnostic output meant to be pasted on CurseForge for the maintainer; left as-is.
- **`Skip the bird` (`UI/Bird.lua`):** `不用坐鸟` uses authentic Mainland WoW player slang (`坐鸟` = taking a flight master gryphon/wyvern). A native speaker could confirm whether `不用坐鸟` feels right in tone alongside the more neutral `飞行报价`.

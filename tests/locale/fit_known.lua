-- The text fit gate's known list: layout problems in the nine languages that are real and not fixed yet. THIS LIST ONLY SHRINKS.
-- Its entries are 2.6.1 work: each one needs a different layout (a row or card that is rebuilt, not a width that is nudged), and
-- none is ever fixed by shorter words. 2.6.0 emptied it from 1101 entries to the few that are left (text fit group 6: one fit rule
-- in every language, English too); tests/look260/f6_english_fit_test.lua holds the count it may never exceed.
-- sweep[locale]["<shot> | <the label's source line> | <kind>"] = why: a problem of the layout check's languages pass
--   (tools/layout-check.lua, a full run or --languages-only: each language with its margin, 8% Latin, 15% the stand-in fonts).
--   The source line is the problem's frame name without its words, a row's number as # ("Confirm.lua:247(Tokens.lua) headline").
-- slots[locale]["<file under Wuber/> | <key>"] = why: a kit call whose translation does not fit its box at the kit's largest size
--   (tests/locale/fit_slots_test.lua).
-- A listed line is reported and does not fail while it still fails. The moment it passes it FAILS the gate:
-- "now fits: take it off the list". So the list only shrinks: delete the line in the pull request that makes it fit.
-- A new problem is never added here to make a gate green, and the count in f6_english_fit_test.lua is never raised: fix the layout
-- (the maintainer's rule: never shorten the words).
-- The reason is what the check said when the line was written. Many of the ruRU, koKR, zhCN and zhTW lines come from the fake game's
-- stand-in fonts and may not show in the real client; the Lab photo tour (which needs the game) is where to look at them.
return {
	sweep = {
		deDE = {
			["crew/folded | Wizard.lua:231(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('Name oder Name-Realm')",
			["demand/unfolded | Demand.lua:262(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('ein Wunsch, keine Zahlung')",
			["home_bounty/folded | Home.lua:420(Tokens.lua) note | clipped"] = "clipped: cut by its view Home.lua:886 Frame (bottom by 5) ('Ein Kopfgeld ist ein Wunsch,~')",
			["raid/unfolded | Raid.lua:520(Tokens.lua) FontString | clipped"] = "clipped: cut by its view Console.lua:393(Forms.lua) Frame (right by 7) ('Klick: als Nächsten beschw�~')",
			["raid/unfolded | Rows.lua:406(Tokens.lua) what | cut"] = "cut: cut short ('...') (' · erneut beschwören (Vers~')",
			["wizard_noanswer_long/folded | Wizard.lua:231(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('Name oder Name-Realm')",
		},
		frFR = {
			["crew_noanswer_long/folded | Wizard.lua:123(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Il vous faut deux autres per~')",
			["messages_line_greet/unfolded | Messages.lua:207(Tokens.lua) FontString | clipped"] = "clipped: cut by its view Console.lua:393(Forms.lua) Frame (top by 2) ('149 / 190')",
			["messages_line_greet/unfolded | Messages.lua:210(Tokens.lua) FontString | clipped"] = "clipped: cut by its view Console.lua:393(Forms.lua) Frame (top by 2) ('Touchez pour ajouter')",
		},
		esES = {
			["wizard_notlock/folded | Screens.lua:161(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('Configurar la conducción')",
		},
		esMX = {
			["wizard_notlock/folded | Screens.lua:161(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('Configurar la conducción')",
		},
		ptBR = {
		},
		ruRU = {
			["crew/folded | Crew.lua:185(Tokens.lua) FontString | overlap"] = "overlap: overlaps Screens.lua:214(Tokens.lua) FontString 'Ваша команда. Ч�~' (96 x 2) ('В вашей команде')",
			["crew_noanswer_long/folded | Crew.lua:185(Tokens.lua) FontString | overlap"] = "overlap: overlaps Screens.lua:214(Tokens.lua) FontString 'Ваша команда. Ч�~' (96 x 2) ('В вашей команде')",
			["crew_noanswer_long/folded | Wizard.lua:123(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Чтобы открытьс�~')",
			["earnings/folded | Earnings.lua:667(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Команда')",
			["earnings/unfolded | Earnings.lua:667(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Команда')",
			["earnings_empty/folded | Earnings.lua:667(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Команда')",
			["earnings_empty/unfolded | Earnings.lua:667(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Команда')",
			["earnings_heatmap/folded | Earnings.lua:1095(Tokens.lua) days.# | clipped"] = "clipped: cut by its view Screens.lua:185(Forms.lua) Frame (top by 2) ('Пт')",
			["earnings_heatmap/unfolded | Earnings.lua:667(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Команда')",
			["earnings_tips/unfolded | Earnings.lua:667(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Команда')",
			["login_drive/folded | Build.lua:774(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Здесь появятся ~')",
			["login_drive/folded | Build.lua:979(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Продавать приз�~')",
			["login_drive/folded | Window.lua:457(Tokens.lua) label | pill"] = "pill: runs out of its own button Window.lua:446 Button (left by 3) ('Вождение')",
			["menu_chat/folded | Sheets.lua:561(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Пришёл нажать н~')",
			["settings/folded | Find.lua:270(Tokens.lua) title | clipped"] = "clipped: cut by its view Find.lua:442(Forms.lua) Frame (bottom by 10) ('Водители на кар~')",
			["settings_check_long/folded | Find.lua:270(Tokens.lua) title | clipped"] = "clipped: cut by its view Find.lua:442(Forms.lua) Frame (bottom by 10) ('Водители на кар~')",
			["sheet_places/folded | Sheets.lua:119(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('Оставьте пусты�~')",
			["simple_sheet/folded | Sheets.lua:119(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('Оставьте пусты�~')",
			["console_close_line/folded | Build.lua:774(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Слово для шепот~')",
			["console_close_line/unfolded | Build.lua:774(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Слово для шепот~')",
			["console_close_keep/folded | Build.lua:774(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Слово для шепот~')",
			["console_close_keep/unfolded | Build.lua:774(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('Слово для шепот~')",
			["wizard_summoner/folded | Wizard.lua:534(Tokens.lua) sub | cut"] = "cut: cut short (\"...\") ('главный призыв�~')",
			["blocked_full/folded | Screens.lua:234(Tokens.lua) why | under"] = "under: partly under Messages.lua:649(Widgets.lua) btn \"Разблокиро~\" (38 x 19) ('you left without paying last~')",
			["blocked_full/folded | Messages.lua:649(Tokens.lua) label | overlap"] = "overlap: overlaps Screens.lua:234(Tokens.lua) why \"you left without paying last~\" (18 x 12) ('Разблокировать')",
			["inflight/folded | Home.lua:404(Tokens.lua) label | clipped"] = "clipped: cut by its view Home.lua:895 Frame (bottom by 8) ('Закрепить 50s')",
			-- (2.6.0) whatsnew_list_260: the 2.6.0 card over the phone, as whatsnew_list (its entries above)
			["whatsnew_list_260/folded | ListBar.lua:150(Tokens.lua) line | cut"] = "cut: cut short ('...') ('Водители сами з~')",
			["whatsnew_list_260/unfolded | ListBar.lua:150(Tokens.lua) line | cut"] = "cut: cut short ('...') ('Водители сами з~')",
		},
		koKR = {
			["console_open/unfolded | Earnings.lua:1072(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('칸을 누르세요')",
			["crew_noanswer_long/folded | Wizard.lua:123(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('열려면 차원문을 클�~')",
			["crew/folded | Crew.lua:185(Tokens.lua) FontString | overlap"] = "overlap: overlaps Screens.lua:234(Tokens.lua) FontString \"내 크루입니다. 흑마�~\" (98 x 6) ('내 크루에 있음')",
			["messages/folded | Messages.lua:383(Tokens.lua) when | under"] = "under: partly under Messages.lua:357 Button \"환영, 지불 부�~\" (113 x 4) ('내 대기열에서 첫 번�~')",
			["messages/unfolded | Messages.lua:383(Tokens.lua) when | under"] = "under: partly under Messages.lua:357 Button \"환영, 지불 부�~\" (113 x 4) ('내 대기열에서 첫 번�~')",
			["messages_edit/unfolded | Messages.lua:383(Tokens.lua) when | under"] = "under: partly under Messages.lua:357 Button \"환영, 지불 부�~\" (113 x 4) ('내 대기열에서 첫 번�~')",
			["crew_noanswer_long/folded | Crew.lua:185(Tokens.lua) FontString | overlap"] = "overlap: overlaps Screens.lua:234(Tokens.lua) FontString \"내 크루입니다. 흑마�~\" (98 x 6) ('내 크루에 있음')",
			["messages_line_greet/unfolded | Messages.lua:383(Tokens.lua) when | under"] = "under: partly under Messages.lua:357 Button \"환영, 지불 부�~\" (113 x 4) ('내 대기열에서 첫 번�~')",
			["messages_line_pay/unfolded | Messages.lua:383(Tokens.lua) when | under"] = "under: partly under Messages.lua:357 Button \"환영, 지불 부�~\" (113 x 4) ('내 대기열에서 첫 번�~')",
			["messages_line_next/unfolded | Messages.lua:383(Tokens.lua) when | under"] = "under: partly under Messages.lua:357 Button \"환영, 지불 부�~\" (113 x 4) ('내 대기열에서 첫 번�~')",
		},
		zhCN = {
			["crew_noanswer_long/folded | Wizard.lua:123(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('开放前，你的小队中�~')",
			["customers_mail/folded | Customers.lua:747(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('上次：17 Nov · Orgrimmar~')",
			["customers_mail/unfolded | Customers.lua:747(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('上次：17 Nov · Orgrimmar~')",
			["demand/unfolded | \"3位乘客 · 40s–60s · 最新2分...\" | tofu"] = "tofu: U+2013 – is not in arkai_t.ttf (gb2312)",
			["demand/unfolded | Console.lua:421(Tokens.lua) gold | clipped"] = "clipped: cut by its view Console.lua:393(Forms.lua) Frame (bottom by 3) ('3g 80s')",
			["earnings/folded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 目标2g' (109 x 3) ('1.7g')",
			["earnings/unfolded | \"最佳时段：19:00–22:00\" | tofu"] = "tofu: U+2013 – is not in arkai_t.ttf (gb2312)",
			["earnings/unfolded | Earnings.lua:438(Tokens.lua) text | overlap"] = "overlap: overlaps Earnings.lua:436(Tokens.lua) text '试试周一 22:00' (9 x 13) ('最佳时段：19:00–22:00')",
			["earnings/unfolded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 目标2g' (109 x 3) ('1.7g')",
			["earnings/unfolded | Earnings.lua:734(Tokens.lua) label | cut"] = "cut: cut short ('...') ('重置统计')",
			["earnings/unfolded | Earnings.lua:798(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('每小时10金')",
			["earnings_empty/folded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 开放一段时~' (22 x 3) ('-')",
			["earnings_empty/unfolded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 开放一段时~' (22 x 3) ('-')",
			["earnings_empty/unfolded | Earnings.lua:734(Tokens.lua) label | cut"] = "cut: cut short ('...') ('重置统计')",
			["earnings_empty/unfolded | Earnings.lua:798(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('每小时10金')",
			["earnings_heatmap/folded | \"最佳时段：19:00–22:00\" | tofu"] = "tofu: U+2013 – is not in arkai_t.ttf (gb2312)",
			["earnings_heatmap/folded | Earnings.lua:438(Tokens.lua) text | overlap"] = "overlap: overlaps Earnings.lua:436(Tokens.lua) text '试试周一 22:00' (9 x 13) ('最佳时段：19:00–22:00')",
			["earnings_heatmap/folded | Earnings.lua:734(Tokens.lua) label | cut"] = "cut: cut short ('...') ('重置统计')",
			["earnings_heatmap/folded | Earnings.lua:798(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('每小时10金')",
			["earnings_heatmap/unfolded | \"最佳时段：19:00–22:00\" | tofu"] = "tofu: U+2013 – is not in arkai_t.ttf (gb2312)",
			["earnings_heatmap/unfolded | Earnings.lua:438(Tokens.lua) text | overlap"] = "overlap: overlaps Earnings.lua:436(Tokens.lua) text '试试周一 22:00' (9 x 13) ('最佳时段：19:00–22:00')",
			["earnings_heatmap/unfolded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 目标2g' (109 x 3) ('1.7g')",
			["earnings_heatmap/unfolded | Earnings.lua:734(Tokens.lua) label | cut"] = "cut: cut short ('...') ('重置统计')",
			["earnings_heatmap/unfolded | Earnings.lua:798(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('每小时10金')",
			["earnings_tips/folded | Earnings.lua:438(Tokens.lua) text | overlap"] = "overlap: overlaps Earnings.lua:436(Tokens.lua) text '试试周一 22:00' (22 x 13) ('开放几个小时来找出�~')",
			["earnings_tips/folded | Earnings.lua:734(Tokens.lua) label | cut"] = "cut: cut short ('...') ('重置统计')",
			["earnings_tips/folded | Earnings.lua:798(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('每小时10金')",
			["earnings_tips/unfolded | Earnings.lua:438(Tokens.lua) text | overlap"] = "overlap: overlaps Earnings.lua:436(Tokens.lua) text '试试周一 22:00' (22 x 13) ('开放几个小时来找出�~')",
			["earnings_tips/unfolded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 目标2g' (109 x 3) ('1.3g')",
			["earnings_tips/unfolded | Earnings.lua:734(Tokens.lua) label | cut"] = "cut: cut short ('...') ('重置统计')",
			["earnings_tips/unfolded | Earnings.lua:798(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('每小时10金')",
			["finding_grouped/folded | Booking.lua:489(Tokens.lua) to | cut"] = "cut: cut short ('...') ('Undercity')",
			["login_drive/folded | Button.lua:983(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('点击下方的“开放”�~')",
			["login_paused/folded | Button.lua:983(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('没有新的人被邀请：�~')",
			["menu_chat/folded | Sheets.lua:561(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('你下一次点击大按钮�~')",
			["raincheck/folded | Cards.lua:276(Tokens.lua) title | overlap"] = "overlap: overlaps Moments.lua:391(Tokens.lua) label '接受' (32 x 3) ('Nia's Portals')",
			["rank_own/unfolded | Console.lua:447(Tokens.lua) text | cut"] = "cut: cut short ('...') ('黑色出租车 · 73次召�~')",
			["sheet_places/folded | Sheets.lua:125(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Eastern Plaguelands')",
			["simple_earnings/folded | Earnings.lua:674(Tokens.lua) FontString | overlap"] = "overlap: overlaps Earnings.lua:675(Tokens.lua) FontString '每小时 · 目标2g' (109 x 3) ('1.7g')",
			["tipcard/folded | Cards.lua:276(Tokens.lua) title | overlap"] = "overlap: overlaps Tips.lua:282(Tokens.lua) label '下一条提示' (61 x 3) ('Nia's Portals')",
			["finding_grouped/unfolded | Cards.lua:276(Tokens.lua) FontString | overlap"] = "overlap: overlaps Cards.lua:276(Tokens.lua) sub \"前往Thunder Bluff · 无�~\" (6 x 11) ('123g 45s 67c')",
			["home_busy_long/folded | Cards.lua:276(Tokens.lua) sub | overlap"] = "overlap: overlaps Home.lua:858(Tokens.lua) FontString \"在线司机\" (36 x 3) ('前往Thunder Bluff · 由Ba~')",
			["inflight/folded | Home.lua:605(Tokens.lua) title | overlap"] = "overlap: overlaps Home.lua:858(Tokens.lua) FontString \"前往Feathermoon Stronghold~\" (172 x 18) ('目前没有人召唤到Feat~')",
			["inflight/unfolded | Home.lua:605(Tokens.lua) title | overlap"] = "overlap: overlaps Home.lua:858(Tokens.lua) FontString \"前往Feathermoon Stronghold~\" (172 x 18) ('目前没有人召唤到Feat~')",
			-- (2.6.0) whatsnew_list_260: the 2.6.0 card over the phone, the same labels as whatsnew_list_253 (its entries above)
			["whatsnew_list_260/folded | Cards.lua:254(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('50s')",
			["whatsnew_list_260/folded | WhatsNew.lua:337(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('车队的点击者：即使~')",
			["whatsnew_list_260/unfolded | WhatsNew.lua:337(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('车队的点击者：即使~')",
			["whatsnew_list_260/unfolded | Cards.lua:201(Tokens.lua) label | overlap"] = "overlap: overlaps Cards.lua:254(Tokens.lua) title 'Nia's Portals' (13 x 13) ('创始人')",
			["whatsnew_list_260/unfolded | Cards.lua:254(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('60s')",
			["whatsnew_list_260/unfolded | Cards.lua:254(Tokens.lua) title | under"] = "under: partly under Cards.lua:201(Widgets.lua) royal.chip '创始人' (21 x 17) ('Nia's Portals')",
			["whatsnew_list_260/unfolded | WorldMap.lua:1378(Tokens.lua) FontString | cut"] = "cut: cut short ('...') ('卡利姆多')",
		},
		zhTW = {
			["crew_noanswer_long/folded | Wizard.lua:123(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('你的小隊中需要另外�~')",
		},
	},
	slots = {
		deDE = {
			["UI/Driver/Build.lua | Sell summons"] = "'Beschwörungen verkaufen' needs 176, room 144 x 1 line(s)",
		},
		frFR = {
		},
		esES = {
		},
		esMX = {
		},
		ptBR = {
		},
		ruRU = {
		},
		koKR = {
		},
		zhCN = {
		},
		zhTW = {
		},
	},
}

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
			["raid/unfolded | Raid.lua:531(Tokens.lua) FontString | clipped"] = "clipped: cut by its view Draw.lua:1678(Forms.lua) Frame (right by 7) ('Klick: als Nächsten beschw�~')",
		},
		frFR = {
			["messages_line_greet/unfolded | Messages.lua:210(Tokens.lua) FontString | clipped"] = "clipped: cut by its view Draw.lua:1678(Forms.lua) Frame (top by 2) ('Touchez pour ajouter')",
		},
		esES = {
		},
		esMX = {
		},
		ptBR = {
		},
		ruRU = {
			["login_drive/folded | State.lua:1769(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Продавать приз�~')",
			["login_drive/folded | Window.lua:457(Tokens.lua) label | pill"] = "pill: runs out of its own button Window.lua:446 Button (left by 3) ('Вождение')",
		},
		koKR = {
		},
		zhCN = {
			["customers_mail/folded | Customers.lua:747(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('上次：17 Nov · Orgrimmar~')",
			["customers_mail/unfolded | Customers.lua:747(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('上次：17 Nov · Orgrimmar~')",
			["login_paused/folded | Button.lua:983(Tokens.lua) sub | cut"] = "cut: cut short ('...') ('没有新的人被邀请：�~')",
			["sheet_places/folded | Sheets.lua:164(Tokens.lua) label | cut"] = "cut: cut short ('...') ('Eastern Plaguelands')",
		},
		zhTW = {
		},
	},
	slots = {
		deDE = {
			["UI/Driver/State.lua | Sell summons"] = "'Beschwörungen verkaufen' needs 176, room 144 x 1 line(s)",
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

-- The known failures of tests/localisation/localised_clients_test.lua: [check id] = { [locale] = why }.
-- Measured on main with the fake's localised clients (tests/lib/locales.lua). A listed check must still FAIL
-- (the test says when it starts to pass: then take its line off here and off KNOWN-FAILURES.md). A check not
-- listed for a locale is a guard and must pass. "got:" is what the check saw on main.
return {
	["advert-general-only"] = {
		koKR = "W.ChannelBase (Wuber/Net/Outreach.lua:78-84) reads only English channel names, so the local General channel is not an advert channel: the player is told to join General while in it (the German player's report) (got: advert channel base (got nil): expected general, got nil)",
	},
	["driver-adtargets"] = {
		esES = "DR.AdTargets (Wuber/Drive/Service.lua) picks channels by W.ChannelBase, English names only (got: advert targets: expected 2,4, got )",
	},
	["channel-base-general"] = {
		koKR = "W.ChannelBase (Wuber/Net/Outreach.lua:83) takes the first ASCII word: a local name is not mapped to 'general' (accented or non-Latin letters even cut it short) (got: 공개 - 오그리마: expected general, got nil)",
	},
	["channel-base-localdefense"] = {
		ruRU = "W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LocalDefense name is not mapped to 'localdefense' (got: ОборонаЛокальный - Оргриммар: expected localdefense, got nil)",
		koKR = "W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LocalDefense name is not mapped to 'localdefense' (got: 수비 - 오그리마: expected localdefense, got nil)",
		zhCN = "W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LocalDefense name is not mapped to 'localdefense' (got: 本地防务 - 奥格瑞玛: expected localdefense, got nil)",
		zhTW = "W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LocalDefense name is not mapped to 'localdefense' (got: 本地防務 - 奧格瑪: expected localdefense, got nil)",
	},
	["channel-base-lookingforgroup"] = {
		esES = "W.ChannelBase (Wuber/Net/Outreach.lua:83): the local LookingForGroup name is not mapped to 'lookingforgroup' (got: Buscando grupo: expected lookingforgroup, got buscando)",
	},
	["channel-base-services"] = {
		esES = "W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)' (got: Servicios - Ciudad: expected services, got servicios)",
		esMX = "W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)' (got: Servicios - Ciudad: expected services, got servicios)",
		ptBR = "W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)' (got: Serviços - Cidade: expected services, got servi)",
		ruRU = "W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)' (got: Торговля (Услуги) - Город: expected services, got nil)",
		zhCN = "W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)' (got: 服务 - 城市: expected services, got nil)",
		zhTW = "W.ChannelBase (Wuber/Net/Outreach.lua:82) knows only the English 'Trade (Services)' (got: 服務 - 城鎮: expected services, got nil)",
	},
	["buyer-watch-trade"] = {
		deDE = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. Handel - Stadt) with watchChannels services, trade, lookingforgroup, world, general)",
		frFR = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. Commerce - Ville) with watchChannels services, trade, lookingforgroup, world, general)",
		esES = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. Comercio - Ciudad) with watchChannels services, trade, lookingforgroup, world, general)",
		esMX = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. Comercio - Ciudad) with watchChannels services, trade, lookingforgroup, world, general)",
		ptBR = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. Comércio - Cidade) with watchChannels services, trade, lookingforgroup, world, general)",
		ruRU = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. Торговля - Город) with watchChannels services, trade, lookingforgroup, world, general)",
		koKR = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. 거래 - 도시) with watchChannels services, trade, lookingforgroup, world, general)",
		zhCN = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. 交易 - 城市) with watchChannels services, trade, lookingforgroup, world, general)",
		zhTW = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches the channel name against the English words of watchChannels (Wuber/Drive/Core.lua:78): a driver hears no buyers in the local Trade channel (got: DR.Market(2. 交易 - 城鎮) with watchChannels services, trade, lookingforgroup, world, general)",
	},
	["buyer-watch-lfg"] = {
		deDE = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. SucheNachGruppe) with watchChannels services, trade, lookingforgroup, world, general)",
		frFR = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. RechercheDeGroupe) with watchChannels services, trade, lookingforgroup, world, general)",
		esES = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. Buscando grupo) with watchChannels services, trade, lookingforgroup, world, general)",
		esMX = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. BuscarGrupo) with watchChannels services, trade, lookingforgroup, world, general)",
		ptBR = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. ProcurandoGrupo) with watchChannels services, trade, lookingforgroup, world, general)",
		ruRU = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. ПоискСпутников) with watchChannels services, trade, lookingforgroup, world, general)",
		koKR = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. 파티찾기) with watchChannels services, trade, lookingforgroup, world, general)",
		zhCN = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. 寻求组队) with watchChannels services, trade, lookingforgroup, world, general)",
		zhTW = "DR.Market (Wuber/Drive/Queue.lua:646-656) matches English words only: a driver hears no buyers in the local LookingForGroup channel (got: DR.Market(4. 尋求組隊) with watchChannels services, trade, lookingforgroup, world, general)",
	},
	["money-symbols"] = {
		frFR = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5o20a: expected 52000, got nil)",
		esES = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5o20p: expected 52000, got nil)",
		esMX = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5o20p: expected 52000, got nil)",
		ptBR = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5o20p: expected 52000, got nil)",
		ruRU = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5з20с: expected 52000, got nil)",
		koKR = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5골20실: expected 52000, got nil)",
		zhCN = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5金20银: expected 52000, got nil)",
		zhTW = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only the letters g, s and c, not the client's own coin letters (got: 5金20銀: expected 52000, got nil)",
	},
	["money-words"] = {
		enUS = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 Gold: expected 50000, got nil)",
		deDE = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 Gold: expected 50000, got nil)",
		frFR = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 Or: expected 50000, got nil)",
		esES = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 oro: expected 50000, got nil)",
		esMX = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 oro: expected 50000, got nil)",
		ptBR = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 de Ouro: expected 50000, got nil)",
		ruRU = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 |4золотая:золотые:золотых;: expected 50000, got nil)",
		koKR = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5 골드: expected 50000, got nil)",
		zhCN = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5金币: expected 50000, got nil)",
		zhTW = "W.ParseMoney (Wuber/Core/Runtime.lua:320-339) reads only g/s/c letters, not the coin words of GOLD_AMOUNT (in English either) (got: 5金幣: expected 50000, got nil)",
	},
}
